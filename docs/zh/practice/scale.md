# 多目标与突发新建

`多组客户端 → 同一出口线路 → 多个独立 TCP 网关`

## 共享探测预算

下方 3 个观察目标各探索 96 次。按默认常规最短间隔 252 ms 计算，287 个间隔至少耗时 72.324 秒（未计入错峰、冷却和独立复测）。优选目标首次预热可提速：相邻目标至少间隔 15 秒，全局启动间隔至少 126 ms。库存下限先设为 `32`，再根据需求调整。

![示例概览对比多个目标的可用库存和回退](../../assets/guide/zh/overview.png)

[下载示例](../../../examples/multi-target.uci) · 服务和目标均停用。替换保留地址及设备名后再启用。

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'gateway_a'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.40'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'

config target 'gateway_b'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.41'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'

config target 'gateway_c'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.42'
	option port '8443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
```

## 只调整繁忙目标

每分钟新建 12 条，125 秒无法补充，另有 8 条突发，预留 20% 余量，通过[库存计算器](../evaluation/calculators.md#inventory)估算需 40 个可用端口。该目标可先将库存下限设为 `64`。同步重连仍可能耗尽 `128` 档。第二份文件是独立示例，已有服务段时仅合并目标段。

[下载示例](../../../examples/high-concurrency.uci) · 服务和目标均停用。替换保留地址及设备名后再启用。

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'busy_rpc'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.50'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
	option stock '64'
```

## 验证与恢复

逐个启用目标。在业务高峰比较 `fallback_empty`、`issued` 的增量和 `available` 的最低值。检查端口占用、冷却、进行中的探测和保护状态。用 `contiguous` 核对游标前方的连续库存。观察 `recovered` 增量，区分跳空命中和 9 次查询均落空的连接。

探测工作量增加但覆盖没有改善时，降低该目标的下限或停用最近新增的目标。核实旧目标和既有会话。保留全局速率与资源保护。
