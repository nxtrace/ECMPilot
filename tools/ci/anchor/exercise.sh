#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# Sourced by guest.sh after the firmware, clock and routing fixture checks.
test "$(pwd)" = /root/ci
grep -qw ecmpilot_anchor_lab=1 /proc/cmdline
test -b /dev/vdc
test -z "$(ip route show default)"
for dev in /sys/class/net/*; do test ! -e "$dev/device"; done
init=/etc/init.d/ecmp-optimizer
core=/usr/sbin/ecmp-optimizer
status=/var/run/ecmp-optimizer/status.json
cp ecmp-optimizer "$core"
cp init "$init"
cp ecmp-optimizer-start /usr/libexec/ecmp-optimizer-start
cp ecmp-status.uc /usr/libexec/ecmp-status.uc
chmod 700 "$core" "$init" /usr/libexec/ecmp-optimizer-start pressure ecmpilot-anchor

server() {
    ip netns exec "srv$1" ./ecmpilot-anchor -listen "192.0.2.$2:$3" \
        -allow "198.51.100.$((129 + 4*$1))/32" -stats-interval 15s >>"evidence/echo$1-$2.log" 2>&1 &
    echo "$!" >"echo$1-$2.pid"
}
for link in 0 1; do
    server "$link" 30 34125
    server "$link" 31 34126
done
sleep 2
for key in 0-30 0-31 1-30 1-31; do kill -0 "$(cat echo$key.pid)"; done

target() {
    # Same test service and echo endpoints on separate, isolated uplinks.
    cat >>/etc/config/ecmp_optimizer <<UCI
config target '$1'
    option enabled '1'
    option mode 'live'
    option wan 'wan$2'
    option device 'test$2'
    option address '192.0.2.20'
    option port '$3'
    option dns 'fixed'
    option strategy 'auto'
    option anchor_enabled '$4'
    option anchor_mode '$5'
UCI
    if [ "$5" = echo ]; then
        cat >>/etc/config/ecmp_optimizer <<'UCI'
    option anchor '192.0.2.30:34125'
    option anchor_check '192.0.2.31:34126'
UCI
    else
        echo "    option anchor '192.0.2.32:34127'" >>/etc/config/ecmp_optimizer
    fi
}
setup() {
    cat >/etc/config/ecmp_optimizer <<'UCI'
config service 'main'
    option enabled '1'
    option mode 'live'
    option stock '32'
UCI
    if [ "$1" = silent ]; then
        # Start the two members first so their independent discovery rounds
        # share live sockets and can publish a common key on the two maps.
        cat >>/etc/config/ecmp_optimizer <<'UCI'
    option anchor_limit '96'
    option anchor_wan_limit '64'
UCI
        target one 0 446 1 echo
        target shared 0 448 1 echo
        target two 1 446 1 echo
        target three 0 447 1 idle
    elif [ "$1" = limits ]; then
        cat >>/etc/config/ecmp_optimizer <<'UCI'
    option anchor_limit '24'
    option anchor_wan_limit '16'
UCI
        target one 0 446 1 echo
        target two 1 446 1 echo
        target three 0 447 1 idle
        target shared 0 448 1 echo
    else
        target stable 0 443 1 echo
        target other 1 443 1 echo
        target baseline 0 444 0 idle
    fi
    cp /etc/config/ecmp_optimizer "evidence/$1-uci.txt"
}
hold() {
    ip netns exec client ./fixture hold 0 443 "$2" >"evidence/$1.log" 2>&1 &
    echo "$!" >"$1.pid"
    sleep 2
    kill -0 "$(cat "$1.pid")"
    grep -q ' 198.51.100.129:' "evidence/$1.log"
}
beats() {
    for id in original preferred; do
        kill -0 "$(cat "$id.pid")"
        wc -l <"evidence/$id.log" >>"evidence/$1-beats.txt"
    done
}
get() { jsonfilter -i state -e "@.$1"; }
snapshot() {
    cp "$status" "evidence/$1.json"
    nft -n list table ip ecmp_optimizer >"evidence/$1-nft.txt"
    pid=$(pidof ecmp-optimizer | awk '{print $1}')
    if [ -n "$pid" ]; then
        echo "$1 $pid $(ls "/proc/$pid/fd" | wc -l) $(cat /proc/sys/net/netfilter/nf_conntrack_count)" >>evidence/process.txt
    fi
}
condition() {
    case "$1" in
        started) [ "$(get targets.stable.state)" = warming ] ;;
        anchors) [ "$(get targets.stable.initial)" -ge 96 ] && [ "$(get targets.other.initial)" -ge 96 ] ;;
        prepared) [ "$(get targets.stable.available)" -ge 16 ] &&
            [ "$(get targets.baseline.available)" -ge 12 ] && [ "$(get targets.other.available)" -ge 12 ] ;;
        lost) [ "$(get targets.stable.anchor.lost)" -gt "$lost" ] &&
            [ "$(get targets.stable.retry_after)" -gt "$(get updated)" ] &&
            [ "$(get targets.stable.available)" = 0 ] ;;
        recovered) [ "$(get targets.stable.available)" -gt 0 ] ;;
        warning) [ "$(get system.Pressure)" = memory ] && [ "$(get probe_limit)" -le 2 ] && [ -z "$(get guard)" ] ;;
        stopped) [ "$(get guard)" = memory ] && [ "$(get probe_limit)" = 0 ] ;;
        released) [ "$(get system.AvailableKiB)" -ge "$warn" ] && [ -z "$(get system.Pressure)" ] ;;
        capacity) [ "$(get targets.one.anchor.open)" -gt 0 ] ;;
        supplied)
            for name in one shared two three; do
                [ "$(get targets.$name.available)" -gt 0 ] || return 1
            done ;;
        joint)
            for name in one shared two three; do
                [ "$(get targets.$name.available)" -gt 1 ] || return 1
            done
            [ "$(get targets.one.batch)" -ge 2 ] || [ "$(get targets.shared.batch)" -ge 2 ] || return 1
            for name in one shared; do
                [ "$(get targets.$name.pending)" = 0 ] || return 1
                issued_ports "$name" > "$name.ports"
            done
            # Prefer a tail key so the healthy front remains usable.
            victim=$(awk 'FNR == NR { a[$2]=$1; next }
                $2 in a && (!port || $1+a[$2]>best) { best=$1+a[$2]; port=$2 }
                END { print port }' one.ports shared.ports)
            [ -n "$victim" ] ;;
        withdrawn)
            [ "$(get targets.one.anchor.lost)" -gt "$was_lost" ] &&
            [ "$(get targets.shared.anchor.lost)" -gt "$was_lost" ] ;;
        group_down)
            [ "$(get targets.one.retry_after)" -gt "$(get updated)" ] &&
            [ "$(get targets.shared.retry_after)" -gt "$(get updated)" ] &&
            [ "$(get targets.one.available)" = 0 ] && [ "$(get targets.shared.available)" = 0 ] ;;
    esac
}
expect() {
    until_time=$(($(date +%s) + $2))
    while [ "$(date +%s)" -lt "$until_time" ]; do
        if [ -s "$status" ]; then
            cp "$status" state
            if condition "$1"; then
                stage "$1"
                snapshot "$1"
                return 0
            fi
        fi
        sleep 2
    done
    echo "timeout waiting for $1"
    if [ -s "$status" ]; then cp "$status" "evidence/timeout-$1.json"; fi
    exit 1
}
action() {
    printf '{"kind":"command","target":"%s","action":"%s"}\n' "$1" "$2" |
        "$core" panel >"evidence/$1-$2.json"
    grep -q '"ok":true' "evidence/$1-$2.json"
}
resource_test() {
    stage pressure
    cp "$status" state
    warn=$(get system.MemoryWarnKiB)
    stop=$(get system.MemoryStopKiB)
    touch pressure-ok
    ./pressure pressure "$warn" "$stop" >evidence/pressure.log 2>&1 &
    pressure_pid=$!
    expect warning 45
    touch hard
    expect stopped 35
    client once 0 443 32003 >evidence/guard-fallback.log
    sleep 7
    snapshot guarded
    touch release
    wait "$pressure_pid"
    expect released 20
    beats released
}
stop_service() {
    "$init" stop
    for i in $(seq 1 18); do
        if ! pidof ecmp-optimizer >/dev/null; then return; fi
        sleep 1
    done
    exit 1
}

full() {
    stage original
    hold original 32000
    setup full
    stage start
    "$init" start
    expect started 32
    client once 0 443 32001 >evidence/cold.log
    expect anchors 190
    stage diagnostic
    action stable anchor_check
    action other anchor_check
    begun=$(date +%s)
    expect prepared 240
    stage traffic
    hold preferred 32002
    # Interleave ordinary control and preferred samples on the same uplink.
    for i in 1 2 3; do
        client batch 0 449 6 >>evidence/random.log
        client batch 0 443 4 >>evidence/stable.log
        client batch 0 444 4 >>evidence/disabled.log
    done
    client batch 1 443 5 >evidence/other.log
    # Change the target mapping without moving the echo endpoint. New
    # service connections on the negative-control link no longer preserve it.
    ip netns exec nat1 nft 'insert rule ip upstream nat oifname "outside" tcp dport 443 tcp sport 61000-65535 counter snat to 198.51.100.133:11000-27000 random'
    client batch 1 443 5 >evidence/changed.log
    sleep 8
    snapshot served
    beats served
    stage idle
    uci set ecmp_optimizer.baseline.anchor_enabled=1
    uci commit ecmp_optimizer
    "$init" reload
    # The manual diagnostic uses the real cooldown and second repeat window.
    left=$((begun + 320 - $(date +%s)))
    if [ "$left" -gt 0 ]; then sleep "$left"; fi
    stage checked
    snapshot checked
    cp "$status" state
    lost=$(get targets.stable.anchor.lost)
    stage disconnect
    kill -TERM "$(cat echo0-30.pid)"
    expect lost 22
    client once 0 443 32004 >evidence/lost-fallback.log
    server 0 30 34125
    stage reconnect
    sleep 9
    snapshot disconnected
    beats reconnect
    cp "$status" state
    # Observe the whole circuit-breaker delay without touching the daemon.
    retry=$(get targets.stable.retry_after)
    while [ "$((retry - $(date +%s)))" -gt 180 ]; do
        sleep 180
        stage waiting
        cp "$status" state
        test "$(get targets.stable.available)" = 0
        client once 0 443 0 >>evidence/during-backoff.log
        client once 1 443 0 >>evidence/unaffected.log
    done
    expect recovered 520
    client once 0 443 32005 >evidence/after.log
    sleep 7
    snapshot reissued
    beats reissued
    resource_test
    stop_service
    beats stop
}
limits() {
    # Configured smaller ceilings, run separately from the default budget.
    stage reduced_limits
    setup limits
    "$init" start
    expect capacity 180
    # With eight slots per group, the first wave may require a retest
    # followed by a second full cooldown. Observe actual availability.
    expect supplied 480
    client once 0 446 32006 >evidence/limited0.log
    client once 1 446 32007 >evidence/limited1.log
    client once 0 447 32008 >evidence/limited2.log
    client once 0 448 32009 >evidence/limited3.log
    sleep 8
    snapshot reduced
    stop_service
}

issued_ports() {
    nft -n list map ip ecmp_optimizer "ports_$1" | awk '
        /elements =/ { values=1 }
        values {
            gsub(/[,{}]/," ")
            for (i=2;i<NF;i++) {
                if ($i==":" && $(i+1)+0>=61000 && $(i+1)+0<=65535) print $(i-1), $(i+1)
            }
        }'
}

silent() {
    stage reduced_limits
    setup silent
    "$init" start
    expect capacity 180
    expect joint 420
    was_lost=$(get targets.one.anchor.lost)
    echo "$victim" >evidence/victim.txt
    # Drop both directions on the NAT forward hook. Only the echo session
    # for this port goes silent. Both business destinations remain reachable.
    ip netns exec nat0 nft -f - <<RULES
add chain ip upstream silent { type filter hook forward priority -10; policy accept; }
add rule ip upstream silent iifname "inside" ip daddr 192.0.2.30 tcp sport $victim tcp dport 34125 counter drop
add rule ip upstream silent iifname "outside" ip saddr 192.0.2.30 tcp sport 34125 tcp dport $victim counter drop
RULES
    stage silence
    client once 1 446 32101 >evidence/second-wan.log
    expect withdrawn 82
    ip netns exec nat0 nft -nt list chain ip upstream silent >evidence/drops.txt
    for name in one shared; do
        issued_ports "$name" > "$name.ports"
        awk -v p="$victim" '$2==p { exit 1 }' "$name.ports"
    done
    client batch 0 446 2 >evidence/first-survivors.log
    client batch 0 448 2 >evidence/shared-survivors.log
    client once 1 446 32102 >>evidence/second-wan.log
    sleep 6
    snapshot survivors
    stage group_disconnect
    kill -TERM "$(cat echo0-30.pid)"
    expect group_down 24
    client once 0 446 32103 >evidence/first-fallback.log
    client once 0 448 32104 >evidence/shared-fallback.log
    client once 1 446 32105 >>evidence/second-wan.log
    client once 0 447 32106 >evidence/other-group.log
    sleep 6
    snapshot group_fallback
    stop_service
}

case "$(cat case)" in
    limits) limits ;;
    recover) full ;;
    full) full; limits ;;
    silent) silent ;;
esac
