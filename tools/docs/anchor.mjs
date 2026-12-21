import { repository } from './catalog.mjs'

// A partial publication must not offer a script or container for deployment.
export function anchorAssets(release) {
  const { tag, assets } = release
  const file = name => assets.find(entry => entry.name === name)
  const installer = file('install-anchor.sh')
  const keys = ['SHA256SUMS', 'SHA256SUMS.rsa.sig', 'ecmpilot.rsa.pub', 'SHA256SUMS.sig', 'ecmpilot.pub'].map(file)
  const platforms = ['amd64', 'arm64'].map(arch => ({
    arch,
    kit: file(`ECMPilot-Anchor-${tag}-linux-${arch}.tar.gz`),
    binary: file(`ecmpilot-anchor-${tag}-linux-${arch}`)
  }))
  const files = [installer, ...keys, ...platforms.flatMap(p => [p.kit, p.binary])]
  if (!/^v\d+\.\d+\.\d+$/.test(tag) || !files.every(f => f?.url && f.size > 0 && /^[a-f0-9]{64}$/.test(f.sha256))) return null
  return { tag, installer, keys, platforms, files }
}

export function anchorMarkdown(source, release, zh, site) {
  const anchor = anchorAssets(release)
  const t = (en, cn) => zh ? cn : en
  const pending = t(`Anchor is unavailable in ${release.tag}. Check the published files before deploying.`,
    `${release.tag} 尚未提供锚定服务。部署前请核对发布文件。`)
  if (!anchor) return source
    .replace(/<!-- anchor-(?:install|downloads) -->[^\n]*/g, pending)
    .replace('<!-- anchor-rsa -->', '')
    .replace(/<!-- anchor-published -->[\s\S]*?<!-- \/anchor-published -->/g, '')

  const digest = name => anchor.keys.find(f => f.name === name).sha256
  const script = [
    '```sh',
    '(',
    '  set -eu',
    '  umask 077',
    '  work=$(mktemp -d)',
    '  cd "$work"',
    `  base='${repository}/releases/download/${anchor.tag}'`,
    `  script_sha='${anchor.installer.sha256}'`,
    `  fetch() { curl -qfsSL --proto '=https' --proto-redir '=https' "$1" -o "$2"; }`,
    `  fetch '${site}/install-anchor.sh' install-anchor.sh`,
    `  printf '%s  install-anchor.sh\\n' "$script_sha" | sha256sum -c -`,
    '  for f in ecmpilot.rsa.pub SHA256SUMS SHA256SUMS.rsa.sig; do fetch "$base/$f" "$f"; done',
    ...['ecmpilot.rsa.pub', 'SHA256SUMS', 'SHA256SUMS.rsa.sig'].map(name =>
      `  printf '%s  ${name}\\n' '${digest(name)}' | sha256sum -c -`),
    '  openssl dgst -sha256 -verify ecmpilot.rsa.pub -signature SHA256SUMS.rsa.sig SHA256SUMS',
    '  grep -Fqx "$script_sha  install-anchor.sh" SHA256SUMS',
    `  printf 'Installer directory: %s\\n' "$PWD"`,
    '  if [ "$(id -u)" -eq 0 ]; then',
    '    bash ./install-anchor.sh',
    '  else',
    '    sudo bash ./install-anchor.sh',
    '  fi',
    ')',
    '```'
  ].join('\n')
  const list = anchor.files.map(f => `- [${f.name}](${f.url}) · ${f.size} B · \`${f.sha256}\``).join('\n')
  return source
    .replace(/<!-- anchor-install -->[^\n]*/, () => script)
    .replace('<!-- anchor-rsa -->', '`ecmpilot.rsa.pub` · SHA-256 · `' + digest('ecmpilot.rsa.pub') + '`')
    .replace(/<!-- anchor-downloads -->[^\n]*/, () => list)
    .replace(/<!-- \/?anchor-published -->/g, '')
}
