# 命令与接口

按 v1.5.0 和面板 API 1 说明。快照包含端点和配置元数据，命令输出仅在本地查看。`probe_warmup` 和 `probe_limit` 分别表示预热状态与当前上限。在 `system` 中，将 `AvailableKiB` 与 `MemoryWarnKiB`、`MemoryStopKiB` 对照。按 `MemTotalKiB` 选档。`system.HighPerformance` 表示生效中的模式。`probe_warmup` 为 `false` 且未降速时，启用模式的 `probe_limit` 为 8，停用时为 4。

## 读取当前状态

```sh
/etc/init.d/ecmp-optimizer status
uci changes ecmp_optimizer
ubus call ecmp-optimizer status
ubus call ecmp-optimizer history '{"kind":"target","limit":8}'
ubus call luci.ecmp_optimizer snapshot
```

最后一条命令需要安装面板。核心 `status` 无参数，快照缺失或超过 10 秒未更新时返回 `offline`。刚启动时对象可能尚未出现，按[运行状态检查](../install.md#命令行配置)等待。

核心 `history` 的 `kind` 默认 `target`，也可用 `resource`、`daily`、`event`。可选 `target` 名称和不含边界的 `before` 时间戳，单位为 Unix 秒。`offset` 从 0 开始。`limit` 默认 32，范围 1–128。保持筛选条件，以 `next` 作为下一页偏移。

v1.2.1 起，核心状态中的 `package_version` 表示运行中的版本。核心与面板均更新后，确认该字段为 `1.5.0-r1` 且面板快照显示 `compatible: true`。旧进程尚在运行时，面板会拦截写入。

面板快照的 `core` 是已装版本，`running_version` 仅在运行状态有效时返回。`auto_update` 表示[自动更新](../start/upgrade.md#auto-update)是否开启。

## 控制服务

在 `/etc/init.d/ecmp-optimizer` 后接一个动作，无需附加参数。

| 动作 | 效果 |
| --- | --- |
| `status`、`enabled` | 分别检查运行状态与开机启动状态。 |
| `enable`、`disable` | 开启或关闭开机启动。 |
| `start`、`stop` | UCI 开启时启动，或停止进程。停止后可能保留隔离。 |
| `reload` | 重读 UCI。已停用则停止，否则通知运行中的核心或按需启动。 |
| `restart` | 重建库存。预热时新连接可能使用普通端口。 |
| `withdraw` | 仅在停服后撤销专表，见[卸载](../start/uninstall.md)。 |

服务以无参数方式启动 `/usr/sbin/ecmp-optimizer`。除下述计划升级命令外，位置参数支持 `withdraw`、`legacy-target`（兼容旧目标历史流）和 `panel`（标准输入中的内部 JSON）。后者按需接收 `kind`、`target`、`wan`、`from`、`to`、`port`、`action`。类型包括 `version`、`resource`、`target`、`daily`、`event`、`ports`、`connections`、`timeline`、`command`。变更通过 LuCI 操作以保留预览和权限检查。

<a id="pool-handoff"></a>

## 升级时交接库存（v1.1.0 起）

**v1.0.1 未包含此功能。** 新旧核心须支持同一交接格式。从不支持交接的旧版首次升级、普通停启和重启都要重新预热。安装器不会自动请求交接。

先[验证发布签名和软件包](../start/upgrade.md#full-upgrade)。将 `NEXT_BINARY_SHA256` 设为**新核心可执行文件**的 SHA-256 摘要，用 64 位小写十六进制表示。替换前用当前核心执行以下命令。

```sh
/usr/sbin/ecmp-optimizer prepare-upgrade "$NEXT_BINARY_SHA256"
```

运行中的核心须在 15 秒内收到 `SIGTERM`。保留插件专表，不重启设备。自库存冻结起，新核心须在 45 秒内接收一次性快照。

仅未开启锚定的 `live` 目标可复用合格端口，出口、端点、策略及内核状态均须匹配。锚定目标始终重新预热。`restored` 为启动时恢复的端口数，`available` 为当前可用量。预热期间新连接可走普通端口。

## 面板读取接口

`luci.ecmp_optimizer` 的 `data` 为字符串，内容是一个 JSON 对象，上限 256 KiB。省略时默认 `{}`。以下查看最近一天，最多 8 条。

```sh
ubus call luci.ecmp_optimizer history '{"data":"{\"kind\":\"target\",\"limit\":8}"}'
```

- `snapshot` 返回兼容性、配置和当前状态。`history` 的 `kind` 需指定为 `resource`、`target`、`daily`、`event` 或 `handshakes`。仅目标历史接受 `bins: true`。
- `distribution` 和 `decay` 汇总目标数据。`ports` 和 `timeline` 要求有效 `target`。仅时间线接受指定 `port`，范围 61000–65535。
- `connections` 仅接受目标名 `target`。返回最多 512 条在用连接，`source` 是发起地址及端口，`port` 是出口端口。`at` 与 `rtt` 是本次握手时间和毫秒数。重传标记为 `retransmit`。`previousAt` 和 `previous` 仅为同端口历史参考。
- 可按需传入 `target` 或 `wan` 名称进行筛选（资源数据仅按全局统计，忽略该筛选）。`from` 含起点，`to` 不含终点，均为 Unix 秒。默认取路由器当前时间加 1 秒前的 86400 秒。跨度最多 91 天，结束时间最多超前 86400 秒。
- `step` 为 0–86400 秒，资源和目标最低分别为 60 和 900。其他视图忽略。`offset` 为 0–2000000。`limit` 默认 128，最多 512。

目标历史中，`Typical` 保存同期中位数配对结果。`Optimized.Slow` 仅在分布完整时提供。缺失字段不能按零计算。

`handshakes` 仅适用于面板的只读 `history`。需指定当前目标名，且核心运行中、版本匹配。仅传 `target`、`from`、`to` 和 `limit` 作为筛选参数。默认最近 24 小时，起点在近 7 天内，跨度最多 86401 秒，最多返回 50 条异常。下例依次查询在用连接和异常握手。将 `demo` 替换为目标段名。

```sh
ubus call luci.ecmp_optimizer connections '{"data":"{\"target\":\"demo\"}"}'
ubus call luci.ecmp_optimizer history '{"data":"{\"kind\":\"handshakes\",\"target\":\"demo\",\"limit\":8}"}'
```

## 管理权限接口

| 方法 | 输入与效果 |
| --- | --- |
| `versions` | 无参数。返回最多 10 份历史版本。 |
| `restore` | `revision` 和 `id`。返回待预览草稿。 |
| `resolve` | `domain`。发起 DNS 查询。 |
| `preview` | `revision` 和 `config`。返回规范化配置、差异与凭证。 |
| `apply` | 同一 `revision`、规范化的 `config`、有效期 600 秒的 `token` 和 `confirm: true`。变更后重新预览。 |
| `command` | 当前配置的 `revision`、`confirm: true` 和 `action`。`updates_on`、`updates_off` 分别开启和关闭自动更新，核心停用时也可执行。`restart`、`clear` 作用于全局，`clear` 会永久清除所有本机历史记录且不可恢复。`relearn` 要求 `target`。`recheck` 要求 `target`，可选 `port` 为 61000–65535。 |

凭证不可分享。发生冲突后先处理未提交的 UCI 变更，核对[版本兼容性](versions.md)，勿重放写入请求。

v1.5.0 的首次配置向导在 `preview` 和 `apply` 中传入相同的 `setup_ipv4`。两次均核对该线路在线，设备和出口 IPv4 与预览一致。普通编辑不传此字段，仍可停用离线目标。

v1.1.0 支持手动 `anchor_check`，同样需要 `revision`、`confirm: true`、`target`，省略 `port`。使用前先配置两个回显端点并启用该目标的锚定。请求通过后查阅 `anchor.check`，详见 [TCP 自检](../guide/cgnat.md#tcp-check)。
