# 单 WAN 的固定网关

办公室每天多次连接同一台 TLS 网关。网关使用固定公网 IPv4，允许短时 TCP 握手，服务端能查看接入源端口。先在这里验证路由器测过的端口能否用于下游设备。

## 核对实际出口

`客户端 → OpenWrt → wan（pppoe-wan）→ 网关:443`

保留独立管理连接，在路由器上读取当前设备和 IPv4。

```sh
ubus call network.interface.wan status
```

`wan` 填逻辑接口名，`device` 填返回的 `l3_device`。服务端应看到预期出口地址。上级网关会不规则改写源端口时，先[核查 NAT](../troubleshooting/nat.md)。

![新增目标，适用于 LuCI 1.0.0-r2](../../assets/guide/zh/first-target.png)

## 先启用观察

按[首个目标](../start/first-target.md)配置，或参考下方片段。新连接较少时，将库存下限设为 `32`，地址策略设为 `fixed`（固定 IP），筛选策略设为 `auto`。预览后只启用服务和这个目标，模式设为 `observe`。观察期间仍会探测，并将匹配的新连接限制在普通端口区间。

[下载示例](../../../examples/single-wan.uci) · 服务和目标均停用。替换保留地址及设备名后再启用。

```uci
# Documentation address only. Replace address, wan and device before enabling.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option resolver '127.0.0.1:53'
	option dns_interval '30'

config target 'gateway'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.20'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
```

## 验证一次独立握手

1. 有效探索样本应持续增加。等候 125 秒冷却和必要的复测。观察时可用库存仍可能为零。
2. 只将目标改为 `live` 并应用。等待可用库存出现，用 `ubus call ecmp-optimizer status` 记录 `issued`、`fallback_empty` 和 `fallback_inactive`。
3. 保留原会话，另建一条独立 TCP 连接，核对服务端新增接入。没有并发新建时，`issued` 增加 1 且两项回退不变，说明已成功分配一个优选端口。
4. 统计完成后，[比较优选业务与同期随机对照的 RTT](../start/verify.md)。一条新连接可以验证端口分配，持续收益要看多个时段。

![示例概览中的优选命中、普通回退和可用库存](../../assets/guide/zh/hits.png)

## 恢复

切回 `observe` 可暂停优选。停用目标并应用可停止探测，确认目标已从运行列表移除。已有连接保留。需要完整撤销时，再[停止核心并撤销专表](../start/uninstall.md)。
