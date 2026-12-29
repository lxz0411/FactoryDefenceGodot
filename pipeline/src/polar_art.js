// Sector illustration for the level card and tablet. The cropped portrait
// frame is centred on x = .69, directly over the breaching sea dragon.
import {random} from './game/data.js'
export function midnightSun(){
  const cv=document.createElement('canvas')
  cv.width=1800;cv.height=810
  const c=cv.getContext('2d'),r=random(7351)
  c.scale(1.5,1.5)
  function stops(g,list){list.forEach((v,j)=>g.addColorStop(j/(list.length-1),v));return g}
  function grad(y,h,...colors){return stops(c.createLinearGradient(0,y,0,h),colors)}
  function poly(points,fill,width=0){
    c.beginPath()
    for(const [i,[x,y]] of points.entries())i?c.lineTo(x,y):c.moveTo(x,y)
    if(width){c.strokeStyle=fill;c.lineWidth=width;c.stroke()}
    else{c.closePath();c.fillStyle=fill;c.fill()}
  }
  function glow(x,y,size,...colors){
    c.fillStyle=stops(c.createRadialGradient(x,y,.1,x,y,size),colors)
    c.fillRect(x-size,y-size,size*2,size*2)
  }
  function box(x,y,w,h,color){c.fillStyle=color;c.fillRect(x,y,w,h)}
  box(0,0,1200,266,grad(0,266,'#0c1d3f','#135483','#42bbce','#ffe6c9'))
  for(let j=0;j<447;j++)box(1200*r(),180*r(),r()*1.6,1.1,'#cafaff9a')
  for(let k=0;k<3;k++)for(let i=0;i<1320;i+=2){
    const y=64+Math.sin(i*.009+k*1.3)*48+19*Math.sin(i*.022+k)+k*29
    const m=Math.max(0,.63*Math.sin(i*.008+.4)+.48*Math.sin(i*.012-k*.2))
    const h=77+74*r()
    c.globalAlpha=(.09+m*.29)*(1-k*.09)
    poly([[i,y],[i+2,y],[i+91,y-h],[i+89,y-h]],grad(y-h,y,'#91fbe600','#50ebde52','#96ffe2'))
  }
  c.globalAlpha=1
  glow(834,183,228,'#edffeadb','#a4fefc4f','#faffff00')
  c.beginPath();c.arc(834,183,95,0,2*Math.PI)
  c.fillStyle=grad(79,279,'#fffff2','#b2faff');c.fill()
  for(let j=0;j<155;j++){
    const y=124+130*r(),x=r()*1245
    poly([[x,y],[x+83*r(),y+3*r()],[x-94*r(),y+2]],j%3?'#eeffff37':'#4b9cba14')
  }
  for(let j=0;j<3;j++){
    const y=215+j*18
    for(let x=-100;x<1260;x+=33+64*r()){
      const h=18+r()*83*(x>644&&x<968?.22:1),w=66+81*r()
      poly([[x-w,y],[x-w*.24,y-h*.76],[x,y-h],[x+29,y-.63*h],[x+w,y],[x+w,285],[x-w,285]],['#83d4e1','#4094ae','#286f91'][j])
      poly([[x-w,y],[x-w*.24,y-h*.76],[x,y-h],[x-13,y-h*.59],[x-30,y-h*.47]],['#ccf8f4','#aee7ee','#85c3dc'][j])
    }
  }
  box(0,264,1200,280,grad(264,530,'#60cade','#09688e','#0a3761','#07162a'))
  for(let j=0;j<1850;j++){
    const x=r()*1240,y=r()*205+264
    const w=(.2+(y-264)*.012)*(7+r()*28)
    const sun=Math.abs(x-830)<(15+150*r())
    poly([[x,y],[x+w,y+1],[x-21*r(),y+1.7]],sun?'#cfffff74':j%2?'#8febf63e':'#06456950')
  }
  // Glacier face, shelf stations and the fractured floes.
  function cliff(x,y,w,h){
    const points=[]
    for(let i=0;i<=9;i++)points.push([x+w*i/9,y-h+r()*h*.22])
    poly([...points,[x+w*.94,y+2],[x,y]],grad(y-h,y,'#50cde0','#278cb8','#114b7b'))
    for(let i=0;i<9;i++){
      const a=points[i],b=points[i+1]
      poly([a,b,[b[0]-w*.041,y],[a[0]+w*.009,y]],i%3?'#b5ffff58':'#1d679087')
      poly([a,b,[a[0]+w*.021,a[1]+h*r()*.47]],'#b7faff6e')
    }
    poly([[x-w*.06,y-h],[x+w*.67,y-h*1.01],...points.reverse()],'#e3fffd')
  }
  cliff(4,280,342,119);cliff(306,274,194,52);cliff(1052,284,201,78)
  cliff(500,285,105,42)
  for(let j=0;j<13;j++){
    const x=130+r()*182,h=17+r()*44
    box(x,165-h,9+r()*22,h,'#123454')
    box(x,165-h,2,h,'#65ccda')
    box(x,156-h,2,19,'#122c47')
    glow(x,156-h,7,'#ffbe46','#ff9b3100')
  }
  // Mirrored spike lines lead down the creature's arching back.
  for(let j=8;j>=0;j--){
    const x=847+j*24,y=244+j*5,h=74-j*5+13*Math.sin(j)
    poly([[x-30,y+10],[x+14,y-h],[x+16,y-h*.36],[x+38,y-h*.62],[x+31,y+27]],'#103f5a')
    poly([[x,y-5],[x+14,y-h],[x+8,y-h*.18]],'#53c8ce')
    poly([[x-12,y],[x+21,y-35],[x+45,y+28],[x+15,y+47],[x-19,y+11]],j%2?'#0f2640':'#13395a')
    poly([[x+9,y],[x+21,y-24],[x+14,y+8]],'#78f9ff')
  }
  poly([[766,188],[822,160],[874,180],[905,240],[869,295],[830,282],[808,230],[767,213],[715,239],[731,201]],'#0b203a')
  poly([[737,192],[766,161],[812,146],[860,174],[858,195],[787,180],[757,191],[722,220]],'#24627b')
  for(let j=0;j<5;j++){
    const x=750+j*24,y=181-24*Math.sin(j*.81),h=41+21*r()
    poly([[x,y+2],[x+54,y-h],[x+31,y-14],[x+37,y+16]],'#10354d')
    poly([[x+2,y-1],[x+54,y-h],[x+13,y-1]],'#45bfd4')
  }
  poly([[728,204],[760,185],[799,188],[764,191]],'#66f8fa')
  for(let j=0;j<3;j++){
    const x=754+j*15,y=198-j*2
    glow(x,y,21-j*3,'#ff8428cb','#ff4a2300')
    poly([[x-4,y+2],[x,y-3],[x+8,y-1],[x+2,y+2]],'#ffe18e')
  }
  poly([[793,214],[754,246],[726,251],[781,251],[813,227]],'#0a2844')
  for(let j=0;j<6;j++){
    const x=730+j*9,y=230-j*3
    poly([[x-3,y],[x+1,y+10-j%2*4],[x+4,y-2]],'#91d7df')
  }
  for(let j=0;j<4;j++){
    const x=812+j*9
    poly([[x,210+j*4],[x+29,191+j*10],[x+4,215+j*4]],'#3fa5bf')
  }
  for(let j=0;j<245;j++){
    const x=797+261*r(),y=278+r()*23
    const h=r()**3*48
    poly([[x-11,y],[x+(x-926)*h*.01,y-h],[x+10,y]],j%3?'#86e5eead':'#dcfdffad')
  }
  for(let j=0;j<65;j++){
    const x=r()*1200,y=304+r()*126,w=(y-272)*(.09+r()*.45)
    poly([[x-w,y],[x,y-w*.08],[x+w*.56,y+w*.07],[x-w*.29,y+w*.16]],'#a5dfed')
    poly([[x-w,y],[x-w*.29,y+w*.16],[x+w*.56,y+w*.07],[x+w*.47,y+w*.21],[x-w*.38,y+w*.29],[x-w,y+w*.12]],'#328caf')
  }
  poly([[0,305],[334,316],[509,357],[420,388],[858,436],[1046,396],[1200,451],[1200,540],[0,540]],grad(308,540,'#ffffff','#8ed2e4','#294969'))
  poly([[0,381],[334,386],[234,416],[639,439],[848,481],[1200,441],[1200,540],[0,540]],'#135378')
  poly([[0,420],[821,504],[1031,467],[1200,480],[1200,540],[0,540]],'#0a253f')
  return cv.toDataURL('image/jpeg',.94)
}
