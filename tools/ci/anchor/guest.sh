#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
set -eu
umask 077
test "$(pwd)" = /root/ci
test -b /dev/vdc
grep -qw ecmpilot_anchor_lab=1 /proc/cmdline
for dev in /sys/class/net/*; do test ! -e "$dev/device"; done
. /etc/openwrt_release
test "$DISTRIB_ARCH" = aarch64_generic
test "$DISTRIB_RELEASE" = 25.12.7
test ! -e /etc/config/ecmp_optimizer
mkdir evidence
exec 3>&1
exec >> evidence/guest.log 2>&1
stage() { echo "LAB_STAGE $1" >&3; echo "$(date +%s) $1" >>evidence/stages.txt; }
finish(){
    rc=$?
    trap - EXIT
    set +e
    touch release
    echo "$rc" >evidence/exit.txt
    dmesg | grep -Ei 'out of memory|oom-kill|killed process' >evidence/oom.log
    logread | grep -E 'ecmp-optimizer|ucode|nft' | tail -40 >evidence/service.log
    tar cf - -C evidence . | dd of=/dev/vdc bs=65536
    sync
    echo LAB_STAGE exported >&3
    exit "$rc"
}
trap finish EXIT
stage boot
sha256sum -c checksums
export GOMAXPROCS=1
ubus -t 120 wait_for network uci
for i in $(seq 1 40); do
    if nft list table inet fw4 >/dev/null 2>&1; then break; fi
    sleep 1
done
nft list table inet fw4 >/dev/null
stage dependencies
for index in "$PWD"/feed/*/packages.adb; do
    apk --no-network --repositories-file /dev/null verify "$index"
    echo "$index" >>repos
done
apk --no-network --repositories-file "$PWD/repos" add conntrack ip-full kmod-veth tc-full kmod-netem kmod-sched-prio
failures=0
while read -r file; do
    name=${file%.test}
    stage "tests-$name"
    chmod 700 "$file"
    if ! "./$file" -test.timeout=180s -test.v -test.run "$(cat test-filter)" >"evidence/$name-tests.log" 2>&1; then
        failures=$((failures+1))
    fi
    grep -q '^=== RUN ' "evidence/$name-tests.log" || failures=$((failures+1))
done <tests
test "$failures" -eq 0
if [ "$(cat case)" = unit ]; then stage complete; exit 0; fi
chmod 700 fixture
stage topology
sh topology.sh
stage capture
# A zero sockstat page count does not include the fixed socket objects.
for cache in TCP sock_inode_cache; do
    size=/sys/kernel/slab/$cache/object_size
    if [ -r "$size" ]; then echo "$cache $(cat "$size")" >>evidence/slab.txt; fi
done
if [ -r /proc/slabinfo ]; then
    awk '$1=="TCP" || $1=="sock_inode_cache" {print $1,$4}' /proc/slabinfo >>evidence/slab.txt
fi
./fixture sample >evidence/watch.log 2>&1 &
for i in 0 1; do
    ip netns exec "srv$i" ./fixture serve "$i" >"evidence/server$i.log" 2>&1 &
done
sleep 2
for name in watch server0 server1; do grep '^READY' "evidence/$name.log"; done
client(){ ip netns exec client ./fixture "$@"; }
case "$(cat case)" in
topology)
    stage pins
    ./fixture pin 0 >evidence/pin0.log 2>&1 &
    ./fixture pin 1 >evidence/pin1.log 2>&1 &
    sleep 2
    client once 0 443 61234 >evidence/stable.log
    client once 1 443 61234 >evidence/other.log
    client once 0 443 61236 >evidence/unpinned.log
    grep -q ' 198.51.100.129:30233 ' evidence/pin0.log
    grep -q ' 198.51.100.129:30233 ' evidence/stable.log
    grep -q ' 198.51.100.133:30233 ' evidence/pin1.log
    grep -q ' 198.51.100.133:43234 ' evidence/other.log
    awk '$5~/^198\.51\.100\.129:/ {split($5,s,":"); if (s[2]>=11000 && s[2]<=27000) ok=1} END {exit !ok}' evidence/unpinned.log
    for file in inside0 inside1 outside0 outside1; do test -s "evidence/$file.log"; done
    ;;
*) . ./exercise.sh ;;
esac
stage complete
