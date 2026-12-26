#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Download this file, verify its published SHA-256, then run it with Bash.
set +x
set -euo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset CDPATH
version='1.3.0'
rsa_sha='97b240d1e8cee496e686b934455cb21a24973c18f03cf0b4bd571c5359e589c6'
repo=https://github.com/nxtrace/ECMPilot/releases/download
etc=/etc/ecmpilot-anchor
lib=/usr/local/lib/ecmpilot-anchor
units=/etc/systemd/system
key=$etc/anchor.key
zh=0
[[ ${LC_ALL:-${LANG:-}} != zh* ]] || zh=1
export LC_ALL=C

msg() { if (( zh )); then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }
fail() { msg "$1" "${2:-$1}" >&2; exit 1; }
usage() {
    cat <<EOF
ECMPilot Anchor $version · Linux amd64/arm64 · systemd 247+
sudo bash install-anchor.sh [install|update|configure|status|logs|uninstall]
  --instance both|anchor|check    default both
  --public-ip IPv4               reachable from the router
  --listen-ip IPv4               local bind, default 0.0.0.0
  --port N --check-port N        defaults 34125 and 34126
  --allow IPv4[/CIDR],...        actual client egress, required on first install
  --key-file FILE                import a private 64-hex key, otherwise generate or reuse
  --version $version             require this exact installer release
  --assets DIR                   verified offline installation from release files
  --non-interactive              never prompt, nonzero on failure
  --yes                          confirm removal of selected instance(s)
EOF
}
action=
instance=both
allow= public= bind= port= check_port= import_key= assets=
batch=0
confirm=0
while (( $# )); do
    case $1 in
        -h|--help) usage; exit 0 ;;
        install|configure|update|status|logs|uninstall)
            [[ -z $action ]] || fail 'Specify one action.' '仅可指定一个操作。'
            action=$1 ;;
        --non-interactive) batch=1 ;;
        --yes) confirm=1 ;;
        --instance|--allow|--public-ip|--listen-ip|--port|--check-port|--key-file|--version|--assets)
            [[ $# -gt 1 && -n $2 && $2 != -* ]] || fail "Missing value for $1" "参数 $1 缺少取值。"
            case $1 in
                --instance) instance=$2 ;;
                --allow) allow=$2 ;;
                --public-ip) public=$2 ;;
                --listen-ip) bind=$2 ;;
                --port) port=$2 ;;
                --check-port) check_port=$2 ;;
                --key-file) import_key=$2 ;;
                --assets) assets=$2 ;;
                --version) [[ ${2#v} == "$version" ]] || fail "Use the installer for v${2#v}." "版本不匹配，请使用 v${2#v} 对应的安装脚本。" ;;
            esac
            shift ;;
        *) fail 'Unknown option. See --help.' '参数有误，请查看 --help。' ;;
    esac
    shift
done
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $rsa_sha =~ ^[0-9a-f]{64}$ ]] ||
    fail 'Use the installer from a signed release.' '请使用正式发行版的安装脚本。'
[[ $EUID == 0 && $OSTYPE == linux* ]] || fail 'Run on Linux as root.' '请在 Linux 上以 root 身份运行。'
[[ -t 0 ]] || batch=1
if [[ -z $action ]]; then
    (( !batch )) || fail 'A non-interactive run needs an action.' '非交互模式下必须指定操作。'
    msg '1 Install   2 Update   3 Configure   4 Status   5 Logs   6 Uninstall   0 Exit' \
        '1 安装   2 更新   3 配置   4 状态   5 日志   6 卸载   0 退出'
    read -rp '> ' choice
    case $choice in
        1) action=install ;; 2) action=update ;; 3) action=configure ;;
        4) action=status ;; 5) action=logs ;; 6) action=uninstall ;; 0) exit 0 ;;
        *) fail 'Invalid choice.' '选项有误，请重新运行并选择有效编号。' ;;
    esac
    read -rp "$(msg 'Instance [both/anchor/check]' '实例 [both/anchor/check]') (both) " choice
    instance=${choice:-both}
fi
case $instance in
    both) roles=(anchor check) ;; anchor|check) roles=("$instance") ;;
    *) fail 'Unknown instance.' '实例名称有误，请填写 both、anchor 或 check。' ;;
esac
case $(uname -m) in
    x86_64|amd64) arch=amd64 ;; aarch64|arm64) arch=arm64 ;;
    *) fail 'Expected Linux amd64 or arm64.' '仅支持 Linux amd64 或 arm64 架构。' ;;
esac
needs=(systemctl flock stat install cmp awk grep ss mktemp cp rm mkdir rmdir sleep)
[[ $action != logs ]] || needs+=(journalctl)
if [[ $action == install || $action == update ]]; then
    needs+=(openssl sha256sum)
    [[ -n $assets ]] || needs+=(curl)
fi
for tool in "${needs[@]}"; do
    command -v "$tool" >/dev/null || fail "Missing dependency: $tool" "缺少依赖 $tool"
done
[[ -d /run/systemd/system && $(systemctl --version | awk 'NR==1{print $2}') -ge 247 ]] ||
    fail 'Requires systemd 247 or newer as PID 1.' '需要 systemd 247 或更高版本。'
exec 9>/run/ecmpilot-anchor-install.lock
flock -n 9 || fail 'Another instance is running.' '另一项管理操作正在进行，请稍后再试。'
tmp=$(mktemp -d /run/ecmpilot-anchor.XXXXXXXX)
transaction=0
generated=0
created_etc=0
created_lib=0
declare -A active enabled existing dirty listeners public_ips ports
service() { printf 'ecmpilot-anchor@%s.service' "$1"; }
paths() {
    unit=$(service "$1")
    file=$units/$unit
    envfile=$etc/$1.env
    binary=$lib/$1
}
cleanup() {
    local rc=$? role
    trap - EXIT HUP TERM INT
    set +e
    if (( transaction )); then
        msg 'Restoring previous services.' '正在恢复原有服务。' >&2
        for role in "${roles[@]}"; do
            [[ ${dirty[$role]:-0} == 1 ]] || continue
            paths "$role"
            systemctl stop "$unit" >/dev/null 2>&1
            systemctl disable "$unit" >/dev/null 2>&1
            if [[ ${existing[$role]} == 1 ]]; then
                cp -p "$tmp/old/$role" "$binary"
                cp -p "$tmp/old/$role.env" "$envfile"
                cp -p "$tmp/old/$unit" "$file"
            else
                rm -f -- "$file" "$envfile" "$binary"
            fi
        done
        (( !generated )) || rm -f -- "$key"
        (( !created_lib )) || rmdir "$lib"
        (( !created_etc )) || rmdir "$etc"
        systemctl daemon-reload
        for role in "${roles[@]}"; do
            [[ ${dirty[$role]:-0} == 1 && ${existing[$role]} == 1 ]] || continue
            unit=$(service "$role")
            [[ ${enabled[$role]} == 0 ]] || systemctl enable "$unit"
            [[ ${active[$role]} == 0 ]] || systemctl start "$unit"
        done
        rc=1
    fi
    rm -rf -- "$tmp"
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

regular() { [[ -f $1 && ! -L $1 && $(stat -c '%u:%h' -- "$1") == 0:1 ]]; }
for dir in "$etc" "$lib" "$units"; do
    if [[ -e $dir || -L $dir ]]; then
        [[ -d $dir && ! -L $dir && $(stat -c %u "$dir") == 0 && $(stat -c %a "$dir") =~ ^[0-7][0145][0145]$ ]] ||
            fail "Unsafe directory: $dir" "目录权限或类型异常：$dir，请检查后重试。"
    fi
done
if [[ -e $units/ecmpilot-anchor.service || -L $units/ecmpilot-anchor.service ||
      -L $etc/anchor.env || ( -e $etc/anchor.env && ! -f $units/ecmpilot-anchor@anchor.service ) ]]; then
    fail 'Manual installation found. Keep it separate or migrate it first.' '发现手动安装，请先核对原配置。'
fi
mkdir "$tmp/old"
for role in "${roles[@]}"; do
    paths "$role"
    existing[$role]=0
    active[$role]=0
    enabled[$role]=0
    fragment=$(systemctl show "$unit" -p FragmentPath --value)
    [[ -z $(systemctl show "$unit" -p DropInPaths --value) ]] || fail "Existing overrides: $unit" "检测到已有服务覆盖配置（$unit），请先核对后重试。"
    if [[ -e $file || -L $file || -e $binary || -L $binary || -e $envfile || -L $envfile || -n $fragment ]]; then
        regular "$file" && regular "$binary" && regular "$envfile" &&
            [[ $fragment == "$file" && $(stat -c %a "$binary") == 755 &&
               $(stat -c %a "$envfile") == 600 && $(stat -c %a "$file") == 644 ]] &&
            grep -Fxq '# Managed by ECMPilot Anchor v1' "$file" ||
            fail "Conflicting or incomplete installation: $unit" "检测到冲突或不完整的安装（$unit），请先检查原配置。"
        existing[$role]=1
        systemctl is-active --quiet "$unit" && active[$role]=1
        systemctl is-enabled --quiet "$unit" && enabled[$role]=1
        cp -p -- "$file" "$binary" "$envfile" "$tmp/old/"
    fi
done
if [[ $action == status || $action == logs ]]; then
    rc=0
    for role in "${roles[@]}"; do
        paths "$role"
        if [[ ${existing[$role]} == 0 ]]; then echo "$unit absent"; rc=1; continue; fi
        if [[ $action == logs ]]; then
            journalctl --no-pager -n 40 -u "$unit"
        else
            systemctl show "$unit" -p Id -p ActiveState -p SubState -p UnitFileState -p MainPID
            "$binary" -version
            grep -E '^ANCHOR_(LISTEN|PUBLIC)=' "$envfile"
            [[ ${active[$role]} == 1 ]] || rc=1
        fi
    done
    exit "$rc"
fi
if [[ $action == uninstall ]]; then
    if (( !confirm && !batch )); then
        read -rp "$(msg 'Remove selected services, keep key?' '移除选定服务并保留密钥？') [$instance] (yes/N) " answer
        [[ $answer == yes ]] || exit 1
        confirm=1
    fi
    (( confirm )) || fail 'Uninstall requires --yes.' '卸载需要 --yes 确认。'
    transaction=1
    for role in "${roles[@]}"; do
        [[ ${existing[$role]} == 1 ]] || continue
        paths "$role"
        dirty[$role]=1
        systemctl disable --now "$unit"
        rm -- "$file" "$binary" "$envfile"
    done
    systemctl daemon-reload
    transaction=0
    echo "removed=$instance retained_key=$key"
    exit 0
fi

ipv4() {
    local octet
    [[ $1 =~ ^(0|[1-9][0-9]{0,2})(\.(0|[1-9][0-9]{0,2})){3}$ ]] || return 1
    number=0
    for octet in ${1//./ }; do
        (( octet <= 255 )) || return 1
        number=$((number * 256 + octet))
    done
    (( number < 0xe0000000 ))
}
sources() {
    local item addr bits
    local -a items
    [[ -n $1 && $1 != *, && $1 != *,,* && $1 != *$'\n'* && ${#1} -le 4096 ]] || return 1
    IFS=, read -ra items <<<"$1"
    for item in "${items[@]}"; do
        addr=${item%/*}
        bits=32
        [[ $item != */* ]] || bits=${item##*/}
        ipv4 "$addr" && [[ $bits =~ ^([1-9]|[12][0-9]|3[0-2])$ ]] &&
            (( number > 0 && (number & ((1 << (32-bits))-1)) == 0 )) || return 1
    done
}
ask() {
    local answer
    read -rp "$(msg "$1" "$2") [${3:-}] " answer
    printf '%s' "${answer:-${3:-}}"
}
field() { awk -F= -v key="$1" '$1==key {print $2}' "$envfile"; }
if (( !batch )) && [[ $action != update ]]; then
    paths "${roles[0]}"
    old_allow= old_public= old_bind=0.0.0.0
    if [[ -f $envfile ]]; then
        old_allow=$(field ANCHOR_SOURCES)
        old_public=$(field ANCHOR_PUBLIC)
        old_bind=$(field ANCHOR_LISTEN)
    fi
    [[ -n $allow ]] || allow=$(ask 'Client egress IPv4/CIDRs' '客户端出口 IPv4 或网段' "$old_allow")
    [[ -n $public ]] || public=$(ask 'Reachable server IPv4' '服务器公网 IPv4' "$old_public")
    [[ -n $bind ]] || bind=$(ask 'Local bind IPv4' '本机监听地址' "${old_bind%:*}")
fi
for role in "${roles[@]}"; do
    paths "$role"
    old_allow= old_public= old_bind=0.0.0.0
    if [[ $role == anchor ]]; then p=$port; default=34125; else p=$check_port; default=34126; fi
    if [[ ${existing[$role]} == 1 ]]; then
        old_allow=$(field ANCHOR_SOURCES)
        old_public=$(field ANCHOR_PUBLIC)
        old_listen=$(field ANCHOR_LISTEN)
        default=${old_listen##*:}
        old_bind=${old_listen%:*}
    elif [[ $action != install ]]; then
        fail "Not installed: $unit" "服务尚未安装：$unit。"
    fi
    a=${allow:-$old_allow}
    ip=${bind:-$old_bind}
    pub=${public:-$old_public}
    if (( !batch )) && [[ -z $p && $action != update ]]; then p=$(ask "$role TCP" "$role 监听 TCP 端口" "$default"); fi
    p=${p:-$default}
    sources "$a" || fail 'Provide client IPv4 addresses or canonical CIDRs with --allow.' '请指定有效的客户端出口地址或网段。'
    ipv4 "$ip" || fail 'Invalid --listen-ip.' '--listen-ip 地址格式不正确，请重新填写。'
    ipv4 "$pub" && (( number > 0 )) || fail 'Specify a reachable server IPv4 with --public-ip.' '请通过 --public-ip 指定服务器可达的 IPv4 地址。'
    [[ $p =~ ^[1-9][0-9]{0,4}$ ]] && (( p >= 1024 && p <= 65535 )) || fail 'Port range: 1024–65535.' '端口范围需在 1024 至 65535 之间。'
    [[ $p != "${ports[anchor]:-}" ]] || fail 'Use different TCP ports.' '两个 TCP 端口不能相同。'
    busy=$(ss -H -lntp "sport = :$p")
    if [[ -n $busy ]]; then
        pid=$(systemctl show "$unit" -p MainPID --value)
        [[ ${active[$role]} == 1 && $pid =~ ^[1-9][0-9]*$ && $busy != *$'\n'* && $busy == *"pid=$pid,"* ]] ||
            fail "TCP $p in use." "TCP $p 已占用。"
    fi
    ports[$role]=$p
    public_ips[$role]=$pub
    listeners[$role]=$ip:$p
    self=$ip
    [[ $self != 0.0.0.0 ]] || self=127.0.0.1
    cat >"$tmp/$role.env" <<EOF
ANCHOR_LISTEN=$ip:$p
ANCHOR_PUBLIC=$pub
ANCHOR_SOURCES=$a
ANCHOR_ALLOW=$a,$self/32
EOF
    cat >"$tmp/$unit" <<EOF
# Managed by ECMPilot Anchor v1
[Unit]
Description=ECMPilot Anchor ($role)
After=network-online.target
Wants=network-online.target

[Service]
Type=exec
DynamicUser=yes
LoadCredential=anchor.key:$key
RuntimeDirectory=%N
RuntimeDirectoryMode=0700
ExecStartPre=/usr/bin/install -m 0400 %d/anchor.key %t/%N/anchor.key
EnvironmentFile=$envfile
ExecStart=$binary -listen=\${ANCHOR_LISTEN} -allow=\${ANCHOR_ALLOW} -key-file=%t/%N/anchor.key
Restart=on-failure
RestartSec=5
LimitNOFILE=8192
NoNewPrivileges=yes
CapabilityBoundingSet=
ProtectSystem=strict
ProtectHome=yes
PrivateDevices=yes
PrivateTmp=yes
RestrictAddressFamilies=AF_INET

[Install]
WantedBy=multi-user.target
EOF
done

valid_key() {
    [[ -f $1 && ! -L $1 && $(stat -c %a -- "$1") =~ ^[46]00$ ]] &&
        LC_ALL=C awk 'NR != 1 || length != 64 || /[^0-9A-Fa-f]/ {exit 1} END {if (!NR) exit 1}' "$1"
}
if [[ -n $import_key ]]; then
    valid_key "$import_key" || fail 'Use a private file (0400/0600) with 64 hexadecimal digits.' '密钥文件格式或权限有误。请使用权限为 0400 或 0600、包含 64 位十六进制字符的文件。'
fi
if [[ -e $key || -L $key ]]; then
    regular "$key" && valid_key "$key" || fail 'Existing key is invalid. No change made.' '现有密钥文件格式或权限有误，未作任何更改。'
    if [[ -n $import_key ]] && ! cmp -s -- "$key" "$import_key"; then
        fail 'Existing key differs. Refusing replacement.' '现有密钥与导入文件不一致，为避免覆盖，已保留现有密钥。'
    fi
else
    [[ $action == install && ! -f $etc/anchor.env && ! -f $etc/check.env ]] || fail 'Missing shared key.' '未找到共享密钥文件，请先核对或重新安装。'
    if [[ -n $import_key ]]; then
        install -m 0600 -- "$import_key" "$tmp/key"
    else
        openssl rand -hex 32 >"$tmp/key"
    fi
    valid_key "$tmp/key" || fail 'Invalid key.' '密钥格式不正确，请检查后重试。'
fi

fetch() {
    if [[ -n $assets ]]; then
        [[ -f $assets/$1 && ! -L $assets/$1 ]] || fail "Missing release file: $1" "缺少发行文件：$1。"
        cp -- "$assets/$1" "$tmp/$1"
    else
        curl -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
            --connect-timeout 10 --max-time 120 --retry 2 --output "$tmp/$1" "$repo/v$version/$1"
    fi
}
if [[ $action != configure ]]; then
    asset=ecmpilot-anchor-v$version-linux-$arch
    fetch ecmpilot.rsa.pub
    printf '%s  %s\n' "$rsa_sha" "$tmp/ecmpilot.rsa.pub" | sha256sum -c --status - || fail 'Untrusted release key.' '发行公钥校验失败，请确认脚本来源。'
    fetch SHA256SUMS
    fetch SHA256SUMS.rsa.sig
    openssl dgst -sha256 -verify "$tmp/ecmpilot.rsa.pub" -signature "$tmp/SHA256SUMS.rsa.sig" "$tmp/SHA256SUMS" >/dev/null ||
        fail 'Invalid release signature.' '发行包签名校验失败，请重新下载后重试。'
    hash=$(awk -v name="$asset" '$2==name && NF==2 {print $1}' "$tmp/SHA256SUMS")
    [[ $hash =~ ^[0-9a-f]{64}$ ]] || fail 'Missing or duplicate binary digest.' '校验文件中缺少或重复包含程序摘要。'
    fetch "$asset"
    printf '%s  %s\n' "$hash" "$tmp/$asset" | sha256sum -c --status - || fail 'Invalid binary digest.' '程序文件完整性校验失败，请重新下载后重试。'
fi
for role in "${roles[@]}"; do
    paths "$role"
    dirty[$role]=1
    if [[ ${existing[$role]} == 1 && ${active[$role]} == 1 && ${enabled[$role]} == 1 ]] &&
        cmp -s "$tmp/$unit" "$file" && cmp -s "$tmp/$role.env" "$envfile" &&
        { [[ $action == configure ]] || cmp -s "$tmp/$asset" "$binary"; }; then
        dirty[$role]=0
    fi
done
transaction=1
if [[ ! -d $etc ]]; then mkdir -m 0700 "$etc"; created_etc=1; fi
if [[ ! -d $lib ]]; then install -d -m 0755 "$lib"; created_lib=1; fi
if [[ -f $tmp/key ]]; then install -m 0600 "$tmp/key" "$key"; generated=1; fi
for role in "${roles[@]}"; do
    [[ ${dirty[$role]} == 1 ]] || continue
    paths "$role"
    if [[ $action != configure ]]; then
        install -m 0755 "$tmp/$asset" "$binary"
        [[ $("$binary" -version) == "ECMPilot Anchor $version" ]] || fail 'Unexpected binary version.' '程序版本与当前脚本不一致，已中止安装。'
    fi
    install -m 0600 "$tmp/$role.env" "$envfile"
    install -m 0644 "$tmp/$unit" "$file"
done
if [[ " ${dirty[*]} " == *' 1 '* ]]; then systemctl daemon-reload; fi
for role in "${roles[@]}"; do
    paths "$role"
    if [[ ${dirty[$role]} == 1 ]]; then
        systemctl enable "$unit"
        systemctl restart "$unit"
    fi
    ok=0
    for attempt in {1..10}; do
        if systemctl is-active --quiet "$unit" &&
            "$binary" -check-local -listen "${listeners[$role]}" -key-file "$key" 2>/dev/null; then
            ok=1
            break
        fi
        sleep 0.3
    done
    (( ok )) && systemctl is-enabled --quiet "$unit" || fail "Local authentication failed: $unit" "本地服务认证未通过（$unit），已恢复原有状态。"
done
transaction=0
for role in "${roles[@]}"; do
    printf '%s=%s:%s listen=%s local_auth=ok enabled=yes changed=%s\n' \
        "$role" "${public_ips[$role]}" "${ports[$role]}" "${listeners[$role]}" "${dirty[$role]}"
done
msg 'Allow only the listed client networks in both firewalls. Public reachability is untested.' \
    '仅向指定出口放行上述 TCP 端口。主机防火墙、云安全组和公网可达性需另行确认。'
msg "Securely transfer $key to OpenWrt as /etc/ecmp-optimizer/anchor-keys/site_a.key (0600)." \
    "请将 $key 安全传输至 OpenWrt 的 /etc/ecmp-optimizer/anchor-keys/site_a.key，并将权限设为 0600。"
msg 'LuCI: select one target, observe, use echo + site_a, enter both endpoints, then run TCP self-check.' \
    '在 LuCI 中选择单个目标并设为“观察”模式，启用上游 NAT 锚定，模式选择 ECMPilot Anchor，依次填写锚定端点、自检端点和密钥文件名 site_a。应用后再执行映射自检。'
msg 'A same-IP check covers that IP only. Test different IPs before cross-IP reuse.' \
    '使用同一 IP 自检仅能验证该地址的映射。如需验证跨 IP 复用，请使用不同 IP 分别自检。'
