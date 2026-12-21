import { createServer } from 'node:http'
import { statSync, readFileSync } from 'node:fs'
import { extname, resolve, sep } from 'node:path'
import { gzipSync } from 'node:zlib'

const root = resolve(process.argv[2] || 'docs/.vitepress/dist')
const port = Number(process.env.PORT || 4287)
const mime = {
  '.html':'text/html', '.css':'text/css', '.js':'text/javascript', '.mjs':'text/javascript',
  '.json':'application/json', '.xml':'application/xml', '.svg':'image/svg+xml', '.txt':'text/plain',
  '.md':'text/markdown', '.csv':'text/csv', '.uci':'text/plain', '.sh':'text/plain', '.py':'text/plain',
  '.woff2':'font/woff2', '.png':'image/png', '.webp':'image/webp', '.ico':'image/x-icon', '.zip':'application/zip', '.sha256':'text/plain'
}
createServer((req,res) => {
  if (!['GET','HEAD'].includes(req.method) || !['localhost:'+port, '127.0.0.1:'+port].includes(req.headers.host))
    return res.writeHead(403).end()
  try {
    const url = new URL(req.url, 'http://127.0.0.1')
    const pathname = decodeURIComponent(url.pathname)
    if (/^\/(?:v1\.0|latest|next)\/(?:zh|en)\//.test(pathname))
      return res.writeHead(302, { Location: url.pathname.replace(/^\/[^/]+/, '') }).end()
    const file = resolve(root, '.' + pathname)
    if (file !== root && !file.startsWith(root + sep)) return res.writeHead(403).end()
    const candidates = pathname.endsWith('/') ? [resolve(file, 'index.html')] : [file, file + '.html']
    const path = candidates.find(f => statSync(f, { throwIfNoEntry: false })?.isFile())
    if (!path && !pathname.endsWith('/') && statSync(file, { throwIfNoEntry: false })?.isDirectory())
      return res.writeHead(301, { Location: url.pathname + '/' }).end()
    const actual = path || resolve(root, '404.html')
    const type = actual.endsWith('SHA256SUMS') ? 'text/plain' : mime[extname(actual)]
    if (!type) return res.writeHead(404).end()
    const binary = type.startsWith('image/') && !type.includes('svg') || type.startsWith('font/') || type.endsWith('zip')
    const compress = !binary && req.headers['accept-encoding']?.includes('gzip')
    const body = readFileSync(actual)
    const output = compress ? gzipSync(body, { level:6 }) : body
    res.writeHead(path ? 200 : 404, {
      'Content-Type': type + (binary ? '' : '; charset=utf-8'), 'Content-Length': output.length,
      'Cache-Control': pathname.startsWith('/assets/') ? 'public, max-age=31536000, immutable' : 'no-cache',
      'Referrer-Policy':'no-referrer', 'X-Content-Type-Options':'nosniff', ...(process.env.LOCAL_SEO === '1' ? {} : { 'X-Robots-Tag':'noindex, nofollow' }),
      ...(compress ? { 'Content-Encoding':'gzip', Vary:'Accept-Encoding' } : {})
    })
    res.end(req.method === 'HEAD' ? undefined : output)
  } catch { res.writeHead(400).end() }
}).listen(port, '127.0.0.1', () => console.log('Local preview at http://127.0.0.1:' + port + '/'))
