# 下载 ECMPilot

适用于 OpenWrt 和 ImmortalWrt 24.10、25.12 或实验性 SNAPSHOT。**x86_64** 正式支持，**ARM64** 实验性支持，仅经 QEMU 验证。按 `/etc/openwrt_release` 中的 `DISTRIB_ARCH` 选择套件。

路由器需能控制新建 IPv4 TCP 连接的源端口。多层 NAT 下先核对映射，选择允许探测的固定 TCP 服务。[内存建议](compatibility.md#memory-tiers) · 256 MiB 轻量使用，384 MiB 少量目标，推荐 512 MiB，1 GiB 余量更充足。

[适用自检](guide/fit.md) · [安装前检查](start/preflight.md) · [已测版本](compatibility.md)

## 路由器安装

<!-- install-paths -->[一键安装](install.md#quick-install) · [AI 辅助](install.md#ai-install) · [手动与离线](install.md#manual-install)

完整套件包含核心和两版 LuCI。仅安装核心也使用此套件。[安装指南](install.md) · [升级与回退](start/upgrade.md)

<!-- interactive -->

<a id="anchor"></a>

## Linux 锚定服务

ECMPilot Anchor 仅安装在获准使用的 Linux 主机上。使用默认的两处认证回显前，核对客户端实际出口。路由器仍安装上方套件。

[脚本安装](guide/anchor-server.md#install-anchor) · [独立程序与验签](guide/anchor-server.md#server-files) · [Docker Compose](guide/anchor-server.md#docker-compose) · [TCP 自检](guide/cgnat.md#tcp-check)

<!-- anchor-downloads -->[查看已发布的服务器文件](https://ecmpilot.nxtrace.org/zh/download#anchor)

<a id="panel-update"></a>

## 仅更新 v1.0.0 面板 · x86_64

**1.0.0-r2** 为新版与经典版面板加入中英文帮助。更新前，核心与面板都须为 `1.0.0-r1`。安装器只更新面板，重载 `rpcd` 时可能需要重新登录。先保存草稿并保留独立管理连接。[更新与回退](start/upgrade.md)

<!-- panel -->

## 核验发布者

各版本分目录保存。下载对应压缩包、`SHA256SUMS`、`SHA256SUMS.sig` 和 `ecmpilot.pub`。先通过独立可信渠道核对对应版本的发布者，再用 `sha256sum ecmpilot.pub` 与发行说明或下表对照。

| 发布与校验 | 公钥 SHA-256 |
| --- | --- |
<!-- release-key -->
| [完整套件 v1.5.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.1) | `6a62a62327a8384f1c4c680f7c4e2eba7721e297a12da1be413db44fdccea47b` |
| [完整套件 v1.5.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.0) | `e18adb7c3069a77032a32a1c9435b1135a6270f8faee8350926c8130bc9f0111` |
| [完整套件 v1.4.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.4.0) | `625c1ce12d4be71e5b59bbbbba5af6855f2115a273e63f487c00539f7f0671b6` |
| [完整套件 v1.3.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.3.0) | `b24c53bd1a4d279653ccd4dc6ad680aa3e58f8dbba598c79b83e30f83a1fb68a` |
| [完整套件 v1.2.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.1) | `0f4ad38b2f57db7e29e0b93e274f41a2ffe4b4dfb59c40c09f51dd1b1d077159` |
| [完整套件 v1.2.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.0) | `8b3b8bc834f507a9972a4ec310e6577e73afd85d2ce654f38b7e874cf2c9b9e6` |
| [完整套件 v1.1.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.1.0) | `fbf5babe44299d989081eb6d964819ab622346bb5db062f7b71f975c89ba436a` |
| [完整套件 v1.0.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1) | `23294e9c4ce68b58e33b48c12fed829006b361454f952a358b3da7f253ec9570` |
| [完整套件 v1.0.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0) | `a3424eb46d8b6726abeee7c79cf1158807729b2d09e1dcab9bc6f26b0336700e` |
| [面板更新 1.0.0-r2](https://github.com/nxtrace/ECMPilot/releases/tag/luci-v1.0.0-r2) | `cb749f79d16a702925dc2a7f47d1ea576309d4c8c80638bf44d3b386bb873937` |

不同版本的公钥可能不同。按对应教程验签并校验压缩包后再解压。任一步不通过都应停止安装。

## 其他下载

- [双语离线手册](https://ecmpilot.nxtrace.org/ECMPilot-handbook.zip) · [SHA-256](https://ecmpilot.nxtrace.org/ECMPilot-handbook.zip.sha256)。解压后打开 `index.html`。
- [默认停用的配置示例](configuration.md) · [数据结构](reference/versions.md)
- [AI 资料包](development/ai.md) · [实测数据](results.md) · [源码与更新记录](development/changes.md)
