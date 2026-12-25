import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { join } from 'node:path'
import Ajv2020 from 'ajv/dist/2020.js'
import { site } from './catalog.mjs'

const read = file => readFileSync('packages/ecmp-optimizer/management/' + file + '.go', 'utf8')
const snapshot = read('snapshot')
const versions = read('versions')
const validate = read('validate')
function extract(src, re) {
  const found = src.match(re)?.[1]
  if (!found) throw Error('Missing source constraint: ' + re)
  return found
}
const numbers = key => extract(validate, new RegExp(key)).split(',').map(Number)
const stocks = numbers('stocks := \\[\\]int\\{([\\d, ]+)\\}')
const intervals = numbers('\\[\\]int\\{([\\d, ]+)\\}, c.Main.Interval')
const options = (src,name) => extract(src,new RegExp(name + ' +\\= regexp.MustCompile\\(["`]([^"`]+)'))
function fields(struct, properties, source = snapshot) {
  const definition = extract(source,new RegExp('type ' + struct + ' struct \\{([^}]+)\\}'))
  const fields = Array.from(definition.matchAll(/(\S+)\s+`json:"(\w+)"/g), ([,type,name]) => [name,type])
  const types = { bool:'boolean', int:'integer', int64:'integer', string:'string', '[]string':'array', '[]target':'array', settings:'object' }
  if (!fields.length || Object.keys(properties).length !== fields.length
      || fields.some(([k,t]) => !(k in properties) || !types[t] || properties[k].type !== types[t]))
    throw Error('JSON fields differ from Go: ' + struct)
  return object(properties)
}
const object = properties => ({type:'object', additionalProperties:false, properties, required:Object.keys(properties)})
const number = (minimum,maximum) => ({type:'integer', minimum, ...(maximum == null ? {} : { maximum })})
const choice = (...values) => ({type:'string', enum:values})
const string = pattern => ({ type:'string', pattern })
const short = field => ({ ...string('^[^\\u0000-\\u001f\\u007f-\\u009f]*$'),
  maxLength:Number(extract(validate,new RegExp('validText\\(' + field + ', (\\d+)\\)'))) })
const stock = values => ({type:'integer',enum:values})
const enabled = {type:'boolean'}
const exclusions = string('^(?: *[0-9]{1,5}(?:-[0-9]{1,5})? *(?:, *[0-9]{1,5}(?:-[0-9]{1,5})? *)*)?$')
const main = fields('settings', {
  enabled, high_performance:enabled, stock:stock(stocks), exclude_preferred_ports:exclusions, dns_interval:stock(intervals),
  anchor_limit:number(8,1024), anchor_wan_limit:number(8,512)
})
const segment = '(?:25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])'
const id = string(options(snapshot,'identifier'))
const label = extract(validate,/domainLabel\s+= regexp.MustCompile\(`\^(.+)\$`/)
const remote = string('^(?:'+segment+'(?:\\.'+segment+'){3}:(?:[1-9][0-9]{0,3}|[1-5][0-9]{4}|6[0-4][0-9]{3}|65[0-4][0-9]{2}|655[0-2][0-9]|6553[0-5]))?$')
const target = fields('target', {
  anchor_enabled:enabled, anchor:remote, anchor_mode:choice('idle','echo'),
  anchor_key:string('^[a-zA-Z0-9_]{0,32}$'), anchor_check:remote,
  name:{ ...id, not:{ const:'main' } }, label:short('t.Label'),
  domain:{...string('^(?:(?:' + label + '\\.)+(?![0-9]+$)' + label + ')?$'), maxLength:253},
  address:string('^' + segment + '(?:\\.' + segment + '){3}$'),
  port:number(1,65535), wan:id, device:string(options(snapshot,'deviceName')), enabled,
  mode:choice('live','observe','pilot'), strategy:choice('auto','percentile'), stock:stock([0,...stocks]),
  exclude_ports:exclusions, dns:choice('fixed','notify','auto'), region:short('t.Region'), note:short('t.Note'),
  tags:{type:'array',maxItems:Number(extract(validate,/len\(t.Tags\) > (\d+)/)),items:{ ...short('tag'), minLength:1,not:string('^\\s*$') }}
})
// Existing exports predate the opt-in fields. In their absence the
// optimizer cannot open any anchor connections.
for (const item of [main,target]) item.required = item.required.filter(k => !k.startsWith('anchor') && k !== 'high_performance')
target.dependentSchemas = {
  anchor_enabled:{
    if:{properties:{enabled:{const:true},anchor_enabled:{const:true}}},
    then:{properties:{anchor:{type:'string',minLength:1}},required:['anchor']}
  }
}
target.if = {properties:{domain:{const:''}}}
target.then = {properties:{dns:{const:'fixed'}}}
const targets = {type:'array',items:target}
const config = fields('config',{ main,targets })
const row = fields('version',{id:string(options(versions,'versionID')), at:number(0), count:number(0)},versions)
const index = object({rows:{type:'array', items:row, maxItems:Number(extract(versions,/len\(rows\) == (\d+)/))}})
for (const value of [...target.properties.mode.enum, ...target.properties.strategy.enum, ...target.properties.dns.enum])
  if (!validate.includes('"' + value + '"')) throw Error('Unknown option ' + value)
export function schemas(folder) {
  const release = JSON.parse(readFileSync('docs/public/releases.json', 'utf8'))
  const ajv = new Ajv2020({strict:true})
  mkdirSync(folder,{ recursive:true })
  for (const [key,body] of Object.entries({config,targets,versions:index})) {
    const name = key + '.schema.json'
    const schema = {$schema:'https://json-schema.org/draft/2020-12/schema', $id:site+'/schemas/'+name,
      title:'ECMPilot ' + release.tag + ' · ' + key, ...body}
    ajv.compile(schema)
    writeFileSync(join(folder,name), JSON.stringify(schema,null,2)+'\n')
  }
}
