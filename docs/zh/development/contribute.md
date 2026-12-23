# 社区贡献

每次聚焦一个可复现的问题，写明版本、影响场景、预期结果和恢复路径。公开讨论和变更中移除凭据与真实网络标识。

## 选择问题类型

[文档纠错](https://github.com/nxtrace/ECMPilot/issues/new?template=docs.md) · [翻译](https://github.com/nxtrace/ECMPilot/issues/new?template=translation.md) · [安装](https://github.com/nxtrace/ECMPilot/issues/new?template=install.md) · [兼容性](https://github.com/nxtrace/ECMPilot/issues/new?template=compatibility.md) · [功能建议](https://github.com/nxtrace/ECMPilot/issues/new?template=feature.md) · [实验数据](https://github.com/nxtrace/ECMPilot/issues/new?template=experiment.md)

安全漏洞请通过[私密报告](security.md)提交。提交数据时附时长、匹配连接、失败、回退、配对样本量和负向结果。参考[实验范围](../evaluation/experiment.md)。

## 单语修改

英文位于 `docs/`，简体中文位于 `docs/zh/`，相对路径一致。使用普通 Markdown 和相对链接。单语贡献可以先进入审查，正式发布前同步命令、限制、兼容范围和安全提醒。无 JavaScript 时图解说明仍应可读。

```sh
npm ci --ignore-scripts
npm run docs:build
npm run docs:check
npm run docs:preview
```

需要 Node.js 22.13 及以上。本地服务仅监听回环地址。品牌资源 · [浅色](../../public/logo-light.svg) · [深色](../../public/logo-dark.svg) · [单色](../../public/logo-mono.svg) · [社交预览](../../assets/social.png)

[源码贡献指南](../../../CONTRIBUTING.md)。
