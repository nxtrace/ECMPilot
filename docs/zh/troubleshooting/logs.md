# 历史缺失或状态滞后

先检查时间和存储。进程计数与图表的统计时段可能不同。

## 本地核对

```sh
date
df -h / /tmp
logread -e ecmp-optimizer
ubus call service list '{"name":"ecmp-optimizer","verbose":true}'
ubus call ecmp-optimizer status
```

- **状态未更新或重启**：查看 `updated`、`started` 和 `history_error`。重启会重置累计计数；刚启动时可能尚无状态，运行中长时间未更新才需检查采集。
- **时段或时钟不匹配**：检查所选时段已完成统计、目标身份未变、时钟正确。当前小时可能仍在缓存中，按数据类型核对[保留期限](../advanced/storage.md)。
- **磁盘空间不足**：持久分区不足会阻止写入。除预计的历史占用外，至少保留 16 MiB。

**注意：** 请勿为刷新页面删除现场日志或重启路由器。

## 核心持续离线

查看服务列表中 `instances.optimizer` 下的 `running` 和 `respawn`。核心停止后，独立的 `status` 进程仍可返回 `offline`。日志中出现 `ecmp-optimizer::optimizer` 的 `crash loop` 记录，表示 procd 已停止重试。

`respawn 3600 20 10` 表示每次重试前等待 20 秒，最多重试 10 次。单次运行满 3600 秒后退出，计数归零。1.2.1 至 1.5.0 的重试间隔为 10 秒，最多重试 3 次。

在本地保留 `crash loop` 前的报错。排除故障后，执行 `/etc/init.d/ecmp-optimizer restart` 重启已启用的服务。确认 `ubus call ecmp-optimizer status` 返回 `running`，且 `updated` 持续更新。

## 恢复与确认

空间恢复后，查看下一个完整时段是否有新增记录。保留缺失时段的标记。分享前查看[安全与隐私](../development/security.md)。
