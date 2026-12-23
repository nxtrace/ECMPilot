<script setup>
import { computed, defineAsyncComponent, onMounted, onUnmounted, ref, watch, nextTick } from 'vue'
import { ChevronRight, ArrowLeft, ArrowRight, List, Check, History, FileText, ExternalLink, MessagesSquare, BookOpen, Download, Copy, SquarePen } from '@lucide/vue'
import SiteHeader from './SiteHeader.vue'
import { contentInfo, repository } from './paths'
import { copyText } from './copy.js'
import release from '../../public/releases.json'
const Home = defineAsyncComponent(() => import('./Home.vue'))
const { page, zh, slug, label, text, root, readerMenu, adjacent, pageUrl, group } = contentInfo()
const file = computed(() => page.value.frontmatter.source)
const headings = computed(() => page.value.headers || [])
const active = ref('')
const status = ref('')
const mobile = ref()
const rawURL = computed(() => pageUrl.value + '.md')
const edit = computed(() => repository + '/edit/main/' + file.value)
const feedback = computed(() => repository + '/issues/new?template=docs.md&title=' + encodeURIComponent('[Docs] ' + file.value))
let timer, observer
function notify(message) {
  clearTimeout(timer)
  status.value = message
  timer = setTimeout(() => { status.value = '' }, 2300)
}
async function copyPage() {
  try {
    const res = await fetch(rawURL.value, { referrerPolicy:'no-referrer' })
    if (!res.ok || res.headers.get('content-type')?.includes('html')) throw Error()
    await copyText(await res.text())
    notify(text('Markdown copied','已复制全文'))
  } catch { notify(text('Open the source to copy','复制失败，请打开源码页手动复制')) }
}
function trackSection() {
  observer?.disconnect()
  active.value = ''
  if (mobile.value) mobile.value.open = false
  if (!('IntersectionObserver' in window)) return
  const sections = [...document.querySelectorAll('article .prose h2')]
  observer = new IntersectionObserver(() => {
    const node = sections.filter(el => el.getBoundingClientRect().top < innerHeight * 0.35).pop()
    active.value = node ? '#' + node.id : ''
  }, { rootMargin: '-76px 0px -64% 0px' })
  sections.forEach(node => observer.observe(node))
}
onMounted(trackSection)
watch(slug, async () => { await nextTick(); trackSection() })
onUnmounted(() => { observer?.disconnect(); clearTimeout(timer) })
</script>

<template>
  <SiteHeader/>
  <main v-if="page.isNotFound" id="main" class="missing wrap">
    <p>404</p><h1>Page not found · 找不到页面</h1>
    <a class="primary" href="/en/start/preflight">Quick start</a> <a class="secondary" href="/zh/start/preflight">快速开始</a>
  </main>
  <Home v-else-if="slug === 'index'"/>
  <main v-else id="main" class="reading" :class="{ standalone: !group }">
    <aside v-if="group" class="directory" :aria-label="text('Chapters','章节')">
      <a class="version-link" :href="root+'reference/versions'">
        <BookOpen :size="16"/>{{ release.tag }} <span>{{ text('Latest','稳定版') }}</span><ChevronRight :size="15"/>
      </a>
      <nav v-for="g of readerMenu" :key="g.en" :aria-label="zh?g.zh:g.en">
        <h2>{{ zh?g.zh:g.en }}</h2>
        <a v-for="item of g.rows" :key="item[0]" :aria-current="item[0]===slug?'page':undefined" :href="root+item[0]">{{ label(item) }}</a>
      </nav>
    </aside>
    <article>
      <div class="crumbs">
        <a :href="root">ECMPilot</a><ChevronRight :size="13"/>
        <span>{{ group ? (zh ? group.zh : group.en) : text('Downloads','下载中心') }}</span>
        <a v-if="group" class="small-version" :href="root+'reference/versions'">{{ release.tag }}</a>
      </div>
      <details ref="mobile" class="mobile-index">
        <summary><List :size="16"/>{{ text('Contents','目录') }}</summary>
        <div v-for="g of readerMenu" :key="g.en">
          <strong>{{ zh ? g.zh : g.en }}</strong>
          <a v-for="item of g.rows" :key="item[0]" :href="root+item[0]">{{ label(item) }}</a>
        </div>
        <strong v-if="headings.length">{{ text('On this page','本页内容') }}</strong>
        <a v-for="heading of headings" :key="heading.link" :href="heading.link" @click="mobile.open=false">{{ heading.title }}</a>
      </details>
      <div class="article-actions">
        <button @click="copyPage"><Copy :size="15"/>{{ text('Copy page','复制全文') }}</button>
        <a :href="rawURL" download><Download :size="15"/>Markdown</a>
        <a :href="repository + '/blob/main/' + file" target="_blank" rel="noopener noreferrer"><FileText :size="15"/>{{ text('Source','源码') }}</a>
        <a :href="root+'development/ai'"><BookOpen :size="15"/>{{ text('AI packs','AI 资料包') }}</a>
      </div>
      <Content class="prose"/>
      <div class="page-feedback">
        <a :href="feedback" target="_blank" rel="noopener noreferrer"><MessagesSquare :size="15"/>{{ text('Feedback','反馈') }}</a>
        <a :href="edit" target="_blank" rel="noopener noreferrer"><SquarePen :size="15"/>{{ text('Edit page','编辑') }}</a>
        <a :href="repository+'/commits/main/'+file" target="_blank" rel="noopener noreferrer"><History :size="15"/>{{ text('History','历史') }}</a>
      </div>
      <nav class="pager" :aria-label="text('More in this section','前后文')">
        <template v-for="(item, p) of adjacent" :key="p">
          <a v-if="item" :href="root+item[0]">
            <span><ArrowLeft v-if="p===0" :size="15"/>{{ p===0 ? text('Previous','上一篇') : text('Next','下一篇') }}<ArrowRight v-if="p" :size="15"/></span>
            {{ label(item) }}
          </a>
          <span v-else/>
        </template>
      </nav>
    </article>
    <aside class="outline" :aria-label="text('On this page','本页目录')">
      <nav v-if="headings.length" :aria-label="text('Section links','本页章节')">
        <h2>{{ text('On this page','本页内容') }}</h2>
        <a v-for="section of headings" :key="section.link" :href="section.link" :aria-current="active===section.link?'location':undefined">{{ section.title }}</a>
      </nav>
      <a :href="root+'start/here'">{{ text('Start here','从这里开始') }}<ArrowRight :size="13"/></a>
      <a :href="root+'download'">{{ text('Downloads','下载中心') }}<Download :size="13"/></a>
    </aside>
    <div role="status" class="copied" v-if="status"><Check :size="16"/>{{status}}</div>
  </main>
  <footer class="foot">
    <div class="wrap">
      <a class="brand" :href="root"><img src="/favicon.svg" width="28" height="28" alt="">ECMPilot</a>
      <span>GPL-3.0-only</span>
      <nav :aria-label="text('Footer','页尾')">
        <a :href="root+'development/security'">{{ text('Security','安全报告') }}</a>
        <a :href="root+'development/changes'">{{ text('Releases','更新记录') }}</a>
        <a :href="root+'development/ai'">{{ text('AI packs','AI 资料包') }}</a>
        <a :href="repository" target="_blank" rel="noopener noreferrer">GitHub <ExternalLink :size="13"/></a>
      </nav>
    </div>
  </footer>
</template>
