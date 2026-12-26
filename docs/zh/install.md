# 安装 ECMPilot

[English](../install.md) · [兼容范围](compatibility.md) · [配置](configuration.md)

完成[安装前检查](start/preflight.md)，按 `/etc/openwrt_release` 里的 `DISTRIB_ARCH` 下载 [v1.5.0 签名套件](download.md)。核心与面板均为 `1.5.0-r1`，新装默认停用且没有目标。ARM64 为实验性支持，仅经 QEMU 验证。

核对[内存档位](compatibility.md#memory-tiers)。256 MiB 从单目标起步，384 MiB 适合少量目标，推荐 512 MiB 起，1 GiB 可为其他服务保留更多余量。已安装用户参见[升级与回退](start/upgrade.md)。

遇到上游 NAT，先[核对 TCP 映射](guide/cgnat.md#tcp-check)。映射稳定时只需路由器套件。频繁变化时再评估[独立 Linux 锚定服务](guide/anchor-server.md)，v1.0.1 及更早版本不支持锚定。

SNAPSHOT 为实验性支持。先用一键安装脚本的 `preflight` 核对包管理器与缺少的依赖，再选下表对应命令。快照软件源须与当前内核匹配。

<!-- install-paths -->[一键安装](install.md#quick-install) · [AI 辅助](install.md#ai-install) · [手动与离线](install.md#manual-install)

<!-- router-online -->

<a id="quick-install"></a>

## 一键安装

在**路由器**上使用 root 终端，保留独立管理连接和配置备份。先通过独立可信渠道核对发布者及[公钥指纹](download.md)。

命令下载到 `/tmp` 下的私有目录，核对文件摘要、`usign` 签名及清单中的脚本记录。全部通过才打开菜单。先做安装前检查，缺少依赖时先核对清单。

<!-- router-script -->[复制对应版本的官网校验命令](https://ecmpilot.nxtrace.org/zh/install)

预检结束会退出菜单。执行上方输出的 `cd` 命令进入工作目录。`preflight` 和 `status` 仅读取本机状态，`verify` 下载并核验套件。仅需核心时，在以下两条命令中都加上 `--core-only`。

```sh
sh ./install-router.sh preflight --json &&
sh ./install-router.sh verify --non-interactive
```

检查通过后，运行 `LC_ALL=zh_CN.UTF-8 sh ./install-router.sh` 重新打开菜单。选择 **完整安装** 或 **仅核心**，核对变更后输入 `yes`。

`install` 安装核心与 LuCI，`core` 只装核心。`upgrade` 保留原安装范围。`uninstall` 停止服务并撤销插件规则，保留配置与历史。非交互变更需 `--yes`，先核对[回退步骤](start/upgrade.md)。使用 `--assets DIR` 时，提供下方离线安装的四个文件，版本须与脚本一致。

检查会列出缺少的依赖，不会改动软件源。助手使用 `--json` 时自动进入非交互模式。退出码 `0` 表示本步成功，`5` 表示下载或验签失败，`8` 表示需要手动恢复。保留恢复文件，先核验原版本签名包再回退。

<!-- /router-online -->

<a id="ai-install"></a>

## AI 辅助安装

复制任务给获准使用的 AI 助手。离线助手可直接附上 [install.txt](https://ecmpilot.nxtrace.org/zh/ai/install.txt)。先做只读核对。任务文本不授予连接设备、改配置或探测业务的权限。

<!-- install-agent -->

<a id="manual-install"></a>

## 手动与离线安装

以下命令在路由器上以 root 执行。在线下载和离线传包都需先检查依赖。

### 补齐依赖

保留独立管理连接。已有配置先备份 `/etc/config/ecmp_optimizer`。以下命令适用于原版镜像，从与当前固件匹配的官方签名源补齐缺少的依赖。面板还需要 LuCI。

| 系统 | 依赖安装 |
| --- | --- |
| 25.12 | `apk update && apk add conntrack` |
| 24.10 | `opkg update && opkg install conntrack ucode-mod-uloop` |

自定义固件还需核对 fw4、nftables NAT、Conntrack 和对应内核模块。依赖或签名检查失败时先停止，查看[安装排障](troubleshooting/install.md)。

### 在路由器下载并验签

先通过可信渠道核对签名公钥。需要 `uclient-fetch` 或 `wget`、`sha256sum` 和 `usign`。命令按实际 `DISTRIB_ARCH` 获取当前版本的套件，只下载和核验文件。进入末尾输出的目录，继续 **校验和安装套件**。保留 TLS 检查，无法直连发布源时改用离线传包。

<!-- router-download -->[复制下载命令](https://ecmpilot.nxtrace.org/zh/install#manual-install)

### 离线传包

从同一份 [v1.5.0 发布](download.md)下载 `ECMPilot-v1.5.0-<arch>.tar.gz`、`ecmpilot.pub`、`SHA256SUMS`、`SHA256SUMS.sig`，传到路由器 `/tmp` 下的空目录。先核对发行页身份，将公钥的 SHA-256 与发行说明对照。同一目录下载的公钥本身不能独立证明发布者身份。

```sh
sha256sum ecmpilot.pub
```

### 校验和安装套件

在四个文件所在目录核对公钥指纹。下方会在写入前再次验证签名和套件摘要，最后一条命令执行安装。

```sh
(
  set -e
  DISTRIB_ARCH=$(awk -F"['\"]" '$1=="DISTRIB_ARCH=" {print $2; exit}' /etc/openwrt_release)
  case "$DISTRIB_ARCH" in ""|*[!a-zA-Z0-9_-]*) exit 1 ;; esac
  kit="ECMPilot-v1.5.0-${DISTRIB_ARCH}.tar.gz"
  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
  awk -v name="$kit" '$2 == name { print }' SHA256SUMS > kit.sha256
  test "$(wc -l < kit.sha256)" -eq 1
  sha256sum -c kit.sha256
  tar xzf "$kit"
  cd "ECMPilot-1.5.0-${DISTRIB_ARCH}"
  sh install.sh verify
  sh install.sh install
)
```

只装核心时，最后一条改为 `sh install.sh core`。安装器校验套件内签名、架构和包格式。APK 公钥仅供本次命令使用，系统信任库保持原样。安装面板会重载 `rpcd`，登录过期时重新进入 LuCI。

### 图形安装

**24.10** 将 `<arch>` 换成软件包架构名，可在可信电脑上完成套件校验和解压。进入 **系统 > 软件包 > 上传软件包**，先安装 `ecmp-optimizer_1.5.0-r1_<arch>.ipk`，再安装 `luci-app-ecmp-optimizer_1.5.0-r1_<arch>.ipk`，逐次核对依赖。重新登录后进入 **服务 > ECMPilot**。

**25.12** 请使用上面的签名套件，再进入 LuCI 配置。默认信任库可能拒绝项目 APK 公钥，保留签名验证。

## 确认安装结果

核对本机软件包记录。核心为 `ecmp-optimizer`，完整套件还应有同版本的 `luci-app-ecmp-optimizer`。面板入口为 **服务 > ECMPilot**。新装默认停用，仅凭缺少运行状态无法判断安装失败。

```sh
if [ -f /lib/apk/db/installed ]; then
  awk '/^P:/{p=substr($0,3)} /^V:/&&(p=="ecmp-optimizer"||p=="luci-app-ecmp-optimizer"){print p,substr($0,3)}' /lib/apk/db/installed
else
  opkg list-installed | awk '$1=="ecmp-optimizer"||$1=="luci-app-ecmp-optimizer"{print $1,$3}'
fi
```

| 要确认的结果 | 依据 |
| --- | --- |
| 已安装 | 软件包名称和版本符合预期，装了 LuCI 时能进入面板。 |
| 已命中 | 切到优选后另建一条独立 TCP 连接，该目标 `issued` 增加。同时核对 `fallback_empty` 和 `fallback_inactive`。 |
| 有收益 | 比较同目标、同线路、同时间窗的有效业务 RTT 和随机探测，兼看 P95、重传与回退。缺少配对样本时收益未知。 |

改回观察可停止优选分配，停用该目标可撤销其端口隔离。完整恢复参见[版本回退](start/upgrade.md)或[卸载](start/uninstall.md)。

## 首次优选

进入 **服务 > ECMPilot**，用[配置向导](start/first-target.md#guided-setup)核对远端端口、出口和现有 NAT 规则。先预览并开始观察，此时会主动探测和隔离源端口。单独确认优选后，[另建连接验证](start/verify.md)。

新版资源加载失败时，访问 `/cgi-bin/luci/admin/services/ecmp_optimizer?ecmp_ui=classic`。两版共用服务和配置。

## 命令行配置

以下命令适用于全新安装。按需修改逻辑接口名，将 `192.0.2.10` 替换为允许短连接探测的远端公网 IPv4。示例使用 TCP 443 和观察模式，保留原有选路。先用 `uci changes ecmp_optimizer` 确认没有其他待提交的修改。

```sh
wan=wan
dev=$(ubus call "network.interface.$wan" status | jsonfilter -e '@.l3_device')
address=192.0.2.10
test -n "$dev" && test -n "$address" && test "$address" != 192.0.2.10 && (
  set -e
  uci set ecmp_optimizer.gateway=target
  uci set ecmp_optimizer.gateway.enabled=1
  uci set ecmp_optimizer.gateway.wan="$wan"
  uci set ecmp_optimizer.gateway.device="$dev"
  uci set ecmp_optimizer.gateway.address="$address"
  uci set ecmp_optimizer.gateway.port=443
  uci set ecmp_optimizer.gateway.mode=observe
  uci set ecmp_optimizer.gateway.dns=fixed
  uci set ecmp_optimizer.main.enabled=1
  uci changes ecmp_optimizer
)
```

确认仅包含预期变更后，再执行下段。没有列出变更时先检查地址和接口。

```sh
uci commit ecmp_optimizer &&
/etc/init.d/ecmp-optimizer enable &&
/etc/init.d/ecmp-optimizer reload && (
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    state=$(ubus -S call ecmp-optimizer status 2>/dev/null | jsonfilter -e '@.state' 2>/dev/null)
    [ "$state" = running ] && break
    sleep 1
  done
  ubus call ecmp-optimizer status
)
```

重载后，接口可能暂时不可用或显示 `offline`。轮询结束后若仍未显示 `running`，先用 `logread -e ecmp-optimizer` 查看日志，保留观察模式。

核对测量后，用 `uci set ecmp_optimizer.gateway.mode=live` 切换为优选，再提交并重载。未提交的 UCI 编辑会阻止面板写入，切换管理方式前先处理草稿。

## 故障排查

- 安装失败、菜单缺失或只读时，先[检查安装与版本](troubleshooting/install.md)。
- 出口不显示或没有优选端口时，检查[探测状态](troubleshooting/probe.md)和[库存](troubleshooting/inventory.md)。
- 有分配却看不到改善时，核对[实际连接](troubleshooting/hits.md)和[业务收益](troubleshooting/benefit.md)。
- 查看[日志与历史](troubleshooting/logs.md)、[端口冲突](troubleshooting/nat.md)或[撤销专表](start/uninstall.md)。

## 升级、回退与卸载

### 原位升级

[备份现有设置并升级](start/upgrade.md#原位升级)

### 退回旧包

[恢复面板或配套双包](start/upgrade.md)

### 恢复原 NAT 并卸载

[停用目标或完整撤销并卸载](start/uninstall.md)
