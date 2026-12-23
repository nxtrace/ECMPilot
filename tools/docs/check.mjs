import { readFileSync, existsSync, readdirSync, writeFileSync } from 'node:fs'
import { posix } from 'node:path'
import { createHash } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import { parse } from 'parse5'
import { unzipSync } from 'fflate'
import { anchorAssets } from './anchor.mjs'
import { requiresRouterInstaller, routerAssets, routerScript, verifiedInstaller } from './router.mjs'
import { entries, sourcePath, locales, repository, route, site } from './catalog.mjs'
import { guide as helpGuide } from '../../packages/luci-app-ecmp-optimizer/files/www/luci-static/resources/ecmp/help.js'

const dist = 'docs/.vitepress/dist'
const pending = []
const errors = new Set()
const fail = message => errors.add(message)
const read = file => readFileSync(file, 'utf8')
const preview = process.env.DOCS_PREVIEW === '1'
const files = new Set(readdirSync(dist, {recursive:true}))
const pages = JSON.parse(read('docs/.vitepress/generated/pages.json'))
const anchors = new Map()
const links = []
const sha = data => createHash('sha256').update(data).digest('hex')
const redirects = new Set(read(dist + '/_redirects').trim().split('\n'))
for (const prefix of ['latest', 'v1.0', 'next']) {
  if (!redirects.has('/' + prefix + '/* /:splat 302')) fail('Missing legacy redirect: ' + prefix)
}

const release = JSON.parse(read('docs/public/releases.json'))
const anchor = anchorAssets(release)
const router = routerAssets(release)
const quick = verifiedInstaller(router)
if (quick !== requiresRouterInstaller(release.tag) || quick !== !!router?.installer || quick !== files.has(routerScript) ||
    quick && !verifiedInstaller(router, dist + '/' + routerScript)) fail('Router installer publication mismatch')
const script = dist + '/install-anchor.sh'
if (anchor && (!existsSync(script) || sha(readFileSync(script)) !== anchor.installer.sha256)) fail('Anchor installer digest')
if (!anchor && existsSync(script)) fail('Unexpected Anchor installer')
if (!preview) for (const lang of locales) {
  const pack = read(dist + '/' + lang + '/ai/cgnat.txt')
  const first = read(dist + '/' + lang + '/ai/install.txt')
  const guide = read(dist + '/' + lang + '/install.md')
  if (!first.includes(guide) || !guide.includes('usign -V') || !guide.includes('sh install.sh verify'))
    fail(lang + ' incomplete router installation instructions')
  if (quick && (!first.includes(read(dist + '/' + lang + '/start/first-target.md')) ||
      !guide.includes(router.installer.sha256) || !guide.includes(site + '/' + routerScript) ||
      !guide.includes('preflight --json &&\nsh ./' + routerScript + ' verify --non-interactive')))
    fail(lang + ' missing router verification')
  const html = read(dist + '/' + lang + '/install.html')
  if (quick !== html.includes('id="quick-install"')) fail(lang + ' incorrect router installer section')
  if (!quick && (first.includes(routerScript) || html.includes(routerScript)))
    fail(lang + ' unpublished router script')
  for (const chapter of ['guide/cgnat', 'guide/anchor-server']) {
    if (![pack, first].every(text => text.includes(site + '/' + lang + '/' + chapter)))
      fail(lang + ' incomplete Anchor reference: ' + chapter)
  }
  if (!pack.startsWith('# ECMPilot ' + release.tag + ' · ')) fail(lang + ' wrong AI release')
  if (anchor) {
    if (!pack.includes(anchor.installer.sha256) || !pack.includes(site + '/install-anchor.sh') ||
        !pack.includes('--version ' + release.tag.slice(1) + ' ') ||
        !pack.includes('ECMPilot-Anchor-' + release.tag + '-linux-${arch}.tar.gz') ||
        !pack.includes('ghcr.io/nxtrace/ecmpilot-anchor:' + release.tag))
      fail(lang + ' incomplete verified installer command')
    if (!anchor.files.every(f => first.includes(f.url) && first.includes(f.sha256)))
      fail(lang + ' incomplete server downloads')
  } else if (pack.includes(site + '/install-anchor.sh') || pack.includes('ghcr.io/nxtrace/ecmpilot-anchor:')) {
    fail(lang + ' unpublished server file')
  }
}

function visit(node, fn) {
  if (node.tagName) fn(node.tagName, Object.fromEntries(node.attrs.map(a=>[a.name,a.value])))
  if (node.childNodes) for (const child of node.childNodes) visit(child, fn)
}
for (const key of Object.keys(pages)) {
  const file = key + '.html'
  const ids = new Set()
  const path = '/' + key.replace(/\/index$/, '/')
  let canonical = '', languages = 0
  visit(parse(read(dist + '/' + file)), (tag, attr) => {
    if (attr.id && ids.has(attr.id)) fail(file + ' duplicate #' + attr.id)
    if (attr.id) ids.add(attr.id)
    if (tag === 'link' && attr.rel === 'canonical') canonical = attr.href
    if (tag === 'link' && attr.hreflang) languages++
    if (tag === 'img' && attr.alt === undefined) fail(file + ' missing alt')
    if (attr.src && /^(?:https?:)?\/\//.test(attr.src)) fail(file + ' remote resource')
    const href = attr.href || attr.src
    if (href) links.push([path,href])
  })
  anchors.set(file, ids)
  if (canonical !== site + path || languages !== 3) fail(file + ' canonical or language')
  if (/<!-- interactive -->|<PortalTool|<script\b/i.test(pages[key].raw)) fail('Non-Markdown in ' + key)
}
for (const lang of locales) {
  const page = route(lang, 'reference/versions')
  const source = sourcePath(lang, 'reference/versions')
  const targets = new Set(links.filter(([path]) => path === page).map(([, href]) => href))
  for (const href of [route(lang, 'index'), repository + '/blob/v1.0.1/' + source, repository + '/blob/main/' + source]) {
    if (!targets.has(href)) fail(page + ' missing version link: ' + href)
  }
  // LuCI opens a new tab, so its legacy URLs reach the server before VitePress.
  for (const { url } of helpGuide(lang === 'zh')) {
    if (!url.startsWith(site + '/v1.0/' + lang + '/')) fail('Unexpected help URL: ' + url)
    links.push(['LuCI', url.slice((site + '/v1.0').length)])
  }
}
for (const [path, href] of links) {
  let url
  try { url = new URL(href, site + (path === 'LuCI' ? '/' : path)) }
  catch { fail(path + ' invalid link'); continue }
  if (url.origin !== site) continue
  const name = decodeURIComponent(url.pathname).slice(1)
  if (/^(?:latest|v1\.0|next|docs)\//.test(name)) fail(path + ' uses a server redirect: ' + href)
  const file = name.endsWith('/') ? name + 'index.html' : files.has(name) ? name : name + '.html'
  if (!files.has(file) || (url.hash && !anchors.get(file)?.has(decodeURIComponent(url.hash.slice(1))))) {
    if (preview && !files.has(file)) continue
    fail(path + ' → ' + href)
  }
}
const commands = body => Array.from(body.matchAll(/```(?:sh|uci|json|bash)\n([\s\S]*?)```/g), m => m[1].trim()).sort()
const tokens = body => Array.from(body.matchAll(/`([a-z][\w.]*|[0-9][\d.,–-]*)`/g), m=>m[1])
const digits = body => [...new Set(Array.from(body.replace(/!?\[[^\]]*\]\(.*?\)/g,'').matchAll(/(?<![\w])\d+(?:[.,]\d+)*/g), x=>x[0]))].sort()
const ref = process.env.DOCS_BASE
let changed
const copyedit = new Set()
if (ref && !/^0+$/.test(ref) && /^[0-9a-f]{40}$/.test(ref)) {
  changed = new Set(execFileSync('git',['diff','--name-only',ref,'HEAD','--','docs'],{encoding:'utf8'}).split('\n'))
  // Allow explicit single-locale copyediting when every docs commit in the range opts in.
  const raw = execFileSync('git',['log','-z','--format=%(trailers:key=Docs-Copyedit,valueonly,separator=%x2C)',`${ref}..HEAD`,'--','docs'],{encoding:'utf8'})
  if (raw) {
    const sets = raw.split('\0').slice(0, -1).map(line => new Set(line.split(',').map(v => v.trim()).filter(v => locales.includes(v))))
    for (const lang of locales) if (sets.length && sets.every(s => s.has(lang))) copyedit.add(lang)
  }
}
for (const [slug] of [['index'],...entries]) {
  const pair = locales.map(lang=>sourcePath(lang,slug))
  if (pair.some(f => !existsSync(f))) {
    pending.push(slug + ' — missing page'); continue
  }
  const [en, zh] = pair.map(read)
  const changedLocale = changed && changed.has(pair[0]) !== changed.has(pair[1])
    ? (changed.has(pair[0]) ? locales[0] : locales[1]) : null
  if (changedLocale && !copyedit.has(changedLocale)) pending.push(slug + ' — review counterpart')
  if (String(commands(en)) !== String(commands(zh))) pending.push(slug + ' — commands')
  if (/^(reference\/(target|global|cli)|configuration|compatibility)$/.test(slug)) {
    if (String([...new Set(tokens(en))].sort()) !== String([...new Set(tokens(zh))].sort()))
      pending.push(slug + ' — terminology')
    if (String(digits(en)) !== String(digits(zh))) pending.push(slug + ' — numerical parameters')
  }
  if (/^(install|development\/security|start\/(uninstall|prepare|upgrade))$/.test(slug) &&
      (!/(signature|verify|authorized|permission|independent|protect|private|backup)/i.test(en)
        || !/(验签|签名|授权|获准|独立|私密|安全|备份)/.test(zh))) pending.push(slug + ' — safety note')
}
writeFileSync('docs/.vitepress/generated/translations.txt',pending.join('\n') + '\n')
if (pending.length) {
  console.log('Translation review:',pending.join(', '))
  if (!preview) fail('Unresolved translation differences')
}

for (const name of readdirSync('examples').filter(n=>n.endsWith('.uci'))) {
  const sample = read('examples/'+name)
  const count = sample.match(/^config /gm)?.length || 0
  if (!count || sample.match(/^\s+option enabled '0'$/gm)?.length !== count ||
      !sample.includes("option mode 'observe'") || /option address '(?!192\.0\.2\.)/.test(sample))
    fail('Unsafe example ' + name)
}
for (const args of [[], ['--day']]) {
  execFileSync('python3', ['-B', dist+'/research/recalculate.py', '--data', dist+'/data', ...args])
}

function privacy(file, bytes) {
  if (/\.(?:map|key|pem|sec|rsa|pcap|log)$/i.test(file) || /(^|\/)(?:private|\.env|\.git)(\/|$)/.test(file))
    fail('Sensitive file type: ' + file)
  if (file.endsWith('.png')) {
    for (let at=8; at+12<=bytes.length; at+=bytes.readUInt32BE(at)+12) {
      if (['eXIf','tEXt','zTXt','iTXt','tIME'].includes(bytes.toString('ascii',at+4,at+8))) fail('Review image metadata: '+file)
    }
    return
  }
  if (/\.(?:zip|woff2|ico|webp)$/.test(file)) return
  const body = bytes.toString('utf8')
  if (/-----BEGIN [A-Z ]*PRIVATE KEY-----|(?:github_pat_|gh[pousr]_)[\w-]{20,}|(?:\/Users\/|\/home\/)[\w.-]+\//.test(body))
    fail('Private token or path in ' + file)
  if (/\.(?:md|csv|txt|html|uci)$/.test(file) || /(?:^|\/)data\/.+\.json$/.test(file)) {
    const addresses = body.replace(/(?<![\d.])(?:10\.0\.0\.0\/8|172\.16\.0\.0\/12|192\.168\.0\.0\/16|100\.64\.0\.0\/10)(?![\d.])/g, '')
    for (const [ip] of addresses.matchAll(/(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])/g)) {
      if (!/^(?:192\.0\.2|198\.51\.100|203\.0\.113|127\.0\.0)\.\d+$/.test(ip)) fail('Review address in '+file)
    }
    if (/\b(?:FIXME|TODO)\b|@KEY_SHA256@/.test(body)) fail('Unresolved template in ' + file)
  }
}
const archive = readFileSync(dist+'/ECMPilot-handbook.zip')
if (sha(archive) !== read(dist+'/ECMPilot-handbook.zip.sha256').split(' ')[0]) fail('Manual checksum')
for (const [name, bytes] of Object.entries(unzipSync(archive))) {
  if (posix.normalize(name) !== name || name.startsWith('/') || name.startsWith('../')) fail('Unsafe manual member')
  if (name.endsWith('.html') && /<script\b|<(?:img|iframe|source)\b[^>]*src="https?:/i.test(Buffer.from(bytes).toString()))
    fail('Active offline content: '+name)
  if (/^(en|zh)\/(ai\/install\.txt|install\.md)$/.test(name) && sha(bytes) !== sha(readFileSync(dist + '/' + name)))
    fail('Offline installation instructions differ: ' + name)
  privacy(name,Buffer.from(bytes))
}
for (const name of files) {
  if (!name.includes('.') || !/\.[a-z0-9]+$/i.test(name)) continue
  privacy(name,readFileSync(dist+'/'+name))
}
const source = execFileSync('git',['ls-files','--cached','--others','--exclude-standard','-z'], {encoding:'utf8'})
for (const file of source.split('\0').filter(Boolean)) {
  if (!existsSync(file)) continue
  if (!/^(?:docs\/|examples\/|tools\/(?:research|docs)\/|README|\.github\/)/.test(file)) continue
  const bytes = readFileSync(file)
  const template = /^docs\/releases\/v\d+\.\d+\.\d+\.md$/.test(file)
  privacy(file, template ? Buffer.from(bytes.toString('utf8').replaceAll('@KEY_SHA256@', '')) : bytes)
}
if (errors.size) {
  console.error(Array.from(errors).slice(0,14).join('\n'), '\nProblems:', errors.size)
  process.exitCode = 1
} else console.log('Checked', Object.keys(pages).length, 'localized pages, release files, help destinations, data and manual')
