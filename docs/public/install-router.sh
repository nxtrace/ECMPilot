#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# Verify the release installer before running it. The source template is not executable as-is.
set +x
set -eu
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset CDPATH
lang=${LC_ALL:-${LANG:-}}
export LC_ALL=C
version='1.6.0'
key_sha='d3441c62af3e387ca4ba3418aa5f53e606742d644f100f48a26278365b64ca42'
revision=$version-r1
repo=https://github.com/nxtrace/ECMPilot/releases/download/v$version
init=/etc/init.d/ecmp-optimizer
config=/etc/config/ecmp_optimizer
sites=/etc/luci-ecmp-optimizer/sites.json
lock=/var/lock/ecmpilot-installer
core_deps='firewall4 nftables-json conntrack uci ubus ucode ucode-mod-ubus ucode-mod-uloop ucode-mod-fs procd kmod-nft-core kmod-nft-nat'
panel_deps='luci-base rpcd'
action= scope=full assets= batch=0 yes=0 json=0
system= firmware= arch= manager= core= panel= missing= install_deps=
ram=0 available=0 root_kib=0 tmp_kib=0
pending=false running=false boot_hook=false luci=false enabled=false
work= backup= locked=0 changing=0 automatic=0 result=error detail=

say() {
    [ "$json" = 0 ] || return 0
    case "$lang" in zh*) printf '%s\n' "$2";; *) printf '%s\n' "$1";; esac
}

usage() {
    cat <<EOF
ECMPilot $version · OpenWrt / ImmortalWrt 25.12, 24.10 or SNAPSHOT
sh install-router.sh [preflight|verify|install|core|upgrade|status|uninstall]
  preflight, status    local read-only checks, no download
  verify               verify the matching kit without installing
  install, core        full install or core only, disabled by default
  upgrade              update installed components only
  uninstall            stop, withdraw and remove packages, keep settings and history
  --core-only          omit LuCI for preflight, verify or install
  --auto-update        require protected upgrade and an enabled scheduler
  --assets DIR         use local release files instead of GitHub
  --non-interactive    never prompt, requires an action
  --json               one JSON result, implies --non-interactive
  --yes                confirm changes, including service restarts and rpcd reloads
Exit: 0 success, 2 usage, 3 unsupported system, 4 not ready, 5 verification/download,
      6 not confirmed, 7 operation failed or rolled back, 8 manual recovery required.
EOF
}

fail() {
    result=$2
    say "$3" "$4" >&2
    exit "$1"
}

report() {
    if [ "$json" = 1 ]; then
        # No raw UCI, logs, paths supplied by the caller, or remote error messages.
        printf '{"exit":%s,"result":"%s","action":"%s","scope":"%s","release":"%s",' "$1" "$result" "$action" "$scope" "$version"
        printf '"system":"%s","firmware":"%s","arch":"%s","manager":"%s",' "$system" "$firmware" "$arch" "$manager"
        printf '"core":"%s","panel":"%s","luci":%s,"enabled":%s,"running":%s,"boot_hook":%s,"pending":%s,' "$core" "$panel" "$luci" "$enabled" "$running" "$boot_hook" "$pending"
        printf '"memory_kib":%s,"available_kib":%s,"root_free_kib":%s,"tmp_free_kib":%s,' "$ram" "$available" "$root_kib" "$tmp_kib"
        printf '"missing":"%s","install_deps":"%s","recovery":"%s","detail":"%s"}\n' "$missing" "$install_deps" "$backup" "$detail"
    else
        [ -z "$install_deps" ] || say "Missing dependencies. Review official feeds, then run: $install_deps" "缺少依赖。请核对官方源后执行 $install_deps"
        [ -z "$backup" ] || say "Keep the private recovery files in $backup before rebooting." "请在重启前妥善保存 $backup 中的恢复资料。"
        printf 'ECMPilot %s · %s %s\n' "$version" "$result" "$detail"
    fi
}

# Read the package database directly. Neither apk nor opkg refreshes a cache here.
installed() {
    awk -v pkg="$1" '
        $0=="P:" pkg {found=ok=1}
        $0=="Package: " pkg {found=1}
        found && /^V:/ {v=substr($0,3)}
        found && /^Version: / {v=$2}
        found && /^Status: / {ok=($NF=="installed")}
        !NF && found {exit}
        END {if (ok && v ~ /^[a-zA-Z0-9._+~-]+$/) print v}
    ' "$db"
}

inspect() {
    core=$(installed ecmp-optimizer)
    panel=$(installed luci-app-ecmp-optimizer)
    running=false boot_hook=false pending=false enabled=false
    if [ -f "$config" ] && [ "$(uci -q get ecmp_optimizer.main.enabled 2>/dev/null)" = 1 ]; then enabled=true; fi
    if pidof ecmp-optimizer >/dev/null 2>&1; then running=true; fi
    for link in /etc/rc.d/S*ecmp-optimizer; do
        if [ -L "$link" ]; then boot_hook=true; fi
    done
    # rpcd reload can discard pending changes in other LuCI sessions too.
    for delta in /tmp/.uci/* /var/run/rpcd/uci-*/* /var/run/uci/*; do
        if [ -f "$delta" ] && [ -s "$delta" ]; then pending=true; break; fi
    done
}

platform() {
    [ -r /etc/openwrt_release ] || fail 3 firmware 'OpenWrt release data not found.' '未找到固件信息。'
    # Accept only plain release fields, never evaluate their values as shell code.
    field() { awk -F"['\"]" -v key="$1=" '$1==key && $2 ~ /^[a-zA-Z0-9._-]+$/ {print $2;exit}' /etc/openwrt_release; }
    system=$(field DISTRIB_ID)
    firmware=$(field DISTRIB_RELEASE)
    arch=$(field DISTRIB_ARCH)
    case "$system" in OpenWrt|ImmortalWrt) ;; *) fail 3 firmware 'Unsupported distribution.' '当前系统不受支持，仅支持 OpenWrt 或 ImmortalWrt。';; esac
    case "$arch" in
        x86_64|aarch64_generic|aarch64_cortex-a53|aarch64_cortex-a72|aarch64_cortex-a76) ;;
        *) fail 3 architecture 'No matching package architecture.' '当前设备架构不受支持，未找到匹配的安装包。';;
    esac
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
    inspect
    case "$action" in upgrade|uninstall|status) [ -n "$panel" ] || scope=core;; esac
    ram=$(awk '/^MemTotal:/ {print $2+0;exit}' /proc/meminfo)
    available=$(awk '/^MemAvailable:/ {print $2+0;exit}' /proc/meminfo)
    root_kib=$(df -Pk / | awk 'END {print $(NF-2)+0}')
    tmp_kib=$(df -Pk /tmp | awk 'END {print $(NF-2)+0}')
    deps=$core_deps
    if [ "$scope" = full ]; then deps="$deps $panel_deps"; fi
    if [ -n "$(installed luci-base)" ]; then luci=true; fi
    for dep in $deps; do
        if [ -z "$(installed "$dep")" ]; then missing="${missing:+$missing }$dep"; fi
    done
    if [ -n "$missing" ]; then
        if [ "$manager" = apk ]; then install_deps="apk add $missing"; else install_deps="opkg install $missing"; fi
    fi
    say "$system $firmware · $arch · $manager · LuCI $luci" "$system $firmware · $arch · $manager · LuCI $luci"
    say "Core ${core:--} · Panel ${panel:--} · enabled $enabled · running $running · boot hook $boot_hook · pending $pending" \
        "核心 ${core:-未安装} · 面板 ${panel:-未安装} · 开关 $enabled · 运行 $running · 开机自启 $boot_hook · 待提交 $pending"
    say "KiB free · RAM $available/$ram · / $root_kib · /tmp $tmp_kib" "可用空间 KiB · 内存 $available/$ram · / $root_kib · /tmp $tmp_kib"
}

ready() {
    for tool in usign sha256sum tar mktemp; do
        command -v "$tool" >/dev/null || fail 4 tools "Missing command: $tool" "缺少命令 $tool"
    done
    if [ -z "$assets" ]; then
        if command -v uclient-fetch >/dev/null; then downloader=uclient-fetch
        elif command -v wget >/dev/null; then downloader=wget
        else fail 4 downloader 'Install uclient-fetch or use --assets.' '请安装 uclient-fetch 或使用 --assets。'
        fi
    fi
    if [ "$automatic" = 1 ]; then
        for tool in flock jsonfilter pidof cmp; do
            command -v "$tool" >/dev/null || fail 4 tools "Missing command: $tool" "缺少命令 $tool"
        done
        [ "$tmp_kib" -ge 49152 ] || fail 4 space 'Need 48 MiB free in /tmp for rollback.' '自动回退需要 48 MiB 临时空间。'
    fi
    [ "$tmp_kib" -ge 32768 ] && [ "$available" -ge 65536 ] ||
        fail 4 memory 'Need 32 MiB free in /tmp and 64 MiB available RAM.' '可用空间不足，至少需要 32 MiB 临时空间和 64 MiB 可用内存。'
    [ "$action" != verify ] || return 0
    [ -z "$missing" ] || fail 4 dependencies 'Dependencies missing.' '依赖不完整。'
    uname -r | awk -F. '($1+0)>6 || ($1==6 && $2+0>=6) {ok=1} END{exit !ok}' ||
        fail 3 kernel 'Linux 6.6 or later required.' '需要 Linux 6.6 或更高版本。'
    need=16384
    [ "$scope" = full ] || need=8192
    [ "$root_kib" -ge "$need" ] || fail 4 space "Need $need KiB free on /." "根分区至少需要 $need KiB 可用空间。"
}

get_asset() {
    if [ -n "$assets" ]; then
        [ -f "$assets/$1" ] && cp "$assets/$1" "$work/$1"
    elif [ "$downloader" = uclient-fetch ]; then
        uclient-fetch -q --timeout=60 -O "$work/$1" "$repo/$1"
    else
        wget -q -T 60 -O "$work/$1" "$repo/$1"
    fi
}

verify_kit() (
    cd "$work" || exit 1
    # Bound unauthenticated downloads before parsing or extracting anything.
    for file in ecmpilot.pub SHA256SUMS SHA256SUMS.sig; do
        (ulimit -f 64 && get_asset "$file") || exit 1
    done
    printf '%s  ecmpilot.pub\n' "$key_sha" | sha256sum -c - || exit 1
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig || exit 1
    kit=ECMPilot-v$version-$arch.tar.gz
    awk -v kit="$kit" '$2==kit && NF==2 {n++; print $1 "  " kit} END {exit n!=1}' SHA256SUMS > selected || exit 1
    (ulimit -f 32768 && get_asset "$kit") || exit 1
    sha256sum -c selected || exit 1
    tar xzf "$kit" || exit 1
    rm -f "$kit" || exit 1
    cd "$directory" || exit 1
    printf '%s  ecmpilot.pub\n' "$key_sha" | sha256sum -c - || exit 1
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig || exit 1
    sha256sum -c SHA256SUMS || exit 1
    sh ./install.sh verify
)

# Hashes are used only for local comparisons and never included in reports.
state() {
    for path in "$config" "$sites" "$init" /usr/sbin/ecmp-optimizer /usr/libexec/rpcd/luci.ecmp_optimizer; do
        if [ -f "$path" ]; then sha256sum "$path" || return 1; else printf '%s\n' '-'; fi
    done
}

guard() {
    [ "$pending" = false ] || fail 4 pending 'Resolve pending UCI changes before continuing.' '检测到未提交的 UCI 配置更改，请先提交或撤销后再继续。'
    for path in "$config" "$sites" "$init" /usr/sbin/ecmp-optimizer /usr/libexec/rpcd/luci.ecmp_optimizer; do
        if [ -L "$path" ] || { [ -e "$path" ] && [ ! -f "$path" ]; }; then
            fail 4 conflict 'Unexpected file type. Inspect the existing installation.' '文件类型异常，请检查原安装。'
        fi
    done
    if [ -z "$core" ]; then
        if [ -n "$panel" ] || [ -e "$init" ] || [ -e /usr/sbin/ecmp-optimizer ] || [ "$running" = true ] || [ "$boot_hook" = true ]; then
            fail 4 conflict 'Unmanaged core or incomplete install.' '检测到手动安装或不完整的核心组件，请先清理后再试。'
        fi
        if [ -f "$config" ]; then
            case "$(uci -q get ecmp_optimizer.main.enabled)" in
                0|off|false|no) ;;
                *) fail 4 retained_config 'Disable the retained service setting before reinstalling.' '请先核对保留配置并关闭服务，再重装。';;
            esac
        fi
    elif [ ! -f "$config" ] || [ ! -x "$init" ] || [ ! -x /usr/sbin/ecmp-optimizer ]; then
        fail 4 conflict 'Missing core files. Repair the original package first.' '核心文件缺失，请先修复原安装。'
    fi
    if [ -z "$panel" ] && [ -e /usr/libexec/rpcd/luci.ecmp_optimizer ]; then
        fail 4 conflict 'Unmanaged LuCI backend.' '检测到手动安装的 LuCI 面板组件，请先清理后再试。'
    elif [ -n "$panel" ] && [ ! -x /usr/libexec/rpcd/luci.ecmp_optimizer ]; then
        fail 4 conflict 'Repair the missing LuCI backend first.' 'LuCI 面板组件不完整，请先修复原安装。'
    fi
    case "$action" in
        upgrade)
            [ -n "$core" ] || fail 4 absent 'Install the core first.' '请先安装核心。'
            for old in "$core" "$panel"; do
                [ -n "$old" ] || continue
                # Official releases use numeric x.y.z-rN versions. Never downgrade.
                awk -v a="$old" -v b="$revision" 'BEGIN {
                    if (a !~ /^[0-9]+\.[0-9]+\.[0-9]+-r[0-9]+$/) exit 1
                    split(a,x,/\.|-r/); split(b,y,/\.|-r/)
                    for(i=1;i<=4;i++) if (x[i]+0!=y[i]+0) exit (x[i]+0>y[i]+0)
                }' || fail 4 version 'Unsupported version or downgrade.' '当前版本不受支持，且不支持降级安装。'
            done ;;
        install|core)
            if { [ -n "$core" ] && [ "$core" != "$revision" ]; } || { [ -n "$panel" ] && [ "$panel" != "$revision" ]; }; then
                fail 4 version 'Use upgrade to change the installed release.' '已安装其他版本，请使用 upgrade 命令进行升级。'
            fi ;;
    esac
}

confirm() {
    if [ "$action" = uninstall ]; then
        say 'Stop the service, withdraw plugin NAT rules and remove installed packages. Keep settings and history.' \
            '将停用服务、撤除插件 NAT 规则并卸载软件包。保留配置和历史。'
    elif [ -n "$core" ]; then
        say 'Back up settings and old packages. A core restart may use ordinary ports during warm-up.' \
            '请备份配置和旧软件包。核心重启预热期间，新连接可能使用普通端口。'
    else
        say 'New installation. Service, probes and anchoring stay off.' '新装默认关闭服务、探测和锚定。'
    fi
    if [ "$scope" = full ]; then
        say 'LuCI changes reload rpcd and may sign you out. Save drafts and keep a separate management session.' \
            '面板变更会重载 rpcd，可能退出登录。请先保存草稿并保留其他管理连接。'
    fi
    if [ "$yes" = 0 ]; then
        if [ "$batch" = 0 ]; then
            say "Confirm $action ($scope) by typing yes:" "输入 yes 以确认执行 $action（范围：$scope）："
            if read -r answer && [ "$answer" = yes ]; then return 0; fi
        fi
        fail 6 confirmation 'No changes made. Confirmation required.' '操作已取消，未作任何更改。'
    fi
}

# Keep the LuCI/DNS commit lock only in the installer. Close it before
# running any package script or service command, including during recovery.
child() (
    exec 9>&-
    exec "$@"
)

stop_core() {
    # A failed replacement can be between procd retries with no PID.
    if pidof ecmp-optimizer >/dev/null 2>&1 ||
        { [ "$automatic" = 1 ] && [ "$before_running" = true ] && [ -x "$init" ]; }; then
        child "$init" stop || return 1
        n=0
        while pidof ecmp-optimizer >/dev/null 2>&1; do
            [ "$n" -lt 15 ] || return 1
            sleep 1
            n=$((n+1))
        done
    fi
}

restore_service() {
    inspect
    if [ "$running" = true ] && [ "$before_running" = false ]; then stop_core || return 1; fi
    if [ "$boot_hook" != "$before_boot" ]; then
        if [ "$before_boot" = true ]; then child "$init" enable || return 1; else child "$init" disable || return 1; fi
    fi
    if [ "$before_running" = true ] && [ "$running" = false ]; then
        child "$init" start || return 1
        sleep 1
    fi
    inspect
    [ "$running" = "$before_running" ] && [ "$boot_hook" = "$before_boot" ]
}

restore_files() {
    for path in "$config" "$sites"; do
        saved="$backup/${path##*/}"
        [ -f "$saved" ] || continue
        [ ! -L "$path" ] || return 1
        if [ ! -e "$path" ]; then cp -p "$saved" "$path" || return 1; fi
        cmp -s "$saved" "$path" || return 1
    done
}

fresh_defaults() {
    [ "$pending" = false ] || { detail=pending; return 1; }
    [ "$running" = false ] || { detail=running; return 1; }
    [ "$boot_hook" = true ] || { detail=boot_hook; return 1; }
    [ "$(uci -q get ecmp_optimizer.main.enabled)" = 0 ] || { detail=service_switch; return 1; }
    uci -q show ecmp_optimizer > "$work/defaults" || { detail=config; return 1; }
    if grep -q '=target$' "$work/defaults"; then detail=targets; return 1; fi
    nft list tables > "$work/tables" || { detail=nft; return 1; }
    if grep -Fxq 'table ip ecmp_optimizer' "$work/tables"; then detail=rules; return 1; fi
}

recover() {
    inspect
    # Never start an unknown combination or overwrite a concurrent edit.
    detail=packages
    if ! restore_files; then
        detail=config
    elif [ "$pending" = true ]; then
        detail=pending
    elif [ "$automatic" = 1 ]; then
        if rollback_upgrade; then detail=$failure; return 0; fi
        detail=rollback_failed
    elif [ "$core" = "$before_core" ] && [ "$panel" = "$before_panel" ] && [ "$(state)" = "$before_files" ]; then
        if restore_service; then detail=unchanged; return 0; fi
        detail=service
    elif [ "$scope" = full ] && [ -z "$before_core" ] && [ ! -e "$backup/ecmp_optimizer" ]; then
        # A partial clean install can keep the stock hook only if the core
        # is installed and inactive. Recheck transient status once, never
        # enable a missing hook or treat saved settings as a fresh install.
        for pass in first last; do
            [ "$core" = "$revision" ] && [ -z "$panel" ] && [ -x "$init" ] && [ -x /usr/sbin/ecmp-optimizer ] || break
            if fresh_defaults; then detail=panel_missing; return 0; fi
            case "$detail" in running|boot_hook|nft) ;; *) break;; esac
            [ "$pass" = first ] || break
            sleep 1
            inspect
        done
    fi
    if [ -x "$init" ]; then
        if ! stop_core; then detail=stop_failed; fi
        if [ "$boot_hook" = true ] && ! child "$init" disable; then detail=disable_failed; fi
    fi
    inspect
    return 1
}

finish() {
    rc=$1
    trap - EXIT HUP INT TERM
    set +e
    if [ "$changing" = 1 ]; then
        if recover >/dev/null 2>&1; then
            result=retry rc=7
            if [ "$automatic" = 1 ]; then
                result=rolled_back
            else
                say 'Operation failed. Check status, correct the cause, then retry the same command.' \
                    '操作失败。请检查 status，处理后重试原命令。' >&2
            fi
        else
            result=recovery_required rc=8
            say 'Check service state. Restore verified matching packages and settings before starting.' \
                '请检查服务状态。重新启动前，请先恢复已通过验签的原配套软件包及配置。' >&2
        fi
        if [ "$automatic" = 1 ]; then
            child /etc/init.d/ecmpilot-update disable >/dev/null 2>&1 || rc=8
            if [ "$rc" = 8 ]; then
                result=recovery_required
                logger -t ecmpilot-update "Manual recovery required after $failure ($detail). Recovery files: $backup"
            else
                logger -t ecmpilot-update "Rolled back to $before_core after $failure. Automatic updates disabled."
            fi
        fi
    fi
    if [ -n "$backup" ] && { [ "$changing" = 0 ] || [ "$result" = rolled_back ]; }; then
        rm -rf "$backup"
        backup=
    fi
    if [ "$locked" = 1 ]; then rmdir "$lock"; fi
    if [ -n "$work" ]; then rm -rf "$work"; fi
    report "$rc"
    exit "$rc"
}

apk_remove() {
    if [ -n "$panel" ]; then set -- "$@" luci-app-ecmp-optimizer; fi
    child apk --no-network --no-progress --repositories-file /dev/null del "$@" ecmp-optimizer
}

check_removal() {
    # An automatic dependency of the plugin might otherwise be removed too.
    apk_remove --simulate > "$work/plan" 2>&1 || return 1
    awk -v core="$core" -v panel="$panel" '
        BEGIN {
            want["ecmp-optimizer"]=core
            if (panel) want["luci-app-ecmp-optimizer"]=panel
            count=panel ? 2 : 1
        }
        /^\([0-9]+\/[0-9]+\)/ {
            n++
            if ($1 != "(" n "/" count ")" || NF!=4 || $2!="Purging" ||
                !($3 in want) || $4 != "(" want[$3] ")") bad=1
            delete want[$3]
        }
        END {exit bad || n!=count}
    ' "$work/plan"
}

remove_packages() {
    stop_core || return 1
    if nft list table ip ecmp_optimizer >/dev/null 2>&1; then child "$init" withdraw || return 1; fi
    if [ "$manager" = apk ]; then
        apk_remove || return 1
    else
        if [ -n "$panel" ]; then child opkg remove luci-app-ecmp-optimizer || return 1; fi
        child opkg remove ecmp-optimizer || return 1
    fi
    inspect
    [ -z "$core$panel" ] && [ "$running" = false ] && [ "$boot_hook" = false ] || return 1
    nft list tables > "$work/tables" && ! grep -Fxq 'table ip ecmp_optimizer' "$work/tables"
}

apply_kit() {
    # Suppress a post-upgrade start if the user intentionally stopped this service.
    if [ "$before_running" = false ] && [ "$before_boot" = true ]; then child "$init" disable || return 1; fi
    mode=install
    [ "$scope" = full ] || mode=core
    child sh "$directory/install.sh" "$mode" || return 1
    inspect
    [ "$core" = "$revision" ] && [ -x "$init" ] && [ -x /usr/sbin/ecmp-optimizer ] || return 1
    if [ "$scope" = full ]; then
        [ "$panel" = "$revision" ] && [ -x /usr/libexec/rpcd/luci.ecmp_optimizer ] || return 1
    fi
    [ "$pending" = false ] || return 1
    restore_files || return 1
    if [ -z "$before_core" ]; then
        # The stock boot hook must remain available after users subsequently
        # enable the service in LuCI. Its UCI switch is off on fresh installs.
        case "$(uci -q get ecmp_optimizer.main.enabled)" in 0|off|false|no) ;; *) return 1;; esac
        [ "$running" = false ] || return 1
        if [ ! -f "$backup/ecmp_optimizer" ]; then
            fresh_defaults || return 1
        fi
        return 0
    fi
    restore_service
}

change() {
    mkdir "$lock" 2>/dev/null || fail 4 busy 'Another install is active. Check the installer lock.' '检测到另一项安装任务正在运行，请等待其完成或确认进程已退出。'
    locked=1
    # Stock firmware provides flock. Minimal images still use the directory
    # lock and the same before/after state and UCI checks.
    if command -v flock >/dev/null; then
        run_dir=/var/run/ecmp-optimizer
        file=$run_dir/management.lock
        [ ! -L "$run_dir" ] && [ ! -L "$file" ] && { [ ! -e "$file" ] || [ -f "$file" ]; } &&
            mkdir -p "$run_dir" || fail 4 conflict 'Unsafe management directory.' '运行目录状态异常，请检查权限与路径后重试。'
        exec 9>> "$file"
        flock -n 9 || fail 4 busy 'A configuration change is in progress.' '其他配置正在应用中，请稍后再试。'
    fi
    inspect
    guard
    if [ "$core" != "$before_core" ] || [ "$panel" != "$before_panel" ] ||
        [ "$running" != "$before_running" ] || [ "$boot_hook" != "$before_boot" ] ||
        [ "$(state)" != "$before_files" ]; then
        fail 4 changed 'Installation changed. Check status again.' '系统状态已发生变化，请重新执行 status 检查。'
    fi
    if [ "$action" = uninstall ]; then
        command -v nft >/dev/null || fail 4 tools 'Need nft to verify withdrawal.' '请先安装 nft 以核对规则撤除。'
    fi
    if [ "$action" = uninstall ] && [ "$manager" = apk ]; then
        check_removal || fail 4 removal_plan 'Expected only ECMPilot removals. Inspect apk del --simulate.' '卸载计划超出预期，请检查 apk del --simulate。'
    fi
    backup=$(mktemp -d /tmp/ecmpilot-recovery.XXXXXX)
    for path in "$config" "$sites"; do
        if [ -f "$path" ]; then cp -p "$path" "$backup/"; fi
    done
    printf 'core=%s\npanel=%s\nrunning=%s\nboot_hook=%s\n' "$core" "$panel" "$running" "$boot_hook" > "$backup/before"
    if [ "$automatic" = 1 ]; then
        # Keep the verified kit with the private settings until either version passes.
        mv "$previous" "$backup/"
        previous=$backup/ECMPilot-$old_version-$arch
        prepare_handoff >/dev/null 2>&1 ||
            fail 4 handoff 'Cannot safely hand off the running installation.' '当前状态不适合交接，已跳过更新。'
    fi
    changing=1
    if [ "$action" = uninstall ]; then
        remove_packages >/dev/null 2>&1 || exit 7
        restore_files || exit 7
    elif [ "$automatic" = 1 ]; then
        protected_upgrade >/dev/null 2>&1 || exit 7
    else
        apply_kit >/dev/null 2>&1 || exit 7
    fi
    changing=0
    result=changed
}

[ -t 0 ] || batch=1
for option in "$@"; do
    if [ "$option" = --json ]; then json=1 batch=1; fi
done
trap 'finish $?' EXIT
trap 'exit 7' HUP INT TERM
while [ "$#" -gt 0 ]; do
    case "$1" in
        --help|-h) trap - EXIT; usage; exit 0 ;;
        preflight|verify|--verify-only|install|core|upgrade|status|uninstall)
            [ -z "$action" ] || fail 2 usage 'Specify one action.' '仅可指定一个操作。'
            action=$1
            if [ "$action" = --verify-only ]; then action=verify; fi ;;
        --json|--non-interactive) batch=1 ;;
        --auto-update) automatic=1 ;;
        --yes) yes=1 ;;
        --core-only) scope=core ;;
        --assets)
            [ "$#" -ge 2 ] && [ -z "$assets" ] && [ -d "$2" ] || fail 2 usage 'Expected an assets directory.' '需指定发行文件目录。'
            assets=$(cd -P "$2" && pwd)
            shift ;;
        *) fail 2 usage 'Invalid option. See --help.' '参数有误，请查看 --help。';;
    esac
    shift
done
[ "$(id -u)" = 0 ] || fail 3 root 'Run as root on the router.' '请在路由器上以 root 运行。'
printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' &&
    printf '%s\n' "$key_sha" | grep -Eq '^[a-f0-9]{64}$' ||
    fail 3 template 'Use the signed release installer.' '请使用签名发行版中的脚本。'
if [ -z "$action" ]; then
    [ "$batch" = 0 ] || fail 2 usage 'Specify an action.' '请指定操作。'
    say '1 Preflight   2 Full install   3 Core only   4 Upgrade   5 Status   6 Uninstall   7 Verify   0 Exit' \
        '1 预检   2 完整安装   3 仅核心   4 升级   5 状态   6 卸载   7 验签   0 退出'
    read -r choice
    case "$choice" in
        1) action=preflight;; 2) action=install;; 3) action=core;; 4) action=upgrade;;
        5) action=status;; 6) action=uninstall;; 7) action=verify;; 0) result=cancelled; exit 0;;
        *) fail 2 usage 'Invalid selection.' '输入选项有误，请重新运行并选择有效编号。';;
    esac
fi
case "$action" in
    core) scope=core ;;
    upgrade|uninstall|status) [ "$scope" = full ] || fail 2 usage 'Cannot override installed scope.' '升级、卸载和状态查询将按已安装组件自动执行，无需指定 --core-only。' ;;
esac
# v1.5.0 and v1.5.1 run the signed script from a temporary update directory.
# A manual invocation elsewhere must not inherit an active scheduler's mode.
if [ "$action" = upgrade ] && [ "$batch" = 1 ] && [ "$yes" = 1 ]; then
    case "$PWD" in /tmp/ecmpilot-update.??????) automatic=1;; esac
fi
if [ "$automatic" = 1 ]; then
    [ "$action" = upgrade ] || fail 2 usage 'Expected upgrade.' '自动更新仅支持升级。'
    /etc/init.d/ecmpilot-update enabled || fail 4 disabled 'Automatic updates are off.' '自动更新已关闭。'
fi
platform
if [ "$action" = status ]; then result=status; exit 0; fi
if [ "$action" = uninstall ] && [ -z "$core$panel" ]; then result=unchanged; exit 0; fi
if [ "$action" != verify ]; then guard; fi
if [ "$action" != uninstall ]; then ready; fi
if [ "$action" = preflight ]; then result=ready; exit 0; fi
if [ "$action" != verify ]; then
    if [ "$action" != uninstall ] && [ "$core" = "$revision" ] && { [ "$scope" = core ] || [ "$panel" = "$revision" ]; }; then
        result=unchanged
        exit 0
    fi
    before_core=$core before_panel=$panel before_boot=$boot_hook before_running=$running
    before_files=$(state)
    confirm
fi
work=$(mktemp -d /tmp/ecmpilot-router.XXXXXX)
directory=$work/ECMPilot-$version-$arch
if [ "$action" != uninstall ]; then
    verify_kit >/dev/null 2>&1 || fail 5 verification 'Download or signature verification failed.' '下载或验签失败。'
    if [ "$action" = verify ]; then result=verified; exit 0; fi
    if [ "$automatic" = 1 ]; then
        . "$directory/auto-upgrade.sh"
        stage_rollback >/dev/null 2>&1 ||
            fail 5 rollback_unavailable 'Cannot verify rollback packages. Skipping upgrade.' '无法验证回退包，已跳过更新。'
    fi
fi
change
