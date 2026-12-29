// Body sections are perpendicular to +Z. Fins, arms and the two tail lobes
// use alternating rigs to switch from paddling to a crawl on the ice shelf.
import {P,PI,TAU,sides,tint} from './kit.js'

export const marine=['skimmer','shellback','specter','siren','leviathan']
const palette={
  skimmer:[0x1b4256,0x24979d,0x67f7da,0xff9958],
  shellback:[0x292c50,0x4e647e,0xf78c4f,0xffdc58],
  specter:[0x381a58,0x9752c8,0xf47ae7,0x7effed],
  siren:[0x1c3769,0x1284b0,0x9fefff,0xff588f],
  leviathan:[0x171c38,0x255574,0x49dfea,0xff6734]
}
const bone=0xffefcf
function spine(g,section,n,col,shine=0){
  const rings=section.map(([z,y,w,h,x=0])=>Array.from({length:n},(_,i)=>{
    const t=TAU*i/n
    return [x+w*Math.sin(t),y-h*Math.cos(t),z]
  }))
  g.loft(rings,col,shine)
}
// Triangular teeth project outwards from the local tangent plane.
function lance(g,p,q,r,c,e=0){
  const [x,y,z]=p,dx=q[0]-x,dy=q[1]-y,dz=q[2]-z
  const l=Math.hypot(dx,dy,dz),a=Math.atan2(dx,dz)
  g.at(x,y,z,a,k=>k.cyl(0,l/2,0,r,l,c,5,.001,e),Math.acos(dy/l))
}
function fin(g,p,q,r,t,c,e=0){
  const a=[p[0],p[1]+t,p[2]], b=[p[0],p[1]-t,p[2]]
  const m=[q[0],q[1],q[2]],n=[r[0],r[1],r[2]]
  // Present both sides to the renderer regardless of handedness.
  g.tri(a,m,n,c,e).tri(b,n,m,tint(c,.85),e)
  g.tri(a,n,m,c,e).tri(b,m,n,tint(c,.85),e)
}
function mark(g,x,y,z,w,h,d,c,e=.3){
  const points=[[x+w,y,z],[x,y,z-d],[x-w,y,z],[x,y,z+d]]
  for(let j=0;j<4;j++){
    const a=points[j],b=points[(j+1)%4]
    g.tri(a,b,[x,y+h,z],c,e).tri(b,a,[x,y-h,z],c,e)
  }
}
function small(g,type){
  const [dark,base,lit,eye]=palette[type]
  const tank=type==='shellback', silk=type==='specter'
  const w=tank?.192:silk?.112:.153, y=tank?.175:.15
  spine(g,[[-.421,y+.04,.019,.025],[-.229,y,.087,.069],[-.065,y,w,y*.81],
    [.125,y,w*.97,y*.74],[.237,y-.026,w*.68,.065],[.285,y-.013,.054,.023]],8,dark)
  spine(g,[[-.289,y+.063,.049,.033],[-.077,y+.089,w*1.01,tank?.134:.078],
    [.062,y+.083,w,.087],[.182,y+.072,w*.67,.047]],8,base)
  mark(g,0,y+.155,.063,.064,.032,.105,lit,.55)
  for(const s of sides){
    mark(g,s*w*.795,y+.049,.182,.051,.027,.049,eye,1.23)
    lance(g,[s*.071,y-.045,.219],[s*.064,y-.093,.302],.024,bone)
    fin(g,[s*w*.75,y+.019,-.105],[s*(w+.12),y+.101,-.344],[s*w*.48,y+.042,-.263],.028,base)
    for(let j=0;j<3;j++){
      mark(g,s*w*(.94-j*.061),y+.048,.06-j*.074,.029,.037,.023,lit,.39)
    }
    if(tank){
      for(let j=0;j<3;j++){
        const z=.123-j*.119
        mark(g,s*.117,.283,z,.107,.069,.093,0x718396,.0)
        lance(g,[s*.147,.304,z],[s*.217,.396-j*.021,z-.075],.04,j===0?lit:base)
      }
    }else if(silk){
      lance(g,[s*.064,.235,.139],[s*.183,.355,-.227],.046,lit,.27)
      fin(g,[s*.071,y+.09,-.058],[s*.146,.322,-.495],[s*.095,.163,-.345],.015,lit,.58)
    }
  }
  if(!tank){
    fin(g,[0,y+.128,.095],[0,y+.28,-.18],[0,y+.107,-.206],.012,lit,.43)
    lance(g,[0,y+.14,.07],[0,y+.278,-.18],.027,base)
  }
}

function crown(g,lev){
  const [dark,base,lit,eye]=palette[lev?'leviathan':'siren']
  if(lev){
    // Breaching sea dragon. The segmented ridge protrudes above the water.
    spine(g,[[-.78,.25,.009,.009],[-.62,.182,.066,.067],[-.434,.219,.148,.132],[-.26,.304,.209,.172],
      [-.11,.35,.267,.226],[.073,.368,.276,.204],[.252,.35,.24,.18],[.402,.337,.142,.122],[.535,.345,.092,.065]],12,dark)
    spine(g,[[.115,.28,.135,.089],[.31,.22,.17,.06],[.5,.221,.082,.042],[.567,.244,.04,.024]],10,base)
    for(let j=0;j<7;j++){
      const z=.29-j*.147,y=.526-Math.max(0,j-3)**1.25*.051
      const w=.24-Math.abs(2-j)*.034
      mark(g,0,y,z,w,.09,.16,j%2?0x245472:0x327695,.04)
      lance(g,[0,y+.043,z],[0,y+.305-.012*j,z-.179],w*.322,j%2?lit:0x85dfea,.21)
      for(const s of sides){
        mark(g,s*w*.92,y-.102,z,w*.49,.117,.128,base,.02)
        mark(g,s*w*1.24,y-.075,z,.029,.049,.069,lit,.64)
        lance(g,[s*w*.87,y-.034,z],[s*w*1.42,y+.116,z-.169],.056,0x498ca9)
      }
    }
    for(const s of sides){
      // Split lower jaw, recurved frost tusks, four bioluminescent eyes.
      lance(g,[s*.119,.311,.38],[s*.215,.153,.536],.046,bone)
      lance(g,[s*.118,.239,.417],[s*.165,.354,.541],.036,lit,.16)
      for(let j=0;j<5;j++)lance(g,[s*(.109+.016*j),.278,.49-.043*j],[s*(.108+.016*j),.23,.502-.043*j],.012,bone)
      for(let j=0;j<3;j++){
        mark(g,s*(.168+j*.028),.388+j*.026,.381-j*.061,.059,.028,.061,0x101c31,.0)
        mark(g,s*(.182+j*.029),.399+j*.026,.397-j*.063,.047,.019,.049,eye,1.34)
      }
      lance(g,[s*.183,.51,.192],[s*.394,.698,-.114],.083,0xb9e3ea)
      lance(g,[s*.29,.611,.044],[s*.401,.707,-.129],.049,lit,.49)
      fin(g,[s*.163,.347,-.161],[s*.47,.53,-.609],[s*.196,.199,-.53],.051,base)
    }
    return
  }
  // Siren: a flared bell, swept crest and trailing barbs.
  spine(g,[[-.42,.192,.022,.028],[-.213,.229,.157,.115],[.04,.267,.196,.231],
    [.189,.197,.145,.125],[.274,.192,.064,.052]],10,dark)
  g.cyl(0,.329,-.041,.224,.123,base,12,.192)
  g.cyl(0,.435,-.041,.193,.107,0x67b7c6,12,.089)
  g.cyl(0,.488,-.041,.095,.065,lit,8,.005,.43)
  g.band(0,.304,-.041,.216,.241,.02,lit,.94,20)
  for(let j=-3;j<=3;j++){
    const t=j*.63,x=Math.sin(t)*.179,z=-Math.cos(t)*.183
    lance(g,[x,.368,z-.051],[x*1.65,.613-Math.abs(j)*.037,z*1.55-.09],.054,0x8cdaef,.21)
  }
  for(const s of sides){
    for(let j=0;j<3;j++){
      mark(g,s*(.074+j*.041),.242+j*.013,.224-j*.05,.039,.019,.032,eye,1.29)
      g.pipe([[s*.133,.173,.046-j*.082],[s*(.219+j*.037),.121,-.14-j*.058],
        [s*(.243+j*.042),.232,-.329-j*.044],[s*.141,.188,-.49-j*.049]],.014,lit,.4)
    }
    lance(g,[s*.093,.153,.193],[s*.054,.053,.303],.032,P.ice)
  }
}

export function seaBody(g,type){
  if(type==='siren'||type==='leviathan')return crown(g,type==='leviathan')
  small(g,type)
}

export function seaFins(g,type,set){
  const [dark,base,lit,eye]=palette[type]
  const lev=type==='leviathan',siren=type==='siren',tank=type==='shellback'
  const scale=lev?1.59:siren?1.24:tank?1.1:1
  g.at(0,0,0,0,k=>{
    for(let i=0;i<(lev||siren?3:2);i++){
      const s=i%2?-set:set,z=.149-i*.174
      const elbow=[s*.244,.118,z-.051], tip=[s*.328,.018,z-.156]
      k.beam([s*.079,.139,z],elbow,.064,.068,dark)
      mark(k,...elbow,.067,.056,.061,base,.02)
      lance(k,elbow,tip,.047,base)
      lance(k,[s*.3,.047,z-.134],[s*.327,.009,z-.074],.021,bone)
      fin(k,elbow,[s*(lev?.454:.36),.122,z-.271],tip,.024,lit,.31)
      if(lev||siren){
        lance(k,[s*.19,.163,z-.082],[s*.452,.099,z-.278],.04,lit,.24)
        lance(k,[s*.25,.117,z-.066],[s*.339,.043,z-.005],.026,eye,.36)
      }
    }
    const s=set,z=lev?-.424:-.333
    fin(k,[0,.18,z],[s*.166,.26,z-.161],[s*.035,.148,z-.175],.018,lit,.3)
    lance(k,[0,.18,z],[s*.17,.265,z-.166],.029,base)
  },0,0,scale)
}
