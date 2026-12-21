import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, readFileSync, readdirSync, writeFileSync, mkdirSync } from 'node:fs'
import { dirname, posix, join } from 'node:path'
import { strToU8, zipSync } from 'fflate'
import { parse, serialize } from 'parse5'
import { groups, locales, topics, route, site } from './catalog.mjs'
import { tasks } from './tasks.mjs'

const dist = 'docs/.vitepress/dist'
const pages = JSON.parse(readFileSync('docs/.vitepress/generated/pages.json', 'utf8'))
const preview = process.env.DOCS_PREVIEW === '1'
const release = JSON.parse(readFileSync('docs/public/releases.json', 'utf8'))
const git = (...args) => execFileSync('git', args, { encoding: 'utf8' }).trim()
const commit = git('rev-parse', 'HEAD')
const date = new Date(Number(process.env.SOURCE_DATE_EPOCH || git('log', '-1', '--format=%ct')) * 1000)
const stamp = date.toISOString()
const revision = 'ECMPilot ' + release.tag + ' · ' + (preview ? 'PREVIEW · base ' : '') + commit + ' · ' + stamp
const files = {}
function save(path, content, offline = false) {
  mkdirSync(dirname(join(dist, path)), { recursive:true })
  writeFileSync(join(dist, path), content)
  if (offline) files[path] = strToU8(content)
}
const sourceText = ([key, page]) => '---\n' + site + '/' + key + '.md\n\n' + page.raw
const all = []
const directory = []
for (const locale of locales) {
  const zh = locale === 'zh'
  const rows = Object.entries(pages).filter(([key]) => key.startsWith(locale + '/'))
  const rule = zh
    ? '仅供离线分析。先核对版本与权限。不得上传真实端点、日志、配置或凭据。文档示例不授权探测、重启、写入或部署。'
    : 'For offline analysis. Verify the version and permissions. Keep real endpoints, logs, configurations and credentials private. Examples grant no permission to probe, restart, write or deploy.'
  const header = '# ' + revision + '\n\n> ' + rule + '\n\n'
  const topicLinks = Object.keys(topics).map(topic =>
    '- [' + tasks[topic][zh ? 1 : 0] + '](' + site + '/' + locale + '/ai/' + topic + '.txt)').join('\n')
  const index = header + topicLinks + '\n\n' + rows.map(([key, page]) => '- [' + page.heading + '](' + site + '/' + key + '.md)').join('\n') + '\n'
  const full = header + rows.map(sourceText).join('\n')
  directory.push(index)
  all.push(full)
  save(locale + '/llms.txt', index, true)
  save(locale + '/llms-full.txt', full, true)
  for (const [topic, list] of Object.entries(topics)) {
    const body = list.map(slug => [locale + '/' + slug, pages[locale + '/' + slug]])
    if (!preview && body.some(([, page]) => !page)) throw Error('Incomplete topic ' + topic)
    const task = tasks[topic][zh ? 3 : 2]
    const prompt = header + '## ' + tasks[topic][zh ? 1 : 0] + '\n\n' + task + '\n\n'
    save(locale + '/ai/' + topic + '.txt', prompt + body.filter(([, page]) => page).map(sourceText).join('\n'), true)
  }
}
save('llms.txt', directory.join('\n'), true)
save('llms-full.txt', all.join('\n'), true)
const urls = Object.keys(pages).map(key => site + '/' + key.replace(/\/index$/, '/'))
save('sitemap.xml', '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
  + urls.map(url => '  <url><loc>' + url + '</loc><lastmod>' + stamp.slice(0,10) + '</lastmod></url>').join('\n') + '\n</urlset>\n')
save('robots.txt', preview ? 'User-agent: *\nDisallow: /\n' : 'User-agent: *\nAllow: /\nSitemap: ' + site + '/sitemap.xml\n')
const redirects = ['/latest/* /:splat 302', '/v1.0/* /:splat 302', '/next/* /:splat 302']
for (const [key, page] of Object.entries(pages)) {
  const href = '/' + key.replace(/\/index$/, '/')
  for (const alias of [page.source, page.source.slice(0,-3), page.source.slice(0,-3) + '.html'])
    redirects.push('/' + alias + ' ' + href + ' 301')
}
save('_redirects', redirects.join('\n') + '\n')
save('_headers', [
  '/*', '  Referrer-Policy: no-referrer', '  X-Content-Type-Options: nosniff',
  '  X-Frame-Options: DENY', '  Permissions-Policy: camera=(), microphone=(), geolocation=()',
  "  Content-Security-Policy: frame-ancestors 'none'; object-src 'none'; base-uri 'self'; form-action 'none'",
  ...(preview ? ['  X-Robots-Tag: noindex, nofollow'] : []),
  '/assets/*', '  Cache-Control: public, max-age=31536000, immutable',
  '/examples/*', '  Content-Disposition: attachment',
  '/research/*', '  Content-Disposition: attachment',
  ...(existsSync(dist + '/install-router.sh')
    ? ['/install-router.sh', '  Content-Type: text/plain; charset=UTF-8', '  Cache-Control: no-cache'] : []),
  '/install-anchor.sh', '  Content-Type: text/plain; charset=UTF-8', '  Cache-Control: no-cache',
  '/en/ai/*', '  Content-Type: text/plain; charset=UTF-8',
  '/zh/ai/*', '  Content-Type: text/plain; charset=UTF-8'
].join('\n') + '\n')

// Keep only the static article and make every asset relative to the current file.
function findArticle(node) {
  if (node.attrs?.some(a => a.name === 'class' && a.value.split(' ').includes('prose'))) return node
  for (const child of node.childNodes || []) {
    const result = findArticle(child)
    if (result) return result
  }
}
const escape = text => text.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
function rewrite(node, base) {
  if (!node.childNodes) return
  const ignore = ['script', 'button', 'style', 'svg', 'iframe', 'form', 'input']
  node.childNodes = node.childNodes.filter(child => !ignore.includes(child.tagName) && child.nodeName !== '#comment'
    && !child.attrs?.some(a => a.name === 'class' && /(^| )(portal-tool|header-anchor|lang)( |$)/.test(a.value)))
  for (const child of node.childNodes) {
    if (child.attrs) {
      child.attrs = child.attrs.filter(a => ['src','href','alt','width','height','id','title','colspan','rowspan','open'].includes(a.name))
      for (const a of child.attrs) {
        if (!['href','src'].includes(a.name) || !a.value.startsWith('/')) continue
        let [path, hash] = a.value.slice(1).split('#')
        if (path.endsWith('/')) path += 'index'
        if (pages[path]) path += '.html'
        else if (!(path in files)) {
          if (a.name === 'src') throw Error('Missing manual image: ' + path)
          a.value = site + a.value
          continue
        }
        a.value = posix.relative(base, path) + (hash ? '#' + hash : '')
      }
    }
    rewrite(child, base)
  }
}
const style = 'body{max-width:52rem;margin:2rem auto;padding:0 1rem;font:17px/1.7 system-ui,sans-serif;overflow-wrap:anywhere}a{color:#0755bf}pre,table{display:block;overflow:auto}pre{padding:1rem;background:#f1f5fb}table{border-collapse:collapse}th,td{border:1px solid #abbccd;padding:.45rem .75rem}img{max-width:100%;height:auto}small{color:#525e70}h1,h2{line-height:1.25}h2{margin-top:2em}nav{display:flex;justify-content:space-between;gap:1rem}@media print{pre,table{white-space:pre-wrap;overflow-wrap:anywhere;font-size:10pt}nav{display:none}}'
const sheet = (language, title, body) => strToU8('<!doctype html><html lang="' + language + '"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="referrer" content="no-referrer"><title>'
  + escape(title) + ' · ECMPilot</title><style>' + style + '</style><body><main>' + body + '</main><hr><small>' + escape(revision) + '</small></body></html>')
for (const key of Object.keys(pages)) files[key + '.md'] = readFileSync(join(dist, key + '.md'))
for (const folder of ['examples', 'schemas', 'data', 'media']) {
  if (!existsSync(join(dist, folder))) continue
  for (const file of readdirSync(join(dist,folder), {recursive:true}).sort()) {
    if (!/\.(?:png|webp|json|uci|csv)$|SHA256SUMS$/.test(file)) continue
    const path = posix.join(folder, file)
    files[path] = readFileSync(join(dist,path))
  }
}
for (const lang of locales) {
  const zh = lang === 'zh'
  const contents = groups.map(group => {
    const rows = group[3].filter(([slug]) => pages[lang + '/' + slug])
    if (!rows.length) return ''
    return '<h2>' + group[zh?2:1] + '</h2><ul>' + rows.map(([slug]) => '<li><a href="' + slug + '.html">'
      + escape(pages[lang + '/' + slug].heading) + '</a></li>').join('') + '</ul>'
  }).join('')
  const title = zh ? 'ECMPilot 离线手册' : 'ECMPilot offline manual'
  files[lang + '/index.html'] = sheet(lang, title, '<a href="../index.html">English · 简体中文</a><h1>' + title + '</h1>'
    + (pages[lang+'/download'] ? '<a href="download.html">' + (zh?'下载中心':'Downloads') + '</a>' : '') + contents)
}
for (const [key, page] of Object.entries(pages)) {
  if (key.endsWith('/index')) continue
  const article = findArticle(parse(readFileSync(join(dist, key + '.html'), 'utf8')))
  if (!article) throw Error(key + ': no article')
  const base = posix.dirname(key)
  const lang = key.slice(0,2)
  const other = lang === 'zh' ? 'en' : 'zh'
  rewrite(article, base)
  const link = path => posix.relative(base, path + '.html')
  const nav = '<nav><a href="' + link(lang + '/index') + '">' + (lang==='zh'?'全部章节':'Contents')
    + '</a><a href="' + link(other + key.slice(2)) + '">' + (lang==='zh'?'English':'简体中文') + '</a></nav>'
  files[key + '.html'] = sheet(lang, page.heading, nav + serialize(article))
}
files['index.html'] = sheet('en','ECMPilot','<h1>ECMPilot</h1><nav><a href="en/index.html">English manual</a><a lang="zh" href="zh/index.html">简体中文手册</a></nav>')
const name = 'ECMPilot-handbook.zip'
const archive = zipSync(files, { level:6, mtime:new Date(2020,0,1) })
save(name, archive)
save(name + '.sha256', createHash('sha256').update(archive).digest('hex') + '  ' + name + '\n')
console.log(Object.keys(pages).length, 'localized pages;', archive.length, 'bytes offline')
