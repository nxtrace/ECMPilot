# 隔离 NAT 端口区间

路由器选定出口后，ECMPilot 只处理匹配的新建 IPv4 TCP 连接。同一出口地址连接同一服务器和端口时，并发连接必须使用不同的源端口。分配和探测都要避开已有映射与预留端口。

## 预留现有映射

| 源端口范围 | 用途 | 排除项 |
| --- | --- | --- |
| 1024–60999 | 普通 NAT 和随机对照 | 每目标 `exclude_ports` |
| 61000–65535 | 优选和探索 | 全局 `exclude_preferred_ports` |

启用前检查端口转发、入站服务、回环和其他源 NAT 策略。出口转换优先级为 98。保留探测标记 `0x45434d50`，避免其他规则复用。回包、DNAT 和已建立的连接保持原映射。

## 安全核查冲突

运行 `nft list table ip ecmp_optimizer`，查看该目标的 `conflicts` 和 `fallback_empty`。同一连接查找 9 次均落空，后者增加 1 次。到服务端确认实际源端口，排除[上游改写](../troubleshooting/nat.md)。

库存充足却连续回退时，用 `nft -n list table ip ecmp_optimizer` 查看对应的 `ports_*` 映射。键是 0–511 的槽位编号，`type mark` 允许按十六进制显示，例如 `0x00000001` 表示槽位 1。旧规则中出现 `16777216` 等越界键时，保留 `nft -v` 输出和[退出前的错误](../troubleshooting/logs.md)。

发现冲突先停用受影响目标，核对排除项和剩余容量再启用。保留 Conntrack。停止整个进程会留下普通端口隔离，完整恢复需[撤销专表](../start/uninstall.md)。
