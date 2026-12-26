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

查看服务列表中的 `instances.optimizer`。从 v1.5.1 起，使用 `respawn 120 10 0` 时，已启用的核心意外退出后会持续重试。首次等待 10 秒。连续运行不足 120 秒就退出时，等待时间依次增加到 20、40、80、160 秒，之后每 300 秒重试一次。单次运行满 120 秒，下一次等待恢复为 10 秒。主动停止服务会取消重试。

前 10 秒内，procd 可能显示 `running: false`。额外等待期间，procd 跟踪启动脚本，可能显示 `running: true`，此时状态服务仍会返回 `offline`。用 `ubus call ecmp-optimizer status` 确认核心已恢复 `running`，且 `updated` 持续更新。优选端口可能需要重新预热。

查看 `/var/run/ecmp-optimizer/last_error` 中最近一次核心报错。锁竞争等启动前错误单独保存在同目录的 `last_start_error`。文件仅 root 可读写，各保留最近一条带时间的记录，最多 2 KiB。重启服务会保留记录，重启路由器后清空。内容可能包含私有信息，核对时间后仅分享错误类别。

1.2.1 至 1.5.0 使用 `respawn 3600 10 3`，单次运行满 3600 秒才重置计数。服务重启后，旧的 `ecmp-optimizer::optimizer` 记录仍可能显示 `crash loop`。核对记录晚于最近一次启动、`running` 仍为 `false` 且 `respawn` 已消失。先在本地保存之前的相关报错。排除故障后，执行 `/etc/init.d/ecmp-optimizer restart` 重启已启用的服务。

## 恢复与确认

空间恢复后，查看下一个完整时段是否有新增记录。保留缺失时段的标记。分享前查看[安全与隐私](../development/security.md)。
