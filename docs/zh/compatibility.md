# 系统要求与支持范围

[English](../compatibility.md) · [安装](install.md) · [负载保护](design.md#负载保护)

使用 OpenWrt 或 ImmortalWrt 时，先核对 `/etc/openwrt_release` 中的 `DISTRIB_RELEASE` 和 `DISTRIB_ARCH`。正式支持 **x86_64**，**ARM64** 为实验性支持。

**支持公网 IPv4 及部分 CGNAT 网络。** 本地 WAN 可以使用私网地址，OpenWrt 须能控制出站 TCP 源端口。远端服务需要公网 IPv4 和稳定的 TCP 端口，并允许定期短连接探测。[适用自检](guide/fit.md)

<!-- interactive -->

## 正式支持的 x86_64 系列

| 系统 | 已验证版本 | 内核 | 软件包 |
| --- | --- | --- | --- |
| OpenWrt 25.12 | 25.12.7 | 6.12.122 | APK |
| ImmortalWrt 25.12 | 25.12.2 | 6.12.103 | APK |
| OpenWrt 24.10 | 24.10.8 | 6.6.144 | IPK |
| ImmortalWrt 24.10 | 24.10.7 | 6.6.159 | IPK |

需要 Linux 6.6 及以上、fw4、nftables NAT 和 Conntrack。其他补丁版本请核对内核模块和软件源。安装器会自动校验架构和版本系列；固件版本与网络组件请在安装前另行核对。

全新安装或整套升级使用 [v1.5.1 套件](download.md)，两包均为 `1.5.1-r1`。[独立面板更新](download.md#panel-update)仅适用于旧版 `1.0.0-r1` 双包。

## ARM64 实验支持

`aarch64_generic`、`aarch64_cortex-a53`、`aarch64_cortex-a72`、`aarch64_cortex-a76` 分别提供套件。架构名须与固件完全一致。上表所列系统版本均使用 GitHub Actions 上的 QEMU 验证，未验证实体板卡的驱动、转发性能或硬件卸载。

## 内存和存储

<a id="memory-tiers"></a>

选设备看标称内存。插件按内核可见的 `MemTotal` 选档，按系统可用的 `MemAvailable` 触发保护。内核预留会使可见总量偏低。请在日常负载下查看 `/proc/meminfo` 中这两项。

| 标称内存 | 内核可见总量 MiB | 低于此值降速 | 低于此值暂停 | 使用建议 |
| --- | ---: | ---: | ---: | --- |
| 256 MiB | (192, 256] | 64 MiB | 32 MiB | 轻量使用，先开单目标、库存 32。 |
| 384 MiB | (256, 384] | 96 MiB | 48 MiB | 适合少量目标，后台负载宜低。 |
| 512 MiB | (384, 512] | 128 MiB | 64 MiB | 推荐的日常起点。 |
| 768 MiB | (512, 768] | 192 MiB | 96 MiB | 中间分档规则，未单独进行虚拟机验证。 |
| ≥ 1 GiB | > 768 | 256 MiB | 128 MiB | 多服务共存时余量更充裕。 |

256、384、512、1024 MiB 四档在 OpenWrt 25.12.7 x86_64 虚拟机中验证。还需为 LuCI、历史数据和其他服务留出内存。表中阈值指系统可用内存，插件常驻内存另设 24 和 32 MiB 两道保护。标称低于 256 MiB 的设备未验证。可见总量缺失或不超过 192 MiB 时，保留 256/128 MiB 的保守阈值。[负载保护](design.md#负载保护)

- 依赖就绪后两包约占 10 MiB。另留依赖、升级和 `/tmp` 解压空间。
- 系统及业务、端口历史各最多 64 MiB。写入后需保留 16 MiB 可用空间。要保留完整容量，安装后至少留出 144 MiB，再给系统和升级留余量。小容量闪存需考虑写入寿命。

[查看内存、空间和实际出口](start/preflight.md) · [兼容性技术报告](development/compatibility-report.md)

## 独立 Linux 服务端

[ECMPilot Anchor](guide/anchor-server.md) 提供 Linux `amd64` 和 `arm64`。安装脚本使用 systemd，另可用 Docker Compose 或独立程序。服务器架构与路由器的 `DISTRIB_ARCH` 分开选择。[服务端下载](download.md#anchor)

## SNAPSHOT 实验性支持

安装脚本接受 `SNAPSHOT`、`24.10-SNAPSHOT` 和 `25.12-SNAPSHOT`。架构和内核要求与稳定版相同。脚本根据已安装的命令和软件包数据库识别 apk 或 opkg。两者同时有效或均不可用时停止安装。快照软件源会滚动更新，安装内核模块前须核对固件与软件源版本。

## 其他平台

其余预发布版、架构和版本系列不在支持范围内。请勿跨架构安装。当前仅处理 IPv4 TCP，IPv6 和 UDP 不参与优选。

## 常见问题

**单 WAN 或动态公网可以用吗？** 可以。换址后重新建立库存，无需更改当前出口线路。

**共享公网、光猫路由或多层 NAT 能用吗？** 先[核对上游映射](start/preflight.md)。重连时映射稳定，先用普通优选。映射变化时可查看 [CGNAT 优化](guide/cgnat.md)。v1.1.0 起提供的实验性 TCP 锚定默认关闭，须逐目标手动开启。效果以实际业务的 TCP 握手为准。

**现有防火墙还生效吗？** 转发策略保持不变。匹配连接的源 NAT 早于常规 fw4 地址伪装。观察模式也会隔离端口，启用前先[核对冲突](advanced/isolation.md)。完整恢复原 NAT 请看[撤销步骤](start/uninstall.md)。

**图表为空怎么办？** 检查是否有匹配的新连接、完整统计周期和可用空间。[排查命中](troubleshooting/hits.md) · [核对历史](luci/history.md)
