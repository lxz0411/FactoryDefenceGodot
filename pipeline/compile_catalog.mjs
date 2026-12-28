// Offline CSV compiler. Static controls remain authored in .tscn files.
// Only labels marked with metadata/catalog_text participate in data updates.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { join, relative } from 'node:path'
import { catalog } from './src/config/catalog.js'

const project = fileURLToPath(new URL('../', import.meta.url))
const write = process.argv.includes('--write')
const pending = new Map()
const load = file => readFileSync(file, 'utf8')
const render = template => template.replace(/\{([\w.]+)\}/g, (_, field) => {
  let value = catalog
  for (const token of field.split('.')) {
    if (value == null || !Object.hasOwn(value, token)) throw Error('Unknown field ' + field)
    value = value[token]
  }
  if (!['number', 'string'].includes(typeof value)) throw Error('Expected text or a number ' + field)
  return String(value)
})

let labels = 0
function checkScene(path) {
  const before = load(path)
  const blocks = before.split(/(?=^\[)/m)
  const after = blocks.map(block => {
    if (!block.startsWith('[node ')) return block
    const pattern = block.match(/^metadata\/catalog_text = ("[^\r\n]*")\r?$/m)
    if (!pattern) return block
    if (!/^text = "(?:[^"\\]|\\.)*"/m.test(block)) {
      throw Error(relative(project, path) + ' lacks a text property at ' + block.split('\n')[0])
    }
    labels++
    const caption = JSON.stringify(render(JSON.parse(pattern[1])))
    return block.replace(/^text = "(?:[^"\\]|\\.)*"/m, () => 'text = ' + caption)
  }).join('')
  if (before !== after) pending.set(path, after)
}

const scenes = join(project, 'scenes')
for (const name of readdirSync(scenes, { recursive: true })) {
  if (name.endsWith('.tscn')) checkScene(join(scenes, name))
}
for (const [name, value] of Object.entries({ catalog })) {
  const file = join(project, 'assets', 'data', name + '.json')
  const json = JSON.stringify(value, null, 2) + '\n'
  if (load(file).replaceAll('\r\n', '\n') !== json) pending.set(file, json)
}
for (const [file, text] of pending) {
  console.log(write ? 'Update' : 'Stale', relative(project, file))
  if (write) writeFileSync(file, text)
}
if (!write && pending.size) {
  console.error('Run node pipeline/compile_catalog.mjs --write to apply these changes.')
  process.exitCode = 1
} else {
  console.log('PASS', labels, 'bound labels,', Object.keys(catalog.stages).length, 'stages')
}
