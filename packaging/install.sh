#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# Verify the archive and the release key fingerprint before running this script.
set -eu
cd "$(dirname "$0")"
mode=${1:-verify}
case "$mode" in verify|core|install) ;; *) echo "Usage: sh install.sh [verify|core|install]" >&2; exit 2;; esac
usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
sha256sum -c SHA256SUMS
. /etc/openwrt_release
[ "$DISTRIB_ARCH" = "@ARCH@" ] || { echo "Wrong package architecture: $DISTRIB_ARCH" >&2; exit 1; }
case "$DISTRIB_ID" in OpenWrt|ImmortalWrt) ;; *) echo "Unsupported distribution" >&2; exit 1;; esac
firmware=$DISTRIB_RELEASE
fail() { echo "$3" >&2; exit 1; }
case "$firmware" in
    SNAPSHOT|24.10-SNAPSHOT|25.12-SNAPSHOT)
        manager=
        if command -v apk >/dev/null && [ -s /lib/apk/db/installed ]; then manager=apk; fi
        if command -v opkg >/dev/null && [ -s /usr/lib/opkg/status ]; then
            [ -z "$manager" ] || fail 3 manager 'Ambiguous package manager.' '检测到多个软件包管理器。'
            manager=opkg
        fi ;;
    *)
        printf '%s\n' "$firmware" | grep -Eq '^(24\.10|25\.12)\.[0-9]+$' ||
            fail 3 firmware 'Unsupported firmware.' '当前固件版本不受支持。'
        case "$firmware" in 25.12.*) manager=apk;; 24.10.*) manager=opkg;; esac ;;
esac
case "$manager" in apk) db=/lib/apk/db/installed;; opkg) db=/usr/lib/opkg/status;; esac
[ -n "$manager" ] && command -v "$manager" >/dev/null && [ -s "$db" ] ||
    fail 3 manager 'Package manager unavailable.' '软件包管理器不可用。'
case "$manager" in
    apk)
        keys=$(mktemp -d)
        trap 'rm -f "$keys/ecmpilot.rsa.pub"; rmdir "$keys"' EXIT
        cp ecmpilot.rsa.pub "$keys/"
        offline_apk() {
            apk --no-network --repositories-file /dev/null --keys-dir "$keys" "$@"
        }
        set -- ./ecmp-optimizer-@VERSION@-@ARCH@.apk
        [ "$mode" = core ] || set -- "$@" ./luci-app-ecmp-optimizer-@VERSION@-@ARCH@.apk
        offline_apk verify "$@"
        [ "$mode" != verify ] || exit 0
        offline_apk add --simulate "$@"
        offline_apk add "$@"
        ;;
    opkg)
        set -- ./ecmp-optimizer_@VERSION@_@ARCH@.ipk
        [ "$mode" = core ] || set -- "$@" ./luci-app-ecmp-optimizer_@VERSION@_@ARCH@.ipk
        [ "$mode" != verify ] || exit 0
        opkg --noaction install "$@"
        opkg install "$@"
        ;;
esac
