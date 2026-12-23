# 从这里开始

先选一个允许周期性短连接探测、经常新建 TCP 连接的服务。填入**远端公网 IPv4、远端 TCP 端口和流量实际经过的出口设备**。使用代理时，填服务器监听端口，本机代理端口无需填写。

本地 WAN 无需独立公网地址。OpenWrt 须能控制出站 TCP 源端口。重连时远端看到的公网地址和端口稳定，就先用普通优选。

<!-- interactive -->

## 完成第一次优选

先用[单 WAN](../practice/single-wan.md) 和一个目标验证。观察模式会主动探测并隔离两段源端口，开启观察前就需要检查现有 NAT 规则。

1. 完成[安装前检查](preflight.md)，[选择业务和出口](prepare.md)。
2. [安装签名套件](../install.md)，新装默认停用。
3. 用[配置向导](first-target.md#guided-setup)添加首个目标。先确认观察，核对探测结果，再单独确认优选。
4. 等待可用库存，[另建一条 TCP 连接](verify.md)。先确认是否命中，再将业务握手延迟与同期随机探测对比。

## 按任务查找

| 常见任务 | 推荐阅读 |
| --- | --- |
| 判断是否适用 | [适用自检](../guide/fit.md) · [路径模拟](../design.md) |
| 共享公网、光猫路由或多层 NAT 下映射变化 | [CGNAT 优化](../guide/cgnat.md) · v1.1.0 起提供的实验性 TCP 锚定默认关闭，须逐目标手动开启。 |
| 保持既有分流 | [多 WAN 与爱快](../practice/multi-wan.md) |
| 查找无可用端口的原因 | [库存不足](../troubleshooting/inventory.md) · [没有命中](../troubleshooting/hits.md) |
| 估算增加目标的代价 | [本地计算器](../evaluation/calculators.md) |
| 核实优选效果 | [实测数据](../results.md) · [统计方法与数据](../evaluation/metrics.md) |
| 已装原版双包 | [仅更新 LuCI](upgrade.md#panel-update) |
| 恢复原状 | [版本回退](upgrade.md) · [撤销与卸载](uninstall.md) |
| 参与开发 | [架构](../development/architecture.md) · [构建](../build.md) · [AI 资料包](../development/ai.md) |

一条长时间保持连接的隧道，只有建立时能使用一次优选。ECMPilot 不会迁移已建立的连接。
