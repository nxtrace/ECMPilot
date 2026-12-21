#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# The router has no hardware NIC. Each test link ends at its own NAT and peer.
set -eu
test "$(pwd)" = /root/ci
test -b /dev/vdc
grep -qw ecmpilot_anchor_lab=1 /proc/cmdline
for dev in /sys/class/net/*; do test ! -e "$dev/device"; done
test -z "$(ip route show default)"
test -z "$(ip -6 route show default)"
test -z "$(ip netns list)"
test "$(cat /proc/sys/net/ipv4/ip_forward)" = 1

ip netns add client
ip link add lan0 type veth peer name lanpeer
ip link set lanpeer netns client
ip link set lan0 up
ip addr add 203.0.113.1/29 dev lan0
ip -n client link set lo up
ip -n client link set lanpeer up
ip -n client addr add 203.0.113.2/29 dev lanpeer
ip -n client addr add 203.0.113.3/29 dev lanpeer
ip -n client route add 192.0.2.0/24 via 203.0.113.1 dev lanpeer

# Reserve disjoint port ranges for pinned, endpoint-dependent and random mappings.
# Pinned ports change parity as they pass the NAT. A fast external port will
# therefore correspond to an odd internal port on the positive control link.
port_map() {
    awk -v name="$1" -v shift="$2" 'BEGIN {
        print "add map ip upstream "name" { type inet_service : inet_service; }"
        for (p=61000;p<=65535;p++) {
            if ((p-61000)%128==0) printf "add element ip upstream %s { ",name
            printf "%d : %d",p,p-shift
            if ((p-61000)%128==127 || p==65535) print " }"
            else printf ", "
        }
    }'
}
gateway() {
    i=$1
    localip=$2
    gateway=$3
    public=$4
    host=$5
    for ns in "nat$i" "srv$i"; do
        ip netns add "$ns"
        ip -n "$ns" link set lo up
    done
    ip link add "test$i" type veth peer name inside
    ip link set inside netns "nat$i"
    ip link set "test$i" up
    ip link add outside type veth peer name srvpeer
    ip link set outside netns "nat$i"
    ip link set srvpeer netns "srv$i"
    ip -n "nat$i" link set inside up
    ip -n "nat$i" link set outside up
    ip -n "nat$i" addr add "$gateway/30" dev inside
    ip -n "nat$i" addr add "$public/30" dev outside
    ip -n "nat$i" route add 192.0.2.0/24 via "$host" dev outside
    ip netns exec "nat$i" sysctl -w net.ipv4.ip_forward=1
    ip -n "srv$i" link set srvpeer up
    ip -n "srv$i" addr add "$host/30" dev srvpeer
    for octet in 20 30 31 32; do ip -n "srv$i" addr add "192.0.2.$octet/32" dev lo; done
    ubus call network add_dynamic "{\"name\":\"wan$i\",\"device\":\"test$i\",\"proto\":\"static\",\"ipaddr\":[\"$localip/30\"],\"defaultroute\":false,\"peerdns\":false}"
    for retry in $(seq 1 15); do
        if ip -o -4 addr show dev "test$i" | grep -qF "$localip/30"; then break; fi
        sleep 1
    done
    ip -o -4 addr show dev "test$i" | grep -F "$localip/30"
    for ns in "nat$i" "srv$i"; do test -z "$(ip -n "$ns" route show default)"; done
    {
        echo 'add table ip upstream'
        port_map pinned 31001
        if [ "$i" = 1 ]; then port_map shifted 18000; fi
        cat <<RULES
add set ip upstream held { type inet_service; flags dynamic,timeout; timeout 48s; size 8192; }
add chain ip upstream watch { type filter hook forward priority 0; policy accept; }
add rule ip upstream watch iifname "inside" tcp dport { 34125, 34127 } tcp flags & (rst | fin) == 0 counter update @held { tcp sport timeout 48s }
add rule ip upstream watch iifname "inside" tcp dport { 34125, 34127 } tcp flags & (rst | fin) != 0 delete @held { tcp sport }
add rule ip upstream watch iifname "outside" tcp sport { 34125, 34127 } tcp flags & (rst | fin) != 0 delete @held { tcp dport }
add chain ip upstream nat { type nat hook postrouting priority 100; policy accept; }
add rule ip upstream nat oifname "outside" tcp sport 61000-65535 tcp dport { 34125, 34127 } counter snat to $public : tcp sport map @pinned
RULES
        if [ "$i" = 1 ]; then
            echo "add rule ip upstream nat oifname \"outside\" tcp sport 61000-65535 tcp sport @held counter snat to $public : tcp sport map @shifted"
        else
            echo "add rule ip upstream nat oifname \"outside\" tcp sport 61000-65535 tcp sport @held counter snat to $public : tcp sport map @pinned"
        fi
        echo "add rule ip upstream nat oifname \"outside\" meta l4proto tcp counter snat to $public:11000-27000 random"
    } > "nat$i.nft"
    ip netns exec "nat$i" nft -f "nat$i.nft"
    srv_tc() { ip netns exec "srv$i" tc "$@"; }
    srv_tc qdisc add dev srvpeer root handle 1: prio bands 2 priomap 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1
    srv_tc qdisc add dev srvpeer parent 1:1 handle 10: netem delay 4ms
    srv_tc qdisc add dev srvpeer parent 1:2 handle 20: netem delay 31ms
    srv_tc filter add dev srvpeer protocol ip parent 1: prio 1 u32 match ip protocol 6 0xff match ip dport 0 1 flowid 1:1
}
gateway 0 198.51.100.1 198.51.100.2 198.51.100.129 198.51.100.130
gateway 1 198.51.100.5 198.51.100.6 198.51.100.133 198.51.100.134
ip route add 192.0.2.0/24 via 198.51.100.2 dev test0 src 198.51.100.1
ip route add 192.0.2.0/24 via 198.51.100.6 dev test1 src 198.51.100.5 table 211
ip rule add pref 12001 from 203.0.113.3/32 to 192.0.2.0/24 lookup 211
ip rule add pref 12002 from 198.51.100.5/32 to 192.0.2.0/24 lookup 211
ip rule add pref 12003 oif test1 to 192.0.2.0/24 lookup 211
sleep 4
nft -f - <<'RULES'
insert rule inet fw4 forward iifname "lan0" oifname { "test0", "test1" } ip saddr 203.0.113.0/29 ip daddr 192.0.2.20 tcp dport 443-449 counter accept
insert rule inet fw4 forward iifname { "test0", "test1" } oifname "lan0" ip daddr 203.0.113.0/29 ip saddr 192.0.2.20 tcp sport 443-449 ct state established counter accept
add table ip fixture
add chain ip fixture nat { type nat hook postrouting priority 99; policy accept; }
add rule ip fixture nat iifname "lan0" oifname { "test0", "test1" } ip saddr 203.0.113.0/29 ip daddr 192.0.2.20 tcp dport 443-449 counter masquerade
RULES
ip route get 192.0.2.20 from 203.0.113.2 iif lan0 | grep test0
ip route get 192.0.2.20 from 203.0.113.3 iif lan0 | grep test1
test -z "$(ip route show default)"
test -z "$(ip -n client route show default)"
