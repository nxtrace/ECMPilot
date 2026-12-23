<script setup lang="ts">
import { computed, nextTick, reactive, ref, useId } from 'vue'
import { assess, checkSteps } from './selfCheck.js'

const props = defineProps<{ zh: boolean }>()
const t = (zh: string, en: string) => props.zh ? zh : en
const id = useId()
const heading = ref<HTMLElement>()
const answers = reactive<Record<string, string>>({})
const steps = computed(() => checkSteps(t, answers))
const index = ref(0)
const current = computed(() => steps.value[index.value])
const showHelp = ref(false)
const remaining = computed(() => current.value?.questions.filter(q => !q.optional && !answers[q.key]).length ?? 0)
const guide = computed(() => t('/zh/guide/cgnat', '/en/guide/cgnat'))
function showHint(key: string) {
  return showHelp.value || answers[key] === 'unknown' || ['nat', 'mapping', 'anchor', 'packageArch'].includes(key)
}
function choose(key: string, value: string) {
  answers[key] = value
  const visible = new Set(steps.value.flatMap(step => step.questions.map(q => q.key)))
  for (const field of Object.keys(answers)) {
    if (!visible.has(field)) delete answers[field]
  }
}
const progress = computed(() => {
  if (!current.value) return 100
  const required = current.value.questions.filter(q => !q.optional).length
  return (index.value + 1 - remaining.value / required) * 25
})
const result = computed(() => current.value ? null : assess(answers, t))

async function go(step: number) {
  index.value = step
  showHelp.value = false
  await nextTick()
  heading.value?.focus({ preventScroll: true })
  heading.value?.scrollIntoView({ block: 'start' })
}
function reset() {
  for (const key of Object.keys(answers)) delete answers[key]
  go(0)
}
</script>

<template>
  <div class="ec-tool ec-check" :data-step="current ? index + 1 : 'result'">
    <div class="ec-toolbar">
      <span ref="heading" class="ec-title" tabindex="-1" role="heading" aria-level="2">
        <svg aria-hidden="true" width="20" height="20" viewBox="0 0 24 24">
          <path d="M12 2 4 5v6c0 5 3 9 8 11 5-2 8-6 8-11V5Z"/>
          <path d="m8.5 12 2.5 2.5 5-5"/>
        </svg>
        {{ current ? (index + 1) + ' / 4 · ' + current.title : t('自检结果', 'Your results') }}
      </span>
      <div class="ec-actions">
        <button v-if="current" type="button" class="ec-reset ec-help" :aria-expanded="showHelp"
          :aria-controls="id + '-questions'" @click="showHelp = !showHelp">
          {{ showHelp ? t('收起提示', 'Hide tips') : t('如何查看', 'How to check') }}
        </button>
        <button type="button" class="ec-reset ec-restart" @click="reset">{{ t('重置', 'Reset') }}</button>
      </div>
    </div>
    <div class="ec-progress" aria-hidden="true"><span :style="{ width: progress + '%' }"/></div>
    <div v-if="current" :id="id + '-questions'" class="ec-questions">
      <div v-for="q in current.questions" :key="q.key" class="ec-question" :data-key="q.key"
        role="radiogroup" :aria-labelledby="id + '-' + q.key" :aria-describedby="showHint(q.key) ? id + '-hint-' + q.key : undefined">
        <div :id="id + '-' + q.key" class="ec-label">{{ q.label }}</div>
        <div class="ec-options" :class="{ 'ec-four': Object.keys(q.options).length === 4 }">
          <label v-for="(choice, value) in q.options" :key="value">
            <input type="radio" :name="id + '-' + q.key" :value="value"
              :checked="answers[q.key] === value" @change="choose(q.key, String(value))"/>
            <span>{{ choice }}</span>
          </label>
        </div>
        <p v-if="showHint(q.key)" :id="id + '-hint-' + q.key" class="ec-note">
          {{ q.hint }}
          <a v-if="q.key === 'nat'" :href="guide + '#nat-types'" target="_blank" rel="noopener noreferrer">{{ t('NAT 类型', 'NAT types') }}</a>
          <template v-if="q.optional">
            {{ t('可跳过。', 'Optional.') }}
            <a :href="guide + '#tcp-check'" target="_blank" rel="noopener noreferrer">{{ q.key === 'anchor' ? t('锚定指南', 'Anchor guide') : t('如何测试', 'How to test') }}</a>
          </template>
        </p>
      </div>
    </div>
    <div v-else-if="result" class="ec-verdict" role="status" aria-atomic="true">
      <div v-for="part in result.parts" :key="part.key" :data-part="part.key" :data-state="part.state">
        <span class="ec-note">{{ part.title }}</span>
        <strong>{{ part.label }}</strong>
        <p v-for="reason in part.notes" :key="reason">{{ reason }}</p>
      </div>
    </div>
    <div class="ec-footer">
      <button v-if="index > 0" type="button" class="ec-back" @click="go(index - 1)">{{ t('上一步', 'Back') }}</button>
      <template v-if="current">
        <span class="ec-note" role="status">{{ remaining ? t('剩余 ' + remaining + ' 项未选', remaining + ' left') : t('本步已完成', 'Step complete') }}</span>
        <button type="button" class="ec-next" :disabled="remaining > 0" @click="go(index + 1)">
          {{ index + 1 === steps.length ? t('查看结果', 'Results') : t('下一步', 'Next') }}
        </button>
      </template>
      <a v-else-if="result" class="ec-link" :href="t('/zh/', '/en/') + result.next[0]">
        {{ result.next[1] }} <span aria-hidden="true">→</span>
      </a>
    </div>
  </div>
</template>

<style scoped src="./tool.css"></style>
<style scoped>
.ec-check .ec-toolbar { border: none }
.ec-progress { height: 3px; background: var(--vp-c-divider) }
.ec-progress span { display: block; height: 100%; background: var(--ec-accent) }
.ec-questions { padding: 4px var(--ec-pad) }
.ec-question {
  display: grid;
  grid-template-columns: minmax(142px, 27%) minmax(0, 1fr);
  gap: 12px;
  padding: 12px 0;
  align-items: center;
}
.ec-question + .ec-question { border-top: 1px solid var(--vp-c-divider) }
.ec-label { font-weight: 550; text-wrap: pretty }
.ec-options { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px }
.ec-options label { position: relative; display: flex; min-width: 0; cursor: pointer; touch-action: manipulation }
.ec-options input { position: absolute; width: 1px; height: 1px; left: 50%; top: 50%; opacity: 0 }
.ec-options span {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 44px;
  width: 100%;
  padding: 6px 4px;
  overflow-wrap: anywhere;
  font-size: 13px;
  line-height: 1.35;
  text-align: center;
  text-wrap: balance;
  color: var(--vp-c-text-1);
  border: 1px solid color-mix(in srgb, var(--vp-c-text-2) 42%, var(--vp-c-divider));
  border-radius: 8px;
}
.ec-options span:hover { background: var(--vp-c-bg-soft) }
.ec-options input:checked + span {
  color: var(--ec-accent);
  border-color: var(--ec-accent);
  box-shadow: inset 0 0 0 1px var(--ec-accent);
  background: var(--vp-c-brand-soft);
  font-weight: 650;
}
.ec-options input:focus-visible + span { outline: 3px solid var(--ec-accent); outline-offset: 2px }
.ec-options.ec-four { grid-template-columns: repeat(4, minmax(0, 1fr)) }
[data-key="packageArch"] .ec-options { grid-template-columns: repeat(2, minmax(0, 1fr)) }
.ec-toolbar .ec-title { scroll-margin-top: 100px; font-weight: 600; color: var(--vp-c-text-1) }
.ec-title:focus { outline: none }
.ec-actions { display: flex; align-items: center; gap: 4px }
.ec-check .ec-actions .ec-reset { margin: 0; min-height: 44px }
.ec-actions .ec-restart { color: var(--vp-c-text-2) }
.ec-question .ec-note { grid-column: 1 / -1; overflow-wrap: anywhere }
.ec-note a { white-space: nowrap }
.ec-footer {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 10px;
  padding: 12px var(--ec-pad);
  border-top: 1px solid var(--vp-c-divider);
}
.ec-footer .ec-note, .ec-link { margin-left: auto }
.ec-footer :is(button, a) {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  min-height: 44px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 8px;
  padding: 7px 16px;
  color: var(--vp-c-text-1);
  font: inherit;
  font-weight: 600;
  text-decoration: none;
  cursor: pointer;
  touch-action: manipulation;
}
.ec-footer .ec-back:hover, .ec-footer button:disabled { background: var(--vp-c-bg-soft) }
.ec-footer button:disabled { color: var(--vp-c-text-2); cursor: not-allowed }
.ec-footer .ec-next { transition: none }
.ec-footer .ec-next:enabled, .ec-footer .ec-link {
  background: var(--vp-button-brand-bg);
  border-color: transparent;
  color: var(--vp-button-brand-text);
}
.ec-footer :is(.ec-next:enabled,.ec-link):hover { background: var(--vp-button-brand-hover-bg) }
.ec-link:focus-visible { outline: 3px solid var(--ec-accent); outline-offset: 3px }
.ec-verdict {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: var(--ec-pad);
  padding: 18px var(--ec-pad);
  background: var(--vp-c-bg-soft);
}
.ec-verdict strong { display: block; font-size: 17px; line-height: 1.4; font-weight: 650; margin: 5px 0 }
.ec-verdict [data-state="pass"] strong { color: var(--ec-positive) }
.ec-verdict :is([data-state="review"], [data-state="stop"]) strong { color: var(--ec-caution) }
.ec-verdict p { font-size: 13px; color: var(--vp-c-text-2) }
.ec-verdict p + p { margin-top: 5px }
@container tool (max-width: 685px) {
  .ec-question { grid-template-columns: minmax(0, 1fr); gap: 8px }
}
@container tool (max-width: 560px) {
  .ec-verdict { grid-template-columns: minmax(0, 1fr) }
  .ec-verdict > div + div { padding-top: 10px; border-top: 1px solid var(--vp-c-divider) }
}
@container tool (max-width: 490px) {
  .ec-options, .ec-options.ec-four { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 6px }
  .ec-options label:last-child:nth-child(odd) { grid-column: 1 / -1 }
  .ec-footer { gap: 6px; font-size: 13px }
  .ec-footer :is(button, a) { padding-inline: 10px }
  .ec-check .ec-toolbar { flex-wrap: wrap; gap: 0 6px; padding-block: 4px }
  .ec-actions { margin-left: auto; gap: 0 }
  .ec-check .ec-actions .ec-reset { padding-inline: 5px }
  .ec-toolbar .ec-title { min-height: 36px; gap: 4px }
}
@container tool (max-width: 390px) {
  [data-key="packageArch"] .ec-options { grid-template-columns: minmax(0, 1fr) }
}
@media print {
  .ec-options { display: flex }
  .ec-options input:not(:checked) + span, .ec-footer button, .ec-footer .ec-note { display: none }
}
</style>
