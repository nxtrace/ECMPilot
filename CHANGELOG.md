# Changelog

## [1.6.0](docs/releases/v1.6.0.md) · [#6](https://github.com/nxtrace/ECMPilot/pull/6)

- Before stopping the service, the updater checks the installed files and verifies both the new kit and the kit needed to roll back. It skips the update if either kit cannot be verified or the installed program files have local changes.
- The core hands off eligible preferred ports and keeps established connections on their existing mappings. The installer checks the running version, advancing heartbeats, configuration, NAT chain and LuCI compatibility when the panel is installed.
- If installation or a health check fails, the installer restores the previous packages offline, checks them again and disables automatic updates. Check `logread -e ecmpilot-update` before re-enabling updates.

- 停服前核对已装文件，下载并验签新旧套件。程序文件有本地改动或任一套件无法验签时跳过更新。
- 交接可用的优选端口，保留已有连接的端口映射。升级后检查运行版本、连续心跳、配置和 NAT 链，已装 LuCI 时一并检查面板兼容性。
- 安装或健康检查失败时，离线恢复旧包，复查旧版并关闭自动更新。再次开启前请用 `logread -e ecmpilot-update` 查看记录。

## [1.5.1](docs/releases/v1.5.1.md) · [#4](https://github.com/nxtrace/ECMPilot/issues/4)

- Correct the slot keys used to allocate preferred ports on affected nft 1.1.7 builds. This prevents missed lookups with ports still available and a service exit when refreshing a slot.
- An enabled core keeps retrying after an unexpected exit. The wait starts at 10 seconds, doubles up to 5 minutes and resets after 120 seconds of continuous operation. Stopping the service cancels the retry.
- Keep the latest core and startup errors separately in RAM. Each root-only file holds up to 2 KiB and is cleared on reboot.

- 修正部分 nft 1.1.7 构建下的端口槽位键值，避免有库存时仍回退到普通端口，以及刷新槽位失败导致核心退出。
- 已启用的核心意外退出后会持续重试。首次等待 10 秒，之后逐次加倍，最长 5 分钟。连续运行满 120 秒后重置，主动停止服务会取消重试。
- 在内存中分别保留最近一次核心报错和启动报错。每份最多 2 KiB，仅 root 可读写，路由器重启后清空。

## [1.5.0](docs/releases/v1.5.0.md)

- Both LuCI headers show the version reported by the running core. The version disappears when status expires. Maintenance lists the installed package separately.
- Enable automatic updates in Settings → Maintenance to install newer stable releases during the 04:00 hour. Updates are off by default. The router checks the release key and installer against the official site, verifies signatures and preserves the installed component set.
- Online and offline installers now accept SNAPSHOT builds experimentally. They select apk or opkg by checking the command and its package database.

- 新版与经典版 LuCI 顶部显示核心实际运行版本。状态过期后隐藏，维护管理单列已安装版本。
- 在「全局设置 > 维护管理」开启自动更新后，路由器每天凌晨 4 点时段检查并安装新版。默认关闭。只更新已装组件，按官网正式版清单核对公钥和安装脚本，再验证签名。
- 在线和离线安装脚本新增 SNAPSHOT 实验性支持。按包管理命令和数据库选择 apk 或 opkg。

## [1.4.0](docs/releases/v1.4.0.md)

- Open a target’s **Status** or **Port pool** to match each established connection’s original address and port to its WAN port. Both LuCI interfaces separate preferred and ordinary ports. Search either port or follow a preferred port to its history.
- Read the handshake RTT and time for the current connection. Retransmitted or unobserved handshakes stay unmeasured. A previous handshake on the same port is labeled separately. Live client addresses stay out of status snapshots and history.
- A new connection can skip up to eight vacant positions on the same allocation cursor. See how many assignments recovered after a gap and how many ports are ready before the next gap.
- Check the next 16 positions up to ten minutes ahead. An early round can use a partial retest batch and start a small discovery batch. Probe rate limits and the 125-second reuse guard are unchanged.

- 在目标的**实时状态**和**端口库存**中查看已建立连接，核对发起地址、原始端口和出口端口。新版和经典版都可区分优选与普通，按任一端口查找，点击优选端口查看历史。
- 显示本条连接的握手 RTT 和时间。重传或未捕获时不填实测值，同端口历史单独标注。客户端地址不写入状态快照和历史。
- 新连接最多跳过 8 个空位。新增「跳空命中」和「连续可用」，分别统计补救成功的连接数和首个空位之前可发放的端口数。
- 提前 10 分钟检查接下来的 16 个位置。候选不足时可先复测已就绪的端口，再按缺口小批量探索。沿用原探测速率上限和 125 秒冷却时间。

## [1.3.0](docs/releases/v1.3.0.md)

- Turn on [High performance](docs/reference/global.md#high-performance) to raise the shared routine limits from 4 to 8 probe starts per second and from 4 to 8 in flight. Existing installations keep their current limits.
- In this mode, service CPU or per-core soft IRQ must reach the pause threshold for three consecutive samples. Each recovery step needs 30 healthy seconds. [System, memory and Conntrack limits](docs/advanced/resources.md) still apply immediately.
- Distinguish soft IRQ pressure from overall CPU load. A limit equal to the current schedule no longer appears as a slowdown.
- Match [TCP Fast Open replies](https://github.com/nxtrace/ECMPilot/pull/3) that acknowledge data in the SYN. A reset in response counts as a refusal.

- 可在[全局设置](docs/zh/reference/global.md#high-performance)启用高性能模式，将常规探测从每秒 4 次、并发 4 提至每秒 8 次、并发 8。升级后默认沿用原上限。
- 高性能模式下，插件 CPU 或单核软中断连续 3 次达到暂停阈值才会暂停，连续正常 30 秒恢复一级。[整机、内存和连接跟踪保护](docs/zh/advanced/resources.md)仍即时生效。
- 面板区分软中断与整机负载。保护上限与当前正常上限相同时，不再显示降速。
- 修正 [TCP Fast Open 应答匹配](https://github.com/nxtrace/ECMPilot/pull/3)，支持确认 SYN 携带的数据。相应的重置包计为拒绝连接。

## [1.2.1](docs/releases/v1.2.1.md)

- Compare [median gain](docs/luci/benefits.md) and mean gain over matched intervals. Use matched traffic counts or give each target equal weight.
- Inspect [live handshake anomalies](docs/luci/details.md) by target. Compare a [source port](docs/luci/ports.md) with its last retest and distinguish observed retransmissions from timing clues.
- Check the running core version before accepting panel changes. Update the core and LuCI together. Selection and forwarding rules are unchanged.

- [收益分析](docs/zh/luci/benefits.md)增加同期配对的中位收益，保留均值收益，支持连接加权和目标等权。
- 按目标查看[业务握手异常](docs/zh/luci/details.md)，对比[同一端口](docs/zh/luci/ports.md)的复测和实际握手，区分观测重传与疑似重传。
- 面板写入前核对运行中的核心版本。核心和 LuCI 请一并升级。优选策略与转发规则保持不变。

## [1.2.0](docs/releases/v1.2.0.md)

- Add a [signed router installer](docs/install.md) for preflight, verification, full or core-only installation, upgrades and removal. Keep new installations disabled.
- Offer one-click, AI-assisted and offline installation in both languages. Verify installer files against the signed release before offering commands.
- Add [first setup in LuCI](docs/start/first-target.md#guided-setup). Confirm observation and live selection separately, recheck the WAN on apply and compare probe results with fresh traffic.

- 新增[路由器安装脚本](docs/zh/install.md)，支持预检、验签、整套或仅核心安装、升级与卸载。新装默认关闭。
- 中英文官网和 AI 资料包同步提供脚本、辅助与离线安装入口。核对已签名的发行文件后再提供命令。
- 新增 [LuCI 配置向导](docs/zh/start/first-target.md#guided-setup)，分开确认观察和优选。提交时复核出口，分别显示探测与业务收益。

## [1.1.0](docs/releases/v1.1.0.md)

- Add experimental [TCP anchoring](docs/guide/cgnat.md), disabled by default. LuCI shows anchor health, shared limits and explicit TCP mapping checks for each target.
- Ship a [signed Linux installer, Docker images and static binaries](docs/guide/anchor-server.md) for amd64 and arm64. Keep server files separate from router kits. Add English and Chinese CGNAT guidance for agents.
- Let compatible planned upgrades within one boot hand off qualified unused ports without extending their lifetime. Upgrades from v1.0.1 and anchored targets start cold.
- Improve [compatibility check](docs/guide/fit.md) contrast, export the [field results](docs/results.md) and include third-party notices when building LuCI from linked dependencies.

- 新增实验性 [TCP 锚定](docs/zh/guide/cgnat.md)，默认关闭。LuCI 按目标提供连接状态、共享上限和 TCP 映射自检。
- [Linux 服务器](docs/zh/guide/anchor-server.md)可选签名安装脚本、容器镜像或独立静态程序，支持 amd64 和 arm64。路由器套件单独提供。同步新增中英文 CGNAT AI 资料包。
- 兼容版本在同次系统启动内计划升级时，可交接合格的未用库存，保留原有效期。从 v1.0.1 升级和启用锚定的目标都需重新预热。
- 修正[适用自检](docs/zh/guide/fit.md)主按钮对比度，提供[生产实测结果](docs/zh/results.md)，补齐使用软链接构建 LuCI 时的第三方许可声明。

## [1.0.1](docs/releases/v1.0.1.md)

- Reserve qualified ports for gaps near the front of the queue and bring a scheduled retest forward when several entries are about to expire.
- Start frequently used targets first. Allow up to 8 probes per second during warm-up, then 4 during maintenance. Display both limits in LuCI. [Algorithm](docs/development/algorithm.md)
- Select memory thresholds by visible RAM. Package four experimental ARM64 variants alongside x86_64. [Test coverage](docs/compatibility.md)

- 合格替补优先补齐队首空位，端口集中到期时可提前复测。
- 常用目标先启动。预热每秒最多 8 次，常规维护 4 次，面板分开展示。
- 按可见总内存调整保护阈值。在 x86_64 之外新增四种实验性 ARM64 套件。[算法](docs/zh/development/algorithm.md) · [验证范围](docs/zh/compatibility.md)

## [LuCI 1.0.0-r2](https://github.com/nxtrace/ECMPilot/releases/tag/luci-v1.0.0-r2) and handbook

- Add a [bilingual handbook](https://ecmpilot.nxtrace.org/en/), local planning tools, data downloads, an offline edition and independent documentation builds.
- Add English and Chinese guidance to both dashboards. The standalone x86_64 update requires both original packages at 1.0.0-r1. [Check your router](docs/start/preflight.md) and [verify the update](docs/download.md#panel-update). The original kit and its signatures are unchanged.

- 新增[双语手册](https://ecmpilot.nxtrace.org/zh/)、本地计算器、数据及离线下载。
- 两版面板提供双语帮助，独立更新要求核心和面板均已安装 `1.0.0-r1`。原套件与签名保留。[安装前检查](docs/zh/start/preflight.md) · [校验面板更新](docs/zh/download.md#panel-update)

## [1.0.0](docs/releases/v1.0.0.md)

- Select source ports for new IPv4 TCP connections on one or more existing WANs. Track real handshakes separately from discovery, retests and random controls.
- Add latency-band detection, percentile selection, bounded inventory, cooldown, ordinary fallback and load protection.
- Provide a standalone UCI service, optional DNS monitoring, local history and a LuCI package with two switchable dashboards.
- Ship signed x86_64 kits for OpenWrt and ImmortalWrt 24.10 and 25.12. See [compatibility](docs/compatibility.md) and [field measurements](docs/results.md).

首版提供多出口 IPv4 TCP 源端口优选、独立核心、双版 LuCI、负载保护、域名检查、历史查询和 x86_64 安装套件。[中文发行说明](docs/releases/v1.0.0.md#中文说明)
