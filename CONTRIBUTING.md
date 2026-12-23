# Contributing to ECMPilot

Start with a concrete connection or configuration problem. Describe the firmware, architecture, interface type, observed behavior and expected result. For a security issue use [private reporting](SECURITY.md).

1. Create a topic branch from `main`. Keep changes focused on one behavior. Edit the files under `packages/` and the relevant packaging code. Generated bundles and binaries stay outside Git.
2. Reproduce network problems on an isolated network with authorized endpoints. Separate traffic from probes. Test nonmatching traffic, established sessions and ordinary fallback when changing NAT.
3. Run the relevant Go checks or UI build in the [build guide](docs/build.md). Add a focused regression case for a demonstrated bug. Include the tested firmware, what changed and the limits of verification in the pull request.
4. Update both language versions of affected instructions. Use documentation addresses and synthetic examples. Remove private endpoints, tokens, screenshots of real networks and raw logs. For pure wording or punctuation edits in one locale that do not change facts, commands, or parameters, add a `Docs-Copyedit: zh` or `Docs-Copyedit: en` commit trailer.

The packages share one core and one management API. Preserve the service and UCI names, existing site metadata, saved versions, history, RPC permissions and both LuCI views. Keep deployment defaults in configuration. Changes to packaging must demonstrate an in-place upgrade and rollback on a synthetic network.

By submitting original work you agree to its distribution under GPL-3.0-only. Preserve third-party licenses and identify new dependencies, provenance and notices.

## 参与贡献

核心、管理接口和两版界面共用同一套实现。保留服务名、UCI、既有站点元数据、历史和配置版本、接口权限及双版切换。环境差异使用配置表达。修改打包方式时须在模拟网络核对原位升级和回退。

从 `main` 创建主题分支，每次只处理一个明确问题。在有权使用的隔离环境复现，区分探测和真实业务。改动 NAT 时核对未匹配流量、已有连接及普通回退。按[构建指南](docs/zh/build.md)执行相关检查，在拉取请求中说明已验证范围和限制，更新对应的中英文说明。若仅为单语言文字或标点润色且不涉及事实、命令或参数变更，请在提交信息末尾添加 `Docs-Copyedit: zh` 或 `Docs-Copyedit: en`。请使用文档示例地址及模拟数据，不提交真实网络截图、原始日志、私钥或构建产物。

提交自研代码即同意以 GPL-3.0-only 发布。引入依赖时保留第三方许可、来源及必要声明。安全问题请通过[私密渠道](SECURITY.md)提交。
