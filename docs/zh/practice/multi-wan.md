# 多 WAN 与爱快分流

两组设备访问同一网关，原有策略已将它们分到不同出口。爱快中的线路名称和 OpenWrt 的设备名可能不同。先在 OpenWrt 识别真实出口，再启用探测。

## 分别建库

- `设备组 A → 爱快分流 → OpenWrt wan / pppoe-wan → 网关:443`
- `设备组 B → 爱快分流 → OpenWrt uplink / eth2 → 网关:443`

确认业务经过安装 ECMPilot 的路由器，两个出口均有 IPv4 地址。若上级网关再次执行源 NAT，实际源端口可能改变。业务走错出口时，先检查原分流规则。

```sh
ubus call network.interface.wan status
ubus call network.interface.uplink status
```

![按逻辑出口分组的目标列表及各自运行方式](../../assets/guide/zh/manage.png)

## 按实际匹配关系配置

每个（出口设备、服务器 IPv4、TCP 端口）组合需单独创建一个目标。只优化一条线路时，保留对应目标即可。

较忙的一组用 `64` 个库存下限和 `auto`。另一组用 `32` 和 `percentile`，即使分档也要求独立复测。示例在全局预留 `62000-62009` 和 `64500`，第一组另在普通端口区间预留 `8080` 和 `9000-9010`。实际使用时按已有映射替换。

[下载示例](../../../examples/multi-wan.uci) · 服务和目标均停用。替换保留地址及设备名后再启用。

```uci
# Both targets are disabled. Existing routing policy chooses the uplink.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'
	option exclude_preferred_ports '62000-62009,64500'

config target 'api_primary'
	option enabled '0'
	option label 'API primary'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.20'
	option port '443'
	option domain 'api.example.org'
	option dns 'notify'
	option mode 'observe'
	option strategy 'auto'
	option stock '64'
	option exclude_ports '8080,9000-9010'
	option tags '["api","primary"]'

config target 'api_secondary'
	option enabled '0'
	option label 'API secondary'
	option wan 'uplink'
	option device 'eth2'
	option address '192.0.2.20'
	option port '443'
	option dns 'fixed'
	option mode 'observe'
	option strategy 'percentile'
	option stock '32'
```

## 分出口验证

1. 启用服务，将目标设为 **观察**（`observe`）模式。
2. 确认出口、有效样本和冷却状态后，切换到 `live` 模式。
3. 从对应设备组另建外层 TCP 连接，[对比两组前后计数](../start/verify.md)。

预期结果：其他业务空闲时，仅预期出口的计数增加。

两个逻辑 WAN 指向同一设备时，这对配置无法唯一匹配。先保持停用，核清实际出口。公网地址突变后也要等待重新测量。

## 恢复单组业务

只还原这一组的模式，或停用该目标以结束探测。预览差异并应用，核对另一组的状态和原有连接。保留外部分流、预留端口及现有 NAT 规则。
