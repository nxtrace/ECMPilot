# TCP VPN 与远程访问

`远程客户端 → 当前出口线路 → VPN 网关:1194/TCP → 内部服务`

## 确认传输协议

从客户端核对 VPN 最外层连接使用 TCP，保留独立管理通道。仅看端口号无法判断协议。UDP 隧道内的 TCP 流量无法匹配。远程桌面直连时填写实际公网 TCP 网关。

![目标管理中的端点、模式和出口示例](../../assets/guide/zh/manage.png)

## 保留主会话

已有连接可能整天在线，先用库存下限 `32`、`auto` 和 `observe`。核对备用客户端经由同一出口，查看样本后再启用优选。

**注意：** 即使处于 `observe` 模式，ECMPilot 仍会将匹配的新连接源端口限制在普通端口区间。请确认 VPN 网关不依赖固定源端口放行策略。

[下载示例](../../../examples/vpn.uci) · 服务和目标均停用。替换保留地址及设备名后再启用。

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'remote'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.32'
	option port '1194'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
```

## 不断开管理连接完成验证

使用支持并发登录的测试配置或另一个账号。在当前出口线路检查新握手，再验证登录和业务访问。并发登录会挤掉原会话时，等下一次自然新建。

遇到认证或连接异常，停用测试目标并恢复原策略，保留管理连接。继续检查[地址转换](../troubleshooting/nat.md)。
