import {P,sides} from './kit.js'
import {GRID as SIZE} from '../game/data.js'
const depth=-1.075
export const PIPE_PLANE=depth+.216
const deckVS=`
  varying vec3 vPos;
  varying vec2 screen;
  void main(){
    vec4 p=modelMatrix*vec4(position,1.);
    vPos=p.xyz;
    gl_Position=projectionMatrix*viewMatrix*p;
    screen=gl_Position.xy*.5+.5;
  }
`
const bedrockFS=`
  varying vec3 vPos;
  varying vec2 screen;
  uniform sampler2D uGeo,uField,upper;
  uniform vec3 eye;
  void main(){
    vec2 p=vPos.xz;
    vec4 a=texture2D(uGeo,p*.223);
    vec4 b=texture2D(uGeo,p*.051+a.gb*.014);
    vec2 gridPlane=p+(${PIPE_PLANE.toFixed(4)}-vPos.y)*eye.xz/eye.y;
    vec2 f=abs(fract(gridPlane)-.5)/max(fwidth(gridPlane),vec2(.0001));
    float grid=1.-smoothstep(.02,1.06,min(f.x,f.y));
    float studs=1.-smoothstep(.9,2.28,length(f));
    float ore=.53*a.r+.37*b.r+.10*a.a;
    vec3 stone=mix(vec3(.003,.011,.024),vec3(.054,.125,.165),ore);
    stone+=vec3(.14,.47,.54)*(grid*.44+studs*.55);
    vec3 above=texture2D(upper,screen).rgb;
    float mask=texture2D(uField,gridPlane/${SIZE}.0+.5).r;
    gl_FragColor=vec4(mix(above,mix(stone,above,.18),smoothstep(.0,.72,mask)),1.);
  }
`
// Project the actual rendered surface back onto Y=0 as one sheet of glass.
// It passes in front of pipes, beneath upper sockets and never compounds
// opacity when several surface machines overlap in a low view.
const surfaceFS=`
  varying vec3 vPos;
  varying vec2 screen;
  uniform sampler2D uField,upper;
  void main(){
    vec2 p=vPos.xz;
    vec3 c=texture2D(upper,screen).rgb;
    float mask=texture2D(uField,p/${SIZE}.0+.5).r;
    vec2 dist=abs(fract(p)-.5)/max(fwidth(p),vec2(.0001));
    float crosshair=1.-smoothstep(1.,2.1,length(dist));
    float line=1.-smoothstep(.0,.87,min(dist.x,dist.y));
    float luma=dot(c,vec3(.24,.61,.15));
    vec3 glass=mix(c,vec3(luma)*vec3(.49,1.1,1.43),.54);
    glass+=vec3(.19,.54,.67)*(crosshair+.13*line);
    gl_FragColor=vec4(mix(c,glass,smoothstep(.05,.78,mask)),.31+.13*smoothstep(.18,.84,luma));
  }
`
function bed(g){
  // A small footing and its contact shadow keep the excavated floor open.
  g.cyl(0,-.252,0,.391,.044,0x06111a,8,.4)
  g.cyl(0,-.213,0,.318,.053,0x152934,8,.354)
}
function shaft(g){
  // Exposed riser with a separate collar set flush into the ground.
  g.cyl(0,-.521,0,.124,.721,P.iron,12)
  for(let j=0;j<4;j++)g.cyl(0,-.201-j*.177,0,.158,.045,P.black,12)
  for(const s of sides)g.bar([s*.094,-.875,.082],[s*.094,-.092,.082],.024,0xffffff,6,1.16)
  g.band(0,-.075,0,.149,.23,.104,P.steel,0,16)
  g.band(0,-.008,0,.172,.24,.027,0xffffff,1.06,16)
  g.band(0,.008,0,.242,.317,.032,P.black,0,16)
  g.band(0,.026,0,.279,.307,.017,0xffffff,.76,16)
}

function conduit(g){
  // Outside sleeve, inset raceway, two clamp collars and side capillaries.
  g.box(0,-.135,0,.442,.085,1,0x07121b,.02)
  g.bar([0,0,-.5],[0,0,.5],.163,P.black,12)
  g.bar([0,0,-.326],[0,0,.326],.167,P.steel,12)
  g.box(0,.147,0,.182,.046,.598,P.void,.013)
  g.box(0,.171,0,.131,.015,.596,0x1d536c)
  for(const s of sides){
    g.bar([s*.176,.011,-.5],[s*.176,.011,.5],.029,P.brass,6)
    g.bar([0,0,s*.236],[0,0,s*.327],.201,P.iron,12)
    g.bar([0,0,s*.242],[0,0,s*.268],.209,P.rim,12)
    g.bar([0,0,s*.303],[0,0,s*.328],.204,P.black,12)
    g.box(s*.118,.122,0,.031,.042,.459,P.cyan,.005,.62)
  }
}
export function pipeArt(g){
  g.at(0,0,0,1.19,()=>{
    conduit(g)
    g.at(0,.019,.484,0,()=>coupling(g))
    g.at(0,.019,-.484,0,()=>coupling(g))
    for(const s of sides)g.box(0,.197,.126*s,.126,.032,.08,P.cyan,.006,1.35)
  },-.34)
}
function coupling(g){
  g.cyl(0,-.042,0,.252,.271,P.dark,8,.245)
  g.cyl(0,.136,0,.224,.089,P.steel,8,.191)
  g.cyl(0,.188,0,.15,.027,P.void,12)
  g.cyl(0,.203,0,.095,.024,P.cyan,12,.095,.66)
}
function port(g){
  g.cyl(0,-.072,0,.412,.222,P.void,12,.388)
  g.cyl(0,.063,0,.374,.133,P.steel,12,.371)
  g.band(0,.132,0,.255,.341,.062,P.dark,0,16)
  g.cyl(0,.139,0,.249,.084,P.black,12)
  g.cyl(0,.182,0,.167,.043,P.iron,8,.158)
  g.repeat(8,.316,.166,k=>{
    k.box(0,0,0,.106,.059,.085,P.rim,.011)
    k.cyl(0,.031,0,.021,.015,P.dark,6)
  })
}
function socket(g){
  g.band(0,.211,0,.181,.237,.032,0xffffff,1.14,20)
  g.cyl(0,.217,0,.088,.024,0xffffff,8,.078,1.31)
}
function transfer(g){
  g.band(0,0,0,.129,.184,.041,0xffffff,1.28,12)
}
function plumb(g){
  for(const x of sides)for(const z of sides){
    for(let j=0;j<4;j++){
      const y=-.097-j*.2
      g.box(x*.437,y,z*.437,.018,.091,.018,0xffffff,0,.76)
    }
    g.box(x*.437,.012,z*.437,.05,.026,.05,0xffffff,0,.72)
  }
}
function arrow(g){
  for(const s of sides)g.beam([.112*s,0,-.074],[0,0,.064],.051,.041,0xffffff,2.12)
}
function cargo(g){
  g.box(0,0,0,.119,.113,.261,0xffffff,.022,1.91)
  for(const s of sides)g.box(0,0,s*.073,.144,.13,.034,0xffffff,.015,.31)
}
function preview(g){
  g.bar([0,.14,-.491],[0,.14,.491],.095,0xffffff,10,.55)
  for(const s of sides)g.bar([s*.123,.129,-.47],[s*.123,.129,.47],.011,0xffffff,5,1.84)
}
function marker(g){
  for(const x of sides)for(const z of sides){
    const a=[x*.456,.251,z*.456]
    g.beam(a,[x*.259,.251,z*.456],.031,.033,0xffffff,1.61)
    g.beam(a,[x*.456,.251,z*.259],.031,.033,0xffffff,1.61)
  }
}
export {bedrockFS,surfaceFS}
export const parts={bed,shaft,conduit,coupling,port,socket,transfer,plumb,arrow,cargo,preview,marker,pipeArt}

