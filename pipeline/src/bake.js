// Offline conversion of the game's own vector artwork, model thumbnails and audio cues.
import {Atlas} from './view/atlas.js'
import {brand,stockIcon,paths,icon,stockArt,orbital} from './icons.js'
import {officer} from './officer.js'
import {wordmark} from './wordmark.js'
import {landscape} from './landscape.js'
import {drawRelief,cloudBank} from './view/drop.js'
import {Sound} from './audio.js'
import {random} from './game/data.js'

async function raster(mark,w,h){
  const img=new Image(w,h), canvas=document.createElement('canvas')
  canvas.width=w; canvas.height=h
  img.src='data:image/svg+xml;charset=UTF-8,'+encodeURIComponent(mark.replaceAll('currentColor','white')
     .replace('<svg ','<svg xmlns="http://www.w3.org/2000/svg" width="'+w+'" height="'+h+'" '))
  await img.decode()
  canvas.getContext('2d').drawImage(img,0,0,w,h)
  return canvas.toDataURL()
}
// Keep all three layers in the 170 x 188 design space so the original
// eye pivot (98,84) is independent of radio scale or window aspect ratio.
window.paintOfficer=async function(){
  const template=document.createElement('template')
  template.innerHTML=officer
  const portrait=template.content.querySelector('svg')
  const eyes=portrait.cloneNode(true)
  for (const child of [...eyes.children]) {
    if (!child.matches('defs,.eyes')) child.remove()
  }
  portrait.querySelector('.eyes').remove()
  const alert=portrait.cloneNode(true)
  portrait.querySelector('.calling').remove()
  alert.querySelector('.smile').remove()
  alert.querySelector('.brows').setAttribute('transform','translate(0 -3)')
  const out={}
  for (const [name,svg] of Object.entries({officer:portrait,officer_alert:alert,officer_eyes:eyes})) {
    out[name]=await raster(svg.outerHTML,680,752)
  }
  return out
}
window.paintSeismic=()=>Object.fromEntries(Object.entries(new Atlas().createThumbs('quake')).map(([k,v])=>['thumb/'+k,v]))
window.paintPolar=()=>{
  const atlas=new Atlas(),out={}
  for(const type of ['cryo','skimmer','shellback','specter','siren','leviathan']){
    for(const [k,v] of Object.entries(atlas.createThumbs(type)))out['thumb/'+k]=v
  }
  const canvas=document.createElement('canvas')
  canvas.width=720;canvas.height=410
  drawRelief(canvas,4)
  out.relief4=canvas.toDataURL()
  out.landscape4=landscape(4)
  return out
}
window.paintAll=async function(){
  const out={}
  for(const id in paths) out['icons/'+id]=await raster(icon(id),96,96)
  for(const id in stockArt)out['stock/'+id]=await raster(stockIcon(id),192,176)
  out['orbital']=await raster(orbital,256,256)
  out['logo']=await raster(brand('hud'),264,224)
  out['wordmark']=await raster(wordmark,1764,448)
  Object.assign(out,await window.paintOfficer())
  for(let n=0;n<5;n++){
    out['landscape'+n]=landscape(n)
    const canvas=document.createElement('canvas')
    canvas.width=720;canvas.height=410
    drawRelief(canvas,n)
    out['relief'+n]=canvas.toDataURL()
  }
  for(const seed of [813,241])out['cloud'+seed]=cloudBank(seed).toDataURL()
  for(const [k,url] of Object.entries(new Atlas().createThumbs()))out['thumb/'+k]=url
  return out
}

const rate=44100
async function record(run,duration){
  const c=new OfflineAudioContext(1,Math.ceil(rate*duration),rate)
  const sound=new Sound({sound:true,sfx:100})
  sound.ctx=c
  sound.effects=c.destination
  sound.noise=c.createBuffer(1,rate*2,rate)
  const a=sound.noise.getChannelData(0),r=random(313)
  for(let i=0;i<a.length;i++)a[i]=r()*2-1
  sound.allow=()=>true
  Object.defineProperty(c,'state',{value:'running'})
  run(sound)
  const result=await c.startRendering(), frames=result.getChannelData(0)
  let n=frames.length
  while(n>50&&Math.abs(frames[n-1])<1/32768)n--
  if(n<=50)return ''
  const pcm=new Int16Array(n)
  for(let k=0;k<n;k++)pcm[k]=Math.round(32767*Math.max(-1,Math.min(1,frames[k])))
  const bytes=new Uint8Array(pcm.buffer)
  let data=''
  for(let k=0;k<bytes.length;k+=32768)data+=String.fromCharCode(...bytes.subarray(k,k+32768))
  return btoa(data)
}
window.seismicAudio=async function(){
  Math.random=random(94537)
  const out={quake:await record(s=>s.play({kind:'shot',type:'quake'}),1)}
  for(const kind of ['aftershock','tunnel','shatter'])out[kind]=await record(s=>s.play({kind}),1)
  return out
}
window.polarAudio=async function(){
  Math.random=random(15731)
  const out={cryo:await record(s=>s.play({kind:'shot',type:'cryo'}),1)}
  for(const kind of ['iceBreak','siren','thaw'])out[kind]=await record(s=>s.play({kind}),1.5)
  return out
}
window.audioAll=async function(){
  Math.random=random(78259)
  const out={}
  for(const type of ['gun','mortar','arc','rail'])out[type]=await record(s=>s.play({kind:'shot',type}),1)
  for(const kind of ['build','blast','kill','pipe','warning','detected','specialize','defeat'])out[kind]=await record(s=>s.play({kind}),kind==='defeat'?3:1.6)
  out['orbital']=await record(s=>s.play({kind:'blast',orbital:true}),1)
  for(const key of ['click','notice'])for(const b of [false,true])out[key+(b?'_low':'')]=await record(s=>s[key](b),.6)
  return Object.assign(out,await window.seismicAudio(),await window.polarAudio())
}
