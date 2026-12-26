import fullRelease from '../../../public/releases.json' with { type: 'json' }

import { anchorAssets } from '../../../../tools/docs/anchor.mjs'

export const anchorRelease = anchorAssets(fullRelease)

// Only exact full-kit names in the published manifest qualify. Never use a
// standalone package or the source archive to infer installation support.
export { fullRelease }
const architectures = ['x86_64', 'aarch64_generic', 'aarch64_cortex-a53', 'aarch64_cortex-a72', 'aarch64_cortex-a76']
export const kits = new Map()
for (const arch of architectures) {
  const file = fullRelease.assets.find(asset => asset.name === 'ECMPilot-' + fullRelease.tag + '-' + arch + '.tar.gz')
  if (file) kits.set(arch, file)
}
export const armKits = [...kits.keys()].filter(arch => arch.startsWith('aarch64_'))
export const memoryTiers = fullRelease.tag !== 'v1.0.0' && kits.has('x86_64')

function blockers(a, t) {
  const notes = []
  if (a.firmware === 'other' || a.release === 'other')
    notes.push(t('支持 OpenWrt 和 ImmortalWrt 24.10、25.12 及实验性 SNAPSHOT。', 'Use OpenWrt or ImmortalWrt 24.10, 25.12 or experimental SNAPSHOT.'))
  if (a.arch === 'arm64' && !armKits.length)
    notes.push(t('ARM64 套件尚未发布。', 'No ARM64 kit has been released.'))
  else if (a.arch === 'other' || (a.arch === 'arm64' && a.packageArch && a.packageArch !== 'unknown' && !armKits.includes(a.packageArch)) ||
    (a.arch === 'x86_64' && !kits.has('x86_64')))
    notes.push(t('没有匹配此架构的套件。', 'No kit matches this architecture.'))
  if (memoryTiers && a.memory === 'small')
    notes.push(t('标称内存低于 256 MiB，未验证。', 'Devices with less than 256 MiB of RAM are untested.'))
  return notes
}

export function checkSteps(t, a = {}) {
  function question(key, label, hint, options, optional = false) {
    return { key, label, hint, options: optional ? options : { ...options, unknown: t('不确定', 'Unsure') }, optional }
  }
  const bypass = a.flow === 'bypass'
  const side = a.uplink === 'side'
  const noControl = side && ['bridge', 'no'].includes(a.control)
  const privateWan = !bypass && !noControl && a.wan === 'private'
  const unsupportedTransport = ['udp', 'ipv6'].includes(a.protocol)
  const steps = [
    {
      title: t('路由器与系统', 'Router and system'),
      questions: [
        question('firmware', t('系统', 'Firmware'), t('在 LuCI「状态 > 概览」查看固件版本。', 'Check the firmware name in LuCI under Status → Overview.'), {
          openwrt: 'OpenWrt', immortalwrt: 'ImmortalWrt', other: t('其他', 'Other')
        }),
        question('release', t('系统版本', 'Release'), t('稳定版按版本号前两段选择。', 'Use the first two numbers for stable releases.'), {
          '24.10': '24.10', '25.12': '25.12', snapshot: 'SNAPSHOT', other: t('其他', 'Other')
        }),
        question('arch', t('处理器架构', 'Processor architecture'), t('查看 /etc/openwrt_release 的 DISTRIB_ARCH。aarch64 属于 ARM64。', 'Read DISTRIB_ARCH in /etc/openwrt_release. An aarch64 build is ARM64.'), {
          x86_64: 'x86_64', arm64: 'ARM64', other: t('其他', 'Other')
        }),
        a.arch === 'arm64' && armKits.length > 0 && question('packageArch', t('软件包架构', 'Package architecture'),
          t('逐字匹配 /etc/openwrt_release 中的 DISTRIB_ARCH。ARM64 仅在虚拟机验证。', 'Match DISTRIB_ARCH in /etc/openwrt_release exactly. ARM64 testing covers virtual machines only.'), {
            ...Object.fromEntries(armKits.map(arch => [arch, arch])), other: t('其他', 'Other')
          }),
        question('memory', t('标称内存', 'Installed RAM'),
          t('按设备标称容量或虚拟机分配量选择。运行时可用内存会随负载变化。', 'Use the installed capacity or RAM assigned to the VM. Available memory varies with load.'), {
            small: memoryTiers ? '≤ 255 MiB' : '≤ 256 MiB',
            low: memoryTiers ? '256–383 MiB' : '257–383 MiB',
            middle: '384–511 MiB', normal: '512–1023 MiB', large: '≥ 1 GiB'
          })
      ].filter(Boolean)
    },
    {
      title: t('网络连接方式', 'Internet connection'),
      questions: [
        question('flow', t('待优化的服务通过哪台设备联网？', 'Which device connects this service to the internet?'),
          t('看这条连接实际经过的设备。只用这台路由器查询域名，选「走其他路由器」。', 'Follow the connection itself. If this router only handles DNS, choose another router.'), {
            forward: t('电脑或手机经这台路由器', 'Computer or phone via this router'),
            local: t('代理或 VPN 在路由器上运行', 'Proxy or VPN runs on this router'),
            bypass: t('走其他路由器', 'Via another router')
          }),
        !bypass && question('uplink', t('这台 OpenWrt 如何连接互联网？', 'How does this router get online?'),
          t('查看「网络 > 接口」。PPPoE 是拨号，DHCP 是自动分配。光猫只做桥接时，按路由器的连接方式选。', 'Check Network → Interfaces. PPPoE means dial-up and DHCP means automatic assignment. For a bridged modem, choose the router’s own connection method.'), {
            dial: t('直接拨号', 'Dials the ISP'),
            auto: t('运营商自动分配', 'Automatic IP from ISP'),
            static: t('运营商指定静态地址', 'Static IP from ISP'),
            behind: t('接在光猫或其他路由器后', 'Behind a modem or router'),
            side: t('旁路由', 'Side router')
          }),
        !bypass && side && question('control', t('旁路由能为这条连接分配端口吗？', 'Can the side router assign the outgoing port?'),
          t('核对这台设备是否发起连接或执行源地址转换（SNAT）。只做桥接、旁听或域名解析无法分配端口。', 'Check whether this device originates the connection or applies source NAT (SNAT). A bridge, traffic monitor or DNS server alone cannot assign ports.'), {
            yes: t('可以分配', 'Yes'), bridge: t('只桥接或旁听', 'Bridge or tap only'), no: t('不能分配', 'No')
          }),
        !bypass && !noControl && question('wan', t('这台路由器是否拥有公网 IPv4 地址？', 'Does this router have a public IPv4 address?'),
          t('在「网络 > 接口」查看当前线路的 WAN IPv4，并与对外公网地址比对。10.0.0.0/8、172.16.0.0/12、192.168.0.0/16 为私网地址，100.64.0.0/10 为共享地址。', 'In Network → Interfaces, compare the active WAN IPv4 with the public address seen on that same connection. Private ranges are 10.0.0.0/8, 172.16.0.0/12 and 192.168.0.0/16. The shared range is 100.64.0.0/10.'), {
            public: t('固定公网 IPv4', 'Static public IPv4'),
            dynamic: t('动态公网 IPv4', 'Dynamic public IPv4'),
            private: t('私网或共享地址', 'Private or shared IP'),
            none: t('仅 IPv6 或无 IPv4', 'IPv6 only or no IPv4')
          }),
        privateWan && question('nat', t('哪台设备把地址转换为公网地址？', 'Where does the address change to a public IP?'),
          t('查看光猫或上级路由器的外网地址。运营商共享地址常见于 CGNAT，经过多次转换则选「多层转换」。', 'Check the modem or upstream router’s WAN address. An ISP may share a public IP using CGNAT. Choose multiple layers for more than one translation.'), {
            single: t('光猫或上级路由器', 'Modem or router'), cgnat: t('运营商', 'ISP'), multi: t('多层转换', 'Multiple layers')
          }),
        privateWan && question('mapping', t('不用锚定，间隔重连后公网地址和端口稳定吗？', 'Without an anchor, do the public IP and port stay the same after idle gaps?'),
          t('获准后，在同一线路用相同源端口间隔重连同一目标。请服务方比对首测、复测与实际业务记录。', 'With permission, reconnect to the same endpoint from the same WAN and source port after different idle times. Compare the first probe, retests and real traffic in the server logs.'), {
            stable: t('稳定，端口未改写', 'Stable, original port'),
            translated: t('稳定，端口固定改写', 'Stable, rewritten port'),
            unstable: t('地址或端口常变化', 'IP or port often changes'),
            untested: t('尚未核实', 'Not verified')
          }, true),
        privateWan && a.mapping === 'unstable' && question('anchor', t('保持锚定连接时，业务服务器确认复用了吗？', 'With an anchor open, did the service confirm reuse?'),
          t('由业务服务器核对探测和实际连接的公网地址与端口。仅两处回显一致，无法证明业务复用或延迟改善。', 'Check the public IP and port of probes and real connections at the service. Matching replies from two echo endpoints prove neither reuse by the service nor lower latency.'), {
            verified: t('业务确认复用', 'Service confirmed reuse'),
            failed: t('业务确认仍变化', 'Service still sees changes'),
            echo: t('仅两处回显一致', 'Only echo endpoints match'),
            untested: t('尚未核实', 'Not verified')
          }, true)
      ].filter(Boolean)
    },
    {
      title: t('待优化服务', 'Your service'),
      questions: [
        question('service', t('服务类型', 'Service type'),
          t('选择与远端服务器建立连接的应用。', 'Choose the application that connects to the remote server.'), {
            proxy: t('代理', 'Proxy'), vpn: 'VPN', remote: t('远程访问', 'Remote access'), api: t('接口或数据库', 'API or database'), other: t('其他', 'Other')
          }),
        question('protocol', t('服务实际使用什么协议？', 'Which protocol connects to the server?'),
          t('查看客户端到服务器的外层协议。隧道内的 TCP 也可能由 UDP 承载。', 'Check the outer transport in the client settings. A UDP tunnel can carry TCP inside.'), {
            tcp: 'IPv4 TCP', udp: 'UDP / QUIC', ipv6: 'IPv6'
          }),
        !unsupportedTransport && question('endpoint', t('服务器地址、端口和出口线路能确定吗？', 'Can you pin down the server, port and internet connection?'),
          t('需要确定公网 IPv4、TCP 端口和实际线路。单线可用。多线要确认该服务走哪条线路。域名需核对实际连接的地址。', 'Confirm the public IPv4 address, TCP port and outgoing WAN. One WAN works. With several, identify which one carries this service. For a hostname, check the IP actually used.'), {
            fixed: t('地址、端口和线路固定', 'Fixed IP, port and WAN'),
            dns: t('域名地址已核实，端口和线路固定', 'Verified IP for hostname, fixed port and WAN'),
            hostname: t('只知道域名', 'Only know the hostname'),
            variable: t('地址或端口不固定', 'IP or port varies'),
            unpinned: t('线路不固定', 'WAN varies')
          }),
        !unsupportedTransport && question('permission', t('服务方允许定期探测吗？', 'Does the provider allow periodic latency tests?'),
          t('探测会定期建立 TCP 连接，握手后立即关闭。观察模式也会发起探测。', 'Each test opens a TCP connection and closes it immediately after the handshake. Observe mode also runs tests.'), {
            yes: t('允许', 'Allowed'), no: t('不允许', 'Denied')
          })
      ].filter(Boolean)
    },
    {
      title: t('预期优化效果', 'Potential gains'),
      questions: [
        question('frequency', t('新建连接的频率如何？', 'How often do new connections start?'),
          t('按外层 TCP 连接计数。一条隧道内的多次请求只算一次建连。', 'Count outer TCP connections. Many requests over the same tunnel count as one connection.'), {
            frequent: t('经常新建', 'Frequently'), occasional: t('偶尔新建', 'Occasionally'), reuse: t('长期复用一条连接', 'One long-lived connection')
          }),
        question('delay', t('连接同一服务器时，延迟差别明显吗？', 'Do you see clear latency differences on the same server?'),
          t('同一线路、同一目标，换源端口后多次复测。偶尔一次快慢变化可能只是网络抖动。', 'Change only the source port. Retest on the same WAN and server. A single difference may be jitter.'), {
            repeatable: t('换端口能重复出现', 'Repeatable by port'), jitter: t('偶尔波动', 'Occasional spikes'),
            none: t('差别不明显', 'No clear gap'), untested: t('尚未测试', 'Not tested')
          })
      ]
    }
  ]
  if (blockers(a, t).length) return steps.slice(0, 1)
  if (bypass || noControl || a.wan === 'none' || (privateWan && a.mapping === 'unstable' && a.anchor === 'failed')) return steps.slice(0, 2)
  if (unsupportedTransport || a.permission === 'no' || ['variable', 'unpinned'].includes(a.endpoint)) return steps.slice(0, 3)
  return steps
}

export function assess(a, t) {
  const compatibility = ['compatibility', t('系统要求', 'System requirements')]
  const preflight = ['start/preflight', t('安装检查', 'Preflight checks')]
  const service = ['start/prepare', t('核对业务', 'Check the service')]
  const route = ['start/preflight#' + t('看连接经过哪台设备', 'trace-the-connection'), t('核对网络', 'Check the connection')]
  const line = ['practice/multi-wan', t('核对线路', 'Check the WAN')]
  const wan = ['start/preflight#' + t('核对-wan-ipv4', 'compare-wan-ipv4-addresses'), t('核对地址', 'Check the address')]
  const dns = ['practice/dynamic-ip', t('核对域名', 'Check DNS')]
  const nat = ['guide/cgnat#tcp-check', t('核对映射', 'Check TCP mapping')]
  const anchorGuide = ['guide/cgnat', t('锚定指南', 'Anchor guide')]
  const experiment = ['evaluation/experiment', t('自测指南', 'Test for a gain')]
  const unstable = a.wan === 'private' && a.mapping === 'unstable'
  const unknown = (...keys) => keys.some(key => !a[key] || a[key] === 'unknown')

  const system = { key: 'system', title: t('系统兼容性', 'System compatibility'), notes: blockers(a, t) }
  const network = { key: 'network', title: t('网络部署条件', 'Network readiness'), notes: [] }
  const benefit = { key: 'benefit', title: t('优化收益预期', 'Expected benefit'), notes: [] }

  if (system.notes.length) {
    system.state = 'stop'
    system.label = t('超出发布范围', 'Outside release scope')
  } else {
    const unsure = unknown('firmware', 'release', 'arch', 'memory')
    const arm = a.arch === 'arm64'
    const checkRAM = !memoryTiers && ['small', 'low', 'middle'].includes(a.memory)
    system.state = unsure || arm || checkRAM ? 'review' : 'pass'
    system.label = system.state === 'pass' ? t('符合发布范围', 'Within release scope') : t('需核实', 'Check first')
    if (unsure)
      system.notes.push(t('在系统概览核对设备信息。', 'Confirm the system and device details in LuCI.'))
    if (arm && unknown('packageArch'))
      system.notes.push(t('核对 DISTRIB_ARCH 的完整值。', 'Check the exact DISTRIB_ARCH value.'))
    else if (arm) {
      if (!unsure) system.label = t('实验性支持', 'Experimental')
      system.notes.push(t('仅虚拟机验证，实板兼容性待确认。', 'Tested in VMs only. Board compatibility is unverified.'))
    }
    if (a.release === 'snapshot') {
      system.state = 'review'
      if (!unsure) system.label = t('实验性支持', 'Experimental')
      system.notes.push(t('核对包管理器及内核版本。', 'Check the package manager and kernel version.'))
    }
    if (memoryTiers && !unknown('memory')) {
      const advice = {
        low: t('轻量使用，留意可用内存。', 'Use light workloads and check available RAM.'),
        middle: t('适合少量目标，留意可用内存。', 'Use a few targets and check available RAM under load.'),
        normal: t('达到推荐内存容量。', 'Meets the recommended RAM capacity.'),
        large: t('内存充裕。', 'Ample installed RAM.')
      }
      system.notes.push(advice[a.memory])
    } else if (checkRAM) {
      const advice = {
        small: t('总内存不超过 256 MiB，探测暂停后可能无法恢复。', 'At 256 MiB or less, tests may fail to resume after a pause.'),
        low: t('内存偏少，建议至少 512 MiB。', 'Memory is tight. Aim for at least 512 MiB.'),
        middle: t('轻负载下可用内存宜超过 256 MiB。', 'For light loads, check that more than 256 MiB remains available.')
      }
      system.notes.push(advice[a.memory])
    } else if (!unsure && !arm) {
      system.notes.push(t('安装前核对内核、依赖和空间。', 'Check the kernel, dependencies and free space before installing.'))
    }
  }

  function issue(state, link, note) {
    if (!network.state || (state === 'stop' && network.state !== 'stop')) {
      network.state = state
      network.link = link
    }
    network.notes.push(note)
  }
  if (system.state === 'stop') {
    network.state = 'review'
    network.label = t('未评估', 'Not assessed')
  } else {
    const side = a.uplink === 'side'
    if (a.flow === 'bypass')
      issue('stop', route, t('连接绕过了这台路由器。', 'Traffic bypasses this router.'))
    if (side && ['bridge', 'no'].includes(a.control))
      issue('stop', route, t('旁路由无法分配源端口。', 'The side router cannot assign source ports.'))
    if (a.wan === 'none' || ['udp', 'ipv6'].includes(a.protocol))
      issue('stop', service, t('仅支持 IPv4 TCP 连接。', 'The connection must use IPv4 TCP.'))
    if (unstable && a.anchor === 'failed')
      issue('stop', nat, t('普通重连和锚定后，业务端看到的映射都不稳定。', 'The service sees changing mappings both with and without an anchor.'))
    if (a.permission === 'no')
      issue('stop', service, t('未获许可，请保持停用。', 'Keep testing disabled without permission.'))
    if (a.endpoint === 'variable')
      issue('stop', service, t('需要稳定的服务器地址和端口。', 'Use a stable server IP and port.'))
    if (a.endpoint === 'unpinned')
      issue('stop', line, t('先固定服务使用的线路。', 'Pin the service to one WAN.'))

    if (network.state === 'stop') {
      network.label = t('当前环境不适用', 'Not suitable in this setup')
    } else {
      if (unknown('permission'))
        issue('review', service, t('观察模式也需探测许可。', 'Observe mode also needs permission.'))
      if (unknown('flow', 'uplink') || (side && unknown('control')))
        issue('review', route, t('核对连接经过的设备和端口分配。', 'Check which router handles the connection and assigns ports.'))
      if (unknown('wan'))
        issue('review', wan, t('比对同一线路的内外地址。', 'Compare the WAN and public IPs on the same connection.'))
      if (a.wan === 'private' && !unstable && !['stable', 'translated'].includes(a.mapping))
        issue('review', nat, t('间隔重连，核对业务端看到的公网地址和端口。', 'Reconnect after idle gaps and compare the public IP and port at the service.'))
      if (a.endpoint === 'hostname')
        issue('review', dns, t('核实域名实际连接的 IPv4。', 'Identify the IPv4 address the client uses.'))
      if (unknown('service', 'protocol', 'endpoint'))
        issue('review', service, t('核实服务协议、目标和线路。', 'Confirm the protocol, endpoint and WAN.'))
      if (network.state === 'review' || system.state !== 'pass') {
        network.state = 'review'
        network.label = t('需进一步检查', 'Further checks needed')
        if (!network.notes.length)
          network.notes.push(t('先核对系统兼容性。', 'Confirm system compatibility first.'))
      } else if (unstable) {
        if (a.anchor === 'verified') {
          network.state = 'pass'
          network.label = t('支持锚定优化', 'TCP anchoring supported')
          network.notes.push(t('已确认业务复用，延迟收益另测。', 'The service confirms reuse. Measure latency separately.'))
        } else {
          network.state = 'review'
          network.label = t('可尝试锚定优化', 'Try TCP anchoring')
          network.link = nat
          network.notes.push(t('用实际业务核对 TCP 映射复用。', 'Verify TCP mapping reuse at the actual service.'))
        }
        network.notes.push(anchorRelease
          ? t('锚定默认关闭，逐目标开启。', 'Anchoring is off by default. Enable it per target.')
          : t('当前发布版不含锚定。', 'The current release does not include anchoring.'))
      } else {
        network.state = 'pass'
        network.label = t('支持普通优选', 'Standard selection supported')
        network.notes.push(t('安装前确认能分配源端口。', 'Check source port control before installing.'))
      }
      if (a.wan === 'dynamic')
        network.notes.push(t('公网地址变化后会重新学习。', 'A public IP change triggers fresh measurements.'))
      if (a.endpoint === 'dns')
        network.notes.push(t('域名换址后核对新地址与许可。', 'Recheck the IP and permission after DNS changes.'))
    }
  }

  const ready = system.state === 'pass' && network.state === 'pass'
  let next = preflight
  if (!ready) {
    benefit.state = 'review'
    benefit.label = t('暂不评估', 'Pending checks')
    benefit.notes.push(t('先核实系统和网络条件。', 'Resolve the system and network checks first.'))
    next = system.state === 'pass' ? network.link : compatibility
  } else if (a.frequency === 'reuse' || a.frequency === 'occasional' || a.delay === 'none') {
    benefit.state = 'limited'
    benefit.label = t('收益可能有限', 'Limited potential')
    if (a.frequency === 'reuse' || a.frequency === 'occasional')
      benefit.notes.push(t('很少新建，已有连接不会迁移。', 'Few new connections. Existing sessions stay in place.'))
    if (a.delay === 'none')
      benefit.notes.push(t('未观察到明显延迟差。', 'No clear latency gap was observed.'))
    next = ['troubleshooting/benefit', t('收益排查', 'Review limited gains')]
  } else if (a.delay !== 'repeatable' || a.frequency !== 'frequent') {
    benefit.state = 'review'
    benefit.label = t('有待测量', 'Needs testing')
    benefit.notes.push(a.delay === 'jitter'
      ? t('偶尔波动不足以判断收益。', 'Occasional spikes cannot establish a gain.')
      : t('记录新建次数，换端口复测。', 'Count new connections and retest different ports.'))
    next = experiment
  } else {
    benefit.state = 'pass'
    benefit.label = t('值得验证', 'Worth testing')
    benefit.notes.push(t('先观察一个目标，比较实际握手。', 'Observe one target and compare real handshakes.'))
  }
  if (ready && unstable) next = anchorGuide
  return { parts: [system, network, benefit], next }
}
