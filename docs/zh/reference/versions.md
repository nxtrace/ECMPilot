# 版本与 JSON 结构

[稳定版](../index.md) · [旧版帮助](https://github.com/nxtrace/ECMPilot/blob/v1.0.1/docs/zh/reference/versions.md) (v1.0.1) · [开发入口](https://github.com/nxtrace/ECMPilot/blob/main/docs/zh/reference/versions.md) (main)

先核对已安装的核心与 LuCI 版本，再使用对应功能。

## 已发布版本

| 用途 | 核心 | LuCI | 面板 API |
| --- | --- | --- | --- |
| [完整套件 v1.6.0](../download.md) · 自动更新保护 | `1.6.0-r1` | `1.6.0-r1`，双语 | 1 |
| [完整套件 v1.5.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.1) · 端口分配与自动恢复 | `1.5.1-r1` | `1.5.1-r1`，双语 | 1 |
| [完整套件 v1.5.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.0) · 运行版本、自动更新与 SNAPSHOT 安装 | `1.5.0-r1` | `1.5.0-r1`，双语 | 1 |
| [完整套件 v1.4.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.4.0) · 在用连接与空位补充 | `1.4.0-r1` | `1.4.0-r1`，双语 | 1 |
| [完整套件 v1.3.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.3.0) · 高性能模式 | `1.3.0-r1` | `1.3.0-r1`，双语 | 1 |
| [完整套件 v1.2.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.1) · 中位收益与握手异常 | `1.2.1-r1` | `1.2.1-r1`，双语 | 1 |
| [完整套件 v1.2.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.0) · 安装脚本与配置向导 | `1.2.0-r1` | `1.2.0-r1`，双语 | 1 |
| [完整套件 v1.1.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.1.0) · 可选锚定 | `1.1.0-r1` | `1.1.0-r1`，双语 | 1 |
| [完整套件 v1.0.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1) | `1.0.1-r1` | `1.0.1-r1`，双语 | 1 |
| [初版 v1.0.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0) | `1.0.0-r1` | `1.0.0-r1`，中文 | 1 |
| [双语面板更新](../download.md#panel-update) | 保留 `1.0.0-r1` | `1.0.0-r1` 升至 `1.0.0-r2` | 1 |

独立更新要求已安装原版双包。编辑前核对[快照](cli.md)中的 `compatible`。API 编号相同也需检查包版本。

## 结构文件

以下 JSON Schema 2020-12 说明管理接口的规范化数据。构建时对照 Go 定义核对字段名和数据类型。原始备份与 UCI 文本使用其他格式。

- [config.schema.json](https://ecmpilot.nxtrace.org/schemas/config.schema.json) 对应 `config`，包含 `main` 和 `targets`。服务对象开放 `enabled`、`stock`、`exclude_preferred_ports` 和 `dns_interval`。v1.1.0 另有 `anchor_limit`、`anchor_wan_limit`。v1.3.0 增加可选布尔值 `high_performance`，省略时为 `false`。
- [targets.schema.json](https://ecmpilot.nxtrace.org/schemas/targets.schema.json) 对应 `config.targets` 数组。目标的 `stock` 为 0 表示继承全局下限。未设置 `anchor_enabled` 时保持关闭。LuCI 批量文本导入另有格式。
- [versions.schema.json](https://ecmpilot.nxtrace.org/schemas/versions.schema.json) 对应 `versions` 响应。`rows` 最多 10 条，含 `id`、Unix 秒时间戳 `at` 及目标数 `count`。不含私有配置正文。

## 仍需路由器校验的项目

地址是否可用、区间顺序和容量、当前设备、重复目标及配置版本由路由器核对。预览返回的规范化结果可能与原输入不同。解析器等 UCI 专用项见[服务参数](global.md)与[目标参数](target.md)。完整版本和凭证只保存在可信环境。
