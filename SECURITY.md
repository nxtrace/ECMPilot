# Security reports

Use [GitHub private vulnerability reporting](https://github.com/nxtrace/ECMPilot/security/advisories/new) for issues affecting the latest stable release. Include the ECMPilot version, firmware release, architecture, impact and a minimal reproduction on an isolated network you control.

If the private form is unavailable, use [the issue tracker](https://github.com/nxtrace/ECMPilot/issues/new) only to request a private contact. Withhold technical details until a private channel is available. Do not attach router backups, credentials, raw packet captures, WAN addresses, session cookies or private keys.

The core controls a privileged source NAT table. Treat LuCI write access as router administration. Check the signed manifest and package architecture before installation. Use a separate management connection when changing NAT.

## 安全报告

请通过 [GitHub 私密安全报告](https://github.com/nxtrace/ECMPilot/security/advisories/new) 提交问题。报告中请附带最新稳定版的版本信息、影响范围以及隔离网络下的最小复现步骤。私密表单不可用时，仅在公开问题区请求私下联系，暂不披露漏洞细节。请勿附带路由器备份、凭据、原始抓包、实际出口地址、登录信息或私钥。

核心管理源 NAT，面板写权限按路由器管理权限保护。安装前核验签名清单和架构。修改 NAT 时保留独立管理连接。
