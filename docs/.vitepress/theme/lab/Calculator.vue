<script lang="ts">
import { example } from './calculations'

// VitePress remounts the article on back/forward, even for a fragment change.
// Keep only the active page's inputs in memory, never in the URL or storage.
let remount: { path: string, values: typeof example } | undefined
</script>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive } from 'vue'
import { benefit, budget, inventory } from './calculations'
import { dayTargets } from '../research/field'
import day from '../../../public/data/day.json'

const props = defineProps<{ zh: boolean, kind: 'budget' | 'inventory' | 'benefit' }>()
const t = (zh: string, en: string) => props.zh ? zh : en
const form = reactive({ ...example })
let path = ''
onMounted(() => {
  path = location.pathname
  if (remount?.path === path) Object.assign(form, remount.values)
  remount = undefined
})
onBeforeUnmount(() => {
  remount = path === location.pathname ? { path, values: { ...form } } : undefined
})

interface Field {
  key: keyof typeof example
  label: string
  min: number
  max: number
  unit?: string
  fractional?: boolean
  options?: { value: number, label: string }[]
}

const inputs = computed<Field[]>(() => {
  if (props.kind === 'budget') return [
    { key: 'targets', label: t('目标数', 'Targets'), min: 1, max: 10000 },
    { key: 'fresh', label: t('每个目标的探索次数', 'New probes per target'), min: 0, max: 96 },
    { key: 'controls', label: t('每个目标的对照次数', 'Controls per target'), min: 8, max: 16,
      options: [{ value: 8, label: '8' }, { value: 16, label: '16' }] },
    { key: 'rechecks', label: t('每个目标的复测次数', 'Retests per target'), min: 0, max: form.controls },
    { key: 'bytes', label: t('单次收发合计', 'Bytes in + out per probe'), min: 1, max: 1000000, unit: 'B' },
    { key: 'spacing', label: t('全局启动间隔（ms）', 'Start interval (ms)'), min: 252, max: 505,
      options: [{ value: 252, label: t('常规 252', 'Normal 252') },
        { value: 505, label: t('降速 505', 'Slow 505') }] },
  ]
  if (props.kind === 'inventory') return [
    { key: 'rate', label: t('高峰每分钟新建连接数', 'Peak connections per minute'), min: 0, max: 60000, fractional: true, unit: t('次/分', '/min') },
    { key: 'wait', label: t('库存补充间隔', 'Time between refills'), min: 0, max: 86400, unit: 's' },
    { key: 'burst', label: t('额外突发连接数', 'Extra connections in a burst'), min: 0, max: 1000000 },
    { key: 'margin', label: t('库存余量', 'Headroom'), min: 0, max: 200, unit: '%' },
    { key: 'duration', label: t('平均连接时长', 'Mean lifetime'), min: 0, max: 31536000, unit: 's' },
  ]
  return [
    { key: 'control', label: t('同期随机 RTT', 'Random RTT'), min: 0.001, max: 60000, fractional: true, unit: 'ms' },
    { key: 'preferred', label: t('同期优选 RTT', 'Preferred RTT'), min: 0.001, max: 60000, fractional: true, unit: 'ms' },
    { key: 'issued', label: t('优选分配次数', 'Preferred assignments'), min: 0, max: 1000000000 },
    { key: 'empty', label: t('库存不足回退', 'Empty pool'), min: 0, max: 1000000000 },
    { key: 'inactive', label: t('未激活回退', 'Inactive'), min: 0, max: 1000000000 },
  ]
})

function invalid(f: Field) {
  const n = form[f.key]
  if (!Number.isFinite(n) || n < f.min || n > f.max) return true
  return f.fractional ? Math.round(n * 1000) / 1000 !== n : !Number.isInteger(n)
}
const ready = computed(() => !inputs.value.some(invalid))
const estimate = computed(() => ready.value && props.kind === 'budget' ? budget(form) : null)
const stock = computed(() => ready.value && props.kind === 'inventory' ? inventory(form) : null)
const gain = computed(() => ready.value && props.kind === 'benefit' ? benefit(form) : null)
const changed = computed(() => inputs.value.some(f => form[f.key] !== example[f.key]))
const presets = computed(() => {
  if (props.kind === 'budget') return [{
    name: t('全天样本','Full day'),
    values: { targets: day.targets, bytes: Math.round(day.resources.probe_bytes / day.resources.probe_accounted) }
  }]
  return dayTargets.filter(row => ['T09', 'T21'].includes(row.target)).map(row => ({
    name: row.target + ' · ' + row.group,
    values: props.kind === 'inventory'
      ? { rate:row.peak_new_60s, wait:Math.round(row.batch_interval_s) }
      : { control:Number(row.control_mean_ms.toFixed(3)), preferred:Number(row.preferred_mean_ms.toFixed(3)),
          issued:row.issued, empty:row.empty, inactive:row.inactive }
  }))
})
function matches(values: Partial<typeof example>) {
  return Object.entries(values).every(([key, value]) => form[key as keyof typeof example] === value)
}
const formatter = new Intl.NumberFormat('en-US', { maximumFractionDigits: 3 })

function display(n: number | null, unit = '', decimals = 2) {
  if (n == null) return '—'
  if (n !== 0 && Math.abs(n) < 0.5 * 10 ** -decimals) return (n < 0 ? '> −' : '< ') + (10 ** -decimals).toFixed(decimals) + unit
  return n.toLocaleString('en-US', { minimumFractionDigits: decimals, maximumFractionDigits: decimals }) + unit
}
function tone(n: number | null) {
  return n == null || n === 0 ? '' : n < 0 ? 'ec-warning' : 'ec-success'
}
</script>

<template>
  <div class="ec-tool ec-calculator">
    <div class="ec-toolbar">
      <span>
        <svg aria-hidden="true" width="20" height="20" viewBox="0 0 24 24">
          <rect x="4" y="2" width="16" height="20" rx="3"/>
          <path d="M8 7h8M8 12h.1m4 0h.1m4 0h.1M8 17h.1m4 0h.1M16 16v2"/>
        </svg>
        {{ changed ? t('本地估算', 'Local estimate') : t('本地估算 · 示例值', 'Local estimate · Example') }}
      </span>
      <button class="ec-reset" type="button" @click="Object.assign(form, example)">{{ t('恢复示例', 'Reset') }}</button>
    </div>
    <div class="ec-presets" role="group" :aria-label="t('全天实测预设','24-hour presets')">
      <span>{{ t('取自全天实测','24-hour data') }}</span>
      <button v-for="preset in presets" :key="preset.name" type="button" class="ec-reset"
        :aria-pressed="matches(preset.values)" @click="Object.assign(form, preset.values)">{{ preset.name }}</button>
      <small v-if="kind === 'budget'">{{ t('仅填目标数与单次流量','Sets target count and mean bytes per probe') }}</small>
      <small v-if="kind === 'inventory'">{{ t('仅填采样峰值与批次间隔中位数','Sets sampled peak and median batch interval') }}</small>
    </div>
    <div class="ec-content">
      <div class="ec-fields">
        <label v-for="field in inputs" :key="field.key">
          <span class="ec-name">{{ field.label }}</span>
          <select v-if="field.options" v-model.number="form[field.key]" :name="field.key">
            <option v-for="choice in field.options" :key="choice.value" :value="choice.value">{{ choice.label }}</option>
          </select>
          <span v-else class="ec-number" :class="{ 'has-error': invalid(field) }">
            <input v-model.number="form[field.key]" type="number" :name="field.key"
              :min="field.min" :max="field.max" :step="field.fractional ? 0.001 : 1"
              :aria-invalid="invalid(field)" :inputmode="field.fractional ? 'decimal' : 'numeric'"/>
            <span v-if="field.unit">{{ field.unit }}</span>
          </span>
          <small v-if="invalid(field)" class="ec-warning">
            {{ field.min }} – {{ field.max }} · {{ field.fractional ? t('最多三位小数', 'Up to 3 decimals') : t('整数', 'Whole numbers') }}
          </small>
        </label>
      </div>

      <div class="ec-output" role="status" aria-atomic="true">
        <template v-if="estimate">
          <span>{{ t('每日探测流量', 'Daily probe traffic') }}</span>
          <strong>{{ display(estimate.mib, ' MiB') }}</strong>
          <dl>
            <dt>{{ t('每轮探测', 'Probes per round') }}</dt><dd>{{ formatter.format(estimate.batch) }}</dd>
            <dt>{{ t('每日探测', 'Probes per day') }}</dt><dd>{{ formatter.format(estimate.day) }}</dd>
            <dt>{{ t('首末启动间隔下限', 'Min. start span') }}</dt><dd>{{ display(estimate.firstToLast, ' s', 3) }}</dd>
            <dt>{{ t('启动预算占用', 'Start capacity used') }}</dt>
            <dd :class="{ 'ec-warning': estimate.load > 100 }">{{ display(estimate.load, '%') }}</dd>
          </dl>
          <p v-if="estimate.load > 100" class="ec-warning">{{ t('超出 15 分钟启动预算。', 'Exceeds the 15-minute start budget.') }}</p>
        </template>
        <template v-else-if="stock">
          <span>{{ t('建议库存下限', 'Suggested stock floor') }}</span>
          <strong :class="{ 'ec-warning': stock.need > 128 }">{{ stock.tier ?? (stock.need ? t('超过 128', 'Over 128') : t('暂无需求', 'None needed')) }}</strong>
          <dl>
            <dt>{{ t('所需可用端口', 'Ready ports needed') }}</dt><dd>{{ formatter.format(stock.need) }}</dd>
            <dt>{{ t('占用与冷却', 'In use or cooling') }}</dt><dd>{{ formatter.format(stock.occupied) }}</dd>
          </dl>
          <p v-if="stock.need > 128" class="ec-warning">{{ t('最高档仍可能回退。', 'Even the largest tier may run out.') }}</p>
          <p v-else-if="stock.need > 0" class="ec-note">{{ t('可选下限为 32、64、128。', 'Stock floors are 32, 64 and 128.') }}</p>
        </template>
        <template v-else-if="gain">
          <span>{{ t('握手 RTT 改善', 'Handshake RTT reduction') }}</span>
          <strong :class="tone(gain.difference)">{{ display(gain.percent, '%') }}</strong>
          <dl>
            <dt>{{ t('每次优选节省', 'Saved per hit') }}</dt><dd :class="tone(gain.difference)">{{ display(gain.difference, ' ms', 3) }}</dd>
            <dt>{{ t('分配与回退合计', 'Hits + fallbacks') }}</dt><dd>{{ formatter.format(gain.total) }}</dd>
            <dt>{{ t('命中率', 'Hit rate') }}</dt><dd>{{ display(gain.hit, '%') }}</dd>
            <dt>{{ t('每条新连接平均节省', 'Saved per new connection') }}</dt><dd :class="tone(gain.projected)">{{ display(gain.projected, ' ms', 3) }}</dd>
          </dl>
          <p v-if="gain.difference < 0" class="ec-warning">{{ t('优选握手较慢。', 'Preferred handshakes are slower.') }}</p>
          <p v-if="!gain.total" class="ec-note">{{ t('暂无分配或回退记录。', 'No assignments or fallbacks recorded.') }}</p>
        </template>
        <p v-else class="ec-warning">{{ t('请核对输入范围。', 'Check the highlighted fields.') }}</p>
      </div>
    </div>

    <div class="ec-math">
      <template v-if="kind === 'budget'">
        <p v-if="estimate">{{ t('每日需求', 'Daily demand') }} (MiB) = {{ form.targets }} × ({{ form.fresh }} + {{ form.controls }} + {{ form.rechecks }}) × 96 × {{ form.bytes }} ÷ 1,048,576</p>
        <p class="ec-note">{{ t('按 15 分钟一轮估算。启动占用 = 每轮次数 × 启动间隔 ÷ 900 秒。', 'Assumes one round every 15 minutes. Capacity used = probes per round × start interval ÷ 900 s.') }}</p>
        <p class="ec-note">{{ t('单次流量含收发两向。预热、补测和限速会改变总量。', 'Traffic includes both directions. Warm-up, refills and throttling affect the total.') }}</p>
      </template>
      <template v-else-if="kind === 'inventory'">
        <p v-if="stock">{{ t('所需可用端口', 'Ready ports needed') }} = ⌈({{ form.rate }} × {{ form.wait }} ÷ 60 + {{ form.burst }}) × (1 + {{ form.margin }}%)⌉</p>
        <p v-if="stock">{{ t('占用与冷却', 'Held ports') }} = ⌈{{ form.rate }} × ({{ form.duration }} + 125) ÷ 60⌉</p>
        <p class="ec-note">{{ t('每个目标向上取整。使用中和冷却中的端口按高峰连接数与 125 秒冷却期另算。', 'Round up per target. Busy and cooling ports assume sustained peak demand and a 125-second cooldown.') }}</p>
        <p class="ec-note">{{ t('排除、复测未通过或到期的端口不计入可用库存。', 'Excluded, expired and failed ports do not count toward ready stock.') }}</p>
      </template>
      <template v-else>
        <p v-if="gain">{{ t('改善', 'Reduction') }} = ({{ form.control }} − {{ form.preferred }}) ÷ {{ form.control }} × 100%</p>
        <p v-if="gain && gain.total">{{ t('命中', 'Hit rate') }} = {{ form.issued }} ÷ ({{ form.issued }} + {{ form.empty }} + {{ form.inactive }}) × 100%</p>
        <p class="ec-note">{{ t('比较同一目标、同一线路的同期均值。优选次数不含受控验证。', 'Compare means for the same target, WAN and period. Exclude Pilot assignments.') }}</p>
        <p class="ec-note">{{ t('假设回退与随机对照耗时相同，每条新连接平均节省的握手时间为 RTT 差 × 命中率。', 'Assuming fallbacks match random controls, handshake time saved per new connection equals the RTT difference × hit rate.') }}</p>
      </template>
    </div>
  </div>
</template>

<style scoped src="./tool.css"></style>
<style scoped>
.ec-presets {
  display:flex;
  flex-wrap:wrap;
  align-items:center;
  gap:6px 10px;
  padding:12px var(--ec-pad) 0;
  color:var(--vp-c-text-2);
  font-size:13px;
}
.ec-presets small { font-size:12px }
.ec-presets .ec-reset { margin:0; border:1px solid var(--vp-c-divider) }
.ec-presets .ec-reset[aria-pressed=true] { color:var(--vp-c-bg); background:var(--ec-accent) }
.ec-content {
  display: grid;
  grid-template-columns: minmax(0, 1.22fr) minmax(0, 1fr);
  gap: var(--ec-pad);
  padding: var(--ec-pad);
}
.ec-fields {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  align-content: start;
  gap: 16px 12px;
}
.ec-fields label {
  display: flex;
  flex-direction: column;
  justify-content: end;
  min-width: 0;
  gap: 6px;
}
.ec-fields .ec-name { font-weight: 550; line-height: 1.45; font-size: 13px }
.ec-fields select,
.ec-number {
  display: flex;
  align-items: center;
  justify-content: space-between;
  height: 44px;
  max-width: 100%;
  min-width: 0;
  gap: 5px;
  padding: 0 10px;
  border-radius: 8px;
  border: 1px solid color-mix(in srgb, var(--vp-c-text-2) 42%, var(--vp-c-divider));
  background: var(--vp-c-bg);
  font-size: 16px;
  color: var(--vp-c-text-1);
}
.ec-fields select { appearance: auto; padding-right: 2px; cursor: pointer }
.ec-number.has-error { border-color: var(--ec-caution) }
.ec-number:focus-within { outline: 3px solid var(--ec-accent); outline-offset: 2px }
.ec-number input {
  appearance: textfield;
  border: none;
  padding: 0;
  background: transparent;
  min-width: 0;
  width: 100%;
  height: 100%;
  outline: none;
  font: inherit;
  color: inherit;
}
.ec-tool .ec-number input:focus-visible { outline: none }
.ec-number input::-webkit-inner-spin-button,
.ec-number input::-webkit-outer-spin-button { appearance: none; margin: 0 }
.ec-number span { font-size: 13px; color: var(--vp-c-text-2); white-space: nowrap }
.ec-output {
  padding: 18px;
  border-radius: 12px;
  background: var(--vp-c-bg-soft);
  overflow-wrap: anywhere;
  font-size: 13px;
}
.ec-output span { font-weight: 550 }
.ec-output strong {
  display: block;
  margin-top: 4px;
  color: var(--ec-accent);
  font-size: clamp(25px, 4cqw, 34px);
  font-weight: 650;
  letter-spacing: -.02em;
  line-height: 1.3;
}
.ec-output strong.ec-warning { color: var(--ec-caution) }
.ec-output strong.ec-success { color: var(--ec-positive) }
.ec-output dl {
  display: grid;
  grid-template-columns: 1fr auto;
  align-items: baseline;
  gap: 7px 8px;
  border-top: 1px solid var(--vp-c-divider);
  margin: 14px 0 0;
  padding-top: 12px;
}
.ec-output dt { margin: 0; font-weight: 400; color: var(--vp-c-text-2) }
.ec-output dd { margin: 0; text-align: right; font-weight: 600 }
.ec-output p { margin-top: 10px; font-size: 13px }
.ec-math { padding: 0 var(--ec-pad) var(--ec-pad); overflow-wrap: anywhere }
.ec-math p + p { margin-top: 6px }
@container tool (max-width: 655px) {
  .ec-content { grid-template-columns: minmax(0, 1fr) }
  .ec-output { padding: 16px }
}
@container tool (min-width: 460px) and (max-width: 655px) {
  .ec-fields { grid-template-columns: repeat(3, minmax(0, 1fr)) }
}
@container tool (max-width: 370px) {
  .ec-fields { gap: 12px 8px }
  .ec-number, .ec-fields select { padding-left: 8px; font-size: 16px }
  .ec-fields select { padding-right: 0 }
  .ec-output { padding: 14px }
}
@container tool (max-width: 285px) {
  .ec-fields { grid-template-columns: minmax(0, 1fr) }
}
</style>
