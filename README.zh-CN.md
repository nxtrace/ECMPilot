<p align="center"><img src="docs/assets/logo.png" width="116" height="116" alt=""></p>

<h1 align="center">ECMPilot</h1>
<p align="center">在当前出口线路上，为新建 TCP 连接选择实测延迟更低的源端口。</p>
<p align="center">
  <a href="https://github.com/nxtrace/ECMPilot/actions/workflows/ci.yml"><img src="https://github.com/nxtrace/ECMPilot/actions/workflows/ci.yml/badge.svg" alt="构建检查"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--only-2160cd" alt="GPL-3.0-only"></a>
  <a href="docs/zh/compatibility.md"><img src="https://img.shields.io/badge/OpenWrt%20%2B%20ImmortalWrt-24.10%20%7C%2025.12-008674" alt="OpenWrt 与 ImmortalWrt 24.10 和 25.12"></a>
</p>

[English](README.md) · [官网与手册](https://ecmpilot.nxtrace.org/zh/) · [配置](docs/zh/configuration.md) · [实测结果](docs/zh/results.md)

同一个服务，换一个 TCP 源端口，握手延迟可能相差数毫秒。一条长连接可能把这个差异延续几个小时。在按五元组分配路径的等价多路径（ECMP）网络中，ECMPilot 会在当前出口线路上测量源端口。随后，为代理、隧道和跨地域服务的新连接预留延迟更低的端口。已有连接保留原 NAT 映射。

## 安装前检查

| 条件 | 要求 |
| --- | --- |
| 系统 | OpenWrt 或 ImmortalWrt 24.10、25.12 或实验性 SNAPSHOT，Linux 6.6+、fw4、nftables NAT 和 Conntrack |
| 架构 | x86_64 正式支持，四种 ARM64 架构实验性支持，仅经 QEMU 验证。256 MiB 轻量使用，384 MiB 少量目标，推荐 512 MiB，1 GiB 余量更充足。 |
| 网络 | **支持公网 IPv4 及部分 CGNAT 网络。** OpenWrt 能控制本机发起或转发的 IPv4 TCP 连接的出站源端口。 |
| 业务 | 远端公网 IPv4 或可核实公网解析的域名，TCP 端口稳定，允许定期短连接 |

本地 WAN 无需独立公网 IPv4。单条线路、动态地址均可，无需 PPPoE 或服务器管理权限。使用共享公网、光猫路由或多层 NAT 时，先[核对上游端口映射](docs/zh/start/preflight.md)。若使用相同源端口重连后，远端看到的公网地址和端口保持一致，请先使用普通优选。

**[适用自检](https://ecmpilot.nxtrace.org/zh/guide/fit)** · **[CGNAT 优化](docs/zh/guide/cgnat.md)** · [安装前检查](docs/zh/start/preflight.md) · [已测版本](docs/zh/compatibility.md) · [下载与验签](https://ecmpilot.nxtrace.org/zh/download)

同一 TCP 源端口重连后公网映射常变时，可试 v1.1.0 起提供的**实验性锚定**。默认关闭，逐目标启用。业务始终直连，先在观察模式核对映射。v1.0.1 及更早版本不支持。

在有权限的 Linux 服务器部署 [ECMPilot Anchor](docs/zh/guide/anchor-server.md)。可用[安装脚本](https://ecmpilot.nxtrace.org/zh/guide/anchor-server#install-anchor)、[独立下载](https://ecmpilot.nxtrace.org/zh/download#anchor)或 [Docker Compose](docs/zh/guide/anchor-server.md#docker-compose)。默认使用 TCP `34125` 和 `34126` 端口，共用专用密钥。仅允许客户端实际公网出口。[检查映射](docs/zh/guide/cgnat.md#tcp-check) · [CGNAT AI 资料包](https://ecmpilot.nxtrace.org/zh/ai/cgnat.txt)

## 适用场景

一条北京至法兰克福的隧道曾在 129 ms 与 140 ms 附近出现两档 RTT。最初的实验直接复用获胜的连接。路由器插件复用经过筛选的源端口，在下次连接时生效。两类结果见[研究起点](docs/zh/guide/origin.md)。

- **先观察**。比较随机对照与同端口复测的延迟。观察模式下，匹配的新连接仍使用普通区间的 NAT。
- **逐个启用**。优选模式分配近期验证的端口。库存不足时立即回退普通端口，业务无需等待补货。
- **核对收益**。将实际业务的 TCP 握手延迟与同期随机探测对比，同时检查重传和 P95。上游 NAT 改写端口、回程变化或 ECMP 重新分配都可能使收益消失。

## 实测结果

这套算法的早期部署覆盖 3 条线路、24 个目标。3,636 条新连接中，3,626 条获得优选端口，10 条普通回退，全部收到握手响应。在可比较的采样时段内，按有效优选连接数加权的平均握手 RTT 改善 **4.15%**，其中一个目标的 P95 升高。

观察时段较短，对照来自随机 TCP 探测。不同网络上的结果会有差异。[样本量、计算方法与局限](docs/zh/results.md)

[![运行概览、收益趋势和连接趋势](docs/assets/guide/zh/overview.png)](docs/assets/guide/zh/overview.png)

*LuCI 1.0.0-r2 · 演示数据。* [手机](docs/assets/screen/next-phone.png) · [深色](docs/assets/guide/zh/overview-dark.png) · [端口明细](docs/assets/guide/zh/ports.png) · [经典版](docs/assets/guide/zh/classic.png)

## 安装

[安装前检查](docs/zh/start/preflight.md) → [选定业务](docs/zh/start/prepare.md) → [验签安装](docs/zh/install.md) → [添加目标](docs/zh/start/first-target.md) → [新建连接并验证](docs/zh/start/verify.md) → [排查未命中](docs/zh/troubleshooting/hits.md)

| 组件 | 内容 |
| --- | --- |
| `ecmp-optimizer` | 独立 Go 服务、UCI、procd 和 ubus |
| `luci-app-ecmp-optimizer` | 可选 LuCI 包，含 Vue / Naive UI 新版与经典版 |
| `ECMPilot-v1.5.0-<arch>.tar.gz` | APK、IPK、签名校验文件和安装脚本 |

- **安装 v1.5.0** · [一键安装](https://ecmpilot.nxtrace.org/zh/install#quick-install) · [AI 辅助](https://ecmpilot.nxtrace.org/zh/install#ai-install) · [手动与离线](https://ecmpilot.nxtrace.org/zh/install#manual-install)。核心与可选 LuCI 均为 `1.5.0-r1`，新装默认关闭。
- **自动更新**默认关闭。面板顶部显示运行版本，在[全局设置 > 维护管理](docs/zh/start/upgrade.md#auto-update)中开启正式版更新。
- **首次配置**进入 **服务 > ECMPilot**，用[配置向导](https://ecmpilot.nxtrace.org/zh/start/first-target#guided-setup)核对出口并启用观察。单独确认优选后，新建 TCP 连接验证分配。
- **仅更新 v1.0.0 面板 · x86_64**可用 [LuCI 1.0.0-r2](https://github.com/nxtrace/ECMPilot/releases/tag/luci-v1.0.0-r2) 增加双语帮助。要求已安装的核心和面板均为 `1.0.0-r1`。请使用[面板更新专用公钥与回退步骤](docs/zh/start/upgrade.md)。

## 参考

- [优选原理、NAT 边界和保护](docs/zh/design.md)
- [全部 UCI 参数](docs/zh/configuration.md) · [单 WAN](examples/single-wan.uci) · [多 WAN](examples/multi-wan.uci)
- [故障排查](docs/zh/install.md#故障排查) · [回退](docs/zh/start/upgrade.md) · [卸载](docs/zh/start/uninstall.md)
- [从源码构建](docs/zh/build.md) · [更新日志](CHANGELOG.md) · [参与贡献](CONTRIBUTING.md) · [安全报告](SECURITY.md)

版权所有 © 2026 ECMPilot 贡献者。项目代码按 [GPL-3.0-only](LICENSE) 发布，不提供担保。[第三方许可和对应源码](NOTICE.md)。
