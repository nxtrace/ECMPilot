# 三条出口的回退和慢握手

[English](../../practice/production.md) · [完整实测](../results.md) · [多 WAN 选线](multi-wan.md)

24 小时内，430 次普通回退全部收到 SYN-ACK。339 次发生在目标尚未激活时，91 次是分配位置为空。另有 3 次优选握手超时。排查时要把端口选择和握手结果分开。

## 全天案例

| 指标 | T09 · B | T21 · C |
| --- | ---: | ---: |
| 优选 / 新建 | 2,101 / 2,146 | 1,277 / 1,307 |
| 未激活 / 缺货 | 16 / 29 | 17 / 13 |
| 期末可用 / 目标值 | 0 / 128 | 66 / 128 |
| 配对业务 / 对照 | 2,032 / 1,023 | 1,232 / 2,307 |
| 对照 → 优选均值，ms | 54.605 → 52.173 | 61.925 → 64.710 |
| 有效优选握手超 1 秒 | 0 | 5 |
| 优选重传 / 超时 | 4 / 0 | 15 / 3 |

**T09 的问题是分配。** 业务均值改善 4.45%，仍有 29 次缺货。期末可用数为零，无法据此断定 29 次都耗尽了库存。复核每次回退前的新建突发、冷却和队首空位，再判断是否需要提高下限。[库存排查](../troubleshooting/inventory.md)

**T21 的问题是慢握手。** 中位数从 56.123 降至 55.504 ms，均值却增加 2.785 ms。5 个超过 1 秒的有效 RTT 均计入均值。保留这组慢样本，另查重复 SYN 和超时记录。重传与超时可能重叠，超时原因未定。[收益排查](../troubleshooting/benefit.md)

[逐目标汇总](../../public/data/day-targets.csv) · [计算器预设](../evaluation/calculators.md#benefit) · [升级与预热](../advanced/inventory.md)

## 早期部署与独立编号

下文为早期记录，目标与出口代号只在该记录内有效。T19 有 7 次缺货，T02 全部命中，握手 P95 却升高。

原有分流规则决定使用哪条线路。ECMPilot 在选路后为新连接分配端口。已有连接沿用原来的 Conntrack 映射。

```text
客户端 → 选线策略 → OpenWrt 出口 NAT → A → 15 个目标
                                  → B →  7 个目标
                                  → C →  2 个目标
```

实测核心版本为 0.2.0-r1，计数时长为 2 小时 41 分 03 秒。

| 指标 | T19 · A | T03 · A | T02 · B |
| --- | ---: | ---: | ---: |
| 优选数 / 新建连接数 | 223 / 230 | 46 / 49 | 191 / 191 |
| 库存不足回退 | 7 | 3 | 0 |
| 期末可用库存 / 目标值 | 88 / 128 | 84 / 128 | 24 / 32 |
| 有效优选 / 随机对照 RTT | 200 / 144 | 38 / 149 | 170 / 72 |
| 对照 → 优选均值，ms | 54.730 → 53.605 | 158.381 → 151.181 | 56.620 → 55.983 |
| 对照 → 优选 P95，ms | 56.708 → 55.170 | 165.217 → 154.694 | 75.772 → 76.520 |

[逐目标汇总](../../public/data/targets.csv)中，握手延迟的采集时段较短。T19 有 5 条回退落在该时段内，另 2 条发生在时段外。三条出口合计 10 条回退，全部收到 SYN-ACK。

## 先接入一个目标

选择 IPv4 地址和 TCP 端口固定、允许只建连而不发送数据的服务。按[安装前检查](../start/preflight.md)确认当前出口线路。存在上级 NAT 时，到服务端核对实际源端口。端口被改写可能使优选失效。

已有部署先检查未提交的变更，再查看 `l3_device` 和当前 IPv4。

```sh
uci changes ecmp_optimizer
ubus call network.interface.wan status
```

处理完待提交变更后，在现有 `/etc/config/ecmp_optimizer` 中追加名称唯一的目标。示例默认停用。启用前替换保留地址、远端端口、逻辑 WAN 和设备名。LuCI 会拒绝文档示例地址。

```uci
config target 'sample'
    option enabled '0'
    option wan 'wan'
    option device 'pppoe-wan'
    option address '192.0.2.20'
    option port '443'
    option mode 'observe'
    option strategy 'auto'
    option stock '32'
```

- 策略先用 `auto`。分档清楚时识别快档，分档不明显时按百分位筛选。库存下限从 32 起步，减少初期探测次数。T19 的目标值已达 128，仍然出现过回退。
- 按[首个目标](../start/first-target.md)启用服务和这个目标，保持 `observe`。观察模式仍会发起探测，并把匹配的新连接隔离在普通 NAT 端口区间。出口继续由原策略选择。
- 等待首批 96 个端口完成探索、冷却和必要的复测。检查 `stats.explore.Valid` 和备用端口数 `spare`。观察期间 `available` 可能为零。只将这个目标改成 `live`，预览并应用，等待出现可用端口。同一服务器经不同出口设备访问时，分别添加目标。

## 验证效果

保留一条已建立的连接。记录状态，按既有路由另建一条独立 TCP 连接，等计数刷新后再读一次状态。复用连接池中的旧连接不会产生新握手。

```sh
ubus call ecmp-optimizer status
ubus call ecmp-optimizer history '{"kind":"target","target":"sample","limit":8}'
```

对比 `issued`、`fallback_empty` 和 `fallback_inactive` 的增量，确认旧连接仍能传输数据。进入 **目标详情 > 端口库存**，查看可用数量、最近验证时间和最近使用记录。

![模拟端口库存、握手延迟和使用记录](../../assets/screen/next-ports.png)

早期的 **T19** 先查回退时段的新建连接数、冷却数量、备用库存和资源状态。轮到的位置为空时，即使后面还有可用端口，本次连接也会回退。只看期末库存无法判断是否缺货。调整下限前先检查[库存与补充](../advanced/inventory.md)。

早期的 **T02** 均值改善了 0.637 ms，P95 却升高了 0.748 ms。先在不同负载下重复比较，检查应用响应时间，并按[本地对照实验](../evaluation/experiment.md)保留超时和重传计数。

## 恢复原行为

改回 `observe` 可暂停优选、保留探测和普通端口隔离。要恢复原 NAT，在 LuCI 停用该目标并应用。也可使用以下等效命令，先确认没有无关的 UCI 暂存变更。

```sh
uci set ecmp_optimizer.sample.enabled='0'
uci changes ecmp_optimizer
```

确认差异仅包含这一项后继续。

```sh
uci commit ecmp_optimizer
/etc/init.d/ecmp-optimizer reload
ubus call ecmp-optimizer status
```

确认运行列表已移除该目标，新连接使用原 NAT，其他目标继续工作。已有映射自然结束。停止整个服务仍会保留普通端口隔离，[完全撤销](../start/uninstall.md)需另行操作。
