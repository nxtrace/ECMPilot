export const site = 'https://ecmpilot.nxtrace.org'
export const repository = 'https://github.com/nxtrace/ECMPilot'
export const locales = ['en', 'zh']
export const groups = [
  ['guide', 'Get to know ECMPilot', '认识项目', [
    ['start/here', 'Start here', '从这里开始'],
    ['guide/overview', 'What is ECMPilot?', '项目简介'],
    ['guide/origin', 'The first experiment', '研究起点'],
    ['design', 'How selection works', '优选原理'],
    ['guide/fit', 'Is it a good fit?', '适用自检'],
    ['guide/cgnat', 'TCP behind CGNAT', 'CGNAT 优化'],
    ['guide/anchor-server', 'Deploy ECMPilot Anchor', '部署锚定服务'],
    ['guide/faq', 'FAQ', '常见问题']
  ]],
  ['guide', 'Quick start', '快速开始', [
    ['start/preflight', 'Pre-installation checklist', '安装前检查'],
    ['start/prepare', 'Choose a service', '选择业务'],
    ['compatibility', 'Compatibility', '兼容范围'],
    ['install', 'Install the kit', '安装套件'],
    ['start/first-target', 'Your first target', '首个目标'],
    ['start/verify', 'Verify new connections', '验证收益'],
    ['start/upgrade', 'Upgrade or roll back', '升级与回退'],
    ['start/uninstall', 'Remove ECMPilot', '卸载与撤销']
  ]],
  ['guide', 'LuCI dashboard', 'LuCI 面板', [
    ['luci/overview', 'Overview', '概览'],
    ['luci/manage', 'Manage targets', '目标管理'],
    ['luci/details', 'Target details', '目标详情'],
    ['luci/ports', 'Source ports', '端口记录'],
    ['luci/benefits', 'Benefits', '收益分析'],
    ['luci/history', 'History', '历史记录'],
    ['luci/monitoring', 'Monitoring', '运行监测'],
    ['luci/settings', 'Settings', '全局设置']
  ]],
  ['practice', 'Cases', '最佳实践', [
    ['practice/single-wan', 'One WAN', '单 WAN'],
    ['practice/multi-wan', 'Multi-WAN and iKuai', '多 WAN 与爱快'],
    ['practice/proxy', 'TCP proxy tunnels', 'TCP 代理隧道'],
    ['practice/vpn', 'VPN and remote access', 'VPN 与远程访问'],
    ['practice/database', 'Databases and RPC', '数据库与 RPC'],
    ['practice/scale', 'Many busy targets', '多目标与高并发'],
    ['practice/dynamic-ip', 'Dynamic addresses', '动态 IP'],
    ['practice/production', 'Production case', '生产案例']
  ]],
  ['evaluation', 'Evaluate a deployment', '效果评估', [
    ['results', 'Field results', '实测数据'],
    ['evaluation/metrics', 'Read the metrics', '统计方法'],
    ['evaluation/experiment', 'Run an experiment', '自测指南'],
    ['evaluation/stability', 'Long-term stability', '长期稳定性'],
    ['evaluation/overhead', 'Resource cost', '资源开销'],
    ['evaluation/calculators', 'Planning tools', '本地计算器']
  ]],
  ['reference', 'Tuning', '高级策略', [
    ['advanced/selection', 'Choose a strategy', '筛选策略'],
    ['advanced/retest', 'Retests and drift', '复测与漂移'],
    ['advanced/inventory', 'Pool sizing', '库存与补充'],
    ['advanced/isolation', 'NAT and conflicts', '隔离与冲突'],
    ['advanced/resources', 'Load protection', '负载保护'],
    ['advanced/storage', 'History and storage', '历史与存储']
  ]],
  ['reference', 'Configuration', '配置参考', [
    ['configuration', 'UCI and examples', 'UCI 与示例'],
    ['reference/global', 'Service options', '服务参数'],
    ['reference/target', 'Target options', '目标参数'],
    ['reference/cli', 'Commands and RPC', '命令与接口'],
    ['reference/versions', 'Versions and schemas', '版本与结构']
  ]],
  ['guide', 'Troubleshooting', '排查问题', [
    ['troubleshooting/install', 'Installation failed', '安装失败'],
    ['troubleshooting/probe', 'Probes fail', '探测异常'],
    ['troubleshooting/inventory', 'Empty pool', '库存不足'],
    ['troubleshooting/hits', 'No preferred ports', '没有命中'],
    ['troubleshooting/benefit', 'Latency is unchanged', '收益不明显'],
    ['troubleshooting/nat', 'Address translation', '端口被改写'],
    ['troubleshooting/logs', 'Logs and history', '日志与历史']
  ]],
  ['development', 'Development', '参与开发', [
    ['development/architecture', 'Architecture', '程序架构'],
    ['development/algorithm', 'Selection algorithm', '算法实现'],
    ['build', 'Build from source', '源码构建'],
    ['development/compatibility-report', 'Compatibility test report', '兼容性技术报告'],
    ['development/debug', 'Isolated debugging', '隔离调试'],
    ['development/contribute', 'Contribute', '社区贡献'],
    ['development/security', 'Security reports', '安全报告'],
    ['development/changes', 'Release history', '更新记录'],
    ['development/ai', 'AI reference packs', 'AI 资料包']
  ]]
]
export const special = [['download', 'Downloads', '下载中心']]
export const entries = [...groups.flatMap(group => group[3]), ...special]
export const sourcePath = (lang, slug) => 'docs/' + (lang === 'zh' ? 'zh/' : '') + slug + '.md'
export const route = (lang, slug) => '/' + lang + '/' + (slug === 'index' ? '' : slug)
export const topics = {
  overview: ['guide/overview', 'guide/fit', 'start/preflight', 'design', 'guide/faq'],
  install: ['start/preflight', 'start/prepare', 'compatibility', 'download', 'install', 'start/first-target', 'start/verify', 'start/upgrade', 'start/uninstall'],
  cgnat: ['guide/cgnat', 'guide/anchor-server'],
  configuration: ['configuration', 'reference/global', 'reference/target', 'reference/cli', 'reference/versions'],
  'multi-wan': ['practice/multi-wan', 'practice/dynamic-ip', 'advanced/isolation', 'troubleshooting/nat'],
  optimization: ['advanced/selection', 'advanced/retest', 'advanced/inventory', 'advanced/resources', 'advanced/storage', 'practice/scale'],
  diagnostics: ['luci/details', 'luci/ports', 'reference/cli', ...groups.find(g => g[3][0][0] === 'troubleshooting/install')[3].map(r => r[0])],
  evaluation: ['results', 'luci/benefits', 'evaluation/metrics', 'evaluation/stability', 'evaluation/experiment', 'evaluation/overhead'],
  development: ['development/architecture', 'development/algorithm', 'build', 'development/compatibility-report', 'development/debug', 'development/contribute', 'development/security']
}
