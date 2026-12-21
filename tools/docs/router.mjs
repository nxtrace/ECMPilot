import { createHash } from 'node:crypto'
import { existsSync, readFileSync } from 'node:fs'
import { repository, site } from './catalog.mjs'

export const routerScript = 'install-router.sh'
export const scriptPath = 'docs/public/' + routerScript

// Only stable releases after v1.1.0 can carry the router installer. Anchor is independent.
export function routerAssets({ tag, assets }) {
  if (!/^v\d+\.\d+\.\d+$/.test(tag)) return null
  const base = repository + '/releases/download/' + tag
  const file = name => assets.find(a => a.name === name && a.url === base + '/' + name &&
    a.size > 0 && /^[a-f0-9]{64}$/.test(a.sha256))
  const required = ['ecmpilot.pub', 'SHA256SUMS', 'SHA256SUMS.sig'].map(file)
  const arches = ['x86_64', 'aarch64_generic', 'aarch64_cortex-a53', 'aarch64_cortex-a72', 'aarch64_cortex-a76']
    .filter(arch => file(`ECMPilot-${tag}-${arch}.tar.gz`))
  if (!required.every(Boolean) || !arches.length) return null

  const [major, minor, patch] = tag.slice(1).split('.').map(Number)
  const eligible = major > 1 || major === 1 && (minor > 1 || minor === 1 && patch > 0)
  return { tag, base, arches, required, installer: eligible ? file(routerScript) : null }
}

export function verifiedInstaller(files, path = scriptPath) {
  if (!files?.installer || !existsSync(path)) return false
  const bytes = readFileSync(path)
  return bytes.length === files.installer.size &&
    createHash('sha256').update(bytes).digest('hex') === files.installer.sha256
}

// The same commands appear in the browser, the offline manual and the agent pack.
function download(files, quick, zh) {
  const { tag, base, arches, required, installer } = files
  const check = f => `  printf '%s  ${f.name}\\n' '${f.sha256}' | sha256sum -c -`
  const lines = [
    '```sh', '(', '  set -eu', '  umask 077', '  test "$(id -u)" -eq 0',
    `  field() { awk -F"['\\"]" -v key="$1=" '$1==key {print $2; exit}' /etc/openwrt_release; }`,
    '  DISTRIB_ARCH=$(field DISTRIB_ARCH)',
    '  case "$(field DISTRIB_ID)" in OpenWrt|ImmortalWrt) ;; *) exit 1 ;; esac',
    `  field DISTRIB_RELEASE | grep -Eq '^(24\\.10|25\\.12)\\.[0-9]+$' || exit 1`,
    '  case "$DISTRIB_ARCH" in',
    '    ' + arches.join('|') + ') ;;',
    '    *) echo "Unsupported architecture" >&2; exit 1 ;;',
    '  esac',
    '  fetch=uclient-fetch',
    '  command -v "$fetch" >/dev/null || fetch=wget',
    '  for cmd in "$fetch" sha256sum usign; do command -v "$cmd" >/dev/null; done',
    '  work=$(mktemp -d /tmp/ecmpilot.XXXXXX)',
    '  cd "$work"',
    `  base='${base}'`,
    '  for f in ecmpilot.pub SHA256SUMS SHA256SUMS.sig; do',
    '    "$fetch" -O "$f" "$base/$f"',
    '  done',
    ...required.map(check),
    '  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig'
  ]
  if (quick) {
    lines.push(
      `  "$fetch" -O ${routerScript} '${site}/${routerScript}'`,
      check(installer),
      `  grep -Fqx '${installer.sha256}  ${routerScript}' SHA256SUMS`,
      `  printf 'cd %s\\n' "$work"`,
      (zh ? '  LC_ALL=zh_CN.UTF-8 ' : '  LC_ALL=C ') + 'sh ./' + routerScript
    )
  } else {
    lines.push(
      `  kit="ECMPilot-${tag}-$DISTRIB_ARCH.tar.gz"`,
      `  awk -v name="$kit" '$2 == name && NF == 2 { print }' SHA256SUMS > kit.sha256`,
      '  test "$(wc -l < kit.sha256)" -eq 1',
      '  "$fetch" -O "$kit" "$base/$kit"',
      '  sha256sum -c kit.sha256',
      `  printf 'cd %s\\n' "$work"`
    )
  }
  lines.push(')', '```')
  return lines.join('\n')
}

export function routerMarkdown(text, files, quick, zh) {
  const pending = zh
    ? '当前版本未发布路由器安装脚本。请选择 AI 辅助或手动安装。'
    : 'This version has no router installer. Use AI assistance or manual installation.'
  const manual = zh ? '请使用下方的离线步骤。' : 'Use the offline steps below.'
  return text
    .replace(/<!-- router-online -->([\s\S]*?)<!-- \/router-online -->/, quick ? '$1' : '<!-- router-offline -->' + pending)
    .replace(/<!-- router-script -->[^\n]*/, () => quick ? download(files, true, zh) : pending)
    .replace('<!-- router-checks -->', () => [
      '```sh', 'sh ./' + routerScript + ' preflight --json',
      'sh ./' + routerScript + ' verify --non-interactive', '```'
    ].join('\n'))
    .replace(/<!-- router-download -->[^\n]*/, () => files ? download(files, false, zh) : manual)
}
