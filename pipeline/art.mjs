import {build} from 'esbuild'
import {fileURLToPath} from 'node:url'
import {writeFileSync,mkdirSync} from 'node:fs'
import {brand} from './src/icons.js'
process.chdir(fileURLToPath(new URL('.',import.meta.url)))
mkdirSync('tmp',{recursive:true})
const svg=brand('app').replace('<svg ','<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" ')
writeFileSync('../mark.svg',svg)
await build({absWorkingDir:process.cwd(),entryPoints:['src/bake.js'],outfile:'tmp/generate.js',bundle:true,charset:'utf8',plugins:[{
  name:'compiled-data',
  setup(b){b.onLoad({filter:/config[\\/]catalog.js$/},()=>({contents:'import data from "../assets/data/catalog.json"; export const catalog=data',resolveDir:process.cwd()}))}
}]})

