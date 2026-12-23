# 数据库连接池与 RPC

`应用进程 → 当前出口线路 → 已认证 TCP 网关:443 → 私网服务`

## 先数物理连接

一个连接池可能用一次握手完成数千次查询。按每分钟连到网关的新建 TCP 连接数估算库存。数据库继续留在私网。网关会将短连接记为异常登录或触发封禁时，停用该目标。

![服务负载和连接跟踪占用示例](../../assets/guide/zh/monitoring.png)

## 选择初始库存

小型连接池可从默认停用的[单 WAN 模板](../../../examples/single-wan.uci)开始。填入网关地址和出口设备，将库存下限设为 `32`，地址策略设为 **固定 IP**（`fixed`），筛选策略设为 **自动**（`auto`），并在 LuCI 中启用 **观察**（`observe`）模式。保留原重试和连接池策略。

```uci
config target 'rpc_gateway'
    option enabled '0'
    option wan 'wan'
    option device 'pppoe-wan'
    option address '192.0.2.44'
    option port '443'
    option mode 'observe'
    option stock '32'
    option strategy 'auto'
    option dns 'fixed'
```

<a id="核对一次真实新建"></a>

## 验证新连接

[切换优选](../start/first-target.md)后，用独立客户端新建一条 TCP 连接。核对 `issued` 和服务端接入数。分别记录握手、TLS、认证和首次读取耗时。增加 HTTP/2 流或借用池中空闲连接不会触发新的端口分配。

握手收益较小时可切回观察。要停止探测则停用目标。只关闭测试客户端，核对原连接池仍能服务。
