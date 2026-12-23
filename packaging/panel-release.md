# ECMPilot LuCI 1.0.0-r2 · x86_64

[English handbook](https://ecmpilot.nxtrace.org/en/luci/overview) · [中文手册](https://ecmpilot.nxtrace.org/zh/luci/overview)

This optional update adds English and Simplified Chinese help, first-use links and contextual guidance in both dashboards. It targets an existing **v1.0.0 x86_64 installation with both packages at 1.0.0-r1** on supported OpenWrt or ImmortalWrt 24.10 or 25.12 systems. For a fresh install, start with the [original kit](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0).

Only LuCI changes. The installer reloads rpcd and may sign you out. Preserve an independent management connection and save any draft. The core, NAT rules and service settings are unchanged. Help opens the handbook only after a click. Basic recovery text works offline.

本次仅更新两版 LuCI 的中英文帮助、首次配置和参数入口，要求已安装 x86_64 原版双包 `1.0.0-r1`。全新安装请先使用[原版套件](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0)。

**注意：** 面板安装会重载 `rpcd`，可能需要重新登录。执行前请保存草稿，并保留独立管理连接。核心、NAT 规则和服务配置保持不变。点击后才打开手册，基本恢复说明可离线阅读。

## Verify and update · 校验与更新

Download the LuCI kit, `SHA256SUMS`, `SHA256SUMS.sig` and `ecmpilot.pub` from this release into a new directory on the router. Authenticate the release and check `sha256sum ecmpilot.pub` against the following fingerprint before running the commands.

将本次发布的面板套件、清单、签名和公钥放入路由器的独立目录。通过可信渠道确认发布来源，执行 `sha256sum ecmpilot.pub`，与下列指纹相符后再执行更新。

```text
@KEY_SHA256@
```

```sh
(
  set -e
  kit=ECMPilot-LuCI-v1.0.0-r2-x86_64.tar.gz
  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
  awk -v name="$kit" '$2 == name { print }' SHA256SUMS > kit.sha256
  test "$(wc -l < kit.sha256)" -eq 1
  sha256sum -c kit.sha256
  tar xzf "$kit"
  cd ECMPilot-LuCI-v1.0.0-r2-x86_64
  sh install-panel.sh verify
  sh install-panel.sh update
)
```

## Recovery · 回退

Reopen LuCI and check **Services → ECMPilot**. To restore the original panel, run `sh install-panel.sh rollback` inside the verified extracted directory. The kit bundles the original signed panel files and the original APK public key for rollback. Keep the [original corresponding source](https://github.com/nxtrace/ECMPilot/releases/download/v1.0.0/ECMPilot-v1.0.0-source.tar.gz) with any redistribution of those files.

重新打开 **服务 > ECMPilot**。需要恢复时，在已验证的解压目录内执行 `sh install-panel.sh rollback`。套件包含原版面板和原 APK 公钥。再分发时请保留两版对应源码。
