# 安装 ECMPilot

[English](../install.md) · [兼容范围](compatibility.md) · [配置](configuration.md)

完成[安装前检查](start/preflight.md)，按 `/etc/openwrt_release` 里的 `DISTRIB_ARCH` 下载 [v1.1.0 签名套件](download.md)。核心与面板均为 `1.1.0-r1`，新装默认停用且没有目标。ARM64 为实验性支持，仅经 QEMU 验证。

核对[内存档位](compatibility.md#memory-tiers)。256 MiB 从单目标起步，384 MiB 适合少量目标，推荐 512 MiB 起，1 GiB 可为其他服务保留更多余量。已安装用户参见[升级与回退](start/upgrade.md)。

遇到上游 NAT，先[核对 TCP 映射](guide/cgnat.md#tcp-check)。映射稳定时只需路由器套件。频繁变化时再评估[独立 Linux 锚定服务](guide/anchor-server.md)，v1.0.1 及更早版本不支持锚定。

## 补齐依赖

保留独立管理连接。已有配置先备份 `/etc/config/ecmp_optimizer`。以下命令适用于原版镜像，从与当前固件匹配的官方签名源补齐缺少的依赖。面板还需要 LuCI。

| 系统 | 依赖安装 |
| --- | --- |
| 25.12 | `apk update && apk add conntrack` |
| 24.10 | `opkg update && opkg install conntrack ucode-mod-uloop` |

自定义固件还需核对 fw4、nftables NAT、Conntrack 和对应内核模块。依赖或签名检查失败时先停止，查看[安装排障](troubleshooting/install.md)。

## 校验和安装套件

从同一份 [v1.1.0 发布](download.md)下载 `ECMPilot-v1.1.0-<arch>.tar.gz`、`ecmpilot.pub`、`SHA256SUMS`、`SHA256SUMS.sig`，传到路由器 `/tmp` 下的空目录。先核对发行页身份，将公钥的 SHA-256 与发行说明对照。同一目录下载的公钥本身不能独立证明发布者身份。

```sh
sha256sum ecmpilot.pub
```

指纹一致后在该目录执行以下命令。

```sh
(
  set -e
  . /etc/openwrt_release
  kit="ECMPilot-v1.1.0-${DISTRIB_ARCH}.tar.gz"
  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
  awk -v name="$kit" '$2 == name { print }' SHA256SUMS > kit.sha256
  test "$(wc -l < kit.sha256)" -eq 1
  sha256sum -c kit.sha256
  tar xzf "$kit"
  cd "ECMPilot-1.1.0-${DISTRIB_ARCH}"
  sh install.sh verify
  sh install.sh install
)
```

只装核心时，最后一条改为 `sh install.sh core`。安装器校验套件内签名、架构和包格式。APK 公钥仅供本次命令使用，系统信任库保持原样。安装面板会重载 rpcd，登录过期时重新进入 LuCI。

## 图形安装

**24.10** 将 `<arch>` 换成软件包架构名，可在可信电脑上完成套件校验和解压。进入「系统 → 软件包 → 上传软件包」，先安装 `ecmp-optimizer_1.1.0-r1_<arch>.ipk`，再安装 `luci-app-ecmp-optimizer_1.1.0-r1_<arch>.ipk`，逐次核对依赖。重新登录后进入「服务 → ECMPilot」。

**25.12** 请使用上面的签名套件，再进入 LuCI 配置。默认信任库可能拒绝项目 APK 公钥，保留签名验证。

## 首次优选

进入「服务 → ECMPilot → 目标管理」，按[首个目标图解](start/first-target.md)选择「观察」。观察会主动探测并隔离源端口，应用前核对当前出口线路和现有 NAT 规则。切换优选后[另建连接验证](start/verify.md)。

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
