import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join, posix } from 'node:path'
import { entries, groups, locales, repository, route, site, sourcePath } from './catalog.mjs'

import { schemas } from './schema.mjs'

const generated = 'docs/.vitepress/generated'
const content = 'docs/.vitepress/content'
const staging = content + '/public'
const preview = process.env.DOCS_PREVIEW === '1'
for (const folder of [generated, content]) {
  rmSync(folder, { recursive: true, force: true })
  mkdirSync(folder, { recursive: true })
}
function write(file, text) {
  mkdirSync(dirname(file), { recursive: true })
  writeFileSync(file, text)
}
const active = new Set(entries.filter(([slug]) => locales.every(lang => existsSync(sourcePath(lang, slug)))).map(([slug]) => slug))
const missing = entries.filter(([slug]) => !active.has(slug))
if (!preview && missing.length) throw Error('Missing translations: ' + missing.map(row => row[0]).join(', '))
if (preview) console.log('Paired preview:', active.size, '/', entries.length)
const catalog = groups.map(([key, en, zh, rows]) => ({ key, en, zh, rows: rows.filter(([slug]) => active.has(slug)) })).filter(g => g.rows.length)
write(generated + '/navigation.json', JSON.stringify(catalog))
const { icons } = JSON.parse(readFileSync('node_modules/@iconify-json/simple-icons/icons.json', 'utf8'))
write(generated + '/github.json', JSON.stringify(icons.github.body))
cpSync('docs/public', staging, { recursive: true })
schemas(staging + '/schemas')
cpSync('docs/assets', staging + '/media', { recursive: true, filter: p => !p.endsWith('.DS_Store') })
cpSync('examples', staging + '/examples', { recursive: true, filter: p => !p.endsWith('.DS_Store') })
if (existsSync('tools/research')) {
  for (const name of readdirSync('tools/research').filter(name => /\.(py|sh)$/.test(name)))
    cpSync('tools/research/' + name, staging + '/research/' + name)
}

function resolveLink(file, href, raw) {
  if (!raw && href.startsWith(site + '/')) return href.slice(site.length)
  if (/^(https?:|mailto:|#|\/)/.test(href)) return raw && href.startsWith('/') ? site + href : href
  const [path, hash] = href.split('#')
  const target = posix.normalize(posix.join(posix.dirname(file), path))
  let value
  if (target.startsWith('docs/assets/')) value = '/media/' + target.slice(12)
  else if (target.startsWith('docs/public/')) value = '/' + target.slice(12)
  else if (target.startsWith('examples/')) value = '/' + target
  else if (target.startsWith('tools/research/') && /\.(py|sh)$/.test(target)) value = '/' + target.slice(6)
  else if (/^docs\/(?!releases\/).*\.md$/.test(target)) {
    const locale = target.startsWith('docs/zh/') ? 'zh' : 'en'
    const name = target.slice(locale === 'zh' ? 8 : 5, -3)
    if (name === 'index' || active.has(name)) value = route(locale, name)
  }
  if (!value) value = repository + '/blob/main/' + target
  if (raw && value.startsWith('/')) value = site + value
  return value + (hash ? '#' + hash : '')
}
function render(file, source, raw) {
  let inCode = false
  return source.split('\n').map(line => {
    if (line.startsWith('```')) inCode = !inCode
    if (inCode) return line
    line = line.replace(/(!?\[[^\]]*\]\()([^\s)]+)(\))/g, (_, l, href, r) => l + resolveLink(file, href, raw) + r)
    if (raw) return line.replace(/<a id="[\w-]+"><\/a>/g, '').replace(/<!--.*?-->/g, '')
    return line.replace(/^(\[(English|简体中文|中文)\]\(.*?\)( · .*)?)$/, '')
  }).join('\n').trim() + '\n'
}
const interactions = {
  design: 'path', results: 'research', 'guide/fit': 'fit', 'guide/cgnat': 'anchor', compatibility: 'compatibility', download: 'downloads',
  'evaluation/calculators': 'calculators', 'luci/overview': 'help', 'development/ai': 'ai', 'start/here': 'tasks'
}
const plain = {}
for (const locale of locales) {
  const zh = locale === 'zh'
  for (const [slug, enTitle, zhTitle] of [['index', 'TCP source port selection', 'TCP 源端口优选'], ...entries]) {
    if (slug !== 'index' && !active.has(slug)) continue
    const file = sourcePath(locale, slug)
    const root = slug === 'index'
    const src = readFileSync(file, 'utf8').trim()
    const heading = src.match(/^# (.+)$/m)?.[1] || (zh ? zhTitle : enTitle)
    const first = src.split('\n').find(s => s.length > 25 && !/^[\s[!#|<`>*-]/.test(s)) || heading
    const frontmatter = {
      title: root ? (zh ? zhTitle : enTitle) : heading,
      description: first.replace(/\[([^\]]+)\]\([^)]+\)/g, '$1').replace(/[`*]/g, '').slice(0, zh ? 100 : 162),
      slug, source: file, language: locale
    }
    let body = render(file, src, false)
    if (slug === 'evaluation/calculators') body = body.replace(/<a id="(?:budget|inventory|benefit)"><\/a>/g, '')
    const widget = interactions[slug]
    if (widget) {
      const entry = '\n\n<PortalTool kind="' + widget + '" :zh="' + zh + '" />\n\n'
      body = body.includes('<!-- interactive -->') ? body.replace('<!-- interactive -->', entry) : body.replace(/\n## /, entry + '## ')
      if (!body.includes('<PortalTool ')) body += entry
    }
    if (slug === 'download') {
      body = body.replace('<!-- panel -->', '<PortalTool kind="panel" :zh="' + zh + '" />')
    }
    const raw = render(file, src, true)
    plain[locale + '/' + slug] = { raw, heading, source: file }
    write(staging + '/' + locale + '/' + slug + '.md', raw)
    write(content + '/' + locale + '/' + slug + '.md', '---\n' + JSON.stringify(frontmatter) + '\n---\n\n' + body)
  }
}
write(generated + '/pages.json', JSON.stringify(plain))
write(content + '/index.md', '---\ntitle: ECMPilot\nslug: index\nlanguage: en\nsearch: false\nsource: docs/index.md\n---\n\n' + plain['en/index'].raw)
