# TCP 代理隧道

`应用 → 本地代理:1080 → OpenWrt → 远端网关:8443`

## 找到外层连接

隧道运行时，检查 OpenWrt 看到的远端 IPv4 和 TCP 端口。应用连接的是本地代理端口，ECMPilot 匹配的是远端网关。CDN、链式代理和负载均衡可能改变实际地址。先检查网关的短连接限制和告警规则。

![模拟网关地址、端口和当前出口线路](../../assets/guide/zh/details.png)

## 从小库存开始

多个内层请求可能复用一条外层连接，先用 32。固定 IPv4 选 `fixed`，筛选用 `auto`，兼容连续 RTT 分布。只对实际对端启用观察，查看探测后再[切换优选](../start/first-target.md)。

[下载示例](../../../examples/proxy.uci) · 服务和目标均停用。替换保留地址及设备名后再启用。

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'tunnel'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.31'
	option port '8443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
```

## 验证与恢复

保留原隧道，另开一个客户端进程建立独立隧道。新开网页或发送 WebSocket Ping 可能复用已有连接。检查服务端新增接入并[验证端口分配](../start/verify.md)。分别比较握手时延和应用层往返时延。

公网端口被改写后仍可能稳定。重连时映射变化，先[核对 TCP 映射](../troubleshooting/nat.md)。无法稳定复用或对端连接压力过大时，停用该目标。只关闭临时客户端，保留原代理、路由和会话。
