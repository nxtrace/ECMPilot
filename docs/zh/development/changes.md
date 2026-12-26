# 发布记录

## v1.5.0 · 运行版本、自动更新与快照版安装

- 新版与经典版 LuCI 顶部显示核心实际运行版本。状态过期后隐藏，维护管理单列已安装版本。
- 在「全局设置 > 维护管理」开启自动更新后，路由器每天凌晨 4 点时段检查并安装新版。默认关闭。只更新已装组件，按官网正式版清单核对公钥和安装脚本，再验证签名。
- 在线和离线安装脚本新增 SNAPSHOT 实验性支持。按包管理命令和数据库选择 apk 或 opkg。

## v1.4.0 · 在用连接与空位补充

- 在目标的**实时状态**和**端口库存**中查看已建立连接，核对发起地址、原始端口和出口端口。新版和经典版都可区分优选与普通，按任一端口查找，点击优选端口查看历史。
- 显示本条连接的握手 RTT 和时间。重传或未捕获时不填实测值，同端口历史单独标注。客户端地址不写入状态快照和历史。
- 新连接最多跳过 8 个空位。新增「跳空命中」和「连续可用」，分别统计补救成功的连接数和首个空位之前可发放的端口数。
- 提前 10 分钟检查接下来的 16 个位置。候选不足时可先复测已就绪的端口，再按缺口小批量探索。沿用原探测速率上限和 125 秒冷却时间。

## v1.3.0 · 高性能模式

- 可在[全局设置](../reference/global.md#high-performance)启用高性能模式，将常规探测从每秒 4 次、并发 4 提至每秒 8 次、并发 8。升级后默认沿用原上限。
- 高性能模式下，插件 CPU 或单核软中断连续 3 次达到暂停阈值才会暂停，连续正常 30 秒恢复一级。[整机、内存和连接跟踪保护](../advanced/resources.md)仍即时生效。
- 面板区分软中断与整机负载。保护上限与当前正常上限相同时，不再显示降速。
- 修正 [TCP Fast Open 应答匹配](https://github.com/nxtrace/ECMPilot/pull/3)，支持确认 SYN 携带的数据。相应的重置包计为拒绝连接。

## v1.2.1 · 中位收益与握手异常

- [收益分析](../luci/benefits.md)增加同期配对的中位收益，保留均值收益，支持连接加权和目标等权。
- 按目标查看[业务握手异常](../luci/details.md)，对比[同一端口](../luci/ports.md)的复测和实际握手，区分观测重传与疑似重传。
- 面板写入前核对运行中的核心版本。核心和 LuCI 请一并升级。优选策略与转发规则保持不变。

## v1.2.0 · 安装与首次配置

- [路由器安装](../install.md)支持验签后预检、仅核心或整套安装、原位升级和保留配置卸载。
- [下载中心](../download.md)提供安装脚本、AI 辅助和手动安装三种入口。[AI 安装资料包](https://ecmpilot.nxtrace.org/zh/ai/install.txt)包含验签、回退与首条连接验证。
- [配置向导](../start/first-target.md#guided-setup)分两次确认观察和优选。提交前复核出口，分别显示探测与业务收益。

## v1.1.0 · 实验性锚定

[CGNAT 端口锚定](../guide/cgnat.md)默认关闭，逐目标启用。新增[独立 Linux 服务端](../guide/anchor-server.md)及双端点手动自检。[计划内库存交接](../reference/cli.md#pool-handoff)仅适用于支持同一格式的普通目标。从 v1.0.1 首次升级仍需重新预热。可用文件以[下载中心](../download.md)为准。

## v1.0.1 · x86_64 和实验性 ARM64

核心与面板均为 `1.0.1-r1`。常用目标优先预热，全局每秒最多探测 8 次，常规维护回到 4 次。合格替补优先补齐队首空位，端口集中到期时可提前复测。保留普通回退和 125 秒冷却。

核心按 `MemTotal` 选择内存档位，以 `MemAvailable` 判断当前压力。256、384、512 和 1024 MiB 均在 x86_64 虚拟机验证。四种 ARM64 架构仅经 QEMU 验证。两版面板均包含双语帮助，分开展示预热与常规上限。

[下载](../download.md) · [发行说明与签名](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1) · [兼容性](../compatibility.md) · [升级与回退](../start/upgrade.md#full-upgrade)

## LuCI 1.0.0-r2 · x86_64

已安装核心与面板 `1.0.0-r1` 的设备可单独更新 LuCI。新版与经典版均增加中英文帮助、首次配置和参数说明。核心、选路和目标配置保持不变。更新时 `rpcd` 会重载，请先保存草稿并保留独立管理连接。

[下载与签名](../download.md#panel-update) · [更新与回退](../start/upgrade.md) · [正式发布](https://github.com/nxtrace/ECMPilot/releases/tag/luci-v1.0.0-r2) · [对应源码](https://github.com/nxtrace/ECMPilot/releases/download/luci-v1.0.0-r2/ECMPilot-LuCI-v1.0.0-r2-source.tar.gz)

## v1.0.0 · x86_64

首个公开套件含 TCP 优选服务和两版 LuCI 界面，适用于 OpenWrt 与 ImmortalWrt，提供验签安装、普通回退和逐目标历史。原始双包版本均为 `1.0.0-r1`。

[发布与签名](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0) · [源码包](https://github.com/nxtrace/ECMPilot/releases/download/v1.0.0/ECMPilot-v1.0.0-source.tar.gz) · [兼容范围](../compatibility.md) · [回退](../start/upgrade.md)

## 手册和面板

双语手册与软件分开更新。[离线手册](../download.md#其他下载) · [仓库更新记录](../../../CHANGELOG.md)
