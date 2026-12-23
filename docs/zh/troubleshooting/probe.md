# 探测没有有效样本

先检查服务器地址和 TCP 端口，再区分未发起探测、连接被拒绝和连接成功但延迟样本无效三种情况。

## 本地核对

```sh
ubus call ecmp-optimizer status
ubus call network.interface.wan status
```

1. 将 `wan` 换成实际逻辑接口。核实目标已启用、`device` 正确、有 IPv4 且服务运行。重载后短时间对象缺失可先[等待启动](../install.md)。
2. 没有尝试时查看 `guard`、`pause`、`pending` 和 `retry_after`。连续失败会让单目标延后 15 分钟。多个目标共享调度。
3. 尝试增加而有效样本不增时，分别检查超时、绑定失败和重传。检查服务器监听端口和来源限制。TLS 或登录失败需单独排查。

## 恢复与确认

服务器拒绝短连接时，先停用该目标。修正地址和端口后，先确认有效样本增加，再看[库存](inventory.md)。保留原限速。
