<script setup>
import { ArrowRight, ArrowUpRight, Download, ChevronRight, CircleCheck, CircleMinus, GitPullRequest, Route, Network, Server, Globe, Cable, ShieldCheck } from '@lucide/vue'
import { contentInfo, repository } from './paths'
import { anchorRelease, armKits, fullRelease, memoryTiers } from './lab/selfCheck.js'
import HeroNetwork from './HeroNetwork.vue'
import InstallPaths from './widgets/InstallPaths.vue'
import TaskLinks from './widgets/TaskLinks.vue'
import day from '../../public/data/day.json'
const { root, zh, text: t } = contentInfo()
const field = day.totals
const count = value => value.toLocaleString('en-US')
const cases = [
  ['single-wan', Route, 'One WAN', '单 WAN', 'Start with one TCP service.', '先验证一项固定业务'],
  ['multi-wan', Network, 'Multiple WANs', '多 WAN 与爱快', 'Keep existing routing rules.', '沿用已有出口策略'],
  ['proxy', Cable, 'TCP tunnels', 'TCP 代理隧道', 'Match the remote address and port.', '匹配远端地址与端口'],
  ['vpn', ShieldCheck, 'Remote access', 'VPN 与远程访问', 'Check the outer TCP connection.', '核对外层 TCP 连接'],
  ['database', Server, 'Database and RPC', '数据库与 RPC', 'Measure new pool connections.', '观测连接池新建请求'],
  ['dynamic-ip', Globe, 'Dynamic IP', '动态 IP', 'Rebuild the pool after a change.', '换址后重建库存']
]
</script>

<template>
  <main class="home" id="main">
    <div class="hero-field">
      <div class="hero wrap">
        <div class="intro">
          <a class="release" :href="root+'development/changes'">
            <span>{{ fullRelease.tag }}</span> OpenWrt · ImmortalWrt <ChevronRight :size="14"/>
          </a>
          <h1 v-if="zh">为 TCP 新连接<br><span>优选低延迟路径</span></h1>
          <h1 v-else>Find a faster path<br><span>for new TCP flows</span></h1>
          <p>{{ t('ECMPilot measures source ports on your current WAN. New proxy, tunnel and cross-region connections can use a faster port. Existing sessions keep their mapping.', 'ECMPilot 在当前出口线路上测量源端口。可为代理、隧道和跨地域服务的新连接优选低延迟端口，已有连接保持原映射。') }}</p>
          <dl class="requirements">
            <div><dt>{{t('System','系统')}}</dt><dd>OpenWrt / ImmortalWrt · 24.10 · 25.12 · {{t('Experimental SNAPSHOT','快照版实验支持')}}</dd></div>
            <div><dt>{{t('CPU','架构')}}</dt><dd>x86_64<template v-if="armKits.length"> · {{ t('ARM64 (experimental)', 'ARM64（实验性）') }}</template></dd></div>
            <div v-if="memoryTiers"><dt>{{t('RAM','内存')}}</dt><dd>{{ t('256 MiB for light use · 512 MiB recommended', '轻量 256 MiB · 推荐 512 MiB') }}</dd></div>
            <div><dt>{{t('Network','网络')}}</dt><dd><strong>{{ t('Supports public IPv4 and some CGNAT networks.', '支持公网 IPv4 及部分 CGNAT 网络。') }}</strong>{{ t(' OpenWrt must control outgoing TCP source ports. ', 'OpenWrt 需支持控制出站 TCP 源端口。') }}<a class="subtle-link" :href="root+'guide/cgnat'">{{ t('CGNAT options', 'CGNAT 优化') }}</a></dd></div>
            <div><dt>{{t('Service','业务')}}</dt><dd>{{t('A remote service with a verifiable public IPv4 address, a stable TCP port and permission for periodic probes.', '远端服务需具备可核实的公网 IPv4 与稳定 TCP 端口，并允许定期短连接探测。')}}</dd></div>
          </dl>
          <div class="actions">
            <a class="primary" :href="root+'guide/fit'">{{ t('Check fit','适用自检') }} <ArrowRight :size="17"/></a>
            <a class="secondary" href="#router-install">{{ t('Install','安装方式') }}</a>
            <a class="subtle-link" :href="root+'download'"><Download :size="16"/> {{ t('Download','下载套件') }}</a>
          </div>
        </div>
        <HeroNetwork :zh="zh"/>
      </div>
    </div>
    <section class="wrap snapshot" id="snapshot" :aria-label="t('24-hour field results','全天实测')">
      <div>
        <h2>{{ t('24 hours in production','24 小时生产实测') }}</h2>
        <span>{{ t('24 targets · 3 WANs','24 个目标 · 3 条出口') }}</span>
        <a :href="root+'results'">{{ t('See the data','查看数据') }}<ArrowRight :size="14"/></a>
      </div>
      <dl>
        <div><dt>{{ t('Mean RTT reduction','平均 RTT 降低') }}</dt><dd class="gain">{{ field.gain_pct.toFixed(2) }}<small>%</small></dd></div>
        <div><dt>{{ t('Mean time saved','平均握手节省') }}</dt><dd>{{ field.gain_ms.toFixed(2) }} <small>ms</small></dd></div>
        <div><dt>{{ t('Preferred / new','优选 / 新建') }}</dt><dd>{{ count(field.issued) }}<small> / {{ count(field.attempts) }}</small></dd></div>
        <div><dt>{{ t('Fallbacks / timeouts','回退 / 超时') }}</dt><dd>{{ field.empty + field.inactive }} <small>/</small> {{ field.timeout }}</dd></div>
      </dl>
    </section>
    <p v-if="zh" class="wrap caveat">
      计入两次升级预热，命中率 {{ field.hit_pct.toFixed(2) }}%，未达 99% 目标。
      {{ count(field.preferred_valid) }} 次业务握手与同期随机探测对比，按业务量加权。一个目标均值变慢，整体抖动增加 {{ field.jitter_change_ms.toFixed(2) }} ms。
    </p>
    <p v-else class="wrap caveat">
      Including two warm-ups, the hit rate was {{ field.hit_pct.toFixed(2) }}%, below the 99% goal.
      The comparison with random probes weights {{ count(field.preferred_valid) }} matched handshakes by business volume.
      One target slowed down and weighted jitter rose {{ field.jitter_change_ms.toFixed(2) }} ms.
    </p>

    <section class="wrap router-setup" id="router-install">
      <div class="heading-row">
        <h2>{{ t('Install on your router','路由器安装') }}</h2>
        <a :href="root+'start/preflight'">{{ t('Preflight checks','安装前检查') }} <ArrowRight :size="16"/></a>
      </div>
      <InstallPaths :zh="zh" />
      <a class="subtle-link" :href="root+'guide/anchor-server'">{{ t('Optional Linux server · ECMPilot Anchor', '可选 Linux 服务端 · ECMPilot Anchor') }}<ChevronRight :size="15"/></a>
    </section>

    <section class="wrap band" id="experiment">
      <div class="heading-row">
        <div><h2>{{ t('One service, different paths','同一服务，不同路径') }}</h2>
          <p>{{ t('Compare how a new connection behaves in each simulated network.', '切换模拟网络，比较不同条件下的握手延迟。') }}</p>
        </div>
        <a :href="root+'design'">{{ t('How it works','优选原理') }} <ArrowRight :size="16"/></a>
      </div>
      <PortalTool kind="path" :zh="zh" defer/>
      <p class="no-scripts">{{ t('The router explores ports, compares candidates and assigns an available port only to a new connection. Existing sessions continue unchanged.', '路由器探索源端口，筛选候选并为新连接分配可用端口。已有会话保持原映射。') }}</p>
    </section>
    <section class="wrap band" id="tasks">
      <h2>{{ t('Start here','从这里开始') }}</h2>
      <TaskLinks :zh="zh"/>
    </section>
    <section class="showcase" id="dashboard">
      <div class="wrap">
        <div class="heading-row">
          <div><h2>{{ t('Monitor performance in LuCI','在 LuCI 查看优选效果') }}</h2>
            <p>{{ t('LuCI 1.0.0-r2 · Sample data for inventory, handshakes and fallback.', 'LuCI 1.0.0-r2 · 库存、握手与回退演示数据。') }}</p></div>
          <a :href="root+'luci/overview'">{{ t('Explore LuCI','面板指南') }}<ArrowRight :size="16"/></a>
        </div>
        <a class="product-shot" :href="root+'luci/overview'">
          <img class="day" :src="'/media/guide/'+(zh?'zh':'en')+'/overview.png'" width="1180" height="1287" loading="lazy" decoding="async" :alt="t('LuCI overview with handshake latency and new connections','LuCI 概览，含握手延迟与新建连接图表')">
          <img class="night" :src="'/media/guide/'+(zh?'zh':'en')+'/overview-dark.png'" width="1180" height="1287" loading="lazy" decoding="async" :alt="t('LuCI dark dashboard with latency and connection charts','深色 LuCI 概览，含延迟与连接图表')">
        </a>
      </div>
    </section>
    <section class="wrap band" id="cases">
      <div class="heading-row">
        <h2>{{ t('Choose a deployment','按使用场景选择') }}</h2>
        <a :href="root+'practice/scale'">{{ t('Plan for bursts','高并发规划') }}<ArrowRight :size="16"/></a>
      </div>
      <div class="scenarios">
        <a v-for="c of cases" :key="c[0]" :href="root+'practice/'+c[0]">
          <component :is="c[1]" :size="23"/>
          <div><h3>{{t(c[2],c[3])}}</h3><p>{{t(c[4],c[5])}}</p></div>
          <ChevronRight :size="16"/>
        </a>
      </div>
    </section>
    <section class="wrap band" id="data">
      <div class="heading-row">
        <div><h2>{{ t('Compare field observations','对比实测结果') }}</h2>
          <p>{{ t('Match each service to random probes on its own WAN. IDs are local to each study.', '按目标和出口匹配同期对照。两次观察的代号各自独立。') }}</p>
        </div>
        <a :href="root+'results'">{{ t('Methods and data','统计方法与数据') }}<ArrowRight :size="16"/></a>
      </div>
      <PortalTool kind="research" :zh="zh" compact defer/>
    </section>
    <section class="wrap band boundaries" id="scope">
      <div>
        <h2>{{t('Where it helps','适合的业务')}}</h2>
        <p><CircleCheck/>{{t('One WAN is enough. It doesn’t need its own public IPv4 address.', '单条线路即可，本地 WAN 无需独立公网 IPv4。')}}</p>
        <p><CircleCheck/>{{t('The service reconnects often and faster ports stay faster on retest.','新建连接频繁，复测时仍有延迟优势。')}}</p>
        <p><CircleCheck/>{{t('OpenWrt can originate the connection or forward it.','支持 OpenWrt 本机发起或转发的连接。')}}</p>
        <p><CircleCheck/>{{t('You can try a shared public IP, a routed modem or multiple NAT layers. Start with standard selection if the mapping is stable.','共享公网、光猫路由或多层 NAT 下均可尝试。映射稳定时先用普通优选。')}}</p>
      </div>
      <div>
        <h2>{{t('Limits','适用边界')}}</h2>
        <p><CircleMinus/>{{t('No UDP or IPv6. The router still chooses the WAN.','仅处理 IPv4 TCP，原路由策略决定出口。')}}</p>
        <p><CircleMinus/>{{t('Without a repeatable latency difference, there may be no gain.','延迟优势无法复现时，可能没有收益。')}}</p>
        <p><CircleMinus/>{{t('Judge gains from real TCP handshakes. RTT alone cannot identify the physical path.', '效果看实际业务的 TCP 握手。仅凭 RTT 无法确定物理路径。')}}</p>
        <p><CircleMinus/><span>{{anchorRelease
          ? t('Experimental TCP anchoring is off by default. ', '实验性 TCP 锚定默认关闭。')
          : t('The current release has no TCP anchoring. ', '当前发布版不含 TCP 锚定。')}}<a class="subtle-link" :href="root+'guide/anchor-server'">{{t('Host an anchor', '自托管锚点')}}</a></span></p>
      </div>
    </section>
    <section class="wrap band community" id="community">
      <div><h2>{{ t('Join the project','参与开源项目') }}</h2><p>{{t('Share a reproducible experiment, improve a translation or review the code.', '分享脱敏实验、改进翻译或审阅代码。')}}</p></div>
      <div class="actions">
        <a class="secondary" :href="root+'development/contribute'"><GitPullRequest :size="17"/>{{ t('Contribute','参与贡献') }}</a>
        <a class="primary" :href="repository" target="_blank" rel="noreferrer noopener">GitHub <ArrowUpRight :size="17"/></a>
      </div>
    </section>
  </main>
</template>
