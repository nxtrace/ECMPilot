# ECMPilot

Verify the key fingerprint against the release page before trusting this kit.
Use the official system feeds to install missing dependencies first.
For 25.12 use `apk update && apk add conntrack`.
For 24.10 use `opkg update && opkg install conntrack ucode-mod-uloop`.
On SNAPSHOT, the installer detects apk or opkg from the tool and its database. Keep feeds matched to the running kernel.
A full dashboard install also requires LuCI. Both views show the running core version beside ECMPilot.
Automatic stable updates are off by default. Review [upgrade settings](https://github.com/nxtrace/ECMPilot/blob/v@SEMVER@/docs/start/upgrade.md) before enabling them.

```sh
sha256sum ecmpilot.pub
usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
sha256sum -c SHA256SUMS
sh install.sh verify
sh install.sh install
```

Use `sh install.sh core` for a standalone install. New installations have probing disabled.
Go to **Services → ECMPilot** to add a TCP target you operate and select its existing WAN.
Keep a backup of `/etc/config/ecmp_optimizer` before upgrades. Read the [manual](https://github.com/nxtrace/ECMPilot/blob/v@SEMVER@/docs/install.md) for rollback and the [source](https://github.com/nxtrace/ECMPilot/releases/tag/v@SEMVER@) for this release.

## 中文

1. 从发行页核对公钥的 SHA-256 指纹，再验签并检查文件。
2. 使用系统官方软件源补齐依赖后，运行上方安装命令。仅安装核心时，执行 `sh install.sh core`。
3. 新装默认关闭探测。进入 **服务 > ECMPilot**，添加已获准测试的目标并选择原出口。
4. SNAPSHOT 根据命令和软件包数据库选择 apk 或 opkg，软件源须与内核匹配。
5. 面板顶部显示运行版本。自动更新默认关闭，可在「全局设置 > 维护管理」启用。
6. 升级前请备份 `/etc/config/ecmp_optimizer`。

详见[安装和回退](https://github.com/nxtrace/ECMPilot/blob/v@SEMVER@/docs/zh/install.md)。
