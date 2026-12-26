<script setup>
import { computed, ref } from 'vue'
import { CircleCheck, CircleAlert, Download } from '@lucide/vue'
import { armKits, kits, memoryTiers } from '../lab/selfCheck.js'

const props = defineProps({ zh:Boolean })
const t = (en, cn) => props.zh ? cn : en
const firmware = ref('OpenWrt')
const family = ref('25.12')
const arch = ref('x86_64')
const versions = {
  OpenWrt: { '25.12':'25.12.7', '24.10':'24.10.8' },
  ImmortalWrt: { '25.12':'25.12.2', '24.10':'24.10.7' }
}
const architectures = [...kits.keys()]
const verified = computed(() => versions[firmware.value]?.[family.value])
const snapshot = computed(() => family.value === 'SNAPSHOT' && firmware.value !== 'other')
const available = computed(() => (snapshot.value || !!verified.value) && kits.has(arch.value))
const experimental = computed(() => snapshot.value || armKits.includes(arch.value))
const download = computed(() => (props.zh ? '/zh/download' : '/en/download') +
  (armKits.includes(arch.value) ? '#arch=' + arch.value : ''))
const result = computed(() => {
  if (!verified.value && !snapshot.value)
    return [t('Unsupported','不支持'), t('Choose a supported stable release of OpenWrt or ImmortalWrt.', '请选择支持的 OpenWrt 或 ImmortalWrt 稳定版。')]
  if (!available.value)
    return [t('No matching kit','暂无匹配套件'), t('Check DISTRIB_ARCH before installing.', '安装前核对 DISTRIB_ARCH。')]
  if (snapshot.value)
    return [t('Experimental SNAPSHOT', '快照版实验支持'), t('Check apk or opkg and matching kernel feeds.', '核对包管理器及内核版本。')]
  const release = firmware.value + ' ' + verified.value + ' · ' + (family.value === '25.12' ? 'APK' : 'IPK')
  if (experimental.value)
    return [t('Experimental ARM64','ARM64 实验性支持'), release + t(' · VM tests only. Physical boards are unverified.', ' · 仅虚拟机验证，实板未验证。')]
  return [t('Supported','支持安装'), t('Verified on ', '已验证 ') + release + ' · ' + arch.value]
})
const reserves = [
  ['192 < T ≤ 256', 64, 32],
  ['256 < T ≤ 384', 96, 48],
  ['384 < T ≤ 512', 128, 64],
  ['512 < T ≤ 768', 192, 96],
  ['T > 768', 256, 128]
]
</script>
<template>
  <div class="compat">
    <div class="pick">
      <label>{{ t('Firmware','系统') }}
        <select v-model="firmware"><option>OpenWrt</option><option>ImmortalWrt</option><option value="other">{{ t('Other','其他') }}</option></select>
      </label>
      <label>{{ t('Release family','版本系列') }}
        <select v-model="family"><option>25.12</option><option>24.10</option><option>SNAPSHOT</option><option value="other">{{ t('Other','其他') }}</option></select>
      </label>
      <label>{{ t('Package architecture','软件包架构') }}
        <select v-model="arch"><option v-for="a in architectures" :key="a" :value="a">{{ a }}</option><option value="other">{{t('Other','其他')}}</option></select>
      </label>
    </div>
    <p v-if="armKits.length" class="arch-tip">{{ t('Match DISTRIB_ARCH in /etc/openwrt_release exactly.', '请逐字匹配 /etc/openwrt_release 中的 DISTRIB_ARCH。') }}</p>
    <div class="outcome" role="status">
      <component :is="available && !experimental ? CircleCheck : CircleAlert" :size="20" :class="{ good:available && !experimental }"/>
      <div><strong>{{ result[0] }}</strong><p>{{result[1]}}</p></div>
      <a v-if="available" :href="download"><Download :size="15"/>{{ t('Download','下载') }}</a>
    </div>
    <details v-if="memoryTiers" class="memory">
      <summary>{{ t('RAM · 256 MiB minimum, 512 MiB recommended', '标称内存 · 最低 256 MiB，推荐 512 MiB') }}</summary>
      <p>{{ t('The system selects a tier by visible RAM (MemTotal). Available RAM (MemAvailable) below the thresholds triggers a warning or pause.', '按系统可见总内存分档。当可用内存低于对应阈值时，将触发预警或暂停探测。') }}</p>
      <table>
        <caption>{{ t('Memory thresholds in MiB', '内存阈值（MiB）') }}</caption>
        <thead><tr><th scope="col">{{ t('Visible RAM (T)', '可见总量 T') }}</th><th scope="col">{{ t('Warn', '预警') }}</th><th scope="col">{{ t('Pause', '暂停') }}</th></tr></thead>
        <tbody><tr v-for="[range, warn, stop] in reserves" :key="range"><th scope="row">{{ range }}</th><td>{{ warn }}</td><td>{{ stop }}</td></tr></tbody>
      </table>
      <p>{{ t('At 192 MiB or less, or with no total reported, the thresholds stay at 256 / 128 MiB.', '可见总量不超过 192 MiB 或读取失败时，沿用 256 / 128 MiB。') }}</p>
    </details>
  </div>
</template>
<style scoped>
.compat{padding:20px;border:1px solid var(--line);border-radius:15px;background:var(--soft)}
.pick{display:grid;grid-template-columns:1fr .9fr 1.34fr;gap:12px}
label{display:grid;gap:6px;color:var(--muted);font-size:13px;font-weight:550;min-width:0}
select{max-width:100%;width:100%;min-width:0;border:1px solid var(--line);border-radius:8px;padding:10px;font-size:14px;line-height:1.45;background:var(--surface);color:var(--ink);min-height:44px}
.outcome{display:flex;align-items:flex-start;gap:11px;margin-top:17px;border-top:1px solid var(--line);padding-top:17px;font-size:14px}
.outcome>svg{color:var(--warning);margin-top:2px}
.outcome>.good{color:var(--success)}
.outcome div{flex:1;min-width:0;overflow-wrap:anywhere}
.outcome p{color:var(--muted);margin-top:4px}
.outcome a{display:inline-flex;align-items:center;gap:6px;color:var(--blue);font-weight:550;padding:3px}
.arch-tip,.memory p,.memory caption{color:var(--muted);font-size:13px;margin-top:9px;overflow-wrap:anywhere}
.memory{border-top:1px solid var(--line);margin-top:15px;padding-top:13px;font-size:14px}
.memory summary{font-weight:580;cursor:pointer}
.memory table{width:100%;border-collapse:collapse;font-variant-numeric:tabular-nums}
.memory caption{text-align:left;padding-top:8px}
.memory :is(th,td){text-align:right;padding:6px;border-bottom:1px solid var(--line)}
.memory th:first-child{text-align:left}
.memory tbody th{font-weight:400;white-space:nowrap}
@media(max-width:740px){.pick{grid-template-columns:1fr 1fr}.pick label:last-child{grid-column:1/-1}.compat{padding:14px}.outcome{flex-wrap:wrap}.outcome a{margin-left:auto}}
</style>
