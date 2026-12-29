// Build instructions, not flattened objects. Blender assembles the objects and writes
// the source .blend plus the native mesh stream. A second, independent run of each
// original recipe on Kit is the geometry oracle, never the input to the game.
import * as T from 'three'
import {mkdirSync,writeFileSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {catalog as c} from './src/config/catalog.js'
import {Kit} from './src/view/kit.js'
import {reactor,plasma,gyro,drone,matrixRail,matrixSocket} from './src/view/core.js'
import {ownerOf,moduleArt,gradeBand,scaffold,previewKeys} from './src/view/specializations.js'
import {serac,floe,plow} from './src/view/glacier.js'
import {iceCrystal,hailstone} from './src/view/cryostat.js'
import {sandstone,oasis,outpost,sandScatter} from './src/view/desert.js'
import {units,upgradeRing,depotCargo,medic,destroyed} from './src/view/buildings.js'
import {ridge,deposit,cache,nest,wreck,waste} from './src/view/environment.js'
import {carapace,claws} from './src/view/swarm.js'
import {vaporMap} from './src/view/fog.js'
import {geologyTexture} from './src/view/textures.js'
import {parts} from './src/view/transport.js'
import {apron,skyline} from './src/view/outpost.js'
process.chdir(fileURLToPath(new URL('.',import.meta.url)))
const output='../assets/data/'
mkdirSync(output,{recursive:true})
mkdirSync('tmp',{recursive:true})
const json=(name,obj)=>writeFileSync(name,JSON.stringify(obj))
// Regenerate gameplay data separately with compile_catalog.mjs --write.

json(output+'rigs.json',{units,ownerOf,previewKeys})
writeFileSync('tmp/geology.raw',geologyTexture().image.data)
writeFileSync('tmp/vapor.raw',vaporMap(64).image.data)
const shapes=[],cacheId=new Map(),objects={}
class Blueprint extends Kit {
  commands=[]
  put(g,x,y,z,w,h,d,color,e=0,q){
    if(!cacheId.has(g)){
      cacheId.set(g,shapes.length)
      shapes.push([Array.from(g.attributes.position.array),Array.from(g.attributes.normal.array)])
    }
    const transform=new T.Matrix4().compose(new T.Vector3(x,y,z),q||new T.Quaternion(),new T.Vector3(w,h,d))
    transform.premultiply(this.base)
    this.commands.push(['stamp',transform.toArray(),cacheId.get(g),color,e])
    return this
  }
  tri(a,b,c,color,e=0){this.commands.push(['tri',this.base.toArray(),[a,b,c],color,e]);return this}
  loft(layers,color,e=0,caps=true){this.commands.push(['loft',this.base.toArray(),layers,color,e,caps]);return this}
  band(x,y,z,r,R,h,color,e=0,n=32,start=0,span=Math.PI*2){
    this.commands.push(['band',this.base.toArray(),[x,y,z,r,R,h,n,start,span],color,e])
    return this
  }
}
function build(group,key,fn){
  if(key in objects)throw Error('Duplicate key '+key)
  const recipe=new Blueprint(),reference=new Kit()
  fn(recipe)
  fn(reference)
  if(!reference.p.length)throw Error('Empty '+key)
  const n=reference.e.length, ref=new Float32Array(n*10)
  for(const [i,data] of [reference.p,reference.n,reference.c,reference.e].entries()){
    ref.set(data,i*n*3)
  }
  if(!ref.every(Number.isFinite))throw Error('Non-finite '+key)
  writeFileSync('tmp/'+key+'.oracle',ref)
  objects[key]={group,commands:recipe.commands,triangles:n/3}
}
for(const [k,part] of Object.entries({reactor,plasma,gyro,drone,matrixRail,matrixSocket,medic}))build('01_Core',k,part)
for(const [k,u] of Object.entries(units)){
  build('02_Units',k,u.base)
  if(u.top)build('02_Units',k+'-top',u.top)
}
for(const ore of Object.keys(c.ores)){
  if(ore!=='titanium'){
    build('02_Units','mine-'+ore,g=>units.mine.base(g,ore))
    build('02_Units','mine-'+ore+'-top',g=>units.mine.top(g,ore))
  }
  build('06_Basin','deposit-'+ore,g=>deposit(g,ore,178123))
}
for(const k of Object.keys(c.depotSpace))build('02_Units','cargo-'+k,g=>depotCargo(g,k))
for(const k of ['plant',...Object.keys(c.branches)])build('02_Units','wreck-'+k,g=>destroyed(g,k))
for(const k of Object.keys(ownerOf))build('03_Modules','mod-'+k,g=>moduleArt(g,k))
build('03_Modules','scaffold',scaffold)
for(let lv=2;lv<=c.units.arc.maxLevel;lv++)build('03_Modules','grade'+lv,g=>gradeBand(g,lv))
for(const lv of [2,3])build('03_Modules','level'+lv,g=>upgradeRing(g,lv))
for(const type of Object.keys(c.enemies)){
  build('04_Swarm','bug-'+type,g=>carapace(g,type,false))
  for(const sign of [-1,1])build('04_Swarm','leg'+sign+type,g=>claws(g,type,sign,false))
}
for(const [k,fn] of Object.entries(parts))build('05_Transport','pipe-'+k,fn)
build('06_Basin','nest',g=>nest(g,16331))
build('06_Basin','cache',cache)
for(let n=0;n<6;n++){
  const seed=912951+n*31825
  build('06_Basin','ridge'+n,g=>ridge(g,seed))
  build('06_Basin','debris'+n,g=>waste(g,seed))
  build('06_Basin','wreck'+n,g=>wreck(g,921015+n*791,n))
  for(const [k,make] of Object.entries({ridge:sandstone,pool:oasis,ruins:outpost,sand:sandScatter})){
    build('07_Desert','dune-'+k+n,g=>make(g,seed))
  }
}
for(let n=0;n<4;n++){
  build('09_Shelf','serac'+n,g=>serac(g,733+n*4351))
  build('09_Shelf','floe'+n,g=>floe(g,641+n*3991))
  build('09_Shelf','plow'+n,g=>plow(g,639+n*5721))
}
build('09_Shelf','ice-crystal',iceCrystal)
build('09_Shelf','hailstone',hailstone)
// Keep full precision on the horizon too. The browser used OverviewKit here.
build('08_Outpost','apron',apron)
build('08_Outpost','skyline',skyline)
json('tmp/instructions.json',{shapes,objects})
console.log(Object.keys(objects).length+' models, '+shapes.length+' primitive templates, '+Object.values(objects).reduce((s,x)=>s+x.triangles,0)+' triangles')
