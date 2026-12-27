#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# Sourced by the verified router installer, only for scheduled upgrades.
# Package changes, service restoration and both health checks share its locks.

binary=/usr/sbin/ecmp-optimizer
failure=handoff

# Both formats in a signed kit come from the same staging tree. Read the IPK
# payload even on apk systems, without installing or executing the new binary.
payload_index() (
    kit_dir=$1
    pkg_version=$2
    scratch=$(mktemp -d "$work/payload.XXXXXX") || exit 1
    cd "$scratch" || exit 1
    for name in ecmp-optimizer luci-app-ecmp-optimizer; do
        if [ "$name" != ecmp-optimizer ] && [ "$scope" = core ]; then break; fi
        tar -Oxzf "$kit_dir/${name}_${pkg_version}_${arch}.ipk" ./data.tar.gz > data.tar.gz || exit 1
        tar -xzf data.tar.gz || exit 1
        rm data.tar.gz || exit 1
    done
    [ -s ".$binary" ] && [ -x ".$binary" ] || exit 1
    [ "$scope" = core ] || [ -x ./usr/libexec/rpcd/luci.ecmp_optimizer ] || exit 1
    find . -type f > "$work/payload.list" || exit 1
    while IFS= read -r path; do
        [ "$path" = ".$config" ] || sha256sum "$path" || exit 1
    done < "$work/payload.list"
    cd "$work" && rm -rf "$scratch"
)

# The old key comes from a verified release, never from the download it checks.
fetch_previous() (
    version=$old_version
    directory=$previous
    work=$work/previous
    if [ -n "$assets" ]; then assets=$assets/v$version; fi
    repo=https://github.com/nxtrace/ECMPilot/releases/download/v$version
    key_sha=$old_key
    mkdir "$work" && verify_kit
)

stage_rollback() {
    [ -z "$before_panel" ] || [ "$before_panel" = "$before_core" ] || return 1
    old_version=${before_core%-r1}
    [ "$old_version-r1" = "$before_core" ] || return 1
    old_key=$(awk -v v="$old_version" '
        $1 == v {if (NF != 2 || length($2) != 64 || $2 !~ /^[a-f0-9]+$/) exit 1; print $2; n++}
        END {if (n != 1) exit 1}
    ' "$directory/rollback-keys") || return 1
    previous=$work/previous/ECMPilot-$old_version-$arch
    fetch_previous || return 1
    payload_index "$previous" "$before_core" > "$work/old.files" || return 1
    payload_index "$directory" "$revision" > "$work/new.files" || return 1
    old_binary=$(awk '$2 == "./usr/sbin/ecmp-optimizer" {print $1}' "$work/old.files")
    new_binary=$(awk '$2 == "./usr/sbin/ecmp-optimizer" {print $1}' "$work/new.files")
    [ "${#old_binary}" = 64 ] && [ "${#new_binary}" = 64 ] && [ "$old_binary" != "$new_binary" ]
}

check_files() (
    cd / && sha256sum -c "$1"
)

response_field() {
    jsonfilter -i "$work/response" -e "@.$1"
}

read_uptime() {
    read -r uptime _ < /proc/uptime
}

# A target may be warming up, have no WAN, or be paused. Check the local
# service itself, including a live heartbeat and the loaded UCI revision.
health_sample() {
    expected=$1
    sample=stopped
    heartbeat=0
    inspect
    [ "$core" = "$expected" ] && [ "$pending" = false ] &&
        [ "$running" = "$before_running" ] && [ "$boot_hook" = "$before_boot" ] || return 1
    if [ "$before_running" = true ]; then
        pid=$(pidof ecmp-optimizer) || return 1
        [ "$(readlink "/proc/$pid/exe")" = "$binary" ] || return 1
        ubus -t 4 -S call ecmp-optimizer status > "$work/response" || return 1
        [ "$(response_field state)" = running ] && [ "$(response_field package_version)" = "$expected" ] &&
            [ "$(response_field config_hash)" = "$config_hash" ] && [ -z "$(response_field history_error)" ] || return 1
        heartbeat=$(response_field updated) || return 1
        now=$(date +%s)
        [ "$heartbeat" -le "$now" ] && [ "$heartbeat" -ge "$((now - 10))" ] || return 1
        sample=$pid:$(response_field started) || return 1
        nft list chain ip ecmp_optimizer isolate >/dev/null || return 1
        restored=$(response_field 'targets.*.restored' | awk '
            $1 > 0 {targets++; ports += $1}
            END {printf "restored_ports=%d restored_targets=%d", ports, targets}
        ')
    else
        # A procd retry delay must not be mistaken for an intentionally stopped core.
        ubus -t 4 -S call service list '{"name":"ecmp-optimizer"}' > "$work/services" || return 1
        if jsonfilter -i "$work/services" -e '@["ecmp-optimizer"].instances.optimizer' >/dev/null; then return 1; fi
    fi
    if [ "$scope" = full ]; then
        [ "$panel" = "$expected" ] || return 1
        ubus -t 5 -S call luci.ecmp_optimizer snapshot '{"data":"{}"}' > "$work/response" || return 1
        [ "$(response_field compatible)" = true ] && [ "$(response_field core)" = "$expected" ] &&
            [ "$(response_field revision)" = "$config_hash" ] || return 1
        [ "$before_running" = false ] || [ "$(response_field running_version)" = "$expected" ] || return 1
    else
        [ -z "$panel" ] || return 1
    fi
}

wait_healthy() {
    read_uptime || return 1
    deadline=$((${uptime%.*} + 30))
    last_sample=
    while :; do
        if health_sample "$1"; then
            if [ "$before_running" = false ] ||
                { [ "$last_sample" = "$sample" ] && [ "$heartbeat" -gt "$last_heartbeat" ]; }; then
                restore_files || return 1
                if [ "$before_running" = true ]; then
                    logger -t ecmpilot-update "$1 healthy $restored" || :
                fi
                return 0
            fi
            last_sample=$sample
            last_heartbeat=$heartbeat
        else
            last_sample=
        fi
        read_uptime || return 1
        [ "${uptime%.*}" -lt "$deadline" ] || return 1
        sleep 2
    done
}

prepare_handoff() {
    check_files "$work/old.files" || return 1
    config_hash=$(sha256sum "$backup/ecmp_optimizer") || return 1
    config_hash=${config_hash%% *}
    health_sample "$before_core" || return 1
    child /etc/init.d/ecmpilot-update enabled || return 1
    if [ "$before_running" = true ]; then
        child "$binary" prepare-upgrade "$new_binary" || return 1
    fi
}

protected_upgrade() {
    # Stop promptly while the digest-bound request is valid. No network I/O
    # takes place during the 45-second transfer window or during rollback.
    stop_core || return 1
    failure=install
    apply_kit && check_files "$work/new.files" || return 1
    failure=health
    wait_healthy "$revision"
}

install_previous() (
    cd "$previous" || exit 1
    printf '%s  ecmpilot.pub\n' "$old_key" | sha256sum -c - || exit 1
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig || exit 1
    sha256sum -c SHA256SUMS || exit 1
    if [ "$manager" = apk ]; then
        mkdir "$work/keys" && cp ecmpilot.rsa.pub "$work/keys/" || exit 1
        offline() { child apk --no-network --repositories-file /dev/null --keys-dir "$work/keys" "$@"; }
        set -- "./ecmp-optimizer-$before_core-$arch.apk"
        if [ "$scope" = full ]; then set -- "$@" "./luci-app-ecmp-optimizer-$before_panel-$arch.apk"; fi
        offline verify "$@" && offline add --simulate "$@" && offline add "$@"
    else
        set -- "./ecmp-optimizer_${before_core}_${arch}.ipk"
        if [ "$scope" = full ]; then set -- "$@" "./luci-app-ecmp-optimizer_${before_panel}_${arch}.ipk"; fi
        child opkg --force-downgrade --noaction install "$@" && child opkg --force-downgrade install "$@"
    fi
)

rollback_upgrade() {
    # Do not replace packages from an unrelated concurrent installation.
    case "$core" in ""|"$before_core"|"$revision") ;; *) return 1;; esac
    case "$panel" in ""|"$before_panel"|"$revision") ;; *) return 1;; esac
    [ "$scope" = full ] || [ -z "$panel" ] || return 1
    if [ "$core" != "$before_core" ] || [ "$panel" != "$before_panel" ] || ! check_files "$work/old.files"; then
        if [ "$running" = true ] && [ "$core" = "$revision" ] && check_files "$work/new.files"; then
            # An unhealthy new daemon can still have usable stock. Never
            # depend on it, and never replay a previously consumed snapshot.
            child "$binary" prepare-upgrade "$old_binary" || :
        fi
        stop_core || return 1
        if [ "$before_running" = false ] && [ "$boot_hook" = true ]; then child "$init" disable || return 1; fi
        install_previous || return 1
    fi
    inspect
    [ "$core" = "$before_core" ] && [ "$panel" = "$before_panel" ] &&
        check_files "$work/old.files" && restore_files && restore_service && wait_healthy "$before_core"
}
