import { readFileSync, writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { createHash, verify } from 'node:crypto'
import { repository } from './catalog.mjs'
import { anchorAssets } from './anchor.mjs'
import { requiresRouterInstaller, routerAssets, routerScript, scriptPath } from './router.mjs'

const version = 'v' + readFileSync('VERSION', 'utf8').trim()
const fields = 'assets,isDraft,isPrerelease,tagName,url'
const checking = process.argv.includes('--check')
const sha256 = bytes => createHash('sha256').update(bytes).digest('hex')

function publishedInstallers(tag, assets) {
  const release = anchorAssets({ tag, assets })
  if (!release) throw Error('Incomplete Anchor distribution')
  function download(name) {
    const asset = assets.find(entry => entry.name === name)
    const bytes = execFileSync('gh', ['release', 'download', tag, '--repo', 'nxtrace/ECMPilot', '--pattern', name, '--output', '-'])
    if (bytes.length !== asset.size || sha256(bytes) !== asset.sha256) throw Error('Invalid ' + name)
    return bytes
  }
  const path = 'docs/public/install-anchor.sh'
  const key = download('ecmpilot.rsa.pub')
  const pin = sha256(key)
  const sums = download('SHA256SUMS')
  if (!verify('sha256', sums, key, download('SHA256SUMS.rsa.sig'))) throw Error('Invalid Anchor signature')
  const listed = new Set(sums.toString('ascii').trimEnd().split('\n'))
  for (const entry of assets) {
    if (!entry.name.startsWith('SHA256SUMS') && !listed.has(entry.sha256 + '  ' + entry.name))
      throw Error('Unsigned release asset ' + entry.name)
  }
  const script = download(release.installer.name)
  const expected = readFileSync('packaging/anchor/install-anchor.sh', 'utf8')
    .replaceAll('@VERSION@', tag.slice(1)).replaceAll('@RSA_SHA256@', pin)
  if (script.toString('utf8') !== expected) throw Error('Installer differs from source')
  const scripts = [[path, script]]
  if (assets.some(asset => asset.name === routerScript)) {
    const router = routerAssets({ tag, assets })
    if (!router?.installer) throw Error('Unsupported router installer release')
    const bytes = download(routerScript)
    const routerKey = sha256(download('ecmpilot.pub'))
    const expectedRouter = readFileSync('packaging/install-router.sh', 'utf8')
      .replaceAll('@VERSION@', tag.slice(1)).replaceAll('@KEY_SHA256@', routerKey)
    if (!bytes.equals(Buffer.from(expectedRouter))) throw Error('Router installer differs from source')
    scripts.push([scriptPath, bytes])
    // Preserve verified publisher pins for skipped releases in future signed kits.
    const pins = 'packaging/rollback-keys'
    const history = readFileSync(pins, 'utf8')
    const entry = tag.slice(1) + ' ' + routerKey
    const matches = history.split('\n').filter(line => line.startsWith(tag.slice(1) + ' '))
    if (matches.length && (matches.length !== 1 || matches[0] !== entry))
      throw Error('Conflicting rollback key for ' + tag)
    if (!matches.length) scripts.push([pins, Buffer.from(history.trimEnd() + '\n' + entry + '\n')])
  }
  if (checking) {
    for (const [file, bytes] of scripts)
      if (!bytes.equals(readFileSync(file))) throw Error('Website installer differs from release: ' + file)
  } else {
    if (process.env.ANCHOR_RSA_SHA256 !== pin) throw Error('Set ANCHOR_RSA_SHA256 from the verified signing job')
    for (const [file, bytes] of scripts) writeFileSync(file, bytes)
  }
}

function refresh(file, tag, required) {
  const release = JSON.parse(execFileSync('gh', ['release', 'view', tag, '--repo', 'nxtrace/ECMPilot', '--json', fields], { encoding: 'utf8' }))
  if (release.isDraft || release.isPrerelease || release.tagName !== tag ||
      release.url !== repository + '/releases/tag/' + tag) throw Error('Expected a stable release')
  const assets = release.assets.map(({ name, size, digest, state, url }) => {
    if (state !== 'uploaded' || !/^sha256:[\da-f]{64}$/.test(digest) || size <= 0 ||
        !/^[\w.-]+$/.test(name) || url !== repository + '/releases/download/' + tag + '/' + name)
      throw Error('Incomplete release asset ' + name)
    return { name, size, sha256: digest.slice(7), url }
  }).sort((a, b) => a.name < b.name ? -1 : 1)
  for (const name of ['SHA256SUMS', 'SHA256SUMS.sig', 'ecmpilot.pub', ...required])
    if (!assets.some(a => a.name === name)) throw Error('Missing ' + name)
  const output = JSON.stringify({ tag, url: release.url, assets }, null, 2) + '\n'
  if (tag === version) publishedInstallers(tag, assets)
  if (checking) {
    if (readFileSync(file, 'utf8') !== output) throw Error('Run node tools/docs/release.mjs to refresh the signed release metadata.')
  } else writeFileSync(file, output)
}

const architectures = ['x86_64', 'aarch64_generic', 'aarch64_cortex-a53', 'aarch64_cortex-a72', 'aarch64_cortex-a76']
const revision = version.slice(1) + '-r1'
const files = ['ecmpilot.rsa.pub', 'RELEASE.md', 'ECMPilot-' + version + '-source.tar.gz']
if (requiresRouterInstaller(version)) files.push(routerScript)
for (const arch of architectures) {
  files.push(`ECMPilot-${version}-${arch}.tar.gz`)
  for (const name of ['ecmp-optimizer', 'luci-app-ecmp-optimizer'])
    files.push(`${name}-${revision}-${arch}.apk`, `${name}_${revision}_${arch}.ipk`)
}
refresh('docs/public/releases.json', version, files)
refresh('docs/public/panel-release.json', 'luci-v1.0.0-r2', ['ECMPilot-LuCI-v1.0.0-r2-x86_64.tar.gz'])
