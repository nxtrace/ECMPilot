# UCI 配置

[English](../configuration.md) · [首次优选](install.md#首次优选) · [工作原理](design.md)

配置位于 `/etc/config/ecmp_optimizer`。保留一个 `config service 'main'`，每组出口设备、目标 IPv4 和 TCP 端口对应一个具名 `config target`。段名和逻辑接口名使用 1–32 个英文字母、数字或下划线。保持目标标识稳定，同一设备上的地址与端口组合不能重复。

## 下载示例

示例中的服务和目标均停用。已有配置只合并所需目标段，保留原来的服务段。预览前替换地址、端口、线路、设备和排除项。LuCI 拒绝文档保留地址、私网地址和 Fake IP。

- [单 WAN](../../examples/single-wan.uci)
- [多 WAN](../../examples/multi-wan.uci)
- [代理](../../examples/proxy.uci)
- [VPN](../../examples/vpn.uci)
- [多目标](../../examples/multi-target.uci)
- [高并发](../../examples/high-concurrency.uci)
- [动态 DNS](../../examples/dynamic-dns.uci)

## 全局设置

| 参数 | 初始值 | 说明 |
| --- | --- | --- |
| `enabled` | `0` | 设为 `1` 后重载启动。开机启动还需启用 init 脚本。 |
| `high_performance` | `0` | `1` 启用[高性能模式](reference/global.md#high-performance)，常规探测每秒最多 8 次、并发 8。 |
| `mode` | `live` | 目标未单独指定时继承。首次可选 `observe`。 |
| `stock` | `32` | 每个目标的库存下限，可选 32、64、128。 |
| `exclude_preferred_ports` | 空 | 全局排除 61000–65535 内的端口，例如 `62000-62009,64500`。至少留出 96 个，且满足所有目标最高下限。 |
| `resolver` | `127.0.0.1:53` | 通过 UCI 设置可信 IPv4 解析器，使用 TCP 53，须返回真实 A 记录。 |
| `dns_interval` | `30` | DNS 检查间隔，可选 15、30、60 分钟。与探测周期独立。 |

### 兼容已有站点

可选文件 `/etc/luci-ecmp-optimizer/sites.json` 由管理员维护，安装包不会创建或改写该文件。

```json
{
  "resolver": "127.0.0.1:53",
  "targets": {
    "gateway": {
      "wan": "wan",
      "address": "192.0.2.20",
      "port": 443,
      "domain": "gateway.example.org",
      "dns": "fixed"
    }
  }
}
```

解析器按主配置 `resolver`、站点文件 `resolver`、本地 `127.0.0.1:53` 的顺序选择。已有目标的段名、WAN、地址、端口须同时匹配，且 UCI 未填写 `domain` 和 `dns`，才能从文件补入域名。文件只能指定 `fixed`，其余带域名的条目按 `notify` 处理。文件不能创建或开启目标，也不能启用自动改址。面板修改地址、端口或 WAN 时会把当前域名和 DNS 策略写入 UCI。

## 目标设置

| 参数 | 初始值 | 说明 |
| --- | --- | --- |
| `enabled` | `1` | `0` 停用并保留配置。 |
| `wan` | 必填 | OpenWrt 逻辑接口名，例如 `wan`。 |
| `device` | 必填 | 实际三层出口设备，例如 `pppoe-wan`，最长 15 字节。可用 `ubus call network.interface.wan status` 核对。 |
| `address` | 必填 | 公网单播 IPv4。选用变更提醒或自动更新且只有一个有效解析结果时，面板可在预览时补全空地址。 |
| `port` | UCI 必填 | 目标 TCP 端口 1–65535。编辑器预填 443。 |
| `mode` | 继承 | `observe`、`pilot`、`live`，详见下文。 |
| `stock` | 继承 | 用 32、64、128 单独指定下限。 |
| `strategy` | `auto` | 自动识别延迟分档。分档不明显时按百分位筛选。选择 `percentile` 始终按百分位筛选并独立复测新候选。 |
| `exclude_ports` | 空 | 普通 NAT 和随机对照排除的源端口，范围 1024–60999。升序且不重叠，例如 `8080,9000-9010`。为并发连接留足空间。 |
| `domain` | 空 | 可选域名，至少两段，使用 ASCII 或国际化域名的 A 标签。 |
| `dns` | 无域名 `fixed`，有域名 `notify` | 固定、提醒或明确选择 `auto` 自动更新。手改 UCI 时建议写明。 |
| `label`、`region`、`note` | 空 | 名称、地区、备注，分别最多 64、32、256 字，不可换行。 |
| `tags` | `[]` | 单个 UCI 字符串内存放 JSON 数组，例如 `'["api","west"]'`。最多 16 项，每项 1–24 字。 |
| `pilot_source` | 空 | UCI 高级项。受控验证额外允许的来源 IPv4。 |
| `validation_batches` | 不设置 | UCI 高级项，仅接受 `2`，删除该项关闭限次实验。 |

## 模式

- **观察 observe** 持续探测，匹配的新连接使用普通区间 NAT。此模式也会改变匹配流量的源端口分配。
- **受控验证 pilot** 仅当前 WAN 地址及可选的 `pilot_source`，且原始源端口为 40171–40174 时参与优选。其他匹配连接使用普通区间 NAT。测试时保留这些端口给受控客户端。
- **优选 live** 所有匹配的新连接均可参与。出口由原路由选择，收益较低也会保持启用。

设置 `validation_batches=2` 后，每次初始化运行两批[定时复测](evaluation/stability.md)。实验与常规探测共享额度，实验端口不进入业务库存。查看状态中的 `study`，完成后移除该选项。

## 域名与保存

`fixed` 固定地址，`notify` 仅提示变化。`auto` 要求两次解析结果唯一、合规且相同，间隔至少一个检查周期。失败、多地址、保留地址和目标冲突均保留原地址。目标身份或解析器变化后，旧结果失效。启用自动更新前单独核对外部选路规则能否跟随地址变化。

LuCI 按预览时的配置版本提交更改。出现并行改动、UCI 暂存项或版本不匹配时，先刷新并处理冲突。面板最多保留 10 个旧版本。手工修改 UCI 前另行备份。

```sh
uci changes ecmp_optimizer
uci commit ecmp_optimizer
/etc/init.d/ecmp-optimizer reload
```

启用后按[命令行配置](install.md#命令行配置)确认服务已启动。

手写配置请明确填写 `main.stock` 和每个目标的 `port`。DHCP 或静态地址改为 PPPoE 时重新核对设备名。[排障及撤销规则](install.md#故障排查)

[CGNAT 优化](guide/cgnat.md)为实验功能，默认关闭。先核对 TCP 映射，再决定是否为该目标开启。
