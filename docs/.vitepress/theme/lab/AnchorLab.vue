<script setup lang="ts">
import { computed, onUnmounted, ref } from 'vue'
import { Cable, Pause, Play, RotateCcw, Router, Server, Waypoints } from '@lucide/vue'

const props = defineProps<{ zh: boolean }>()
const t = (zh: string, en: string) => props.zh ? zh : en
const scenarios = computed(() => [
  t('未锚定', 'No anchor'), t('复用映射', 'Shared mapping'),
  t('逐次改写', 'New mapping'), t('锚点断开', 'Anchor lost')
])
const stages = computed(() => [t('建连', 'Open'), t('首测', 'Probe'), t('复测', 'Retest'), t('业务', 'Traffic')])
const mode = ref(1)
const step = ref(3)
const playing = ref(false)
let timer: ReturnType<typeof setInterval> | undefined
function stop() {
  clearInterval(timer)
  playing.value = false
}
function play() {
  if (playing.value) return stop()
  if (step.value === 3) step.value = 0
  playing.value = true
  timer = setInterval(() => {
    if (++step.value === 3) stop()
  }, 1800)
}
function seek(index: number) {
  stop()
  step.value = index
}
function choose(index: number) {
  stop()
  mode.value = index
  step.value = 3
}
onUnmounted(stop)
const lost = computed(() => mode.value === 3 && step.value >= 2)
const local = computed(() => lost.value && step.value === 3 ? '49210' : '61234')
const ports = computed(() => [
  ['—', '30233', '39520', '45318'],
  ['30233', '30233', '30233', '30233'],
  ['30233', '39520', '45318', '51106'],
  ['30233', '30233', '—', '25904']
][mode.value])
const messages = computed(() => [
  [t('未建立锚定', 'No anchor opened'), t('测量后关闭', 'Probe closed'), t('端口重新分配', 'Port reassigned'), t('业务端口再次变化', 'Another new port')],
  [t('空闲连接已建立', 'Idle socket open'), t('首测复用映射', 'Probe reuses mapping'), t('同一锚定仍在', 'Original anchor open'), t('业务复用映射', 'Mapping preserved')],
  [t('空闲连接已建立', 'Idle socket open'), t('业务端点另获端口', 'Different port at service'), t('复测端口变化', 'Retest port changed'), t('锚定存活，映射变化', 'Anchor up, mapping changed')],
  [t('空闲连接已建立', 'Idle socket open'), t('首测复用映射', 'Probe reuses mapping'), t('原记录作废', 'Measurement discarded'), t('业务普通直连', 'Ordinary direct connection')]
][mode.value])
const endpoint = computed(() => step.value === 0 ? t('锚点', 'Anchor') : t('业务端', 'Service'))
const current = computed(() => ports.value[step.value])
</script>

<template>
  <div class="ec-tool mapping" :aria-label="t('TCP 端口映射演示','TCP mapping demo')" role="group">
    <div class="ec-toolbar">
      <span><Cable :size="18" aria-hidden="true" />{{ t('TCP 映射示例','TCP mapping example') }}</span>
      <button type="button" class="run" @click="play">
        <component :is="playing ? Pause : step === 3 ? RotateCcw : Play" :size="15" aria-hidden="true"/>
        {{ playing ? t('暂停','Pause') : step === 3 ? t('重播','Replay') : t('继续','Play') }}
      </button>
    </div>
    <div class="modes" role="group" :aria-label="t('映射方式','Mapping behavior')">
      <button v-for="(name, i) in scenarios" :key="name" type="button" :aria-pressed="mode === i"
        @click="choose(i)">{{ name }}</button>
    </div>
    <div class="diagram" :class="{ halted: current === '—' }">
      <div class="node"><Router :size="21"/>{{ t('本地端口', 'Local port') }}<b>{{ local }}</b></div>
      <i :key="'local'+step+mode" aria-hidden="true"></i>
      <div class="node external"><Waypoints :size="21"/>{{ t('公网端口', 'Public port') }}<b>{{ current }}</b></div>
      <i :key="'remote'+step+mode" aria-hidden="true"></i>
      <div class="node"><Server :size="21"/>{{ endpoint }}<b>{{ step === 0 ? '34125' : '443' }}</b></div>
    </div>
    <div class="result" role="status" aria-live="polite">
      <span class="ec-note">{{ mode === 0 ? t('无锚定','No anchor') : lost ? t('锚定已断','Anchor down') : t('锚定保持','Anchor up') + ' · 30233' }}</span>
      <strong :class="mode === 1 ? 'ec-success' : 'ec-warning'">{{ messages[step] }}</strong>
    </div>
    <div class="stages" role="group" :aria-label="t('演示步骤','Demo steps')">
      <button v-for="(name, i) in stages" :key="name" type="button" :aria-current="step === i ? 'step' : undefined"
        @click="seek(i)">
        {{ name }}<b>{{ i <= step ? ports[i] : '·' }}</b>
      </button>
    </div>
  </div>
</template>

<style scoped src="./tool.css"></style>
<style scoped>
.mapping { overflow: hidden }
.mapping button { min-height: 44px; border-radius: 8px; padding-inline: 8px; font-size: 13px; font-weight: 550 }
.mapping button:hover { background: var(--soft); color: var(--blue) }
.mapping .run {
  display: inline-flex; align-items: center; gap: 6px; padding-inline: 14px;
  background: var(--vp-button-brand-bg); color: var(--vp-button-brand-text)
}
.mapping .run:hover { background: var(--vp-button-brand-hover-bg); color: var(--vp-button-brand-text) }
.modes, .stages { display: grid; grid-template-columns: repeat(4,minmax(0,1fr)); gap: 5px; padding: 14px var(--ec-pad) }
.modes button { border: 1px solid var(--line) }
.modes [aria-pressed="true"], .stages [aria-current] { color: var(--blue); background: var(--tint); box-shadow: inset 0 0 0 1.5px var(--blue) }
.diagram { display: grid; grid-template-columns: auto 1fr auto 1fr auto; align-items: center; padding: 12px var(--ec-pad) }
.node { display: grid; justify-items: center; gap: 4px; font-size: 13px; color: var(--muted) }
.node svg { margin-bottom: 4px; color: var(--ink) }
.mapping b { display: block; font: 600 16px/1.5 var(--mono); color: var(--ink) }
.external svg, .external b, [aria-current] b { color: var(--blue) }
.diagram i { position: relative; height: 2px; background: var(--line); margin: 0 14px }
.diagram:not(.halted) i::after {
  position: absolute; width: 8px; height: 8px; top: -3px; left: 100%; content: '';
  background: var(--blue); border-radius: 50%
}
@keyframes transit { from { left: 0; opacity: 0 } 15%, 85% { opacity: 1 } to { left: 100%; opacity: 0 } }
@media (prefers-reduced-motion: no-preference) {
  .diagram i::after { animation: transit .66s both ease-in-out }
  .diagram i:last-of-type::after { animation-delay: .66s }
}
.result { display: flex; gap: 6px 18px; flex-wrap: wrap; justify-content: center; align-items: baseline; padding: 12px var(--ec-pad) 20px }
.stages { border-top: 1px solid var(--line); background: var(--soft) }
.stages button { min-height: 64px; color: var(--muted) }
.stages button:hover { background: var(--tint) }
.stages b { margin-top: 3px; font-size: 14px }
@container tool (max-width: 530px) {
  .modes { grid-template-columns: repeat(2,minmax(0,1fr)) }
  .stages button { padding-inline: 0; font-size: 12px }
  .node { font-size: 12px }
  .diagram i { margin-inline: 7px }
  .mapping .run { padding-inline: 10px }
}
</style>
