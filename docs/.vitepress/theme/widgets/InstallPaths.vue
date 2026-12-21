<script setup>
import { computed } from 'vue'
import { Bot, ChevronRight, PackageOpen, SquareTerminal } from '@lucide/vue'
import release from '../../generated/install.json'

const props = defineProps({ zh: Boolean })
const t = (en, zh) => props.zh ? zh : en
const guide = computed(() => props.zh ? '/zh/install' : '/en/install')
const choices = computed(() => [
  {
    icon: SquareTerminal, destination: release.quick ? '#quick-install' : '',
    title: t('One-click install', '一键安装'),
    detail: release.quick ? t('Verify and open the menu', '验签后进入菜单')
      : t('No script for ' + release.tag, release.tag + ' 暂无脚本')
  },
  {
    icon: Bot, destination: '#ai-install',
    title: t('AI agent', 'AI 辅助'), detail: t('Copy a setup task', '复制安装任务')
  },
  {
    icon: PackageOpen, destination: '#manual-install',
    title: t('Manual / offline', '手动安装'), detail: t('Verify a signed kit', '下载或离线验签')
  }
])
</script>

<template>
  <nav class="install-paths" :aria-label="t('Router installation methods', '路由器安装方式')">
    <component v-for="item in choices" :key="item.title"
      :is="item.destination ? 'a' : 'div'" :href="item.destination ? guide + item.destination : undefined"
      :class="{ unavailable: !item.destination }">
      <component :is="item.icon" :size="20" aria-hidden="true" />
      <strong>{{ item.title }}</strong>
      <span>{{ item.detail }}</span>
      <ChevronRight v-if="item.destination" :size="16" aria-hidden="true" />
    </component>
  </nav>
</template>

<style scoped>
.install-paths{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,188px),1fr));gap:12px;margin:18px 0}
.install-paths>*{display:grid;grid-template-columns:auto 1fr auto;column-gap:10px;row-gap:5px;align-items:center;padding:18px 15px;line-height:1.45;border-radius:13px;border:1px solid var(--line);background:var(--surface);color:var(--ink)}
.install-paths a:hover{background:var(--tint);border-color:var(--blue)}
.install-paths svg{color:var(--blue)}
.install-paths svg:last-child{grid-row:1/3;grid-column:3}
.install-paths strong{font-weight:620;font-size:16px}
.install-paths span{grid-column:2;font-size:13px;color:var(--muted)}
.install-paths .unavailable{background:var(--soft)}
.install-paths .unavailable,.install-paths .unavailable svg{color:var(--muted)}
@media(max-width:650px){
  .install-paths{grid-template-columns:1fr;gap:8px}
  .install-paths>*{padding:12px 14px;row-gap:1px}
}
</style>
