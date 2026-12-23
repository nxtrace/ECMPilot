<script setup>
import { computed, ref, watch } from 'vue'
import targetsCSV from '../../../public/data/targets.csv?raw'
import trendCSV from '../../../public/data/trend.csv?raw'
import histogramCSV from '../../../public/data/histogram.csv?raw'
import reconnectCSV from '../../../public/data/reconnect.csv?raw'
import ageCSV from '../../../public/data/age.csv?raw'
import resourcesCSV from '../../../public/data/resources.csv?raw'
import dayTrendCSV from '../../../public/data/day-trend.csv?raw'
import dayStagesCSV from '../../../public/data/day-stages.csv?raw'
import dayAgesCSV from '../../../public/data/day-age.csv?raw'
import { dayTargets, read } from './field'

const props = defineProps({ zh: Boolean, compact: Boolean })
const t = (zh, en) => props.zh ? zh : en

const daily = ref(true)
const earlyTargets = read(targetsCSV)
const dayTrend = read(dayTrendCSV)
const dayStages = read(dayStagesCSV)
const dayAges = read(dayAgesCSV)
const targets = computed(() => daily.value ? dayTargets : earlyTargets)
const trend = read(trendCSV)
const histogram = read(histogramCSV)
const reconnect = read(reconnectCSV)
const ages = read(ageCSV)
const resources = read(resourcesCSV)
const views = computed(() => daily.value ? [
  ['trend', t('全天趋势', 'Trend')],
  ['rtt', t('握手对比', 'RTT')],
  ['gain', t('收益排行', 'Ranking')],
  ['stock', t('库存回退', 'Inventory')],
  ['stages', t('版本分段', 'Stages')],
  ['risk', t('慢握手', 'Slow RTTs')],
  ['age', t('探测间隔', 'Probe age')],
  ['resource', t('资源变化', 'Resources')]
] : [
  ['rtt', t('握手对比', 'RTT')],
  ['gain', t('收益排行', 'Ranking')],
  ['histogram', t('直方图', 'Histogram')],
  ['cdf', 'CDF'],
  ['trend', t('时段趋势', 'Trend')],
  ['age', t('独立实验', 'Retest trials')],
  ['stock', t('库存回退', 'Inventory')],
  ['resource', t('资源变化', 'Resources')]
])
const view = ref(props.compact ? 'gain' : 'trend')
const scope = ref('all')
const measure = ref('mean')
const weight = ref('business')
const unit = ref('pct')
const resource = ref('cpu_pct')
const study = ref('graded')
const series = ref('gain')
const steady = ref(false)
const expanded = ref(false)
const cursor = ref(0)
const byTarget = computed(() => ['rtt', 'gain', 'stock', 'risk'].includes(view.value))
const phaseView = computed(() => view.value === 'stages')
const ageView = computed(() => daily.value && view.value === 'age')
function selectStudy(day) {
  if (daily.value === day) return
  daily.value = day
  view.value = props.compact ? 'gain' : day ? 'trend' : 'rtt'
  scope.value = 'all'
  measure.value = 'mean'
  weight.value = 'business'
  unit.value = 'pct'
  resource.value = 'cpu_pct'
  series.value = 'gain'
  steady.value = false
}
const distribution = computed(() => ['histogram', 'cdf'].includes(view.value))
const scored = computed(() => ['rtt', 'gain'].includes(view.value) || (!daily.value && view.value === 'trend'))
const statName = computed(() => ({ mean: t('均值', 'Mean'), median: t('中位数', 'Median'), p95: 'P95', jitter: t('抖动','Jitter') })[measure.value])
const valueName = computed(() => unit.value === 'pct' ? '%' : ' ms')
const selected = computed(() => targets.value.filter(row =>
  scope.value === 'all' || row.group === scope.value || row.target === scope.value))
const sum = (rows, key) => rows.reduce((n, row) => n + row[key], 0)
const fmt = (value, places = 2) => value.toFixed(places)
const count = n => n.toLocaleString('en-US')
const signed = n => (n > 0 ? '+' : n < 0 ? '−' : '') + fmt(Math.abs(n))
const percent = (n, total) => n * 100 / total
const minutes = seconds => fmt(seconds / 60, 1).replace(/\.0$/, '')
const groupName = g => t('出口 ', 'Uplink ') + g
const attempts = row => row.issued + row.inactive + row.empty
const hit = row => percent(row.issued, attempts(row))
const stages = computed(() => dayStages.filter(r => !steady.value || !r.warmup))
const stageName = r => 'r' + r.revision + (r.warmup ? t(' 预热', ' warm-up') : r.revision === 1 ? '' : t(' 稳态', ' steady'))
const stageTotal = computed(() => ({
  issued: sum(stages.value, 'issued'), inactive: sum(stages.value, 'inactive'), empty: sum(stages.value, 'empty')
}))
const ageRange = (r,i) => (dayAges[i+1] ? r.from_min + '–' + dayAges[i+1].from_min : '≥' + r.from_min) + ' min'
const download = computed(() => {
  if (byTarget.value) return daily.value ? 'day-targets.csv' : 'targets.csv'
  if (daily.value) return phaseView.value ? 'day-stages.csv' : ageView.value ? 'day-age.csv' : 'day-trend.csv'
  if (distribution.value) return 'histogram.csv'
  if (view.value === 'age') return study.value === 'single' ? 'reconnect.csv' : 'age.csv'
  return view.value === 'resource' ? 'resources.csv' : 'trend.csv'
})

const scores = computed(() => selected.value.map(row => {
  const control = row['control_' + measure.value + '_ms']
  const preferred = row['preferred_' + measure.value + '_ms']
  const ms = control - preferred
  const delta = unit.value === 'pct' ? percent(ms, control) : ms
  return { ...row, control, preferred, delta, fallback: row.empty + row.inactive,
    weight: weight.value === 'equal' ? 1 : row.preferred_valid }
}))
const summary = computed(() => {
  const data = scores.value
  const issued = sum(data, 'issued')
  const fallback = sum(data, 'fallback')
  const slower = data.filter(row => row.delta < 0).length
  return {
    gain: data.reduce((a, row) => a + row.delta * row.weight, 0) / sum(data, 'weight'),
    preferred: sum(data, 'preferred_valid'), control: sum(data, 'control_valid'),
    total: issued + fallback, issued, fallback, slower,
    slow: daily.value ? sum(data,'preferred_slow') : null
  }
})
const ranked = computed(() => {
  const sortKey = { rtt: 'control', gain: 'delta', stock: 'fallback', risk: 'preferred_slow' }[view.value]
  return [...scores.value].sort((a, b) => b[sortKey] - a[sortKey])
})
const limit = computed(() => props.compact ? 6 : 8)
const visible = computed(() => {
  const rows = ranked.value
  if (expanded.value || rows.length <= limit.value) return rows
  if (view.value === 'gain') return rows.slice(0, limit.value - 1).concat(rows.at(-1))
  return rows.slice(0, limit.value)
})
const maxRtt = computed(() => Math.max(...scores.value.flatMap(row => [row.control, row.preferred])))
const minGain = computed(() => Math.min(...scores.value.map(row => row.delta), 0))
const maxGain = computed(() => Math.max(...scores.value.map(row => row.delta), 0))
function position(gain) {
  return percent(gain - minGain.value, maxGain.value - minGain.value || 1) + '%'
}

const resourceName = computed(() => ({
  cpu_pct: t('服务 CPU', 'Service CPU'), rss_mib: t('服务内存', 'Service RSS'),
  tracked: t('整机连接跟踪', 'System conntrack')
})[resource.value])
const resourceUnit = computed(() => ({ cpu_pct: '%', rss_mib: ' MiB', tracked: '' })[resource.value])
const pooled = ['preferred', 'control'].map(key => sum(histogram, key))

// All line and histogram positions use the actual bucket widths and capture gaps.
const plot = computed(() => {
  const pref = t('优选', 'Preferred')
  const ctrl = t('随机对照', 'Control')
  const interval = row => '+' + minutes(row.from_s) + '–' + minutes(row.to_s) + ' min'
  if (daily.value) {
    const usage = view.value === 'resource'
    const cpu = resource.value === 'cpu_pct'
    const metric = usage ? cpu ? 'cpu_pct' : 'rss_peak_mib' : series.value
    const title = { cpu_pct: t('服务 CPU 均值', 'Mean service CPU'), rss_peak_mib: t('内存采样峰值', 'Peak sampled RSS'),
      gain: t('平均握手改善', 'Mean RTT reduction'), hit: t('优选命中率', 'Preferred hit rate'),
      fallback: t('普通回退', 'Fallbacks') }[metric]
    const byCause = metric === 'fallback'
    return {
      heading: title, labels: byCause ? [t('缺货', 'Empty slot'), t('未激活', 'Inactive')] : [title],
      unit: byCause ? '' : metric === 'rss_peak_mib' ? ' MiB' : '%',
      ticks: [0,6,12,18,24], end: 24, axis: 'h',
      note: usage ? t('按小时汇总', 'Hourly aggregates') : t('第 6、14 小时含预热', 'Warm-ups in hours 6 and 14'),
      rows: dayTrend.map(r => ({
        x:r.hour - 0.5, label:(r.hour - 1) + '–' + r.hour + ' h',
        values: byCause ? [r.empty,r.inactive] : [metric === 'hit' ? hit(r) : metric === 'gain' ? r.gain_pct : r[metric]],
        detail: metric === 'gain' ? count(r.preferred_valid) + t(' 次配对业务', ' matched handshakes')
          : count(r.issued) + ' / ' + count(attempts(r)) + t(' 优选 / 新建', ' preferred / new')
      }))
    }
  }
  if (distribution.value) {
    const cdf = view.value === 'cdf'
    const end = histogram.at(-1).to_ms
    let p = 0, c = 0
    return {
      heading: cdf ? t('低于该 RTT 的比例', 'Share below each RTT') : t('握手 RTT 分布', 'Handshake RTT distribution'),
      labels: [pref, ctrl], unit: '%', ticks: [0, 50, 100, 150, end], end, axis: 'ms',
      note: t('两组分别计算样本占比', 'Share of valid handshakes in each group'),
      rows: histogram.map(r => {
        p = (cdf ? p : 0) + r.preferred
        c = (cdf ? c : 0) + r.control
        return { x: cdf ? r.to_ms : (r.from_ms + r.to_ms) / 2,
          label: (cdf ? '< ' : r.from_ms + '–') + r.to_ms + ' ms',
          values: [percent(p, pooled[0]), percent(c, pooled[1])], detail: count(p) + ' / ' + count(c) }
      })
    }
  }
  if (view.value === 'trend') {
    const key = [measure.value, weight.value, unit.value].join('_')
    const end = trend.at(-1).to_s
    return {
      heading: t('分时段改善', 'Reduction by interval'), labels: [statName.value], unit: valueName.value,
      ticks: [0, 2400, 4800, 7200, end], end, axis: 'min', scale: 60,
      note: t('斜纹为未采集时段', 'Hatching marks a gap in capture'),
      rows: trend.map(r => ({ x: (r.from_s + r.to_s) / 2, label: interval(r), window: r.window,
        from: r.from_s, to: r.to_s, values: [r[key]],
        detail: r.paired_targets + t(' 个目标 · ', ' targets · ') + r.preferred_matched + ' / ' + r.control_matched }))
    }
  }
  if (view.value === 'age') {
    if (study.value === 'single') {
      return {
        heading: t('重连后进入快档的比例', 'Share in the fast band after reconnecting'),
        labels: [t('原快档端口', 'Previously fast'), t('随机新端口', 'New random ports')], unit: '%',
        ticks: [5, 15, 30, 45, 60], end: 60, axis: 'min',
        note: t('单目标，各组端口不同', 'One target with distinct ports per group'),
        rows: reconnect.map(r => ({ x: r.delay_min, label: r.delay_min + ' min',
          values: [percent(r.fast_again, r.fast_n), percent(r.fresh_fast, r.fresh_n)],
          detail: r.fast_again + '/' + r.fast_n + ' · ' + r.fresh_fast + '/' + r.fresh_n }))
      }
    }
    const keep = study.value === 'graded'
    return {
      heading: keep ? t('优质端口复测通过率', 'Retest pass rate for selected ports') : t('复测改善', 'Retest reduction'),
      labels: [keep ? t('通过率', 'Pass rate') : statName.value], unit: '%',
      ticks: [0, 900, 1800, 2700, 3600], end: 3600, axis: 'min', scale: 60,
      note: t('14 个目标，按计划间隔分组', '14 targets grouped by scheduled delay'),
      rows: ages.map(r => ({ x: r.delay_s, label: r.delay_s + ' s',
        values: [keep ? percent(r.kept, r.graded) : r[measure.value + '_equal_pct']],
        detail: keep ? r.kept + ' / ' + r.graded : r.valid_pairs + t(' 对 · 目标等权', ' pairs · equal targets') }))
    }
  }
  const end = resources.at(-1).to_s
  return {
    heading: resourceName.value, labels: [statName.value], unit: resourceUnit.value,
    ticks: [0, 900, 1800, 2700, end], end, axis: 'min', scale: 60,
    note: t('首段观测，每 12 秒采样', 'First capture, sampled every 12 s'),
    rows: resources.map(r => ({ x: (r.from_s + r.to_s) / 2, label: interval(r),
      values: [r[resource.value + '_' + measure.value]], detail: r.samples + t(' 个样本', ' samples') }))
  }
})
const point = computed(() => plot.value.rows[cursor.value] || plot.value.rows[0])
const ceiling = computed(() => {
  if (view.value === 'cdf' || (view.value === 'age' && study.value !== 'gain') ||
      (daily.value && view.value === 'trend' && series.value === 'hit')) return 100
  const max = Math.max(...plot.value.rows.flatMap(row => row.values))
  const step = max > 1000 ? 1000 : max > 20 ? 10 : max > 5 ? 2 : 1
  return Math.ceil(max / step) * step
})
const x = amount => percent(amount, plot.value.end)
const y = value => 100 - percent(value, ceiling.value)
const decimal = n => plot.value.unit ? fmt(n) : fmt(n, 0)
const axis = n => fmt(n / (plot.value.scale || 1), 1).replace(/\.0$/, '')
function line(index) {
  return plot.value.rows.map((r, i, rows) => {
    if (view.value === 'cdf') return (!i ? 'M0,100' : '') + 'H' + x(r.x) + 'V' + y(r.values[index])
    const move = !i || r.window !== rows[i - 1].window
    return (move ? 'M' : 'L') + x(r.x) + ',' + y(r.values[index])
  }).join(' ')
}
function hover(event) {
  if (event.pointerType === 'touch' && event.type === 'pointermove') return
  const box = event.currentTarget.getBoundingClientRect()
  const at = (event.clientX - box.left) / box.width * plot.value.end
  let distance = Infinity
  plot.value.rows.forEach((r, i) => {
    if (Math.abs(at - r.x) < distance) {
      distance = Math.abs(at - r.x)
      cursor.value = i
    }
  })
}
watch([daily, view, study, scope], () => {
  expanded.value = false
  cursor.value = 0
})
const table = computed(() => {
  if (phaseView.value) return {
    headers: [t('阶段','Stage'),t('相对秒数','Elapsed s'),t('优选','Preferred'),t('新建','New'),t('命中率','Hit rate'),t('缺货','Empty'),t('未激活','Inactive'),t('超时','Timeouts')],
    body: stages.value.map(r => [stageName(r),r.from_s+'–'+r.to_s,r.issued,attempts(r),fmt(hit(r))+'%',r.empty,r.inactive,r.timeout])
  }
  if (ageView.value) return {
    headers: [t('探测间隔','Probe age'), t('优选尝试','Attempts'), t('配对业务','Matched'), t('改善','Gain'), t('漂移中位数 ms','Median drift ms')],
    body: dayAges.map((r,i) => [ageRange(r,i),r.attempts,r.preferred_valid,fmt(r.gain_pct,3)+'%',r.drift_median_ms])
  }
  if (view.value === 'risk') return {
    headers: [t('目标','ID'),t('出口','Uplink'),t('优选尝试','Preferred'),t('慢握手','Slow'),t('观测重传','Retransmit'),t('超时','Timeouts')],
    body: ranked.value.map(r => [r.target,r.group,r.issued,r.preferred_slow,r.preferred_retransmitted,r.timeout])
  }
  if (byTarget.value) {
    const stock = view.value === 'stock'
    return {
      headers: [t('目标', 'ID'), t('出口', 'Uplink'), ...(stock
        ? [t('可用', 'Ready'), t('目标值', 'Goal'), t('优选分配', 'Assigned'), t('缺货', 'Miss'), t('未激活', 'Inactive')]
        : [t('对照 ms', 'Control ms'), t('优选 ms', 'Preferred ms'), t('改善', 'Gain') + valueName.value,
           t('有效优选', 'Valid preferred'), t('有效对照', 'Valid controls')])],
      body: ranked.value.map(r => [r.target, r.group, ...(stock
        ? [r.available, r.stock, r.issued, r.empty, r.inactive]
        : [fmt(r.control, 3), fmt(r.preferred, 3), fmt(r.delta, 3), r.preferred_valid, r.control_valid])])
    }
  }
  return {
    headers: [distribution.value ? 'RTT' : t('相对时间', 'Elapsed'), ...plot.value.labels.map(l => l + plot.value.unit), t('样本', 'Samples')],
    body: plot.value.rows.map(r => [r.label, ...r.values.map(n => fmt(n, plot.value.unit ? 3 : 0)), r.detail])
  }
})
</script>

<template>
  <section class="ecmp-results" :class="{ compact }" :aria-label="t('实测数据', 'Field measurements')">
    <div class="studies" role="group" :aria-label="t('观察时段','Observation period')">
      <button type="button" :aria-pressed="daily" @click="selectStudy(true)">
        {{ t('全天实测','Full day') }}<small>{{ t('24 小时', '24 h') }} · r1 → r2 → r3</small>
      </button>
      <button type="button" :aria-pressed="!daily" @click="selectStudy(false)">
        {{ t('早期实测','Early run') }}<small>{{ t('2 小时 41 分 03 秒','2 h 41 min 03 s') }} · r1</small>
      </button>
    </div>
    <div class="views" role="group" :aria-label="t('图表', 'Chart')">
      <button v-for="[key,label] in views" :key="key" type="button" :aria-pressed="view === key" @click="view = key">{{ label }}</button>
    </div>
    <div class="controls">
      <label v-if="byTarget">
        <span>{{ t('范围', 'Scope') }}</span>
        <select v-model="scope">
          <option value="all">{{ t('全部目标', 'All targets') }}</option>
          <option v-for="g in ['A','B','C']" :key="g" :value="g">{{ groupName(g) }}</option>
          <optgroup :label="t('单个目标', 'Single target')">
            <option v-for="r in targets" :key="r.target" :value="r.target">{{ r.target }} · {{ groupName(r.group) }}</option>
          </optgroup>
        </select>
      </label>
      <label v-if="daily && view === 'trend'">
        <span>{{ t('指标','Metric') }}</span>
        <select v-model="series">
          <option value="gain">{{ t('均值改善','Mean reduction') }}</option>
          <option value="hit">{{ t('优选命中率','Preferred hit rate') }}</option>
          <option value="fallback">{{ t('回退原因','Fallback causes') }}</option>
        </select>
      </label>
      <label v-if="view === 'age' && !daily">
        <span>{{ t('实验', 'Study') }}</span>
        <select v-model="study">
          <option value="graded">{{ t('14 个目标 · 复测通过率', '14 targets · pass rate') }}</option>
          <option value="gain">{{ t('14 个目标 · 延迟改善', '14 targets · RTT reduction') }}</option>
          <option value="single">{{ t('单目标 · 快档占比', 'One target · fast band') }}</option>
        </select>
      </label>
      <label v-if="view === 'resource'">
        <span>{{ t('指标', 'Metric') }}</span>
        <select v-model="resource">
          <option value="cpu_pct">{{ t('服务 CPU', 'Service CPU') }}</option>
          <option value="rss_mib">{{ daily ? t('内存采样峰值','Peak sampled RSS') : t('服务内存', 'Service RSS') }}</option>
          <option v-if="!daily" value="tracked">{{ t('整机连接跟踪', 'System conntrack') }}</option>
        </select>
      </label>
      <label v-if="scored || (!daily && (view === 'resource' || (view === 'age' && study === 'gain')))">
        <span>{{ t('统计量', 'Statistic') }}</span>
        <select v-model="measure">
          <option value="mean">{{ t('均值', 'Mean') }}</option>
          <option value="median">{{ t('中位数', 'Median') }}</option>
          <option value="p95">P95</option>
          <option v-if="daily" value="jitter">{{ t('抖动', 'Jitter') }}</option>
        </select>
      </label>
      <template v-if="scored">
        <label>
          <span>{{ t('改善幅度', 'Reduction') }}</span>
          <select v-model="unit">
            <option value="pct">{{ t('相对值', 'Relative') }} %</option>
            <option value="ms">{{ t('绝对值', 'Absolute') }} ms</option>
          </select>
        </label>
        <label v-if="!byTarget || scores.length > 1">
          <span>{{ t('汇总权重', 'Weight by') }}</span>
          <select v-model="weight">
            <option value="business">{{ t('业务加权', 'Connections') }}</option>
            <option value="equal">{{ t('目标等权', 'Equal targets') }}</option>
          </select>
        </label>
      </template>
      <label v-if="phaseView">
        <span>{{ t('统计范围','Coverage') }}</span>
        <select v-model="steady">
          <option :value="false">{{ t('全天 · 含两次预热','Full day with warm-ups') }}</option>
          <option :value="true">{{ t('仅非预热时段','Exclude both warm-ups') }}</option>
        </select>
      </label>
    </div>
    <template v-if="phaseView">
      <div class="heading" aria-live="polite">
        <div>
          <span>{{ steady ? t('分段命中率','Outside warm-ups') : t('全天命中率','Full-day hit rate') }}</span>
          <strong :class="{ slower: hit(stageTotal) < 99 }">{{ fmt(hit(stageTotal)) }}%</strong>
        </div>
        <div class="annotation">
          <b>{{ count(stageTotal.issued) }} / {{ count(attempts(stageTotal)) }}</b>
          <span>{{ t('缺货','Empty') }} {{ stageTotal.empty }} · {{ t('未激活','Inactive') }} {{ stageTotal.inactive }}</span>
        </div>
      </div>
      <div class="legend"><span>{{ t('优选命中','Preferred') }}</span><span class="loss">{{ t('普通回退','Fallback') }}</span></div>
      <div class="row-list">
        <div v-for="r in stages" :key="r.stage" class="item strip">
          <span class="name">{{ stageName(r) }}</span>
          <div class="gauge phase"><i :style="{ width: hit(r) + '%' }"></i></div>
          <b :class="{ slower: r.warmup }">{{ fmt(hit(r)) }}%</b>
          <small>{{ count(r.issued) }} / {{ count(attempts(r)) }}</small>
        </div>
      </div>
    </template>
    <template v-else-if="ageView">
      <div class="plot-head">
        <b>{{ t('距最近合格探测','Time since qualifying probe') }}</b>
        <span>{{ t('业务续期不重置间隔','Business renewals leave this clock unchanged') }}</span>
      </div>
      <div class="legend"><span>{{ t('同窗改善','Within-window gain') }}</span><small>{{ t('配对业务数','Matched count') }}</small></div>
      <div class="row-list">
        <div v-for="(r,i) in dayAges" :key="r.from_min" class="item strip">
          <span class="name">{{ ageRange(r,i) }}</span>
          <div class="gauge"><i :style="{ width: percent(r.gain_pct,5) + '%' }"></i></div>
          <b>{{ fmt(r.gain_pct) }}%</b>
          <small>{{ count(r.preferred_valid) }}</small>
        </div>
      </div>
    </template>
    <template v-else-if="byTarget">
      <div class="heading" aria-live="polite">
        <div v-if="view === 'risk'">
          <span>{{ t('慢握手 / 优选尝试','Slow / preferred attempts') }}</span>
          <strong>{{ summary.slow }} / {{ count(summary.issued) }}</strong>
        </div>
        <div v-else-if="view === 'stock'">
          <span>{{ t('优选命中率', 'Preferred hit rate') }}</span>
          <strong :class="{ slower: daily && percent(summary.issued,summary.total) < 99 }">{{ fmt(percent(summary.issued, summary.total)) }}%</strong>
        </div>
        <div v-else>
          <span>{{ statName }} · {{ measure === 'jitter' ? t('降低幅度','Reduction') : t('握手改善', 'RTT reduction') }}</span>
          <strong :class="{ slower: summary.gain < 0 }">{{ signed(summary.gain) }}{{ valueName }}</strong>
        </div>
        <div class="annotation">
          <template v-if="view === 'risk'">
            <span>{{ t('有效 RTT 超过 1 秒','Valid RTT over 1 second') }}</span>
            <span>{{ t('重传与超时可能重叠','Retransmits and timeouts may overlap') }}</span>
          </template>
          <template v-else-if="view === 'stock'">
            <b>{{ count(summary.issued) }} / {{ count(summary.total) }} · {{ t('回退', 'Fallback') }} {{ summary.fallback }}</b>
            <span>{{ t('期末库存与累计回退次数', 'Final stock and total fallbacks') }}</span>
          </template>
          <template v-else>
            <b>{{ count(summary.preferred) }} / {{ count(summary.control) }}</b>
            <span>{{ t('有效优选 / 随机对照', 'Valid preferred / control') }}</span>
            <span v-if="summary.slower" class="slower">{{ summary.slower }} {{ t('个目标变慢', 'slower') }}</span>
          </template>
        </div>
      </div>
      <div class="legend" :class="{ 'risk-legend': view === 'risk' }">
        <template v-if="view === 'rtt'"><span class="control">{{ t('随机对照', 'Control') }}</span><span>{{ t('优选', 'Preferred') }} · ms</span></template>
        <template v-if="view === 'gain'"><span>{{ t('改善', 'Faster') }}</span><span class="loss">{{ t('变慢', 'Slower') }}</span></template>
        <template v-if="view === 'stock'"><span>{{ t('可用 / 目标值', 'Ready / goal') }}</span><span class="loss">{{ t('回退次数', 'Fallbacks') }}</span></template>
        <template v-if="view === 'risk'"><b>{{ t('目标','ID') }}</b><small>{{ t('慢握手 / 优选','Slow / preferred') }}</small><small>{{ t('重传','Retries') }}</small><small>{{ t('超时','Timeouts') }}</small></template>
        <small v-else>{{ visible.length }} / {{ ranked.length }} {{ t('个目标', 'targets') }}</small>
      </div>
      <div class="row-list" :class="view">
        <div v-for="(r, i) in visible" :key="r.target" class="item"
             :class="{ split: view === 'gain' && visible.length < ranked.length && i === visible.length - 1 }">
          <span class="name">{{ r.target }} <small>{{ r.group }}</small></span>
          <template v-if="view === 'rtt'">
            <div class="tracks">
              <i class="control" :style="{ width: percent(r.control, maxRtt) + '%' }"></i>
              <i :style="{ width: percent(r.preferred, maxRtt) + '%' }"></i>
            </div>
            <span class="vals">{{ fmt(r.control) }}<br><b>{{ fmt(r.preferred) }}</b></span>
            <b :class="{ slower: r.delta < 0 }">{{ signed(r.delta) }}{{ valueName }}</b>
          </template>
          <template v-else-if="view === 'gain'">
            <div class="signed-line">
              <i class="zero" :style="{ left: position(0) }"></i>
              <i class="bar" :class="{ loss: r.delta < 0 }" :style="{ left: position(Math.min(0, r.delta)), right: 'calc(100% - ' + position(Math.max(0, r.delta)) + ')' }"></i>
            </div>
            <b :class="{ slower: r.delta < 0 }">{{ signed(r.delta) }}{{ valueName }}</b>
          </template>
          <template v-else-if="view === 'risk'">
            <b :class="{ slower: r.preferred_slow }">{{ r.preferred_slow }} / {{ count(r.issued) }}</b>
            <span>{{ r.preferred_retransmitted }}</span><span>{{ r.timeout }}</span>
          </template>
          <template v-else>
            <div class="gauge"><i :style="{ width: percent(r.available, r.stock) + '%' }"></i></div>
            <span>{{ r.available }} / {{ r.stock }}</span><b :class="{ slower: r.fallback }">{{ r.fallback }}</b>
          </template>
        </div>
      </div>
      <div v-if="ranked.length > limit" class="expand">
        <small v-if="view === 'gain' && !expanded">{{ t('前 ', 'Top ') }}{{ limit - 1 }}{{ t(' 名及末位', ' and last') }}</small>
        <button type="button" :aria-expanded="expanded" @click="expanded = !expanded">{{ expanded ? t('收起', 'Show less') : t('查看全部', 'Show all') }}</button>
      </div>
    </template>

    <template v-else>
      <div class="plot-head">
        <b>{{ plot.heading }}</b><span>{{ plot.note }}</span>
      </div>
      <div v-if="plot.labels.length > 1 || !daily" class="legend">
        <span v-for="(label, i) in plot.labels" :key="label" :class="{ control: i === 1 }">{{ label }}{{ plot.unit }}</span>
      </div>
      <div class="canvas" role="img" :aria-label="plot.heading" @pointermove="hover" @click="hover">
        <div class="gridline" v-for="a in [0,1,2,3,4]" :key="a" :style="{ top: a * 25 + '%' }">
          <small>{{ Number(fmt((4 - a) * ceiling / 4, 2)) }}</small>
        </div>
        <div v-if="!daily && view === 'trend'" class="gap" :style="{ left: x(trend[4].to_s) + '%', width: x(trend[5].from_s - trend[4].to_s) + '%' }"></div>
        <template v-if="view === 'histogram'">
          <div v-for="r in plot.rows" :key="r.label" class="bucket" :style="{ left: x(r.x) + '%', width: 86 / plot.rows.length + '%' }">
            <i v-for="(v, i) in r.values" :key="i" :class="{ control: i === 1 }" :style="{ height: (100 - y(v)) + '%' }"></i>
          </div>
        </template>
        <svg v-else viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true">
          <path v-for="(label, i) in plot.labels" :key="label" :d="line(i)" :class="{ control: i === 1 }" vector-effect="non-scaling-stroke" />
        </svg>
        <div class="hair" :style="{ left: x(point.x) + '%' }"></div>
        <template v-for="(r, j) in plot.rows" :key="r.label">
          <template v-if="view !== 'histogram'">
            <i v-for="(v, i) in r.values" :key="i" class="dot" :class="{ control: i === 1, current: j === cursor }"
               :style="{ top: y(v) + '%', left: x(r.x) + '%' }"></i>
          </template>
        </template>
        <small v-for="tick in plot.ticks" :key="tick" class="tick" :style="{ left: x(tick) + '%' }">
          {{ axis(tick) }}{{ tick === plot.end ? ' ' + plot.axis : '' }}
        </small>
      </div>
      <div class="readout">
        <select v-model="cursor" :aria-label="t('查看数据点', 'Inspect point')">
          <option v-for="(r, i) in plot.rows" :key="r.label" :value="i">{{ r.label }}</option>
        </select>
        <div aria-live="polite">
          <b v-for="(v, i) in point.values" :key="i" :class="{ muted: i === 1 }">{{ decimal(v) }}{{ plot.unit }}</b>
          <small>{{ point.detail }}</small>
        </div>
      </div>
    </template>

    <div class="data-link"><a :href="'/data/'+download" download>{{ t('完整 CSV','Full CSV') }} ↓</a></div>
    <details>
      <summary>{{ t('数据表', 'Data table') }}</summary>
      <div class="scroll" tabindex="0" role="region" :aria-label="t('图表数据', 'Chart data')">
        <table>
          <thead><tr><th v-for="h in table.headers" :key="h" scope="col">{{ h }}</th></tr></thead>
          <tbody>
            <tr v-for="row in table.body" :key="row[0]">
              <th scope="row">{{ row[0] }}</th>
              <td v-for="(v,i) in row.slice(1)" :key="i">{{ v }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </details>
  </section>
</template>

<style scoped>
.ecmp-results {
  --positive: #087451;
  --negative: #a65308;
  --control: #617188;
  --tint: color-mix(in srgb, var(--vp-c-brand-1) 8%, var(--vp-c-bg));
  --line: var(--vp-c-divider);
  --secondary: var(--vp-c-text-2);
  --paper: var(--vp-c-bg);
  --soft: var(--vp-c-bg-soft);
  container: results / inline-size;
  margin: 28px 0;
  padding: clamp(14px, 3vw, 24px);
  border: 1px solid var(--line);
  border-radius: 18px;
  background: var(--paper);
  color: var(--vp-c-text-1);
  font-size: 14px;
  font-variant-numeric: tabular-nums;
  line-height: 1.5;
  text-align: left;
}
:global(.dark .ecmp-results) {
  --positive: #63dfb4;
  --negative: #ffc471;
  --control: #abbad1;
}
.ecmp-results.compact { margin: 0; }
.ecmp-results * { box-sizing: border-box; }
.studies { display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:8px; margin-bottom:12px; }
.studies button { display:flex; flex-wrap:wrap; align-items:center; justify-content:center; gap:2px 12px; font-weight:600; }
.studies [aria-pressed="true"] { background:var(--tint); border-color:var(--vp-c-brand-1); color:var(--vp-c-brand-1); }
.data-link { float:right; padding:10px 0; font-size:13px; }
.data-link a { color:var(--vp-c-brand-1); text-decoration:underline; text-underline-offset:3px; }
button, select, summary {
  border-radius: 7px;
  font: inherit;
  color: inherit;
  cursor: pointer;
  touch-action: manipulation;
  scroll-margin-top: 100px;
}
button, select {
  min-height: 40px;
  padding: 6px 10px;
  border: 1px solid var(--line);
  background: var(--paper);
}
button:hover, select:hover { border-color: var(--vp-c-brand-1); }
:where(button, select, summary, .scroll):focus-visible {
  outline: 2px solid var(--vp-c-brand-1);
  outline-offset: 2px;
}
.views {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  padding: 4px;
  gap: 3px;
  background: var(--soft);
  border-radius: 12px;
}
.views button {
  font-size: 13px;
  font-weight: 550;
  padding-inline: 2px;
  border-color: transparent;
  color: var(--secondary);
  background: transparent;
}
.views button:hover { color: var(--vp-c-brand-1); }
.views button[aria-pressed="true"] {
  color: var(--vp-c-brand-1);
  background: var(--paper);
  border-color: var(--line);
  box-shadow: 0 1px 3px rgb(1 32 65 / 6%);
}
.controls {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin: 18px 0 0;
}
.controls:empty { display: none; }
.controls label {
  display: grid;
  min-width: 0;
  gap: 4px;
  font-size: 13px;
  flex: 1 1 108px;
}
.controls label:only-child { max-width: 300px; }
.controls label > span, small {
  font-size: 12px;
  font-weight: 450;
  color: var(--secondary);
}
select {
  min-width: 0;
  max-width: 100%;
  appearance: auto;
  padding: 7px 6px;
  text-overflow: ellipsis;
}
select option, select optgroup { background: var(--paper); }
.heading, .plot-head, .expand, .readout, .legend {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 14px;
  align-items: center;
}
.heading, .plot-head {
  margin-top: 20px;
  justify-content: space-between;
}
.heading > div { display: grid; gap: 3px; }
.heading span, .plot-head span, .legend, .readout, summary { font-size: 13px; color: var(--secondary); }
.heading strong {
  color: var(--positive);
  font-weight: 650;
  font-size: clamp(26px, 5cqw, 34px);
  line-height: 1.18;
  letter-spacing: -.025em;
}
.annotation { text-align: right; }
.annotation b { font-size: 16px; font-weight: 600; }
.legend { margin: 12px 0 8px; }
.legend span { display: inline-flex; align-items: center; gap: 6px; }
.legend span::before {
  content: "";
  width: 9px;
  height: 9px;
  background: var(--positive);
  border-radius: 50%;
}
.legend .control::before { background: var(--control); border-radius: 1px; }
.legend .loss::before { background: var(--negative); border-radius: 1px; transform: rotate(45deg); }
.legend small { margin-left: auto; }
.row-list { border-block: 1px solid var(--line); }
.item {
  display: grid;
  align-items: center;
  gap: 12px;
  min-height: 40px;
  padding: 5px 0;
  grid-template-columns: 58px minmax(32px, 1fr) 80px;
  text-align: right;
  font-size: 13px;
}
.rtt .item { grid-template-columns: 58px minmax(34px, 1fr) 62px 80px; }
.stock .item { grid-template-columns: 58px minmax(34px, 1fr) 72px 38px; }
.item.strip { grid-template-columns:88px minmax(35px,1fr) 64px 110px; }
.risk .item, .risk-legend { display:grid; grid-template-columns:1fr 1.8fr 1fr 1fr; gap:6px; text-align:right; }
.risk-legend b { text-align:left; }
.item + .item { border-top: 1px solid color-mix(in srgb, var(--line), transparent 50%); }
.item.split { border-top: 1px dashed var(--control); }
.name { font-weight: 600; text-align: left; }
.name small { margin-left: 3px; }
.tracks, .signed-line {
  background: repeating-linear-gradient(to right, var(--line) 0, var(--line) 1px, transparent 1px, transparent 25%);
}
.tracks { display: grid; gap: 8px; padding: 4px 0; }
.tracks i, .gauge i, .signed-line .bar { display: block; background: var(--positive); height: 6px; border-radius: 2px; }
.tracks .control { background: var(--control); border-radius: 0; }
.vals { color: var(--control); line-height: 1.25; }
.item b, .readout b { font-weight: 600; color: var(--positive); }
.ecmp-results .slower { color: var(--negative); }
.signed-line { position: relative; height: 20px; }
.signed-line .bar { position: absolute; top: 5px; height: 10px; border-radius: 0 3px 3px 0; }
.signed-line .zero { position: absolute; width: 1px; height: 100%; background: var(--control); }
.signed-line .loss { background: var(--negative); border-radius: 3px 0 0 3px; }
.gauge { height: 8px; background: var(--soft); border-radius: 4px; }
.gauge i { height: 100%; }
.gauge.phase { background:var(--negative); }
.expand { justify-content: flex-end; margin-top: 8px; }
.expand button { border-color: transparent; padding-inline: 6px; color: var(--vp-c-brand-1); font-size: 13px; }
.expand button:hover { background: var(--tint); }
.plot-head b { font-size: 16px; font-weight: 600; }
.canvas {
  height: clamp(160px, 38cqw, 256px);
  margin: 24px 26px 42px 42px;
  position: relative;
  cursor: crosshair;
  touch-action: pan-y;
}
.gridline, .hair, .tick, .gap, .dot, .bucket, svg { position: absolute; pointer-events: none; }
.gridline { left: 0; right: 0; border-top: 1px solid var(--line); }
.gridline small { position: absolute; right: calc(100% + 7px); transform: translateY(-50%); }
.gap {
  height: 100%;
  background: repeating-linear-gradient(-45deg, var(--line), var(--line) 1px, transparent 1px, transparent 6px);
}
.hair { height: 100%; border-left: 1px dashed var(--control); opacity: .6; }
.tick { top: calc(100% + 8px); white-space: nowrap; transform: translateX(-50%); }
.tick:last-child { transform: translateX(-66%); }
.bucket { display: flex; gap: 2px; transform: translateX(-50%); height: 100%; align-items: flex-end; }
.bucket i { width: 50%; background: var(--positive); border-radius: 2px 2px 0 0; }
.bucket .control { background: var(--control); }
svg { inset: 0; width: 100%; height: 100%; overflow: visible; }
path { fill: none; stroke: var(--positive); stroke-width: 2.5; }
path.control { stroke: var(--control); stroke-dasharray: 6 3; }
.dot {
  border: 1px solid var(--paper);
  border-radius: 50%;
  background: var(--positive);
  width: 8px;
  height: 8px;
  transform: translate(-50%, -50%);
}
.dot.control { background: var(--control); border-radius: 1px; }
.dot.current { width: 12px; height: 12px; box-shadow: 0 0 0 2px var(--paper); }
.readout { justify-content: space-between; background: var(--soft); border-radius: 10px; padding: 8px 12px; }
.readout > div { display: flex; align-items: baseline; column-gap: 10px; flex-wrap: wrap; }
.readout b { font-size: 16px; }
.readout .muted { color: var(--control); }
details { margin-top: 12px; }
summary { padding: 10px 0; color: var(--vp-c-brand-1); }
.scroll { overflow: auto; max-height: 26rem; }
.scroll table { display: table; width: 100%; border-collapse: collapse; font-size: 13px; margin: 0; }
.scroll :where(td, th) { white-space: nowrap; padding: 6px 10px; text-align: right; border: 1px solid var(--line); }
.scroll th { font-weight: 600; }
.scroll thead th { position: sticky; top: 0; background: var(--soft); }
.scroll tr > :first-child { text-align: left; }
@container results (min-width: 760px) {
  .views { grid-template-columns: repeat(8, minmax(0, 1fr)); }
}
@container results (max-width: 522px) {
  .controls { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 8px; }
  .controls > :only-child { grid-column: 1 / -1; }
  .views { gap: 2px; }
  .views button { font-size: 12px; }
  .item { grid-template-columns: 44px minmax(32px, 1fr) 65px; gap: 6px; font-size: 12px; }
  .name small { margin: 0; }
  .rtt .item { grid-template-columns: 44px minmax(25px, 1fr) 51px 64px; }
  .stock .item { grid-template-columns: 44px minmax(34px, 1fr) 62px 28px; }
  .item.strip { grid-template-columns:75px minmax(24px,1fr) 48px; }
  .item.strip small { grid-column:2/-1; }
  .studies button { font-size:13px; }
  .plot-head { gap: 3px; }
  .canvas { margin-left: 34px; margin-right: 22px; }
  .tick, .gridline small { font-size: 11px; }
  .annotation { text-align: left; }
}
@container results (max-width: 345px) {
  .views { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .views:lang(zh) { grid-template-columns: repeat(4, minmax(0, 1fr)); }
  .tick:not(:last-child):nth-last-child(2) { display: none; }
  .legend small { margin-left: 0; }
}
@media (pointer: coarse) {
  button, select, summary { min-height: 44px; }
  select { font-size: 16px; }
}
@media print {
  .ecmp-results { break-inside: avoid; padding: 8px; }
  .views, .controls, .expand, .data-link, .studies button[aria-pressed="false"] { display: none; }
  .scroll { overflow: visible; max-height: none; }
  .scroll :where(td, th) { font-size: 10px; padding: 3px; }
}
</style>
