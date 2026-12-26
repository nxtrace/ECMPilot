# 停用、撤销与卸载

## 只停用一个目标

保留其他目标与服务。选择目标并关闭启用开关，核对预览差异后点击 **应用**。仅改为 **观察** 会继续探测并隔离普通端口。以下完整卸载步骤适用于所有目标均不再需要的设备。

## 备份与停服

先关闭自动更新，等待已启动的安装结束。备份原配置、历史和旧签名包。保留独立管理连接，记下服务运行及开机启动状态。只想恢复旧版时，按[版本回退](upgrade.md)操作，无需撤销专表。

## 恢复原 NAT 并卸载

使用[已验签的路由器脚本](../install.md)时，选择 **卸载** 并核对范围。脚本会停止服务，撤销插件规则，卸载软件包，保留配置和历史。完成后无需再执行下方手动卸载命令。

确认核心已停止，再撤销专表。

```sh
(
  set -e
  /etc/init.d/ecmp-optimizer stop
  /etc/init.d/ecmp-optimizer disable
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    pidof ecmp-optimizer >/dev/null || break
    sleep 1
  done
  if pidof ecmp-optimizer >/dev/null; then exit 1; fi
  if nft list table ip ecmp_optimizer >/dev/null 2>&1; then
    /etc/init.d/ecmp-optimizer withdraw
  fi
)
```

等待最多约 15 秒。命令失败或进程仍在时，暂停卸载并查日志。

单独停止服务时，匹配目标仍保留普通端口隔离。核心停止后执行 `withdraw` 才撤销专表。卸载时先删面板，再删核心。仅安装核心时跳过面板命令。

| 系统 | 面板 | 核心 |
| --- | --- | --- |
| 25.12 / SNAPSHOT (apk) | `apk del luci-app-ecmp-optimizer` | `apk del ecmp-optimizer` |
| 24.10 / SNAPSHOT (opkg) | `opkg remove luci-app-ecmp-optimizer` | `opkg remove ecmp-optimizer` |

完成后用 `nft list table ip ecmp_optimizer` 确认专表已不存在，再核对普通连接。修改过的配置和历史可能保留。无需清空 Conntrack、重拨或重启路由器。

## 重新安装

需要恢复时重新[验签安装](../install.md)，对照备份预览配置。确认当前出口和地址仍有效后逐个启用。
