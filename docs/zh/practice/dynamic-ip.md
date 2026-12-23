# 网关地址动态变化

`客户端 → 当前出口线路 → gateway.example.org → 唯一公网 A 记录`

## 分清哪一端在变化

出口公网 IPv4 变化会让旧库存失效。网关 A 记录变化则需要更新服务器地址。使用可信的 TCP 解析器，确认域名只返回一个真实公网 IPv4。轮换地址的 CDN 和 Fake IP 不适用。

![解析核对页显示已保存地址和新发现的地址](../../assets/guide/zh/dns.png)

## 默认先提醒

选择 `notify`，默认每 30 分钟检查一次。收到提醒后，旧地址仍保留。核对新地址及分流规则。重新学习时可先将库存下限设为 32。

[下载示例](../../../examples/dynamic-dns.uci) · 服务和目标均停用。启用前替换域名、地址和设备名。

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'dynamic'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.60'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'notify'
	option domain 'gateway.example.org'
```

## 跟进地址变化

1. 核实新地址与原分流策略是否匹配。
2. 若旧地址已被重新分配，请立即停用目标。
3. 预览并应用新地址，检查更新后的探测结果。
4. 另建一条 TCP 连接验证效果。已有连接保留原映射。

仅当网关归属稳定、外部路由能同步跟随时，选择 `auto`。两次解析须至少相隔一个检查周期，都返回相同且唯一的有效地址。失败、多地址或冲突时保留原地址。

## 恢复

归属不明确时先停用目标。确认后以 `fixed` 恢复可信地址，核对出口后重新启用。旧版本中已被重新分配的 IP 不可直接恢复。
