import {random} from './game/data.js'

// Offline Web Audio patches for the 17 effect cues. See ../music for the MIDI score.
export class Sound {
  constructor(settings) {
    this.settings=settings
    this.last={}
    this.muted=false
  }
  unlock() {
    if(!this.settings.sound)return
    if(!this.ctx){
      const Context=window.AudioContext||window.webkitAudioContext
      if(!Context)return
      const c=this.ctx=new Context()
      const limiter=c.createDynamicsCompressor()
      limiter.threshold.value=-17
      limiter.knee.value=17
      limiter.ratio.value=6
      this.master=c.createGain()
      this.effects=c.createGain()
      this.effects.connect(this.master)
      this.master.connect(limiter).connect(c.destination)
      this.noise=c.createBuffer(1,c.sampleRate*2,c.sampleRate)
      const a=this.noise.getChannelData(0),r=random(313)
      for(let i=0;i<a.length;i++)a[i]=r()*2-1
      this.apply()
    }
    if(this.ctx.state==='suspended')this.ctx.resume().catch(()=>{})
  }
  apply(){
    if(!this.ctx)return
    const t=this.ctx.currentTime
    this.master.gain.setTargetAtTime(this.settings.sound&&!this.muted?.75:0,t,.025)
    this.effects.gain.setTargetAtTime(this.settings.sfx/100,t,.02)
  }
  allow(id,seconds) {
    const t=this.ctx?.currentTime
    if(!this.settings.sound||t===undefined||t<(this.last[id]||0))return false
    this.last[id]=t+seconds
    return true
  }
  tone(a,b,vol,duration,wave='sine',delay=0,attack=.006){
    if(!this.ctx||!this.settings.sound)return
    const c=this.ctx,t=c.currentTime+delay,g=c.createGain(),o=c.createOscillator()
    o.type=wave
    o.frequency.setValueAtTime(a,t)
    o.frequency.exponentialRampToValueAtTime(b,t+duration)
    g.gain.setValueAtTime(.0001,t)
    g.gain.exponentialRampToValueAtTime(Math.max(.001,vol),t+attack)
    g.gain.exponentialRampToValueAtTime(.0001,t+duration)
    o.connect(g).connect(this.effects)
    o.start(t);o.stop(t+duration+.05)
  }
  hiss(f1,f2,vol,duration,q=1.3,delay=0) {
    if(!this.ctx||!this.settings.sound)return
    const c=this.ctx,t=c.currentTime+delay,o=c.createBufferSource(),g=c.createGain(),f=c.createBiquadFilter()
    f.type='bandpass'
    f.frequency.setValueAtTime(f1,t)
    f.frequency.exponentialRampToValueAtTime(f2,t+duration)
    f.Q.value=q
    g.gain.setValueAtTime(vol,t)
    g.gain.exponentialRampToValueAtTime(.0001,t+duration)
    o.buffer=this.noise
    o.connect(f).connect(g).connect(this.effects)
    o.start(t,Math.random()*.4)
    o.stop(t+duration)
  }
  click(low=false){
    if(!this.allow('ui',.044))return
    this.tone(low?252:760,low?174:530,.091,.081,'triangle')
    this.tone(low?194:1360,low?127:1295,.024,.115,'sine',.015)
  }
  notice(bad=false){
    if(!this.allow('notice',.165))return
    this.tone(bad?280:615,bad?170:620,.09,.226,'triangle')
    this.tone(bad?185:918,bad?140:921,.055,.37,'sine',.08)
  }
  play(e){
    switch(e.kind){
      case 'shot':
        if(!this.allow(e.type,e.type==='gun'?.034:.097))return
        if(e.type==='gun'){
          this.hiss(2850,680,.335,.082,.89)
          this.tone(176,49,.149,.107,'triangle')
        }else if(e.type==='mortar'){
          this.tone(161,31,.32,.354,'triangle')
          this.hiss(360,100,.476,.315,.78)
        }else if(e.type==='cryo'){
          this.hiss(5840,2060,.128,.151,1.51)
          this.tone(1210,245,.071,.166,'triangle')
          this.tone(3160,2305,.029,.207,'sine',.035)
          this.hiss(1210,298,.14,.228,.91,.036)
        }else if(e.type==='quake'){
          this.hiss(2950,240,.196,.081,.63)
          this.hiss(402,49,.454,.447,.84)
          this.tone(135,32,.413,.483,'sine',.008,.009)
          this.tone(289,69,.156,.21,'triangle',.029)
          this.tone(76,34,.111,.497,'sine',.08,.04)
        }else if(e.type==='arc'){
          this.tone(1404,170,.076,.193,'triangle')
          this.hiss(4240,492,.133,.244,2.61)
        }else{
          this.tone(1928,59,.159,.424,'triangle')
          this.tone(173,41,.18,.412,'sine')
          this.hiss(6960,150,.231,.494)
        }
        break
      case 'iceBreak':
        this.hiss(1200,68,.304,.514,.77)
        this.tone(148,49,.266,.468,'sine')
        for(let i=0;i<11;i++){
          const t=Math.random()*.28
          this.hiss(6640,1049,.075,.166,1.7,t)
          this.tone(1494+Math.random()*1791,656,.043,.36,'triangle',t)
        }
        break
      case 'siren':
        this.hiss(4940,251,.167,.443,.81)
        this.tone(614,985,.109,.422,'sine',.009,.07)
        this.tone(333,102,.109,.527,'triangle',.105)
        break
      case 'thaw':
        this.hiss(125,614,.295,.408,1.1)
        this.hiss(2248,315,.171,.761,.51,.041)
        this.hiss(4726,107,.137,.92,.63,.227)
        this.tone(94,53,.181,.307,'sine')
        break
      case 'aftershock':
        this.hiss(530,65,.224,.285,.66)
        this.tone(94,35,.289,.32,'sine',.006)
        break
      case 'shatter':
        this.hiss(2245,72,.309,.211,.57)
        this.tone(211,63,.082,.094,'triangle',.019)
        break
      case 'tunnel':
        this.hiss(856,5329,.094,.432,1.17)
        this.tone(269,1350,.115,.258,'sine',0,.102)
        this.tone(1611,145,.122,.577,'sine',.134,.035)
        this.tone(628,84,.093,.491,'triangle',.168,.051)
        break
      case 'demolish':
      case 'blast':
      case 'hitCore':
        if(!this.allow('boom',.079))return
        this.hiss(655,56,.561,.716,.52)
        this.tone(126,26,.32,.726)
        if(e.orbital)this.tone(1730,55,.273,.738,'triangle')
        break
      case 'kill':
        if(this.allow('death',.097))this.hiss(560,120,.21,.198)
        break
      case 'build':
      case 'construction':
      case 'upgrade':
      case 'repair':
        if(!this.allow('built',.08))return
        this.hiss(1400,220,.219,.328)
        this.tone(128,47,.281,.273,'triangle')
        this.tone(478,519,.074,.211,'sine',.054)
        this.tone(711,788,.049,.318,'sine',.119)
        break
      case 'sell':this.click(true);break
      case 'pipe':
        this.tone(370,261,.084,.218,'triangle')
        this.tone(618,870,.056,.202,'sine',.078)
        break
      case 'warning':
        this.tone(611,594,.096,.212,'sine')
        this.tone(611,594,.096,.212,'sine',.212)
        break
      case 'detected':
      case 'start':
        for(let j=0;j<2;j++){
          this.tone(181,162,.194,.683,'triangle',.413*j)
          this.tone(274,242,.073,.594,'sine',.413*j)
        }
        break
      case 'specialize':
      case 'clear':
      case 'collect':
      case 'discover':
        for(const [j,f] of [329.63,493.88,659.25,739.99].entries())this.tone(f,f,.114,.81,'sine',j*.11)
        break
      case 'defeat':
        for(const [i,f] of [246.94,185,164.8,82.4].entries())this.tone(f,f*.97,.178,1.85,'triangle',i*.263)
    }
  }
}
