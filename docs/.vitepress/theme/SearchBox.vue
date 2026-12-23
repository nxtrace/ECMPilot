<script setup>
import { computed, onMounted, onUnmounted, ref, shallowRef, watch } from 'vue'
import { Search, X, History, FileText, ArrowRight } from '@lucide/vue'
import indices from '@localSearchIndex'
import MiniSearch from 'minisearch'
import { tokenize } from '../terms.mjs'

const props = defineProps({ lang: String })
const emit = defineEmits(['close'])
const dialog = ref()
const field = ref()
const input = ref('')
const selection = ref(0)
const db = shallowRef(null)
const failed = ref(false)
const stored = ref([])
const historyKey = 'ecmpilot-search-' + props.lang
const t = (en, zh) => props.lang === 'zh' ? zh : en
const matches = computed(() => {
  const phrase = input.value.trim()
  if (!db.value || !phrase) return []
  return db.value.search(phrase.slice(0, 100), {
    prefix: word => !word.startsWith('ecmterm') && word.length >= 3,
    fuzzy: word => word.length >= 5 && !word.startsWith('ecmterm') ? 0.2 : false,
    boost: { title: 5, titles: 1.7, text: 1 }
  }).slice(0, 14)
})
function excerpt(result) {
  const text = String(result.text || '').replace(/\s+/g, ' ')
  const phrase = input.value.toLowerCase().trim()
  const lower = text.toLowerCase()
  const hit = lower.indexOf(phrase)
  const start = Math.max(0, hit - 20)
  return (start ? '…' : '') + text.slice(start, start + (props.lang === 'zh' ? 64 : 120))
}
function move(delta) {
  const count = matches.value.length
  if (!count) return
  selection.value = (selection.value + delta + count) % count
  dialog.value.querySelector('#suggestion-' + selection.value)?.scrollIntoView({ block: 'nearest' })
}
function choose() {
  dialog.value.querySelector('#suggestion-' + selection.value)?.click()
}
function storeChoice() {
  const term = input.value.trim()
  if (term && term.length <= 60 && !/(\d+\.\d+\.\d+|[/:=@]|[A-Za-z0-9_-]{25})/.test(term)) {
    stored.value = [term, ...stored.value.filter(q => q !== term)].slice(0, 6)
    try { localStorage.setItem(historyKey, JSON.stringify(stored.value)) } catch {}
  }
  emit('close')
}
function clear() {
  stored.value = []
  try { localStorage.removeItem(historyKey) } catch {}
  field.value.focus()
}
watch(input, () => { selection.value = 0 })
onMounted(async () => {
  dialog.value.showModal()
  document.documentElement.classList.add('searching')
  field.value.focus()
  try {
    const previous = JSON.parse(localStorage.getItem(historyKey) || '[]')
    if (Array.isArray(previous)) stored.value = previous.filter(q => typeof q === 'string').slice(0,6)
  } catch {}
  try {
    const index = await indices[props.lang]()
    db.value = MiniSearch.loadJSON(index.default, { fields: ['title','titles','text'], storeFields: ['title','titles','text'], tokenize })
  } catch { failed.value = true }
})
onUnmounted(() => document.documentElement.classList.remove('searching'))
</script>

<template>
  <dialog ref="dialog" :aria-label="t('Documentation search','文档搜索')" @cancel.prevent="emit('close')" @click.self="emit('close')">
    <div class="panel">
      <div class="searchfield">
        <Search :size="22"/>
        <input ref="field" v-model="input" type="search" autocomplete="off" maxlength="100" spellcheck="false"
          :placeholder="t('Search pages, options and commands','搜索文章、参数或命令')" :aria-label="t('Search','搜索')"
          role="combobox" aria-controls="hits" aria-autocomplete="list" :aria-expanded="!!matches.length"
          :aria-activedescendant="matches.length ? 'suggestion-' + selection : undefined"
          @keydown.down.prevent="move(1)" @keydown.up.prevent="move(-1)" @keydown.enter.prevent="!$event.isComposing && choose()"/>
        <button class="icon" @click="emit('close')" :aria-label="t('Close','关闭')"><X :size="20"/></button>
      </div>
      <div class="scroll">
        <div aria-live="polite" class="status">
          <span v-if="failed">{{ t('Search index unavailable. Reload and try again.','索引加载失败，请刷新重试。') }}</span>
          <span v-else-if="!db">{{ t('Loading local index…','正在加载本地索引…') }}</span>
          <span v-else-if="!input.trim()">{{ stored.length ? t('Recent searches','最近搜索') : t('Suggested searches','常用搜索') }}</span>
          <span v-else>{{ matches.length ? t('Best matches','匹配段落') : t('No match. Try a shorter term.','未找到匹配内容，请尝试更简短的关键词。') }}</span>
          <button v-if="!input.trim() && stored.length" @click="clear">{{ t('Clear','清除') }}</button>
        </div>
        <div v-if="!input.trim()" class="recent">
          <button v-for="word in (stored.length ? stored : [t('First target','首个目标'), t('Fallback','回退'), 'P95', 'UCI', 'NAT'])" :key="word" @click="input=word;field.focus()">
            <History v-if="stored.length" :size="15"/>{{ word }}
          </button>
        </div>
        <div id="hits" role="listbox" :aria-label="t('Results','结果')">
          <a v-for="(result, i) in matches" :key="result.id" :id="'suggestion-'+i" role="option"
             :aria-selected="selection === i" :href="result.id" @pointermove="selection=i" @click="storeChoice">
            <FileText :size="17"/><span><small v-if="result.titles.length">{{ result.titles.join(' › ') }}</small>
              <strong>{{ result.title }}</strong><small>{{ excerpt(result) }}</small></span>
            <ArrowRight :size="16"/>
          </a>
        </div>
      </div>
      <footer>{{ t('Local search','本地搜索') }}<span>↑ ↓ {{ t('Select','选择') }}　↵ {{ t('Open','打开') }}　Esc {{ t('Close','关闭') }}</span></footer>
    </div>
  </dialog>
</template>

<style scoped>
dialog{width:min(660px,92vw);max-width:100%;max-height:100dvh;margin:10vh auto 0;padding:0;color:var(--ink);background:var(--surface);border:1px solid var(--line);box-shadow:0 24px 100px #071d3b38;border-radius:18px}
dialog::backdrop{background:#0d1a305c;backdrop-filter:blur(3px)}
.panel{display:flex;flex-direction:column;max-height:76dvh}
.searchfield,.status,footer,#hits a,.recent,.recent button{display:flex;align-items:center;gap:12px}
.searchfield{padding:12px 18px;color:var(--blue);border-bottom:1px solid var(--line)}
input{flex:1;min-width:0;font:inherit;font-size:17px;color:var(--ink);border:0;background:transparent;padding:8px 0;outline:none}
.scroll{overflow:auto;overscroll-behavior:contain;padding:0 10px 14px}
.status,footer{justify-content:space-between;color:var(--muted);font-size:13px;padding:14px 12px}
.status button{color:var(--blue)}
.recent{flex-wrap:wrap;padding:3px 10px 24px}
.recent button{border-radius:8px;background:var(--soft);padding:8px 12px;font-size:14px;overflow-wrap:anywhere}
#hits a{padding:12px;border-radius:10px}
#hits a[aria-selected=true],.recent button:hover{background:var(--tint);color:var(--blue)}
#hits a span{flex:1;display:grid;gap:4px;min-width:0}
#hits small{font-size:13px;color:var(--muted);line-height:1.5;overflow-wrap:anywhere}
#hits strong{font-size:15px}
footer{border-top:1px solid var(--line);padding:12px 22px;font-size:12px}
@media(max-width:620px){dialog{height:100dvh;width:100vw;border-radius:0;margin:0;border:0}.panel{height:100%;max-height:none}.scroll{flex:1}footer span{display:none}.searchfield{padding-top:max(env(safe-area-inset-top),12px)}}
</style>
