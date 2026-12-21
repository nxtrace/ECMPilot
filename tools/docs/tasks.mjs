export const tasks = {
  overview: ['Suitability', '适用条件',
    'Check firmware, architecture, WAN ownership and upstream port mappings. Separate installation support from likely gains for new IPv4 TCP connections. List any missing evidence and confirm permission to probe.',
    '核对系统、架构、出口控制权和上游端口映射。分别判断能否安装、能否分配源端口、业务新建 IPv4 TCP 连接是否可能受益。列出待确认项和探测许可。'],
  install: ['Router installation', '插件安装',
    `Help me install ECMPilot on my router. Use only the permissions I granted. Never request passwords, keys, raw logs or full configuration.
1. Start read-only. Check firmware, DISTRIB_ARCH, installed versions, RAM, disk, dependencies, the actual WAN and control of source ports. Ask for missing facts.
2. Select a matching signed kit, core only or with LuCI. Use a verified router installer only when published. Otherwise verify the manual kit. Never substitute the Linux Anchor installer.
3. Show the changes, backup and rollback plan. Get missing permission before writes, service changes or probes. Stop on any signature, dependency or compatibility failure.
4. Check installed versions and LuCI access. Start with one authorized IPv4 TCP target in Observe. Preserve routing and firewall policy.
5. Only with approval, switch to Live and open a new connection. Report installation, preferred-port allocation and RTT benefit separately. Use matched controls, P95, retries and fallback. Mark missing evidence unknown.`,
    `请协助安装 ECMPilot 路由器插件。只在已授权范围内操作，不索取密码、密钥、原始日志或完整配置。
1. 先只读核对固件、DISTRIB_ARCH、已装版本、内存、空间、依赖、实际出口和源端口控制权，缺少信息先问我。
2. 按版本选择签名套件，区分仅核心和含 LuCI。没有已发布且验过的路由器脚本时走手动验签。不要用 Linux Anchor 脚本代替。
3. 列出变更、备份和回退方案。写入、服务变更和探测须有相应授权。验签、依赖或兼容检查失败就停止。
4. 核对已装版本和面板入口。先观察一个获准探测的 IPv4 TCP 目标，保留原选路和防火墙策略。
5. 获准后再切换优选并新建连接。分别报告安装、端口命中和 RTT 收益，核对同窗对照、P95、重传和回退，缺少证据标记未知。`],
  cgnat: ['CGNAT / Anchor', '锚定部署',
    'Start with a read-only plan. Check the installed ECMPilot version, permitted probes, server access and TCP mapping evidence. Separate OpenWrt from the Linux server. Compare the installer, Docker Compose and a manual binary. Allow only the client’s public egress. Preserve firewall rules. Never ask for keys. Start with one target in observation mode. Explain what two matching echoes prove, what requires service-side evidence, when to stop and how to roll back. Do not deploy or probe without explicit permission.',
    '先给只读方案。核对版本、探测许可、主机权限及 TCP 映射证据，分清 OpenWrt 和 Linux 服务端。比较安装脚本、Docker Compose 和手动部署。限定出口来源，保留原防火墙，不索取密钥。先观察单个目标，区分两处回显、业务复用和延迟收益，列出停止条件及恢复步骤。未经明确授权不部署、不探测。'],
  configuration: ['Review configuration', '核对配置',
    'Review a redacted configuration offline. Check inheritance, ranges, exclusions, source of DNS values and pending changes. Return a suggested minimal diff and rollback checks without applying it.',
    '离线核对脱敏配置。检查继承、区间、排除项、DNS 来源和草稿。列出最小修改建议及回退检查项，不执行变更。'],
  'multi-wan': ['Existing routes', '已有分流',
    'Trace how the selected logical WAN, current L3 device, destination and observed source tuple relate. List non-invasive checks. Leave routing policy and other services untouched.',
    '梳理当前出口线路、三层设备、服务器地址和端口与实际源地址和端口的关系。只列无干扰核对项，保留路由策略与其他服务。'],
  optimization: ['Size the pool', '估算库存',
    'Estimate a floor from measured connection arrivals, bursts and refill time. Show the probe budget and cooldown separately. Explain why an empty front slot can coexist with available stock.',
    '用实测的每秒新建连接数、突发和补货时间估算库存下限。单列探测预算和冷却，解释库存非空但队首缺位的情况。'],
  diagnostics: ['Troubleshoot', '故障定位',
    'Given aggregate counters, separate missing traffic, observation mode, retries, stock gaps, upstream rewrites and measurement lag. Rank explanations by evidence and suggest one safe check for each.',
    '根据汇总计数区分业务未匹配、观察模式、重试、库存空位、上游改写及统计滞后。按证据排序，每项给出一条安全检查。'],
  evaluation: ['Interpret results', '解读结果',
    'Recompute the hit denominator and weighted RTT changes from paired windows. Report missing pairs, fallback, failures and P95 regressions. Explain the limits of random probe controls.',
    '用配对窗口复核命中率分母和加权 RTT 变化。列出缺失配对、回退、失败及 P95 退化，说明随机探测对照的局限。'],
  development: ['Review a patch', '审查改动',
    'Map a proposed change to source files and version assumptions. Identify effects on allocation, recovery and privacy. Propose one isolated regression check for each affected invariant.',
    '核对修改涉及的源码和版本前提。说明对端口分配、恢复和隐私的影响。每个受影响的约束给出一项隔离回归检查。']
}
