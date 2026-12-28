// Optional cross-engine fixture refresh. This is a Node test hook, loaded
// only into the source game's isolated test workers by the command below.
import { appendFileSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { spawnSync } from 'node:child_process'
import { gzipSync } from 'node:zlib'

const here = fileURLToPath(new URL('.',import.meta.url))
const destination = join(here, '../tests/browser_saves.json.gz')

if (process.env.ASHEN_TEST_RECORDS) {
  const { Game } = await import(pathToFileURL(join(process.cwd(),'src/game/sim.js')).href)
  const output = join(process.env.ASHEN_TEST_RECORDS,process.pid + '.jsonl')
  const restore = Game.from
  const seen = new Set()
  Game.from = function (input) {
    const result = restore.call(this,input)
    const json = JSON.stringify(input)
    if (seen.has(json)) return result
    seen.add(json)
    const source = JSON.parse(json)
    const file = process.argv[1].split(/[\\/]/).pop()
    const record = { file, source }
    let expected = result
    // Two unit tests construct targeting dummies by hand. Populate missing
    // renderer fields in a copy, leaving the original test and inputs alone.
    if (source.enemies?.some(e => e.id == null)) {
      if (source.phase !== 'prep') throw Error('Incomplete live enemy in ' + file)
      if (file === 'sim.test.mjs') record.probe = 'pack'
      else if (file === 'advancement.test.mjs') record.probe = 'echo'
      else throw Error('Unknown mock targets in ' + file)
      source.enemies = source.enemies.map((e,i) => ({
        id:i+1, type:'crawler', max:e.hp, yaw:0, slow:0, offset:0, hurt:0, ...e
      }))
      source.eid = source.enemies.length
      expected = restore.call(this,source)
    }
    record.state = expected.save()
    record.terrain = expected.terrain
    record.capacity = expected.cap
    appendFileSync(output, JSON.stringify(record) + '\n')
    return result
  }
} else {
  if (!process.argv[2]) throw Error('Pass the web repository folder as the first argument')
  const web = resolve(process.argv[2])
  const tmp = join(here, 'tmp')
  mkdirSync(tmp,{recursive:true})
  const folder = mkdtempSync(join(tmp,'test-records-'))
  const result = spawnSync(process.execPath, [
    '--import',import.meta.url,'--test','--test-concurrency=3','tests/*.test.mjs'
  ], { cwd:web, env:{ ...process.env, ASHEN_TEST_RECORDS:folder }, encoding:'utf8', windowsHide:true })
  if (result.status !== 0) throw Error(result.stderr || result.stdout || result.error)
  const records = readdirSync(folder).sort().flatMap(name =>
    readFileSync(join(folder,name),'utf8').trim().split('\n').map(line => JSON.parse(line))
  )
  records.sort((a,b) => a.file < b.file ? -1 : a.file > b.file ? 1 : 0)
  if (records.length < 1) throw Error('No fixtures captured')
  const compressed = gzipSync(JSON.stringify(records),{level:9})
  writeFileSync(destination,compressed)
  console.log('PASS',records.length,'web restore cases including',records.filter(r=>r.probe).length,'target probes,',compressed.length,'bytes')
}
