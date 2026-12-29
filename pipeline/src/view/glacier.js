// Ice-shelf props. Faceted cross sections leave a blue interior under
// the weathered white cap. Decorative floes never enter the navigation map.
import {P,PI,TAU,sides} from './kit.js'
import {random} from '../game/data.js'

const rime=0xd6f9ff, snow=0xfffdfa, ice=0x9adaf0, deep=0x448db7
function crystal(g,rng,x,z,w,d,h,y=0,slope=.19){
  const count=6+Math.floor(rng()*3)
  const points=Array.from({length:count},(_,i)=>{
    const a=i*TAU/count+.14*rng()
    return [Math.sin(a)*(.87+.21*rng()),Math.cos(a)*(.86+.22*rng()),rng()]
  })
  const ring=(r,k,variation)=>points.map(([u,v,j])=>[x+w*(u*r+slope*k),y+h*(k+variation*(j-.5)),z+d*(v*r-k*slope*.42)])
  const a=ring(1,0,0),b=ring(.88,.24,.08),c=ring(.61,.84,.16),e=ring(.59,.91,.12),f=ring(.43,1,.057)
  g.loft([a,b],deep,.19,false)
  for(let i=0;i<count;i++){
    const j=(i+1)%count
    g.quad(b[i],b[j],c[j],c[i],[0x6bbbdc,0xbbe8f4,ice,0x8ccfe6][i%4],.29)
    g.quad(c[i],c[j],e[j],e[i],0xdaf5ff,.19)
  }
  g.loft([e,f],rime,.12)
}

export function serac(g,seed){
  const rng=random(seed)
  const h=1.05+rng()*.48
  crystal(g,rng,-.056,.021,.271,.248,h,-.052,rng()*.54-.32)
  for(let i=0;i<8;i++){
    const a=i*TAU/8
    crystal(g,rng,Math.sin(a)*.29,Math.cos(a)*.29,.133+rng()*.052,.147,(.15+rng()*.49)*h,-.029,.22*Math.sin(a))
  }
  for(let j=0;j<13;j++){
    const a=rng()*TAU
    g.pebble(Math.cos(a)*.399,.028,Math.sin(a)*.399,.072,.055+rng()*.131,.069,j%3?rime:ice)
  }
}

export function floe(g,seed){
  const rng=random(seed)
  const n=6+Math.floor(3*rng())
  const points=Array.from({length:n},(_,i)=>{
    const t=TAU*i/n
    return [Math.sin(t)*(.32+.19*rng()),Math.cos(t)*(.27+.12*rng()),rng()]
  })
  const ring=(q,h,s)=>points.map(([x,z,v])=>[x*q,h+v*s,z*q])
  const base=ring(.81,-.136,0),body=ring(1,.032,.012),glaze=ring(.95,.061,.017),cap=ring(.81,.089,.028)
  g.loft([base,body],0x4cabc9,.27,false)
  g.loft([body,glaze],ice,.30,false)
  g.loft([glaze,cap],0xc9f6ff,.33)
}
export function plow(g,seed){
  const rng=random(seed)
  const yellow=rng()>.5?0xff9c28:0xde7024, rust=0x9a4927
  g.at(0,-.029,.013,.12+rng()*.45,k=>{
    k.box(0,.151,-.039,.53,.173,.661,P.black,.036)
    k.box(0,.238,-.069,.565,.122,.601,yellow,.046)
    for(const s of sides){
      const x=.278*s
      k.box(x,.136,-.051,.136,.178,.675,P.void,.041)
      for(let j=0;j<9;j++){
        k.box(x,.223,-.349+j*.075,.142,.034,.048,j%3?P.iron:rust)
        if(j%3)k.box(x,.241,-.343+j*.075,.132,.019,.043,rime)
      }
      for(let j=0;j<4;j++)k.at(x,.128,-.289+j*.154,0,m=>{
        m.cyl(0,0,0,.075,.148,P.iron,10)
        m.cyl(0,.079,0,.052,.019,rust,10)
        m.cyl(0,.096,0,.023,.014,alloy,8)
      },0,-s*PI/2)
      k.box(s*.194,.329,.127,.088,.091,.153,yellow,.015)
      k.box(s*.194,.345,.206,.053,.043,.012,s>0?P.rim:dark)
      k.bar([s*.141,.21,.084],[s*.215,.137,.391],.027,P.steel)
      k.bar([s*.13,.287,.152],[s*.217,.18,.342],.036,P.dark)
    }
    k.box(0,.336,-.223,.447,.127,.25,rust,.027)
    for(let j=0;j<6;j++)k.box(-.14+.056*j,.398,-.225,.031,.028,.173,P.iron)
    k.box(0,.445,-.001,.351,.309,.294,0x1d4054,.04)
    k.box(0,.468,.146,.303,.16,.019,0x75a1ad,.009)
    k.beam([-.095,.541,.157],[.023,.461,.158],.009,.012,0xbdd8dc)
    k.beam([.022,.463,.159],[-.006,.39,.158],.009,.012,P.dark)
    for(const x of sides)for(const z of sides)k.box(.166*x,.444,.137*z,.04,.326,.035,yellow)
    k.box(0,.608,-.011,.406,.058,.34,yellow,.031)
    k.box(-.016,.637,-.026,.368,.038,.32,snow,.041)
    k.cyl(.11,.667,0,.034,.068,rust,8)
    k.cyl(.11,.707,0,.033,.035,P.red,8,.019,.29)
    k.bar([-.174,.431,-.22],[-.265,.624,-.333],.031,P.void)
    k.at(0,.149,.363,.13,m=>{
      for(let j=-2;j<=2;j++){
        m.at(j*.147,0,.011*j*j,j*.13,a=>{
          a.box(0,0,0,.156,.247,.061,j===1?rust:yellow,.011)
          a.box(0,.104,.012,.156,.041,.086,rime,.009)
          a.box(0,-.086,.029,.154,.048,.043,P.iron)
          a.box(0,-.033,.044,.018,.017,.013,P.steel)
        },-.26)
      }
    })
    for(let j=0;j<13;j++){
      const x=rng()*.752-.376
      k.pebble(x,.056,.429+rng()*.042,.101,.064+rng()*.105,.071,rime)
    }
  },.069,rng()*.135-.066,.949)
}

const alloy=0xa3b9c0, dark=0x162735
