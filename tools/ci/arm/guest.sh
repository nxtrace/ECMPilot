#!/bin/ash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
umask 077
phase=boot
trap 'rc=$?; if [ "$rc" -ne 0 ]; then echo "CI_FAILURE $phase $rc"; logread | grep -E "ecmp-optimizer|rpcd" | tail -8; fi' EXIT
grep -qw ecmpilot_ci=1 /proc/cmdline
cd /tmp/ci
phase=routes
# BusyBox ip can also return connected LAN routes for "show default".
# Check the destination explicitly before ip-full is available.
for family in -4 -6; do
    ip "$family" route show > routes
    awk '$1=="default" || $1=="0.0.0.0/0" || $1=="::/0" || $2=="default" {exit 1}' routes
done
phase=identity
. /etc/openwrt_release
cpu=$(awk '/^CPU part/{print $NF;exit}' /proc/cpuinfo)
echo "CI_SYSTEM $DISTRIB_ID $DISTRIB_RELEASE $DISTRIB_ARCH $(uname -r) $(uname -m) $cpu"
test "$(uname -m)" = aarch64
test "$DISTRIB_ID" = "$1"
test "$DISTRIB_RELEASE" = "$2"
test "$DISTRIB_ARCH" = "$3"
version=$4
test "$cpu" = "$5"

phase=dependencies
(
    cd feed
    sha256sum -c SHA256SUMS
    if command -v apk >/dev/null; then
        # apk prints the CPU family. DISTRIB_ARCH above identifies the package target.
        test "$(apk --print-arch)" = aarch64
        for index in "$PWD"/*/packages.adb; do
            apk verify --no-network "$index"
            echo "$index" >> /tmp/ci/repos
        done
        apk add --no-network --repositories-file /tmp/ci/repos conntrack ip-full kmod-veth tc-full kmod-netem kmod-sched-prio
    else
        opkg print-architecture | grep -Fq "arch $DISTRIB_ARCH "
        for repo in signed-*; do
            [ -d "$repo" ] || continue
            gzip -dc "$repo/Packages.gz" > "$repo/Packages"
            usign -V -P /etc/opkg/keys -m "$repo/Packages" -x "$repo/Packages.sig"
            while read -r digest filename; do
                awk -v file="$filename" -v sum="$digest" -v name="${filename%%_*}" '
                    /^Package:/ {pkg=$2; path=""; hash=""}
                    /^Filename:/ {path=$2; sub(/^\.\//,"",path)}
                    /^SHA256sum:/ {hash=$2}
                    pkg==name && path==file && hash==sum {ok=1; exit}
                    END {exit !ok}' "$repo/Packages" || { echo "Unsigned or mismatched IPK: $filename"; exit 1; }
            done < "$repo/changed"
        done
        opkg install ./*.ipk
    fi
)
test -z "$(ip route show default)"
test -z "$(ip -6 route show default)"
ubus -t 120 wait_for network uci session
i=0
until nft list table inet fw4 >/dev/null 2>&1 && [ "$(cat /proc/sys/net/ipv4/ip_forward)" = 1 ]; do
    i=$((i+1))
    test "$i" -lt 50
    sleep 1
done

phase=network
for pair in 'client testlan lanpeer' 'server testwan srvpeer'; do
    set -- $pair
    ip netns add "$1"
    ip link add "$2" type veth peer name "$3"
    ip link set "$3" netns "$1"
    ip link set "$2" up
    ip -n "$1" link set lo up
    ip -n "$1" link set "$3" up
done
ip addr add 203.0.113.1/30 dev testlan
ip -n client addr add 203.0.113.2/30 dev lanpeer
ip -n client route add 192.0.2.20/32 via 203.0.113.1 dev lanpeer
ip -n server addr add 198.51.100.2/30 dev srvpeer
ip -n server addr add 192.0.2.20/32 dev lo
ubus call network add_dynamic '{"name":"lab_wan","device":"testwan","proto":"static","ipaddr":["198.51.100.1/30"],"defaultroute":false,"peerdns":false}'
sleep 5
ip route add 192.0.2.20/32 via 198.51.100.2 dev testwan src 198.51.100.1
test -z "$(ip -n server route show default)"
test -z "$(ip -n client route show default)"
test -z "$(ip route show default)"
# Two RTT bands for the same destination, selected by the translated source port.
server_tc() { ip netns exec server tc "$@"; }
server_tc qdisc add dev srvpeer root handle 1: prio bands 2 priomap 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1
server_tc qdisc add dev srvpeer parent 1:1 handle 10: netem delay 4ms
server_tc qdisc add dev srvpeer parent 1:2 handle 20: netem delay 31ms
server_tc filter add dev srvpeer protocol ip parent 1: prio 1 u32 match ip protocol 6 0xff match ip sport 443 0xffff match ip dport 0 1 flowid 1:1
nft -f - <<'EOF'
insert rule inet fw4 forward iifname "testlan" oifname "testwan" ip saddr 203.0.113.2 ip daddr 192.0.2.20 tcp dport 443 accept
insert rule inet fw4 forward iifname "testwan" oifname "testlan" ip saddr 192.0.2.20 ip daddr 203.0.113.2 tcp sport 443 ct state established accept
add table ip fixture
add chain ip fixture nat { type nat hook postrouting priority 99; policy accept; }
add rule ip fixture nat iifname "testlan" oifname "testwan" ip saddr 203.0.113.2 ip daddr 192.0.2.20 tcp dport 443 masquerade
EOF
chmod 700 peer
ip netns exec server ./peer serve </dev/null >server.log 2>&1 &
sleep 2
grep -q '^READY' server.log
hold() {
    ip netns exec client ./peer hold "$2" </dev/null >"$1.log" 2>&1 &
    echo "$!" >"$1.pid"
    sleep 2
    test -s "$1.log"
}
ordinary() {
    ip netns exec client ./peer once "$1" | awk -F '[: ]' '
        NR==1 && $1=="198.51.100.1" && $2>=1024 && $2<61000 && $4==1 {ok=1}
        END {exit !ok}'
}
hold original 32478
grep -q '^198\.51\.100\.1:32478 ' original.log

phase=install
init=/etc/init.d/ecmp-optimizer
status=/var/run/ecmp-optimizer/status.json
(
    cd dist
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
    sha256sum -c SHA256SUMS
    if command -v apk >/dev/null; then
        mkdir ../keys
        cp ecmpilot.rsa.pub ../keys/
        local_apk() { apk --no-network --keys-dir "$PWD/../keys" --repositories-file /dev/null "$@"; }
        local_apk verify ./*.apk
        local_apk add ./*.apk
        for p in ecmp-optimizer luci-app-ecmp-optimizer; do local_apk info -e "$p=$version"; done
    else
        opkg install ./*.ipk
        for p in ecmp-optimizer luci-app-ecmp-optimizer; do
            opkg status "$p" | grep -Fxq "Version: $version"
        done
    fi
)
grep -qF admin/services/ecmp_optimizer /usr/share/luci/menu.d/*.json
ubus -t 45 wait_for luci.ecmp_optimizer
field() { jsonfilter -i "$1" -e "@.$2"; }
panel() {
    ubus -t 20 -S call luci.ecmp_optimizer snapshot '{"data":"{}"}' > panel.json
    test "$(field panel.json core)" = "$version"
    test "$(field panel.json compatible)" = true
    test "$(field panel.json status.state)" = "$1"
}
test "$(uci get ecmp_optimizer.main.enabled)" = 0
panel offline
phase=activate
uci batch <<'EOF'
set ecmp_optimizer.lab=target
set ecmp_optimizer.lab.enabled='1'
set ecmp_optimizer.lab.wan='lab_wan'
set ecmp_optimizer.lab.device='testwan'
set ecmp_optimizer.lab.address='192.0.2.20'
set ecmp_optimizer.lab.port='443'
set ecmp_optimizer.lab.mode='live'
set ecmp_optimizer.lab.strategy='auto'
set ecmp_optimizer.main.enabled='1'
commit ecmp_optimizer
EOF
"$init" enabled
"$init" start
ubus -t 30 wait_for ecmp-optimizer
i=0
until [ -s "$status" ] && nft list chain ip ecmp_optimizer t_lab >/dev/null 2>&1; do
    i=$((i+1))
    test "$i" -lt 30
    sleep 1
done
ordinary 62001
panel running
test "$(field panel.json status.config_hash)" = "$(field panel.json revision)"
test "$(field panel.json status.targets.lab.device)" = testwan
phase=respawn
ubus -S call service list '{"name":"ecmp-optimizer","verbose":true}' |
    jsonfilter -e '@["ecmp-optimizer"].instances.optimizer' > optimizer.json
test "$(field optimizer.json respawn.threshold)" = 120
test "$(field optimizer.json respawn.timeout)" = 10
test "$(field optimizer.json respawn.retry)" = 0
test "$(field optimizer.json term_timeout)" = 12
phase=learn
i=0
while :; do
    cp "$status" reading
    available=$(field reading targets.lab.available)
    if [ "$available" -gt 0 ] || [ $((i%10)) = 0 ]; then
        guard=$(field reading guard)
        echo "CI_LEARN $(field reading targets.lab.initial) ${guard:-clear}"
        if [ "$guard" = cpu ]; then
            echo "CI_CPU core=$(field reading system.CPU) helper=$(field reading system.HelperCPU) service=$(field reading system.ServiceCPU) pressure=$(field reading system.Pressure)"
        fi
    fi
    [ "$(field reading targets.lab.contiguous)" -ge 2 ] && break
    i=$((i+1))
    test "$i" -le 190
    sleep 4
done
test "$(field reading targets.lab.method)" = bands
test "$(field reading targets.lab.state)" = live
connected=$(field reading targets.lab.stats.explore.Connected)
test "$connected" = 96
test "$(field reading targets.lab.stats.explore.Attempted)" = 96
phase=preferred
hold preferred 32502
port=$(awk -F '[: ]' 'NR==1 && $1=="198.51.100.1" {print $2}' preferred.log)
test "$port" -ge 61000
test "$port" -le 65535
test $((port%2)) = 0
# Key zero still matches with swapped byte order. Check the next key on the wire.
ip netns exec client ./peer once 32503 | awk -F '[: ]' -v first="$port" '
    NR==1 && $1=="198.51.100.1" && $2>=61000 && $2<=65535 && $2%2==0 && $2!=first && $4==1 {ok=1}
    END {exit !ok}'
sleep 4
ubus -t 15 -S call ecmp-optimizer status > after
conflicts=$(field after targets.lab.conflicts)
test "$conflicts" = 0
test "$(field after targets.lab.issued)" = 2
test "$(field after targets.lab.fallback_empty)" = 0
test "$(field after targets.lab.fallback_inactive)" = 1
test "$(field after targets.lab.stats.optimized.Connected)" = 2
test "$(field after targets.lab.stats.ordinary.Connected)" = 1
phase=continuity
"$init" stop
i=0
while [ -e "$status" ]; do
    i=$((i+1))
    test "$i" -lt 20
    sleep 1
done
ordinary 62007
for stream in original preferred; do
    last=$(wc -l <"$stream.log")
    sleep 2
    kill -0 "$(cat "$stream.pid")"
    awk -v last="$last" 'NR==1 {a=$1;b=$2} NF!=3 || $1!=a || $2!=b || $3!=NR {bad=1}
        END {exit bad || NR<=last}' "$stream.log"
done
phase=backoff
# Leave the real core disabled and record the launcher's extra waits
# without spending minutes asleep on each firmware.
uci set ecmp_optimizer.main.enabled=0
check_delay() {
    echo 0 > slept
    if (
        sleep() { echo "$1" > slept; }
        set -- "$PWD/retry" 120 10
        . /usr/libexec/ecmp-optimizer-start
    ) 2> launch-error; then exit 1; fi
    grep -q 'service disabled' launch-error
    test "$(cat slept)" = "$1"
}
for extra in 0 0 10 30 70 150 290 290; do check_delay "$extra"; done
echo '0 300' > retry
check_delay 0
grep -q 'service disabled' /var/run/ecmp-optimizer/last_error
uci revert ecmp_optimizer.main.enabled
echo "CI_PASS $port $available $connected $conflicts $(wc -l <original.log) $(wc -l <preferred.log)"
