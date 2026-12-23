<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { Check, Copy, Download, FileText } from '@lucide/vue'
import release from '../../generated/install.json'
import { site } from '../../../../tools/docs/catalog.mjs'
import { tasks } from '../../../../tools/docs/tasks.mjs'
import { copyText } from '../copy.js'
const props = defineProps({ zh:Boolean, install:Boolean })
const selected = ref(props.install ? 'install' : 'overview')
const done = ref('')
const href = computed(() => (props.zh ? '/zh/' : '/en/') + 'ai/' + selected.value + '.txt')
function openTopic() {
  const id = location.hash.slice(1)
  if (Object.hasOwn(tasks, id)) {
    selected.value = id
    done.value = ''
  }
}
onMounted(() => {
  if (props.install) return
  openTopic()
  window.addEventListener('hashchange', openTopic)
})
onUnmounted(() => window.removeEventListener('hashchange', openTopic))
const prompt = computed(() => tasks[selected.value][props.zh ? 3 : 2])
async function copy(what) {
  const url = href.value
  try {
    const reference = props.zh ? '先阅读以下资料，无法访问时请向我索取离线文本。' : 'Read the following pack first. Ask me for its offline text if unavailable.'
    const version = selected.value === 'install' ? 'ECMPilot ' + release.tag + '\n' : ''
    let text = version + reference + '\n' + site + url + '\n\n' + prompt.value
    if (what === 'pack') {
      const response = await fetch(url, { referrerPolicy: 'no-referrer' })
      if (!response.ok || !response.headers.get('content-type')?.includes('text/plain')) throw Error()
      text = await response.text()
    }
    if (url !== href.value) return
    await copyText(text)
    if (url === href.value) done.value = what
  } catch { if (url === href.value) done.value = 'error' }
}
</script>
<template>
  <section class="pack" :class="{ single: install }" :aria-label="zh?'专题资料':'Topic packs'">
    <div v-if="!install" class="choices">
      <button v-for="(pair,key) in tasks" :key="key" :aria-pressed="selected===key" @click="selected=key; done=''">
        {{pair[zh?1:0]}}
      </button>
    </div>
    <div class="prompt">
      <span><FileText :size="15"/>{{ selected }}.txt</span>
      <details v-if="selected === 'install'">
        <summary>{{ zh ? '查看任务' : 'Review the task' }}</summary>
        <p class="checklist">{{prompt}}</p>
      </details>
      <p v-else>{{prompt}}</p>
      <div class="controls">
        <button class="primary" @click="copy('pack')"><Copy :size="16"/>{{zh?'复制整包':'Copy pack'}}</button>
        <button class="secondary" @click="copy('task')">{{ zh?'复制任务':'Copy task' }}</button>
        <a class="secondary" :href="href" download><Download :size="16"/>{{zh?'下载':'Download'}}</a>
      </div>
      <div role="status" v-if="done">
        <template v-if="done==='error'">{{zh?'复制失败，请改用下载功能。':'Copy failed. Download the file instead.'}}</template>
        <template v-else><Check :size="16"/>{{done==='task' ? (zh?'已复制任务':'Task copied') : (zh?'已复制整包':'Pack copied')}}</template>
      </div>
    </div>
  </section>
</template>
<style scoped>
.pack{background:var(--soft);border:1px solid var(--line);border-radius:16px;padding:14px;display:grid;grid-template-columns:minmax(140px,30%) 1fr;gap:14px}
.pack.single{display:block;padding:0;background:transparent;border:0}
.prompt summary{font-weight:580;font-size:15px;color:var(--ink)}
.prompt .checklist{margin-top:12px;white-space:pre-line;font-size:15px;line-height:1.65}
.choices{display:grid;gap:3px}
.choices button{border-radius:8px;font-size:14px;padding:9px 13px;text-align:left;line-height:1.5;color:var(--muted)}
.choices button[aria-pressed=true],.choices button:hover{color:var(--blue);background:var(--surface)}
.choices button[aria-pressed=true]{font-weight:650;box-shadow:inset 3px 0 var(--blue)}
.prompt{border-radius:12px;border:1px solid var(--line);background:var(--surface);padding:clamp(16px,3vw,28px);display:flex;flex-direction:column;justify-content:center;gap:18px;line-height:1.75;font-size:16px;overflow-wrap:anywhere}
.prompt span,.prompt [role=status],.controls{display:flex;align-items:center;gap:8px;flex-wrap:wrap;font-size:14px}
.prompt span{font-family:ui-monospace,monospace;color:var(--muted)}
.prompt [role=status]{color:var(--blue)}
.controls :is(button,a){font-size:13px;min-height:40px;padding-inline:12px}
@media(max-width:720px){.pack{grid-template-columns:1fr;padding:10px;gap:10px}.choices{grid-template-columns:1fr 1fr}.choices button{padding-inline:8px}.controls{gap:6px}.controls :is(button,a){padding-inline:9px}}
</style>
