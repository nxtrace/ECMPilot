#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# Exercise the installer decisions without a router, network or real clock.
set -eu
umask 077
. ./packaging/auto-upgrade.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

reject() {
    if "$@"; then
        echo "Unexpected success: $* ($scenario)" >&2
        exit 1
    fi
}

scope=full revision=1.6.0-r1 before_running=true before_boot=true config_hash=original
inspect() { core=$revision panel=$revision running=true boot_hook=true pending=false; }
pidof() { echo "$process"; }
readlink() { echo "$binary"; }
nft() { :; }
logger() { echo "$*" > "$work/event"; }
restore_files() { :; }
date() { echo "$clock"; }
read_uptime() { uptime=$clock; }
sleep() {
    clock=$((clock + $1))
    [ "$scenario" = frozen ] || tick=$clock
    if [ "$scenario" = restarting ]; then process=$((process + 1)); fi
}

# Project the RPC responses onto key/value pairs for the mock jsonfilter.
ubus() {
    case "$*" in
        *"ecmp-optimizer status"*)
            printf '%s\n' state=running package_version="$runtime" config_hash="$loaded" \
                history_error= updated="$tick" started=90 probe_warmup=true targets.wan.state=wan_down 'targets.*.restored=16' ;;
        *"luci.ecmp_optimizer snapshot"*)
            printf '%s\n' compatible="$compatible" core="$revision" revision="$config_hash" running_version="$revision" ;;
        *) return 1 ;;
    esac
}
jsonfilter() {
    while IFS='=' read -r key value; do
        if [ "$key" = "${4#@.}" ]; then echo "$value"; return 0; fi
    done < "$2"
    return 1
}

clock=100 tick=100 process=42 runtime=$revision loaded=$config_hash compatible=true
scenario=warming
wait_healthy "$revision"
grep -q 'restored_ports=16 restored_targets=1' "$work/event"
(scenario=old-core runtime=1.5.1-r1; reject health_sample "$revision")
(scenario=old-config loaded=stale; reject health_sample "$revision")
(scenario=incompatible compatible=false; reject health_sample "$revision")
(scenario=unexpected-panel scope=core; reject health_sample "$revision")
for scenario in frozen restarting; do
    tick=$clock
    reject wait_healthy "$revision"
done

# The trusted case must reach the download boundary with the matching pin.
fetch_previous() { echo "$old_key" > "$work/selected"; return 1; }
directory=packaging arch=x86_64 before_panel=
(scenario=unlisted before_core=0.0.0-r1; reject stage_rollback)
test ! -e "$work/selected"
read -r version pin < packaging/rollback-keys
(scenario=listed before_core=$version-r1; reject stage_rollback)
test "$(cat "$work/selected")" = "$pin"

# On a partial transaction the core can already be new while LuCI is old.
# A successful package command alone must never count as a safe rollback.
before_core=1.5.1-r1 before_panel=1.5.1-r1
core=$revision panel=$before_panel running=false
stop_core() { :; }
install_previous() { echo restored > "$work/install"; }
inspect() { core=$before_core panel=$before_panel; }
check_files() { test "$1" = "$work/old.files"; }
restore_service() { :; }
wait_healthy() { test "$1" = "$before_core" && test "$scenario" = recovered; }
scenario=failed-check
reject rollback_upgrade
test -f "$work/install"
scenario=recovered
rollback_upgrade
