# 升级与包回退

升级到 [v1.6.0](../install.md) 请按[原位升级](#full-upgrade)同时更新两个包，已包含双语帮助。以下面板单独更新仅适用于原版 x86_64 套件。仅需恢复配置时，可在 **全局设置 > 维护管理 > 历史配置** 中载入保存的版本。

面板顶部显示运行版本。状态已过期或核心离线时隐藏版本号。维护管理中的「已装核心」来自软件包数据库。

<a id="auto-update"></a>

## 自动更新

默认关闭。进入 **全局设置 > 维护管理 > 自动更新** 确认开启。路由器每天按本地时间在 04:00 至 04:59 检查一次。只升级当前已安装的 ECMPilot 组件，保留服务开关和自启状态。不会升级系统固件或独立锚点。

开启后，路由器信任 [ECMPilot 官网发布清单](https://ecmpilot.nxtrace.org/releases.json) 中的正式版号、当版公钥和安装脚本摘要。需要正确的系统时间、可信 CA、`uclient-fetch` 和 `jsonfilter`。从 GitHub 下载后，先核对摘要和签名，再运行该版安装脚本。需要逐版自行核对指纹时，请保留手动升级。

更新可能引起服务重启和 LuCI 重新登录。请留存配置和旧版签名包。手动回退前先关闭自动更新。

### 自动更新保护

以下流程由**目标版本**的签名安装器提供。v1.5.0 和 v1.5.1 的定时任务可以直接使用它。这两个已发布版本自身的安装器仍按原流程升级。

1. **停服前**核对当前组件及文件，下载并验签新旧套件。回退公钥指纹来自新版签名套件。旧包不可用、已有本地程序改动、存在待提交配置或空间不足时跳过更新。需要 `flock`、至少 48 MiB 可用临时空间和 64 MiB 可用内存。
2. **切换时**用新版核心文件的 SHA-256 准备[库存交接](../reference/cli.md#pool-handoff)。已建立连接保留原映射。过期、锚定或无法安全接续的目标重新预热，期间新连接可能使用普通端口。
3. **切换后**核对包版本、文件、配置和自启状态。原来在运行的核心须由同一进程连续上报新状态，且插件的 NAT 链存在。已装 LuCI 时还要通过面板兼容性检查。单站离线或预热不会触发回退。原来停用的服务保持停用。
4. **安装或健康检查失败**时，使用预先验签的旧包离线回退，复核旧版并关闭自动更新。请先查日志，再决定何时重新开启。遇到并发配置变更或无法确认旧版健康时，需要人工恢复。重启前保存日志中所列的 `/tmp/ecmpilot-recovery.*` 目录。断电或重启会清空这份临时副本。

| 命令 | 操作 |
| --- | --- |
| `/etc/init.d/ecmpilot-update on` | 开启 |
| `/etc/init.d/ecmpilot-update off` | 关闭，已开始的安装继续完成 |
| `/etc/init.d/ecmpilot-update enabled` | 返回码为 0 表示已开启 |
| `logread -e ecmpilot-update` | 查看更新与失败记录 |

<a id="panel-update"></a>

## 只更新 LuCI

`luci-v1.0.0-r2` 适用于已安装 `ecmp-optimizer 1.0.0-r1` 和 `luci-app-ecmp-optimizer 1.0.0-r1` 的 x86_64 设备。更新和回退只替换面板，核心、服务配置和 NAT 规则保持不变。

**注意：** 安装会重载 `rpcd`，可能需要重新登录。执行前请保存草稿并保留独立管理连接。

### 下载并验签

从[面板更新](../download.md#panel-update)取得 `ECMPilot-LuCI-v1.0.0-r2-x86_64.tar.gz`、`ecmpilot.pub`、`SHA256SUMS` 和 `SHA256SUMS.sig`。放到路由器上的独立空目录，避免与原版套件的同名文件混用。

```sh
sha256sum ecmpilot.pub
```

通过可信渠道核对**本次面板发布**的公钥指纹。确认一致后，在同一目录验签、校验并解压。

```sh
(
  set -e
  kit=ECMPilot-LuCI-v1.0.0-r2-x86_64.tar.gz
  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
  awk -v name="$kit" '$2 == name { print }' SHA256SUMS > kit.sha256
  test "$(wc -l < kit.sha256)" -eq 1
  sha256sum -c kit.sha256
  tar xzf "$kit"
)
```

### 检查已安装版本

进入解压目录后执行检查。签名、架构、系统系列或现有包版本不匹配时停止操作。

```sh
cd ECMPilot-LuCI-v1.0.0-r2-x86_64 && sh install-panel.sh verify
```

### 更新面板

上一步通过后，在解压目录内执行更新。

```sh
sh install-panel.sh update
```

重新打开 **服务 > ECMPilot**，核对目标列表及 **帮助** 入口。保留已验签的套件，便于回退。

### 只回退面板

仅在需要从面板 `1.0.0-r2` 恢复到 `1.0.0-r1` 时执行。使用同一份已验签的解压目录。套件包含原版面板与回退公钥。

```sh
sh install-panel.sh rollback
```

重新登录后核对原版界面。无需停止核心或撤销专表。

<a id="full-upgrade"></a>

## 原位升级

以下步骤适用于同时更换核心和面板。默认重启会重建库存。从 v1.0.1 升级需重新预热。仅兼容的新旧核心可提前准备[库存交接](../reference/cli.md#pool-handoff)，锚定目标除外。已有连接保留原 NAT 映射，预热期间新连接可能使用普通端口。建议在业务低峰操作。

1. 备份已安装的软件包、校验值、公钥及 `/etc/config/ecmp_optimizer`。保存 `/etc/ecmp-optimizer` 和已有的 `/etc/luci-ecmp-optimizer/sites.json`。配置版本在 `versions`，运行历史在 `history`。记录当前运行及开机启动状态。
2. 处理未提交的 UCI 变更。按[安装页](../install.md)验签。使用路由器脚本时选择 **升级**，沿用已装组件。手动升级时执行 `sh install.sh install` 升级两包；仅使用核心时执行 `sh install.sh core`。对照 `-opkg` 或 `.apk-new` 模板保留原配置，无需重复添加目标。
3. 核对端口、出口、排除项和 DNS 策略。查看 `/etc/init.d/ecmp-optimizer status`。服务运行时检查 `ubus call ecmp-optimizer status`。面板检查 `ubus call luci.ecmp_optimizer snapshot` 中的 `compatible`，再核对历史记录。同一标签页的草稿需重新核对配置版本。

## 退回旧包

先验签旧包，确认核心与面板配套。执行 `/etc/init.d/ecmp-optimizer stop` 并等到 `pidof ecmp-optimizer` 无输出。保留专表，不执行 `withdraw`。将下面的文件名替换为旧包的实际名称。

- 24.10 或使用 opkg 的 SNAPSHOT 执行 `opkg --force-downgrade install ./old-core.ipk ./old-panel.ipk`。
- 25.12 或使用 apk 的 SNAPSHOT 新建空临时目录，仅放入已核实的旧 APK 公钥，保留原公钥文件名。把目录路径赋给 `keys`。执行 `apk --no-network --repositories-file /dev/null --keys-dir "$keys" verify ./old-core.apk ./old-panel.apk`。把 `verify` 换成 `add --simulate` 核对变更范围，仅涉及预期包时再换成 `add` 执行回退。

旧版可能缺少安装脚本。对照备份恢复原配置。原来开机启用时执行 `/etc/init.d/ecmp-optimizer enable`，原来运行时执行 `/etc/init.d/ecmp-optimizer start`。旧面板未注册、需要重载共享 `rpcd` 时，先保留独立管理连接。

## 确认恢复

核对包版本、面板可用性、目标数量和已有会话。按[新建连接验证](verify.md)核对分配。需要完整恢复原 NAT 时，参见[撤销与卸载](uninstall.md)。
