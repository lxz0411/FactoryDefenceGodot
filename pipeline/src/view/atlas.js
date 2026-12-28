import * as T from 'three'
import {meshKit} from './kit.js'
import {units} from './buildings.js'
import {ownerOf,previewKeys,moduleArt} from './specializations.js'
import {reactor,plasma,gyro} from './core.js'
import {deposit} from './environment.js'
import {pipeArt} from './transport.js'
import {carapace,claws} from './swarm.js'
import {geologyTexture} from './textures.js'
import {solidVS,solidFS} from './shaders.js'
import {ORDER,ORES,BUGS,TYPES} from '../game/data.js'
// The 2D equipment portraits are pre-baked separately from gameplay meshes.
export class Atlas {
  constructor(){
    this.canvas=document.createElement('canvas')
    this.renderer=new T.WebGLRenderer({canvas:this.canvas,alpha:true,antialias:true})
    this.eye=new T.Vector3()
    this.u={uGeo:{value:geologyTexture()},thumb:{value:1},sun:{value:new T.Vector3(-.82,1.08,.10).normalize()},eye:{value:this.eye}}
    this.solid=new T.ShaderMaterial({uniforms:this.u,vertexShader:solidVS,fragmentShader:solidFS})
    this.geometry=new Map()
    this.hq={geometry:meshKit(reactor),position:new T.Vector3()}
    this.orb={geometry:meshKit(plasma),position:new T.Vector3(0,1.842,0)}
    this.rotor={geometry:meshKit(gyro),position:new T.Vector3(0,1.386,0)}
    this.unitArt={}
    for(const [k,u] of Object.entries(units))this.unitArt[k]={base:meshKit(u.base),top:u.top&&meshKit(u.top)}
    for(const id of Object.keys(ownerOf))this.geo('mod-'+id,g=>moduleArt(g,id))
    for(const key of Object.keys(BUGS)){
      this.geo('bug-'+key,g=>carapace(g,key,false))
      for(const side of [-1,1])this.geo('leg'+side+key,g=>claws(g,key,side,false))
    }
  }
  geo(key,fn){const g=meshKit(fn);this.geometry.set(key,g);return g}
  createThumbs(only){
    const r=this.renderer
    const W=224,H=168,cols=9
    const items=[...ORDER,'pipe','core',...Object.keys(ORES),...Object.keys(BUGS),...previewKeys].filter(k=>!only||(ownerOf[k.split('-')[0]]||k)===only)
    const rows=Math.ceil(items.length/cols)
    r.setSize(W*cols,H*rows,false)
    r.setClearColor(0x000000,0)
    r.setScissorTest(true)
    this.u.thumb.value=1
    const scene=new T.Scene()
    const cam=new T.OrthographicCamera(-1,1,1,-1,.1,30)
    const thumbnails={}
    for(const [index,key] of items.entries()){
      const parts=key.split('-')
      const type=ownerOf[parts[0]]||key
      const art=this.unitArt[type]
      if(art){
        scene.add(new T.Mesh(art.base,this.solid))
        if(art.top){
          const top=new T.Mesh(art.top,this.solid)
          top.position.set(...units[type].offset)
          if(TYPES[type].resource&&type!=='quake')top.rotation.y=.34
          if(key==='beacon')top.rotation.y=.15
          scene.add(top)
          if(type!==key)for(const id of parts){
            const module=new T.Mesh(this.geometry.get('mod-'+id),this.solid)
            module.position.copy(top.position)
            module.rotation.copy(top.rotation)
            scene.add(module)
          }
        }
      }else if(key==='pipe'){
        scene.add(new T.Mesh(this.geo('pipe',pipeArt),this.solid))
      }else if(key==='core'){
        for(const source of [this.hq,this.orb,this.rotor]){
          const part=new T.Mesh(source.geometry,this.solid)
          part.position.copy(source.position)
          scene.add(part)
        }
      }else if(ORES[key]){
        scene.add(new T.Mesh(this.geo('deposit'+key,g=>deposit(g,key,178123)),this.solid))
      }else{
        for(const k of ['bug-','leg1','leg-1']){
          scene.add(new T.Mesh(this.geometry.get(k+key),this.solid))
        }
      }
      this.eye.set(-.64,.64,1).normalize()
      cam.position.copy(this.eye).multiplyScalar(8)
      cam.lookAt(0,0,0)
      cam.updateMatrixWorld()
      const bounds=new T.Box3(),v=new T.Vector3()
      scene.updateMatrixWorld()
      for(const piece of scene.children){
        const p=piece.geometry.attributes.position
        for(let j=0;j<p.count;j++){
          v.fromBufferAttribute(p,j).applyMatrix4(piece.matrixWorld).applyMatrix4(cam.matrixWorldInverse)
          bounds.expandByPoint(v)
        }
      }
      const h=Math.max((bounds.max.x-bounds.min.x)*.75,bounds.max.y-bounds.min.y)*.539
      const mid=bounds.getCenter(v)
      cam.left=mid.x-h*4/3
      cam.right=mid.x+h*4/3
      cam.bottom=mid.y-h
      cam.top=mid.y+h
      cam.updateProjectionMatrix()
      const x=index%cols*W,y=(rows-1-Math.floor(index/cols))*H
      r.setViewport(x,y,W,H)
      r.setScissor(x,y,W,H)
      r.render(scene,cam)
      scene.clear()
    }
    // One readback of the entire equipment and bestiary atlas. This avoids
    // repeatedly stalling the GPU to export each preview from WebGL.
    const atlas=document.createElement('canvas')
    atlas.width=W*cols;atlas.height=H*rows
    atlas.getContext('2d',{willReadFrequently:true}).drawImage(this.canvas,0,0)
    const tile=document.createElement('canvas')
    tile.width=W;tile.height=H
    const ctx=tile.getContext('2d',{willReadFrequently:true})
    for(const [i,key] of items.entries()){
      ctx.clearRect(0,0,W,H)
      ctx.drawImage(atlas,i%cols*W,Math.floor(i/cols)*H,W,H,0,0,W,H)
      thumbnails[key]=tile.toDataURL()
    }
    r.setScissorTest(false)
    this.u.thumb.value=0
    r.setClearColor(0x040c14,1)
    return thumbnails
  }

}

