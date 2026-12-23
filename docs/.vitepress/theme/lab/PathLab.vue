<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, useId, watch } from 'vue'
import { scenarios, simulate, type Handshake, type Network } from './simulation'

const props = defineProps<{ zh: boolean }>()
const t = (zh: string, en: string) => props.zh ? zh : en
const id = useId()
const root = ref<HTMLElement>()
const params = ref({ ...scenarios[0] })
const presets = computed(() => [
  t('跨境线路', 'Long haul'), t('低延迟', 'Low latency'),
  t('高抖动', 'High jitter'), t('无 ECMP', 'No ECMP'),
])
const compactPresets = computed(() => [t('跨境', 'Long haul'), t('低延迟', 'Local'), t('高抖动', 'Jitter'), t('无 ECMP', 'No ECMP')])
const fields = computed(() => [
  { key: 'paths', label: t('路径数', 'Paths'), min: 1, max: 8 },
  { key: 'base', label: t('基础 RTT', 'Base RTT'), min: 10, max: 300, unit: 'ms' },
  { key: 'spread', label: t('路径差异', 'Path spread'), min: 0, max: 50, unit: 'ms' },
  { key: 'jitter', label: t('抖动', 'Jitter'), min: 0, max: 20, unit: 'ms' },
  { key: 'probes', label: t('探索端口', 'Ports to probe'), min: 16, max: 512 },
] as const)
const preset = computed(() => scenarios.findIndex(s => fields.value.every(f => s[f.key] === params.value[f.key])))
const steps = computed(() => [
  t('普通连接', 'Baseline'), t('主动探索', 'Explore'), t('独立复测', 'Recheck'),
  t('分配端口', 'Assign'), t('收益对比', 'Compare'),
])
const shortSteps = computed(() => [
  t('普通', 'Start'), t('探索', 'Probe'), t('复测', 'Verify'), t('分配', 'Assign'), t('对比', 'Result'),
])
const model = computed(() => simulate(params.value))
const original = computed(() => model.value.ordinary(0))
const next = ref<(Handshake & { kind: 'preferred' | 'ordinary' | 'fallback' }) | null>(null)
const enabled = ref(true)
const taken = ref(0)
let ordinaryCount = 0
const stage = ref(0)
const picked = ref<number | null>(null)
const panel = ref<'settings' | 'data' | null>(null)
const playing = ref(true)
const reduced = ref(false)
const mounted = ref(false)
const visible = ref(false)
const onScreen = ref(false)
const active = computed(() => playing.value && visible.value && onScreen.value && !reduced.value)
const durations = [3100, 3600, 4100, 3500, 3700]
const ms = (n: number) => n.toFixed(2) + ' ms'
const gain = computed(() => next.value ? (original.value.ms - next.value.ms) / original.value.ms * 100 : 0)
const percent = computed(() => {
  const amount = Number(gain.value.toFixed(2))
  return (amount > 0 ? '+' : '') + amount.toFixed(2) + '%'
})
const mapHeight = computed(() => Math.max(210, 45 + params.value.paths * 50))
const y = (i: number) => mapHeight.value / 2 + (i - (params.value.paths - 1) / 2) * 50
function line(i: number, narrow = false) {
  const mid = mapHeight.value / 2, row = y(i)
  if (narrow) return 'M105 ' + mid + ' H156 C198 ' + mid + ' 181 ' + row + ' 232 ' + row +
    ' H768 C819 ' + row + ' 802 ' + mid + ' 844 ' + mid + ' H895'
  return 'M105 ' + mid + ' C235 ' + mid + ' 226 ' + row + ' 350 ' + row +
    ' H650 C774 ' + row + ' 765 ' + mid + ' 895 ' + mid
}

function issue() {
  const entry = enabled.value && model.value.pool[taken.value]
  if (entry) {
    taken.value++
    next.value = { ...entry, kind: 'preferred' }
  } else {
    next.value = { ...model.value.ordinary(++ordinaryCount), kind: enabled.value ? 'fallback' : 'ordinary' }
  }
}

let timer: ReturnType<typeof setTimeout> | undefined
let started = 0
let remaining = durations[0]
function suspend() {
  if (timer === undefined) return
  clearTimeout(timer)
  timer = undefined
  remaining = Math.max(0, remaining - (performance.now() - started))
}
function resume() {
  if (!active.value || timer !== undefined) return
  started = performance.now()
  timer = setTimeout(() => {
    timer = undefined
    show((stage.value + 1) % durations.length)
  }, remaining)
}
watch(active, live => live ? resume() : suspend(), { flush: 'sync' })

function resetFlows() {
  next.value = null
  ordinaryCount = 0
  taken.value = 0
}
function show(n: number) {
  suspend()
  stage.value = n
  picked.value = null
  if (n < 3) resetFlows()
  else if (!next.value) issue()
  remaining = durations[n]
  resume()
}
function jump(n: number) {
  playing.value = false
  show(n)
}
function replay() {
  show(0)
  playing.value = !reduced.value
}
function togglePlayback() {
  picked.value = null
  if (reduced.value) jump((stage.value + 1) % durations.length)
  else playing.value = !playing.value
}
function connect() {
  playing.value = false
  issue()
  show(4)
}
function change(value: Network) {
  params.value = { ...value }
  resetFlows()
  jump(4)
}
function edit(key: keyof Network, event: Event) {
  const input = event.target as HTMLInputElement
  const value = input.value === '' ? params.value[key] : Math.min(+input.max, Math.max(+input.min, Math.round(input.valueAsNumber)))
  input.value = String(value)
  if (value !== params.value[key]) change({ ...params.value, [key]: value })
}
function inspect(i: number) {
  playing.value = false
  picked.value = picked.value === i ? null : i
}
function expand(name: 'settings' | 'data') {
  panel.value = panel.value === name ? null : name
  if (panel.value) playing.value = false
}

let observer: IntersectionObserver | undefined
let motion: MediaQueryList | undefined
function checkVisibility() { visible.value = !document.hidden }
function checkMotion() {
  reduced.value = Boolean(motion?.matches)
  if (reduced.value) jump(4)
}
onMounted(() => {
  mounted.value = true
  motion = window.matchMedia('(prefers-reduced-motion: reduce)')
  checkMotion()
  checkVisibility()
  motion.addEventListener('change', checkMotion)
  document.addEventListener('visibilitychange', checkVisibility)
  if (typeof IntersectionObserver !== 'undefined') {
    observer = new IntersectionObserver(entries => { onScreen.value = entries[0].isIntersecting })
    observer.observe(root.value!)
  } else {
    onScreen.value = true
  }
})
onUnmounted(() => {
  suspend()
  observer?.disconnect()
  motion?.removeEventListener('change', checkMotion)
  document.removeEventListener('visibilitychange', checkVisibility)
})

const destination = computed(() => preset.value === 0 ? t('法兰克福', 'Frankfurt') : t('服务端', 'Server'))
const source = computed(() => preset.value === 0 ? t('北京', 'Beijing') : t('网关', 'Gateway'))
const lanes = computed(() => model.value.lanes.map(lane => {
  const old = lane.index === original.value.path
  const fresh = lane.index === next.value?.path
  const fast = fresh && next.value?.kind === 'preferred'
  const slow = params.value.paths > 1 && params.value.spread > 0 && lane.index === params.value.paths - 1
  const probing = stage.value === 1 || (stage.value === 2 && lane.shortlisted > 0)
  let label = slow ? t('较慢', 'Slower') : t('备选', 'Idle')
  if (old) label = t('原连接', 'Old')
  if (fresh) label = old ? t('新旧同路', 'Both') : t('新连接', 'New')
  if (stage.value === 1) label = t(lane.tested + ' 次', lane.tested + ' tests')
  if (stage.value === 2) label = lane.shortlisted ? lane.accepted + ' / ' + lane.shortlisted : t('未入围', 'Skipped')
  const tone = probing ? 'scan' : fast ? 'fast' : fresh ? 'scan' : old ? 'old' : slow ? 'slow' : 'idle'
  return { ...lane, slow, labelText: label, tone, active: probing || old || fresh, probing }
}))
const story = computed(() => {
  const { checks, pool, lanes } = model.value
  if (picked.value !== null) {
    const l = lanes[picked.value]
    return t('路径 ' + l.label + ' · 探索 ' + l.tested + ' · 复测 ' + l.shortlisted + ' · 通过 ' + l.accepted,
      'Path ' + l.label + ' · ' + l.tested + ' explored · ' + l.shortlisted + ' rechecked · ' + l.accepted + ' passed')
  }
  if (stage.value === 0)
    return t('原连接使用端口 ' + original.value.port + '，走路径 ' + lanes[original.value.path].label + '。',
      'Source port ' + original.value.port + ' maps to path ' + lanes[original.value.path].label + '.')
  if (stage.value === 1)
    return t('仅改变源端口，最快的 ' + checks.length + ' 个进入复测。',
      'Only the source port changes. The fastest ' + checks.length + ' advance.')
  if (stage.value === 2) {
    const lost = checks.find(row => !row.passed)
    return lost ? t('淘汰端口 ', 'Rejected port ') + lost.port + ' · ' + lost.ms.toFixed(2) + ' → ' + ms(lost.second)
      : t('入围端口全部通过独立复测。', 'All shortlisted ports passed the recheck.')
  }
  if (!enabled.value && next.value?.kind !== 'ordinary')
    return t('已建连接不变，下一条使用普通端口。', 'Existing connections stay put. The next one uses a regular port.')
  if (enabled.value && next.value?.kind === 'ordinary')
    return t('已建连接不变，下一条优先使用库存。', 'Existing connections stay put. The next one can use the pool.')
  if (next.value?.kind === 'fallback')
    return t('库存已空，本次使用普通端口。', 'Pool empty. This connection used a regular port.')
  if (next.value?.kind === 'ordinary')
    return t('本次使用普通端口，仅比较两次握手。', 'Both handshakes used regular ports.')
  if (stage.value === 3)
    return t('原连接保持不变，新连接走路径 ' + lanes[next.value!.path].label + '。',
      'The old flow stays on its path. The new one takes path ' + lanes[next.value!.path].label + '.')
  if (params.value.paths === 1 || !params.value.spread)
    return params.value.jitter ? t('路径无延迟差，握手波动来自抖动。', 'No path advantage. Jitter alone changes the handshake.')
      : t('路径无延迟差，换端口没有收益。', 'Equal path delays. Changing ports brings no gain.')
  const delta = original.value.ms - next.value!.ms
  if (Math.abs(delta) < 0.005) return t('两次握手耗时相同。', 'Both handshakes took the same time.')
  return delta > 0 ? t('本次握手快了 ', 'This handshake was faster by ') + ms(delta)
    : t('本次握手慢了 ', 'This handshake was slower by ') + ms(-delta)
})
</script>
<template>
  <section ref="root" class="ep-lab" :class="{ 'is-live': active }" :aria-label="t('TCP 路径模拟', 'TCP path simulator')">
    <header class="ep-top">
      <span class="ep-caption">
        <svg viewBox="0 0 20 20" width="17" height="17" aria-hidden="true">
          <path d="M7 2h6m-5 0v5l-5 8a2 2 0 0 0 1.8 3h10.4a2 2 0 0 0 1.8-3l-5-8V2M6 11c2-1 5 2 8 0" />
        </svg>
        {{ t('本地模拟 · 时间压缩', 'Simulation · compressed time') }}
      </span>
      <div class="ep-presets" role="group" :aria-label="t('网络场景', 'Network scenario')">
        <button v-for="(label, i) in presets" :key="i" type="button"
          :aria-pressed="i === preset" @click="change(scenarios[i])">
          <span class="ep-wide">{{ label }}</span><span class="ep-small">{{ compactPresets[i] }}</span>
        </button>
      </div>
      <div class="ep-player">
        <button type="button" :aria-label="reduced ? t('下一步', 'Next step') : playing ? t('暂停', 'Pause') : t('播放', 'Play')"
          :title="reduced ? t('下一步', 'Next step') : playing ? t('暂停', 'Pause') : t('播放', 'Play')" @click="togglePlayback">
          <svg viewBox="0 0 24 24" aria-hidden="true" width="19" height="19">
            <path v-if="reduced" d="M5 5v14l10-7zM19 5v14" />
            <path v-else-if="playing" d="M8 5v14m8-14v14" stroke-width="3" />
            <path v-else d="M7 4.7v14.6L19 12z" fill="currentColor" />
          </svg>
        </button>
        <button type="button" :aria-label="t('重播', 'Replay')" :title="t('重播', 'Replay')" @click="replay">
          <svg viewBox="0 0 24 24" width="19" height="19" aria-hidden="true">
            <path d="M4 4v6h6M4.5 10a8 8 0 1 1 .5 6"/>
          </svg>
        </button>
      </div>
    </header>

    <div class="ep-plot" :style="{ height: mapHeight + 'px' }" role="group" :aria-label="t('模拟路径与基础延迟', 'Simulated paths and base RTT')">
      <svg v-for="narrow in [false, true]" :key="Number(narrow)" :class="narrow ? 'ep-small' : 'ep-wide'" :viewBox="'0 0 1000 ' + mapHeight" class="ep-links" preserveAspectRatio="none" aria-hidden="true">
        <g v-for="lane in lanes" :key="lane.index" :class="['ep-' + lane.tone, { chosen: picked === lane.index }]">
          <path :d="line(lane.index, narrow)" class="ep-track" vector-effect="non-scaling-stroke" />
          <path v-if="lane.active" :d="line(lane.index, narrow)" class="ep-signal" pathLength="100"
            :class="{ 'ep-return': stage === 2 && lane.probing }" />
        </g>
      </svg>
      <div class="ep-node ep-left">
        <svg viewBox="0 0 40 40" aria-hidden="true">
          <path d="M9 20V9m22 11V9M5 23a3 3 0 0 1 3-3h24a3 3 0 0 1 3 3v6a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3zM10 26h2m4 0h2m7 0h5M15 13l5-5 5 5m-5-5v8"/>
        </svg>
        <strong>{{ source }}</strong>
      </div>
      <div class="ep-node ep-right">
        <svg viewBox="0 0 40 40" aria-hidden="true">
          <rect x="6" y="6" width="28" height="12" rx="3" /><rect x="6" y="22" width="28" height="12" rx="3" />
          <path d="M11 12h1m4 0h1m-6 16h1m4 0h1m7-16h5m-5 16h5"/>
        </svg>
        <strong>{{ destination }}</strong>
      </div>
      <button v-for="lane in lanes" :key="lane.index" class="ep-lane" type="button"
        :class="'ep-' + lane.tone" :style="{ top: y(lane.index) + 'px' }"
        :aria-pressed="lane.index === picked" :disabled="!mounted"
        @click="inspect(lane.index)">
        <span class="ep-code">{{ lane.label }}</span>
        <span class="ep-rtt" :class="{ 'ep-amber': lane.slow }">{{ lane.ms.toFixed(1) }} <small>ms</small></span>
        <span class="ep-state">{{ lane.labelText }}</span>
      </button>
    </div>

    <div class="ep-figures">
      <div>
        <span>{{ t('原连接', 'Original') }} <b>{{ original.port }}</b></span>
        <strong>{{ original.ms.toFixed(2) }} <small>ms</small></strong>
      </div>
      <template v-if="stage === 0">
        <div><span>{{ t('可选路径', 'Paths') }}</span><strong>{{ params.paths }}</strong></div>
        <div><span>{{ t('路径时差', 'RTT spread') }}</span>
          <strong>{{ params.paths === 1 ? 0 : params.spread }} <small>ms</small></strong></div>
      </template>
      <template v-else-if="stage === 1 || stage === 2">
        <div><span>{{ stage === 1 ? t('探索端口', 'Probed') : t('独立复测', 'Rechecked') }}</span>
          <strong>{{ stage === 1 ? params.probes : model.checks.length }}</strong></div>
        <div><span>{{ stage === 1 ? t('候选端口', 'Shortlisted') : t('通过复测', 'Passed') }}</span>
          <strong :class="stage === 2 && model.pool.length ? 'ep-green' : ''">
            {{ stage === 1 ? model.checks.length : model.pool.length }}
          </strong></div>
      </template>
      <template v-else>
        <div><span>{{ t('新连接', 'New') }} <b v-if="next">{{ next.port }}</b></span>
          <strong v-if="next">{{ next.ms.toFixed(2) }} <small>ms</small></strong>
          <strong v-else>—</strong></div>
        <div v-if="stage === 3"><span>{{ t('剩余库存', 'Ports left') }}</span>
          <strong>{{ model.pool.length - taken }}</strong></div>
        <div v-else><span>{{ next?.kind === 'preferred' ? t('握手改善', 'RTT gain') : t('握手差异', 'RTT change') }}</span>
          <strong :class="next && percent !== '0.00%' ? gain > 0 ? 'ep-green' : 'ep-amber' : ''">
            {{ next ? percent : '—' }}
          </strong></div>
      </template>
    </div>
    <div class="ep-steps" role="group" :aria-label="t('演示阶段', 'Simulation step')">
      <button v-for="(name, i) in steps" :key="i" type="button" :aria-pressed="stage === i"
        :style="{ '--ep-time': durations[i] + 'ms' }" @click="jump(i)">
        <span class="ep-wide">{{ name }}</span><span class="ep-small">{{ shortSteps[i] }}</span>
      </button>
    </div>
    <div class="ep-action">
      <p :aria-live="playing ? 'off' : 'polite'">{{ story }}</p>
      <div class="ep-actions">
        <button type="button" class="ep-switch" role="switch" :aria-checked="enabled"
          @click="enabled = !enabled; picked = null">
          <i aria-hidden="true"></i>{{ t('优选', 'Prefer fast ports') }}
        </button>
        <button class="ep-new" type="button" @click="connect">
          <svg viewBox="0 0 20 20" width="16" height="16" aria-hidden="true"><path d="M10 3v14M3 10h14"/></svg>
          {{ t('新建连接', 'New connection') }}
        </button>
      </div>
    </div>

    <div class="ep-tabs">
      <button v-for="tab in (['settings', 'data'] as const)" :key="tab" type="button"
        :aria-expanded="panel === tab" :aria-controls="id + tab" @click="expand(tab)">
        <svg v-if="tab === 'settings'" viewBox="0 0 20 20" width="16" height="16" aria-hidden="true">
          <path d="M2 6h3m4 0h9M2 14h9m4 0h3"/><circle cx="7" cy="6" r="2"/><circle cx="13" cy="14" r="2"/>
        </svg>
        <svg v-else viewBox="0 0 20 20" width="16" height="16" aria-hidden="true">
          <rect x="2" y="3" width="16" height="14" rx="2"/><path d="M2 8h16m-16 4h16M8 8v9"/>
        </svg>
        {{ tab === 'settings' ? t('自由实验', 'Experiment') : t('测量数据', 'Measurements') }}
        <svg class="ep-caret" viewBox="0 0 20 20" width="14" height="14" aria-hidden="true">
          <path d="m5 8 5 5 5-5" />
        </svg>
      </button>
      <span class="ep-info">{{ t('百分位策略', 'Percentile strategy') }}</span>
    </div>
    <div v-show="panel === 'settings'" :id="id + 'settings'" class="ep-panel">
      <div class="ep-inputs">
        <div v-for="f in fields" :key="f.key" class="ep-input">
          <label :for="id + f.key">{{ f.label }}<span v-if="'unit' in f"> · {{ f.unit }}</span></label>
          <input type="number" :min="f.min" :max="f.max" step="1" :value="params[f.key]"
            :aria-label="f.label + ('unit' in f ? ' (ms)' : '')" @change="edit(f.key, $event)" />
          <input :id="id + f.key" type="range" :min="f.min" :max="f.max" step="1"
            :value="params[f.key]" @input="edit(f.key, $event)" />
        </div>
        <button class="ep-reset" type="button" @click="enabled = true; change(scenarios[0])">
          {{ t('恢复默认', 'Reset defaults') }}
        </button>
      </div>
      <p>{{ t('保持其他参数不变，比较不同源端口的握手延迟。',
        'Hold the other settings fixed to compare handshake times across ports.') }}</p>
    </div>
    <div v-show="panel === 'data'" :id="id + 'data'" class="ep-panel">
      <template v-if="panel === 'data'">
        <p>{{ t('复测最快的两成端口。握手延迟还受抖动影响。',
          'The fastest fifth of ports are retested. Jitter affects individual handshake times.') }}</p>
        <div class="ep-table" tabindex="0" role="region" :aria-label="t('路径统计', 'Path statistics')">
          <table>
            <thead><tr><th>{{ t('路径', 'Path') }}</th><th>RTT (ms)</th><th>{{ t('探索', 'Explored') }}</th>
              <th>{{ t('复测', 'Checked') }}</th><th>{{ t('通过', 'Passed') }}</th></tr></thead>
            <tbody><tr v-for="l in model.lanes" :key="l.index">
              <th scope="row">{{ l.label }}</th><td>{{ l.ms.toFixed(2) }}</td><td>{{ l.tested }}</td>
              <td>{{ l.shortlisted }}</td><td>{{ l.accepted }}</td>
            </tr></tbody>
          </table>
        </div>
        <p>{{ t('复测上限取基线中位数 ', 'The cutoff is the lower of the baseline median ') }}{{ ms(model.baseline) }}
          {{ t(' 与随机对照中位数 ', ' and the random control median ') }}{{ ms(model.reference) }}{{ t(' 中较低者。', '.') }}</p>
        <div class="ep-table" tabindex="0" role="region" :aria-label="t('端口复测', 'Port rechecks')">
          <table>
            <thead><tr><th>{{ t('端口', 'Port') }}</th><th>{{ t('路径', 'Path') }}</th>
              <th>{{ t('初测', 'First') }} (ms)</th><th>{{ t('复测', 'Retest') }} (ms)</th><th>{{ t('结果', 'Result') }}</th></tr></thead>
            <tbody><tr v-for="r in model.checks" :key="r.port"><th scope="row">{{ r.port }}</th>
              <td>{{ model.lanes[r.path].label }}</td><td>{{ r.ms.toFixed(2) }}</td><td>{{ r.second.toFixed(2) }}</td>
              <td :class="r.passed ? 'ep-green' : 'ep-amber'">{{ r.passed ? t('通过', 'Pass') : t('淘汰', 'Drop') }}</td>
            </tr></tbody>
          </table>
        </div>
        <p>{{ t('模拟结果汇总多轮复测。自动策略识别出快档时可直接选择快档端口。',
          'The simulation combines multiple retest rounds. Auto can select ports directly from a distinct fast band.') }}</p>
      </template>
    </div>
  </section>
</template>
<style scoped>
.ep-lab {
  --ep-brand: var(--vp-c-brand-1, #235ac4);
  --ep-blue: #205ac9;
  --ep-green: #00745e;
  --ep-amber: #a44e09;
  --ep-muted: var(--vp-c-text-2);
  --ep-link: #95a6bc;
  --ep-tint: color-mix(in srgb, var(--ep-brand) 7%, var(--vp-c-bg));
  --ep-grid: color-mix(in srgb, var(--ep-muted) 13%, transparent);
  --ep-px: clamp(12px, 2vw, 24px);
  width: 100%;
  min-width: 0;
  color: var(--vp-c-text-1);
  background: var(--vp-c-bg);
  border: 1px solid var(--vp-c-divider);
  border-radius: 18px;
  overflow: hidden;
  font: 14px / 1.5 var(--vp-font-family-base, system-ui, sans-serif);
  font-variant-numeric: tabular-nums;
  container: pathlab / inline-size;
}
.dark .ep-lab {
  --ep-blue: #91bcff;
  --ep-green: #57dac0;
  --ep-amber: #ffbd7a;
  --ep-muted: #a6b5cb;
  --ep-link: #71839c;
}
.ep-lab *, .ep-lab *::before, .ep-lab *::after { box-sizing: border-box }
.ep-lab p { font: inherit; line-height: 1.55; margin: 0 }
.ep-lab button, .ep-lab input {
  font: inherit;
  font-variant-numeric: inherit;
  color: inherit;
  background: transparent;
  border: 0;
  margin: 0;
  padding: 0;
}
.ep-lab button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  cursor: pointer;
  touch-action: manipulation;
  border-radius: 8px;
  white-space: nowrap;
  min-height: 40px;
}
.ep-lab :is(button, input, .ep-table):focus-visible { outline: 3px solid var(--ep-blue); outline-offset: 1px; z-index: 3 }
.ep-lab svg { stroke: currentColor; fill: none; stroke-width: 1.8; stroke-linecap: round; stroke-linejoin: round }
.ep-lab .ep-green { color: var(--ep-green) }
.ep-lab .ep-amber { color: var(--ep-amber) }

.ep-top {
  display: grid;
  grid-template-columns: auto 1fr auto;
  align-items: center;
  gap: 12px;
  padding: 10px var(--ep-px);
}
.ep-caption, .ep-info {
  color: var(--vp-c-text-2);
  font-size: 13px;
}
.ep-caption { display: inline-flex; align-items: center; gap: 6px; white-space: nowrap }
.ep-presets {
  display: flex;
  justify-self: center;
  border-radius: 10px;
  padding: 3px;
  background: var(--vp-c-bg-soft);
}
.ep-presets button {
  min-height: 36px;
  padding: 0 13px;
  font-size: 13px;
  font-weight: 550;
  color: var(--vp-c-text-2);
}
.ep-presets button[aria-pressed=true] {
  color: var(--ep-brand);
  background: var(--vp-c-bg);
  box-shadow: 0 1px 3px #172e5221, 0 0 0 1px var(--vp-c-divider);
  font-weight: 650;
}
.ep-player { display: flex; align-items: center; gap: 3px }
.ep-player button { width: 44px; color: var(--vp-c-text-2) }
.ep-player button:first-child { color: var(--ep-brand); background: var(--ep-tint) }

.ep-plot {
  position: relative;
  isolation: isolate;
  background-color: color-mix(in srgb, var(--ep-brand) 2.5%, var(--vp-c-bg));
  background-image: radial-gradient(var(--ep-grid) .9px, transparent 1.1px);
  background-size: 17px 17px;
  background-position: center;
  border-block: 1px solid var(--vp-c-divider);
}
.ep-links { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none }
.ep-idle { --ep-accent: var(--ep-muted) }
.ep-slow { --ep-accent: var(--ep-amber) }
.ep-old { --ep-accent: var(--ep-muted) }
.ep-fast { --ep-accent: var(--ep-green) }
.ep-scan { --ep-accent: var(--ep-blue) }
.ep-links .ep-track { stroke: var(--ep-accent); stroke-width: 1.8; opacity: .65 }
.ep-idle .ep-track, .ep-slow .ep-track { stroke-dasharray: 5 6; opacity: .48 }
.ep-old .ep-track { stroke-width: 2.5; opacity: .8 }
.ep-fast .ep-track, .chosen .ep-track { stroke-width: 3; opacity: .9 }
.ep-links .ep-signal {
  stroke: var(--ep-accent);
  stroke-width: 5;
  stroke-dasharray: 1.4 48.6;
  animation: ep-flow 3s linear infinite paused;
}
.ep-scan .ep-signal, .ep-fast .ep-signal { animation-duration: 1.75s }
.ep-links .ep-return { animation-direction: reverse }
.is-live .ep-signal { animation-play-state: running }
@keyframes ep-flow { from { stroke-dashoffset: 0 } to { stroke-dashoffset: -100 } }
.ep-node, .ep-lab .ep-lane {
  position: absolute;
  transform: translate(-50%, -50%);
  box-shadow: 0 2px 5px #132d530b;
  background: var(--vp-c-bg);
}
.ep-node {
  display: grid;
  top: 50%;
  width: 62px;
  height: 62px;
  place-items: center;
  border-radius: 17px;
  color: var(--ep-brand);
  border: 1px solid color-mix(in srgb, currentColor 35%, var(--vp-c-divider));
  box-shadow: 0 0 0 6px var(--ep-tint), 0 3px 9px #2039680a;
}
.ep-node svg { width: 65%; height: 65%; stroke-width: 2.1 }
.ep-left { left: 10.5% }
.ep-right { left: 89.5% }
.ep-node strong {
  font-size: 14px;
  color: var(--vp-c-text-1);
  position: absolute;
  top: calc(100% + 12px);
  white-space: nowrap;
  font-weight: 600;
}
.ep-lab .ep-lane {
  left: 50%;
  border: 1px solid color-mix(in srgb, var(--ep-accent) 30%, var(--vp-c-divider));
  display: grid;
  grid-template-columns: auto 1fr minmax(55px, auto);
  width: clamp(198px, 29%, 240px);
  gap: 9px;
  min-height: 40px;
  padding: 4px 11px 4px 7px;
  border-radius: 10px;
  background: color-mix(in srgb, var(--ep-accent) 4%, var(--vp-c-bg));
}
.ep-lab .ep-lane[aria-pressed=true] { box-shadow: 0 0 0 2px var(--ep-accent) }
.ep-lane::before, .ep-lane::after {
  position: absolute;
  display: block;
  content: '';
  width: 9px;
  height: 9px;
  background: var(--vp-c-bg);
  border: 2px solid var(--ep-accent);
  border-radius: 50%;
  top: calc(50% - 4.5px);
}
.ep-lane::before { left: -5px }
.ep-lane::after { right: -5px }
.ep-lab .ep-old, .ep-lab .ep-fast, .ep-lab .ep-scan { border-color: var(--ep-accent) }
.ep-code {
  width: 26px;
  height: 26px;
  display: inline-grid;
  place-items: center;
  color: var(--ep-accent);
  border-radius: 6px;
  background-color: color-mix(in srgb, var(--ep-accent) 12%, var(--vp-c-bg));
  font-weight: 750;
}
.ep-rtt { font-weight: 620; font-size: 14px }
.ep-rtt small, .ep-figures small { font-size: .75em; font-weight: 500; color: var(--vp-c-text-2) }
.ep-state { color: var(--ep-accent); font-size: 12px; font-weight: 600; text-align: right }

.ep-figures { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); padding: 17px 0 }
.ep-figures > div { display: grid; grid-template-rows: 1fr auto; gap: 4px; padding-inline: var(--ep-px); text-align: center }
.ep-figures > div + div { border-left: 1px solid var(--vp-c-divider) }
.ep-figures span { font-size: 13px; color: var(--vp-c-text-2) }
.ep-figures b { font-weight: 550; margin-left: 3px }
.ep-figures strong { font-size: clamp(21px, 3cqi, 28px); line-height: 1.22; font-weight: 650; letter-spacing: -.025em }
.ep-figures strong small { font-size: 13px; letter-spacing: normal }
.ep-steps { display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); padding-inline: var(--ep-px) }
.ep-steps button {
  display: block;
  font-size: 14px;
  color: var(--vp-c-text-2);
  font-weight: 520;
  border-top: 2px solid var(--vp-c-divider);
  border-radius: 0;
  position: relative;
  min-height: 44px;
}
.ep-steps button[aria-pressed=true] { color: var(--ep-brand); font-weight: 650; border-color: var(--ep-brand) }
.ep-steps button[aria-pressed=true]::before {
  content: '';
  position: absolute;
  left: 0;
  right: 0;
  top: -2px;
  height: 3px;
  transform-origin: 0 50%;
  background: var(--ep-brand);
  animation: ep-step var(--ep-time) linear forwards paused;
}
.is-live .ep-steps button[aria-pressed=true]::before { animation-play-state: running }
@keyframes ep-step { from { transform: scaleX(0) } to { transform: scaleX(1) } }
.ep-small { display: none }
.ep-action, .ep-tabs, .ep-actions { display: flex; gap: 12px; align-items: center }
.ep-action { justify-content: space-between; min-height: 70px; padding: 8px var(--ep-px) 14px }
.ep-action p { color: var(--vp-c-text-2); font-size: 14px }
.ep-actions { flex: none; gap: 14px }
.ep-switch { color: var(--vp-c-text-1); font-weight: 550 }
.ep-switch i {
  width: 34px;
  height: 20px;
  position: relative;
  background: #6a778b;
  border-radius: 999px;
}
.ep-switch i::after {
  content: '';
  position: absolute;
  top: 3px;
  left: 3px;
  width: 14px;
  height: 14px;
  border-radius: 50%;
  background: white;
}
.ep-switch[aria-checked=true] i { background: #00755e }
.ep-switch[aria-checked=true] i::after { transform: translateX(14px) }
.ep-lab .ep-new {
  padding: 0 16px;
  background: #225cc7;
  color: white;
  font-weight: 600;
}
.ep-tabs { padding: 0 var(--ep-px); border-top: 1px solid var(--vp-c-divider); gap: 22px }
.ep-tabs button { min-height: 48px; color: var(--vp-c-text-2); font-size: 13px; font-weight: 560 }
.ep-tabs button[aria-expanded=true] { color: var(--ep-brand) }
.ep-tabs button[aria-expanded=true] .ep-caret { transform: rotate(180deg) }
.ep-info { margin-left: auto }
.ep-panel { padding: 14px var(--ep-px) 18px; border-top: 1px solid var(--vp-c-divider) }
.ep-panel p { color: var(--vp-c-text-2); font-size: 13px }
.ep-inputs { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); align-items: center; gap: 12px 30px; margin-bottom: 14px }
.ep-input { display: grid; grid-template-columns: 1fr 68px; gap: 4px; align-items: center }
.ep-input label { color: var(--vp-c-text-1); font-size: 14px; font-weight: 550 }
.ep-input label span { color: var(--vp-c-text-2); font-size: 13px }
.ep-input input[type=number] {
  background: var(--vp-c-bg-soft);
  padding: 4px;
  text-align: center;
  color: var(--ep-brand);
  border: 1px solid var(--vp-c-divider);
  border-radius: 6px;
  min-width: 0;
  height: 36px;
}
.ep-input input[type=range] { grid-column: 1 / -1; accent-color: var(--ep-blue); width: 100%; height: 32px; cursor: pointer }
.ep-lab .ep-reset { color: var(--ep-brand); font-weight: 550; background: var(--ep-tint) }
.ep-table { overflow: auto; max-height: 255px; margin: 14px 0; border-radius: 8px; border: 1px solid var(--vp-c-divider) }
.ep-table table { width: 100%; margin: 0; border-collapse: separate; border-spacing: 0; display: table; white-space: nowrap }
.ep-table tr, .ep-table tr:nth-child(2n) { background: transparent; border: 0 }
.ep-table th, .ep-table td { border: 0; padding: 8px 12px; text-align: right; font-size: 13px }
.ep-table tbody tr + tr :is(th, td) { border-top: 1px solid var(--vp-c-divider) }
.ep-table th { text-align: left; font-weight: 600; background: none }
.ep-table thead th { position: sticky; top: 0; background: var(--vp-c-bg-soft); color: var(--vp-c-text-2) }
.ep-table thead th:not(:first-child) { text-align: right }
@media (hover: hover) {
  .ep-lab button:hover:not(.ep-new, .ep-lane) { color: var(--ep-brand); background-color: var(--ep-tint) }
  .ep-lab .ep-new:hover { background: #154899 }
  .ep-lab .ep-lane:hover { border-color: var(--ep-accent); box-shadow: 0 0 0 2px var(--ep-accent) }
}
@media (pointer: coarse) {
  .ep-lab button, .ep-input input[type] { min-height: 44px }
}
@container pathlab (max-width: 770px) {
  .ep-top { grid-template-columns: 1fr auto; gap: 8px; padding-block: 8px 12px }
  .ep-presets { grid-row: 2; grid-column: span 2; width: 100% }
  .ep-presets button { flex: 1 1 auto; padding: 0 7px }
  .ep-inputs { grid-template-columns: repeat(2, minmax(0, 1fr)) }
  .ep-action p { font-size: 13px }
  .ep-actions { gap: 10px; font-size: 13px }
  .ep-node { width: 52px; height: 52px; border-radius: 15px }
}
@container pathlab (max-width: 580px) {
  .ep-action { flex-direction: column; align-items: stretch; gap: 8px; padding-top: 0 }
  .ep-action p { text-align: center; min-height: 42px; display: grid; align-items: center }
  .ep-actions { justify-content: center; gap: 22px; font-size: 14px }
  .ep-node { width: 44px; height: 44px; border-radius: 13px }
  .ep-node strong { font-size: 12px }
  .ep-lab .ep-lane { width: 49%; min-width: 156px; padding-inline: 7px 10px; grid-template-columns: auto 1fr auto; gap: 5px }
  .ep-code { width: 22px; height: 22px; font-size: 12px }
  .ep-rtt { font-size: 13px }
  .ep-figures > div { padding: 0 4px; gap: 6px }
  .ep-figures strong { font-size: 19px }
  .ep-figures strong small { font-size: 11px }
  .ep-figures span { font-size: 12px }
  .ep-small { display: initial }
  .ep-wide { display: none }
  .ep-steps button { font-size: 13px }
  .ep-info { display: none }
  .ep-tabs { justify-content: space-between }
}
@container pathlab (max-width: 450px) {
  .ep-presets button { padding-inline: 3px; font-size: 12px }
  .ep-inputs { grid-template-columns: 1fr; gap: 8px }
  .ep-inputs input[type=number] { font-size: 16px }
  .ep-actions { justify-content: space-between; gap: 6px; font-size: 13px }
  .ep-tabs { gap: 6px }
  .ep-tabs button { gap: 4px }
  .ep-figures strong { font-size: 17px }
  .ep-lab .ep-new { padding: 0 11px }
}
@container pathlab (max-width: 360px) {
  .ep-caption { font-size: 12px; gap: 4px }
  .ep-lab .ep-new { padding: 0 7px }
  .ep-lab .ep-switch { font-size: 12px }
  .ep-steps button, .ep-tabs button { font-size: 12px }
  .ep-tabs button > svg:first-child { display: none }
  .ep-figures strong { font-size: 16px }
  .ep-figures b { display: block; height: 17px; margin: 0 }
}
@media (prefers-reduced-motion: reduce), print {
  .ep-lab *, .ep-lab *::before { animation: none !important }
}
@media (scripting: none), print {
  .ep-top { display: flex; padding-block: 12px }
  .ep-presets, .ep-player, .ep-steps, .ep-actions, .ep-tabs, .ep-inputs { display: none }
  .ep-lab .ep-lane { display: grid !important; pointer-events: none }
}
@media print {
  .ep-plot, .ep-figures { break-inside: avoid }
  .ep-table { max-height: none; overflow: visible }
  .ep-lab { --ep-green: #00745e; --ep-blue: #205ac9; --ep-amber: #9c4807; --ep-muted: #52637b }
}
</style>
