<script setup>
import { computed, onMounted, ref } from 'vue'
import { ArrowUpRight, Check, Copy, Download, ShieldCheck } from '@lucide/vue'
import { copyText } from '../copy'
import { anchorRelease, armKits, fullRelease, kits } from '../lab/selfCheck.js'
import panelRelease from '../../../public/panel-release.json'
const props = defineProps({ zh:Boolean, panel:Boolean, anchor:Boolean })
const info = props.panel ? panelRelease : fullRelease
const asset = name => info.assets.find(a => a.name === name)
const architectures = props.anchor ? anchorRelease.platforms.map(p => p.arch) : [...kits.keys()]
const arch = ref(architectures[0])
const type = ref('kit')
const kit = computed(() => {
  if (props.panel) return asset('ECMPilot-LuCI-v1.0.0-r2-x86_64.tar.gz')
  if (props.anchor) return anchorRelease.platforms.find(p => p.arch === arch.value)[type.value]
  return kits.get(arch.value)
})
const verification = props.anchor ? [anchorRelease.installer, ...anchorRelease.keys]
  : ['SHA256SUMS', 'SHA256SUMS.sig', 'ecmpilot.pub'].map(asset)
const assets = props.anchor ? anchorRelease.files : info.assets
const t = (en, cn) => props.zh ? cn : en
const label = props.panel ? t('LuCI update files', '面板更新文件')
  : props.anchor ? t('Linux Anchor downloads', 'Linux 锚定服务下载') : t('Full installation files', '完整安装文件')
const version = props.panel ? 'LuCI 1.0.0-r2' : props.anchor ? 'Anchor ' + anchorRelease.tag : info.tag
const copied = ref('')
onMounted(() => {
  if (props.panel || props.anchor) return
  const selected = new URLSearchParams(location.hash.slice(1)).get('arch')
  if (kits.has(selected)) arch.value = selected
})
async function copy(entry) {
  try {
    await copyText(entry.sha256)
    if (entry === kit.value) copied.value = entry.name
  } catch {
    if (entry === kit.value) copied.value = 'error'
  }
}
</script>
<template>
  <section class="downloads" :aria-label="label">
    <div v-if="anchor || !panel && armKits.length" class="architecture">
      <label>
        {{ anchor ? t('Linux server CPU', '服务器架构') : t('Package architecture', '软件包架构') }}
        <select v-model="arch" @change="copied = ''">
          <option v-for="name in architectures" :key="name" :value="name">{{ name }}</option>
        </select>
      </label>
      <label v-if="anchor">
        {{ t('File', '下载内容') }}
        <select v-model="type" @change="copied = ''">
          <option value="kit">{{ t('Archive with Compose', '含 Compose 的压缩包') }}</option>
          <option value="binary">{{ t('Standalone executable', '独立程序') }}</option>
        </select>
      </label>
      <p v-if="anchor">x86_64 → amd64 · aarch64 → arm64</p>
      <p v-else>{{ zh ? '逐字匹配 /etc/openwrt_release 中的 DISTRIB_ARCH。' : 'Match DISTRIB_ARCH in /etc/openwrt_release exactly.' }}</p>
      <p v-if="armKits.includes(arch)" class="experimental" role="status">{{ zh ? 'ARM64 实验性支持 · 仅虚拟机验证' : 'Experimental ARM64 · Tested in VMs only' }}</p>
    </div>
    <div class="release-row">
      <div aria-live="polite" aria-atomic="true">
        <b>{{ version }} · {{ arch }}</b>
        <p>{{ anchor ? kit.name : 'OpenWrt / ImmortalWrt' }} · {{(kit.size/1048576).toFixed(2)}} MiB</p>
      </div>
      <a class="primary" :href="kit.url" rel="noopener noreferrer"><Download :size="16"/>{{ panel ? t('Get update','下载更新') : anchor ? t('Download','下载') : t('Get kit','下载套件') }}</a>
    </div>
    <div class="digest">
      <span>SHA-256</span>
      <code>{{kit.sha256}}</code>
      <button class="icon" type="button" :aria-label="t('Copy SHA-256', '复制摘要')" @click="copy(kit)"><Check v-if="copied===kit.name" :size="16"/><Copy v-else :size="16"/></button>
    </div>
    <div class="keys">
      <a v-for="file of verification" :key="file.name" :href="file.url" rel="noopener noreferrer">
        <ShieldCheck :size="15"/>{{file.name}}
      </a>
    </div>
    <p v-if="copied==='error'" role="alert">{{zh?'复制失败，请手动选中并复制摘要。':'Select the checksum to copy it.'}}</p>
    <details>
      <summary>{{zh?'全部文件':'All assets'}} · {{assets.length}}</summary>
      <div v-for="file in assets" class="asset" :key="file.name">
        <a :href="file.url" rel="noopener noreferrer">{{file.name}}</a>
        <span>{{file.size.toLocaleString('en-US')}} B</span><code>{{file.sha256}}</code>
      </div>
    </details>
    <div class="more">
      <a :href="info.url" target="_blank" rel="noopener noreferrer">{{zh?'发布说明':'Release notes'}} <ArrowUpRight :size="16"/></a>
    </div>
  </section>
</template>
<style scoped>
.downloads{border:1px solid var(--line);border-radius:16px;background:var(--soft);padding:22px;font-size:14px}
.release-row,.keys,.more,.more a,.keys a,.digest,.asset{display:flex;align-items:center;gap:12px;flex-wrap:wrap}
.release-row,.more,.asset{justify-content:space-between}
.architecture{border-bottom:1px solid var(--line);margin-bottom:16px;padding-bottom:16px}
.architecture label{display:flex;align-items:center;flex-wrap:wrap;gap:7px 14px;font-weight:550}
.architecture label+label{margin-top:10px}
.architecture select{border:1px solid var(--line);border-radius:8px;padding:9px 12px;max-width:100%;min-height:44px;background:var(--surface);color:var(--ink);font-size:14px}
.architecture p{color:var(--muted);font-size:13px;margin-top:7px;overflow-wrap:anywhere}
.architecture .experimental{color:var(--warning);font-weight:550}
.release-row>div{min-width:0;overflow-wrap:anywhere}
.release-row b{font-size:22px;font-weight:660;letter-spacing:-.024em}
.release-row p{color:var(--muted)}
.digest{padding:5px 10px 5px 14px;border:1px solid var(--line);background:var(--surface);border-radius:9px;margin:18px 0;gap:7px}
.digest span,.asset span{font-size:12px;color:var(--muted)}
.digest code,.asset code{font-size:12px;line-height:1.7;overflow-wrap:anywhere;min-width:0}
.digest code{flex:1}
.keys,.more{gap:10px 20px;overflow-wrap:anywhere}
.downloads a:not(.primary){color:var(--blue);font-weight:550}
.downloads a:hover:not(.primary){text-decoration:underline}
.keys a,.more a{gap:6px;min-height:33px}
details{border-block:1px solid var(--line);padding:12px 0;margin:16px 0}
summary{font-weight:580}
.asset{padding:12px 0;align-items:baseline;gap:5px;overflow-wrap:anywhere}
.asset code{display:block;width:100%}
@media(max-width:560px){.downloads{padding:15px}.architecture select{width:100%}.release-row b{font-size:18px}.release-row .primary{width:100%}.digest span{width:100%}}
</style>
