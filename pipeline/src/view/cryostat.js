// Six-pole industrial cryostat. The exchanger stays fixed on the foundation,
// the emitter, couplings and optional heads turn together around the cold bore.
import {P, PI, TAU, sides} from './kit.js'

const pearl=0xe5f5f5, dark=0x192d46, enamel=0x3577b8, sea=0x096985
const alloy=0x8daabb, neon=0x55eaff, aqua=0x4db2dd, glass=0x77e1f7

function prism(g,x,y,z,r,h,light=1) {
  const tip=[x,y+h,z], ankle=[x,y,z]
  const p=n=>[x+r*Math.sin(n*PI/3),y+h*.43,z+r*Math.cos(n*PI/3)]
  for(let i=0;i<6;i++){
    g.tri(p(i),p(i+1),tip,[0xb4faff,0x7fdffe,pearl][i%3],light*.5)
    g.tri(p(i),ankle,p(i+1),[0x368ace,0x55eaff,0x75b7f2][i%3],light*.38)
  }
}

export function coldBase(g){
  g.box(0,.065,0,.93,.144,.93,P.void,.124)
  g.box(0,.147,0,.879,.092,.879,enamel,.128)
  g.cyl(0,.202,0,.437,.093,dark,16,.389)
  g.band(0,.241,0,.283,.387,.024,pearl,0,32)
  g.repeat(4,.437,0,k=>{
    k.box(0,.148,0,.219,.17,.291,alloy,.045)
    k.box(0,.222,.028,.191,.069,.226,pearl,.034)
    k.box(0,.161,.148,.131,.075,.014,sea)
    for(const s of sides)k.box(.032*s,.162,.16,.038,.044,.012,neon,0,.85)
    k.cyl(0,.265,.082,.031,.017,P.steel,6)
    k.cyl(0,.272,.082,.016,.013,P.iron,6)
  },PI/4)
  // Four liquid nitrogen canisters with independent hoses and a guarded relief valve.
  g.repeat(4,.368,.268,k=>{
    k.cyl(0,0,0,.103,.19,dark,14)
    k.cyl(0,.053,0,.092,.193,aqua,14)
    k.band(0,.053,0,.091,.096,.059,glass,.29,16)
    k.cyl(0,.142,0,.104,.049,pearl,14,.088)
    k.cyl(0,.172,0,.053,.029,sea,12)
    k.pipe([[0,.188,0],[0,.226,-.02],[0,.227,-.073],[0,.2,-.139]],.018,alloy)
    k.box(0,.045,.098,.032,.125,.017,dark)
    k.box(0,.052,.107,.015,.096,.009,neon,0,.76)
  })
  g.cyl(0,.35,0,.265,.196,P.void,24)
  for(let i=0;i<4;i++)g.cyl(0,.287+.041*i,0,.306,.018,alloy,24)
  g.cyl(0,.462,0,.267,.072,sea,24,.287)
  g.band(0,.494,0,.224,.287,.021,neon,.84,32)
  g.cyl(0,.521,0,.298,.035,dark,24)
}

export function coldEmitter(g){
  g.cyl(0,.019,0,.272,.078,pearl,12,.292)
  g.cyl(0,.078,0,.285,.064,enamel,12,.239)
  g.cyl(0,.123,0,.246,.054,dark,24)
  g.band(0,.147,0,.169,.222,.039,neon,.92,28)
  g.cyl(0,.153,0,.162,.071,sea,24,.155)
  g.cyl(0,.191,0,.152,.025,alloy,20)
  g.cyl(0,.206,0,.11,.02,P.void,20)
  g.band(0,.219,0,.06,.084,.013,P.core,1.25,22)
  prism(g,0,.225,0,.095,.265)
  // Snowflake silhouette with six ceramic fingers and a blue central lens.
  g.repeat(6,.205,.085,(k,j)=>{
    k.box(0,.008,.062,.122,.112,.157,dark,.021)
    k.beam([0,.071,.059],[0,.292,.141],.085,.113,alloy)
    k.beam([0,.086,.112],[0,.254,.184],.114,.039,enamel)
    k.beam([0,.124,.119],[0,.211,.159],.038,.048,neon,.72)
    k.at(0,.269,.112,0,m=>{
      m.box(0,0,0,.138,.153,.105,pearl,.025)
      m.box(0,.057,.06,.091,.02,.022,sea,.006)
      m.box(0,.067,.042,.055,.026,.034,neon,0,.87)
      m.box(0,0,-.055,.083,.095,.023,dark,.01)
      m.box(0,.012,-.068,.051,.058,.011,glass,0,.84)
    },-.46)
    for(const s of sides){
      k.bar([s*.058,.046,.063],[s*.058,.222,.116],.012,sea)
      k.beam([s*.023,.199,.111],[s*.077,.226,.136],.025,.05,pearl)
    }
  },PI/6)
  // Oriented projection barrel.
  g.at(0,.142,.271,0,k=>{
    k.cyl(0,0,0,.091,.181,P.dark,12,.112)
    k.cyl(0,.083,0,.115,.048,pearl,12)
    k.cyl(0,.116,0,.084,.039,enamel,16)
    k.band(0,.134,0,.043,.072,.025,neon,.87,20)
    k.cyl(0,.144,0,.037,.013,P.core,12,.037,1.1)
  },PI/2)
}

export function coldModule(g,id,c){
  switch(id){
    case 'permafrost':
      g.repeat(6,.33,.049,k=>{
        k.box(0,0,0,.139,.087,.109,sea,.013)
        for(const s of sides)k.at(s*.024,.039,.026,0,m=>prism(m,0,0,0,.036,.152),.53,s*-.24)
      })
      break
    case 'brittle':
      g.repeat(6,.332,.057,k=>{
        k.box(0,0,0,.186,.091,.111,dark,.011)
        for(let j=0;j<3;j++){
          k.box(j*.05-.05,.009,.067,.027,.085,.06,j===1?0x9979fe:alloy,.004,j===1?.67:0)
          k.box(j*.05-.05,.059,.067,.027,.015,.054,c,0,.58)
        }
      })
      break
    case 'supercool':
      g.repeat(3,0,.272,k=>{
        k.band(0,0,0,.38,.431,.043,sea,0,12,.071,1.948)
        k.band(0,.029,0,.394,.424,.019,c,1.21,12,.071,1.948)
        k.box(0,0,.403,.092,.106,.094,pearl,.02)
      })
      break
    case 'nitrogen':
      g.repeat(4,.415,.208,k=>{
        k.cyl(0,0,0,.066,.224,0x3c60c9,12)
        for(const s of sides)k.cyl(0,s*.107,0,.074,.038,alloy,12)
        k.cyl(0,.136,0,.054,.038,c,10,.035,.75)
        k.box(0,0,.065,.032,.142,.01,c,0,.88)
        k.bar([0,.053,-.019],[0,.041,-.147],.021,sea)
      },PI/4)
      break
    case 'diamond':
      g.repeat(6,.279,.384,k=>{
        k.beam([0,-.031,0],[0,.137,-.051],.049,.054,enamel)
        k.at(0,.063,-.024,0,m=>prism(m,0,0,0,.062,.177,1.24),-.35)
      },PI/6)
      g.band(0,.468,0,.149,.197,.029,sea,0,24)
      g.band(0,.495,0,.164,.185,.026,c,1,24)
      break
    case 'hail':
      g.repeat(3,.223,.37,k=>{
        k.at(0,0,0,0,m=>{
          m.cyl(0,0,0,.114,.27,sea,12,.109)
          m.cyl(0,.077,0,.124,.089,0x7679c5,12)
          m.band(0,.132,0,.080,.123,.064,pearl,0,16)
          m.cyl(0,.154,0,.068,.027,c,12,.068,.95)
          m.band(0,.171,0,.055,.079,.028,dark,0,16)
        },.43)
      })
  }
}

export function iceCrystal(g){
  prism(g,0,0,0,.229,.67,1.25)
  g.repeat(3,.127,.066,k=>prism(k,0,0,0,.07,.36,.65))
}

// Brittle bands and chipped facets on a spinning hailstone.
export function hailstone(g){
  const rings=[]
  for(let k=0;k<=7;k++){
    const v=(k/7-.5)*PI
    rings.push(Array.from({length:11},(_,i)=>{
      const u=(i+(k%2)*.42)*TAU/11
      const r=Math.cos(v)*(.214+.019*Math.sin(4*u-3*v))
      return [Math.sin(u)*r,Math.sin(v)*.232,Math.cos(u)*r]
    }))
  }
  const layers=[0x267ac4,0x328fd8,0x60c5ed,0xbef3ff,0x59caec,0x9fe4ff,0xe9ffff]
  for(let k=0;k<7;k++){
    const lo=rings[k],hi=rings[k+1]
    for(let i=0;i<11;i++){
      const j=(i+1)%11
      if(k>0)g.tri(lo[i],lo[j],hi[i],layers[k],.31)
      if(k<6)g.tri(hi[i],lo[j],hi[j],(k+i)%4?layers[k]:0xd5fdff,.28)
    }
  }
}
