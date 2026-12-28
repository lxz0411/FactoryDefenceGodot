// Z points to the operator. Only the central hammer moves. Its 0.17 tile
// stroke ends on the anvil. All dimensions, including the dial, are geometry.
import {P,PI,TAU,sides} from './kit.js'

const shell=0xffa12a, chrome=0xd3e0e9, bronze=0xad5621, flash=0xffcd53
const bay=(g,r,h,n=4)=>g.repeat(n,r,h,k=>{
  k.box(0,0,0,.141,.057,.04,P.black,.009)
  k.box(0,0,.023,.094,.025,.009,flash,0,.85)
})

export function foundation(g){
  g.box(0,.054,0,.944,.127,.931,P.void,.094)
  g.box(0,.124,0,.886,.087,.884,P.iron,.09)
  g.cyl(0,.2,0,.421,.11,P.black,16,.38)
  g.cyl(0,.253,0,.346,.028,bronze,24)
  g.band(0,.27,0,.243,.322,.012,flash,.47,32)
  g.cyl(0,.268,0,.221,.036,P.steel,24)
  // Four preloaded dampers, flared footplates, polished rams and service ports.
  g.repeat(4,.426,0,k=>{
    k.box(0,.127,0,.223,.17,.296,P.dark,.026)
    k.box(0,.209,.046,.196,.088,.208,shell,.022)
    k.cyl(0,.313,.018,.078,.18,P.iron,12)
    k.cyl(0,.383,.018,.085,.044,bronze,12)
    k.cyl(0,.453,.018,.047,.105,chrome,12)
    k.box(0,.524,-.028,.166,.093,.22,P.dark,.021)
    k.box(0,.54,.078,.109,.05,.018,shell,.006)
    k.box(0,.131,.148,.102,.044,.013,P.void)
    k.box(0,.131,.159,.074,.021,.008,flash,0,.85)
    for(const sign of sides)k.bar([sign*.08,.228,.001],[sign*.076,.492,-.1],.017,P.steel)
  },PI/4)
  g.band(0,.422,0,.229,.326,.112,P.iron,0,24)
  g.band(0,.477,0,.216,.357,.036,P.void,0,32)
  g.band(0,.505,0,.213,.349,.024,chrome,0,32)
  g.band(0,.531,0,.219,.335,.029,bronze,0,32)
  g.repeat(4,.376,.269,k=>{
    k.box(0,0,.01,.24,.169,.139,P.steel,.023)
    k.box(0,.012,.081,.198,.107,.039,P.black,.012)
    for(let j=-1;j<=1;j++){
      k.box(j*.054,.011,.104,.025,.075,.012,shell)
    }
    k.box(0,.101,.015,.22,.04,.145,P.dark,.01)
  })
  bay(g,.32,.442)
}

function trace(g,y,color){
  // Physical waveform inlaid into the hammer face.
  const path=[[-.196,0],[-.112,0],[-.073,.065],[-.025,-.115],[.019,.113],[.062,-.041],[.09,0],[.196,0]]
  for(let j=1;j<path.length;j++){
    const [x,z]=path[j-1],[X,Z]=path[j]
    g.beam([x,y,z],[X,y,Z],.026,.026,color,1.15)
  }
}

export function hammer(g){
  // Pivot at 0.75, anvil at 0.286. The guiding collar never travels with the piston.
  g.cyl(0,-.194,0,.168,.211,P.black,20)
  g.cyl(0,-.267,0,.202,.064,chrome,20)
  g.cyl(0,-.13,0,.127,.254,chrome,20)
  g.cyl(0,-.123,0,.171,.061,bronze,24)
  g.cyl(0,-.074,0,.223,.053,flash,24,.223,.84)
  g.cyl(0,.002,0,.296,.107,P.iron,16,.377)
  g.cyl(0,.077,0,.387,.064,P.void,24)
  g.cyl(0,.158,0,.36,.15,bronze,24)
  g.cyl(0,.234,0,.381,.039,chrome,24)
  g.repeat(8,.342,.175,k=>{
    k.box(0,0,0,.224,.176,.108,shell,.032)
    k.box(0,-.013,.056,.141,.059,.012,P.void,.004)
    k.box(0,-.011,.065,.083,.027,.012,flash,0,1.08)
    for(const side of sides)k.cyl(.077*side,.088,.014,.016,.012,P.black,6)
  },PI/8)
  g.cyl(0,.268,0,.316,.074,P.black,32,.282)
  g.band(0,.305,0,.237,.275,.023,flash,.83,40)
  g.cyl(0,.308,0,.223,.022,0x113345,32)
  g.repeat(12,.202,.321,k=>k.box(0,0,0,.013,.004,.029,P.steel),PI/12)
  trace(g,.333,P.core)
}

// Three separate sockets: lateral transducers, front/back manifolds, crown.
// Leave the waveform legible from both the field camera and the loadout tablet.
export function seismicModule(g,id,c){
  if(id==='resonance'){
    g.repeat(2,.414,.139,k=>{
      k.box(0,0,0,.287,.187,.152,P.black,.028)
      k.box(0,.054,.042,.265,.154,.128,P.ice,.029)
      k.bar([0,0,.064],[0,0,.134],.122,P.dark,16)
      k.bar([0,0,.132],[0,0,.147],.099,shell,16,.47)
      k.bar([0,0,.146],[0,0,.157],.063,P.black,16)
      k.bar([0,0,.154],[0,0,.17],.04,c,12,1.17)
    },PI/2)
  }else if(id==='aftershock'){
    g.repeat(2,.415,.135,k=>{
      k.box(0,.01,.019,.267,.126,.151,P.blue,.024)
      for(const sign of sides){
        k.cyl(sign*.089,.063,.052,.072,.244,P.dark,12)
        k.cyl(sign*.089,.117,.052,.074,.048,P.rim,12)
        k.cyl(sign*.089,.211,.052,.051,.15,c,12,.051,.76)
        k.cyl(sign*.089,.284,.052,.072,.042,P.ice,12)
        k.cyl(sign*.089,.31,.052,.039,.023,c,10,.039,1.09)
      }
    },PI/2)
  }else if(id==='magma'){
    g.repeat(2,.401,.147,k=>{
      k.box(0,0,0,.351,.157,.149,P.oxide,.017)
      for(let j=-1;j<=1;j++){
        k.at(j*.115,.069,.056,0,o=>{
          o.cyl(0,.012,0,.065,.232,P.black,12)
          o.cyl(0,.092,0,.069,.079,P.orange,12,.069,.35)
          o.band(0,.141,0,.04,.072,.042,P.steel,0,12)
          o.cyl(0,.158,0,.041,.008,0xff5923,12,.041,1.82)
          o.box(0,-.002,.064,.034,.078,.015,c,0,1.25)
        },.36)
      }
    })
  }else if(id==='acid'){
    g.repeat(2,.421,.123,k=>{
      k.box(0,0,0,.356,.127,.108,P.iron,.015)
      k.bar([-.188,.089,.017],[.188,.089,.017],.081,0x77b33c,16,.47)
      for(const sign of sides){
        k.bar([sign*.127,.089,.017],[sign*.162,.089,.017],.092,P.black,16)
        k.bar([sign*.174,.089,.017],[sign*.2,.089,.017],.076,P.rim,12)
        k.bar([sign*.105,.054,.042],[sign*.155,-.021,.14],.034,P.void,10)
        k.bar([sign*.146,-.008,.124],[sign*.16,-.027,.146],.035,c,10,.94)
      }
      k.box(0,.086,.096,.192,.043,.016,c,0,1.21)
      k.cyl(0,.181,.012,.047,.054,P.dark,8)
      k.cyl(0,.21,.012,.038,.016,c,8,.038,.7)
    })
  }else if(id==='reaper'){
    g.band(0,.327,0,.268,.305,.046,0xa12a28,0,32)
    g.repeat(5,.305,.322,k=>{
      k.box(0,.02,0,.146,.084,.111,P.black,.026)
      k.beam([0,.025,.012],[0,.188,.062],.104,.093,0x7e2227)
      k.beam([0,.036,.064],[0,.187,.112],.051,.012,c,1.22)
      k.at(0,.188,.054,0,o=>{
        o.cyl(0,.094,0,.075,.208,P.void,6,.008)
        o.bar([0,.005,-.06],[0,.163,-.031],.018,0xff4932,6,1.48)
      },-.72)
    },PI/5)
  }else if(id==='tunnel'){
    g.repeat(3,.283,.3,k=>{
      k.box(0,.081,.007,.072,.186,.064,P.steel,.012)
      k.box(0,.097,.043,.036,.132,.016,c,0,1.16)
      k.box(0,.195,.003,.135,.068,.156,P.blue,.011)
    })
    g.band(0,.468,0,.25,.333,.039,P.dark,0,48)
    g.torus(0,.513,0,.301,.022,P.cyan,.96,40)
    for(let j=0;j<3;j++){
      const start=TAU*j/3+.23
      g.band(0,.568,0,.227,.338,.031,P.ice,0,12,start,1.67)
      g.band(0,.593,0,.272,.301,.022,0x558dff,1.09,12,start,1.67)
    }
    g.sphere(0,.511,0,.089,.103,.089,c,.84)
  }
}
