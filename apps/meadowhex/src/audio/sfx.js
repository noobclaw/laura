import {send} from '../platform/bridge.js'
export function audio(settings){
  let ctx,beat=0,biome=0,music,loop
  function wake(){
    if(document.hidden||(!settings.sound&&!settings.music))return
    if(!ctx){
      if(!window.AudioContext)return
      ctx=new AudioContext()
      music=ctx.createGain()
      music.connect(ctx.destination)
    }
    if(ctx.state!=='running')ctx.resume().catch(()=>{})
    music.gain.value=settings.music?1:0
    if(!loop)loop=setInterval(ambient,1750)
  }
  function note(hz,delay,length,volume,type='sine',bus=ctx.destination){
    const osc=ctx.createOscillator(),env=ctx.createGain(),at=ctx.currentTime+delay
    osc.type=type
    osc.frequency.setValueAtTime(hz,at)
    osc.frequency.exponentialRampToValueAtTime(hz*.985,at+length)
    env.gain.setValueAtTime(.0001,at)
    env.gain.exponentialRampToValueAtTime(volume,at+Math.min(.075,length*.1))
    env.gain.exponentialRampToValueAtTime(.0001,at+length)
    osc.connect(env).connect(bus)
    osc.start(at);osc.stop(at+length)
  }
  function ambient(){
    if(!settings.music||document.hidden)return
    const f=[196,220,174.61,146.83,246.94][biome]
    note(f*[1,1.5,2,1.25,1.5,2.25,2,1.5][beat++%8],0,3,.032,'sine',music)
    note(f*.5,0,4,.023,'sine',music)
    if(beat%4===1)note(f*3,.4,1.4,.013,'triangle',music)
  }
  function play(tier=0,kind=''){
    if(settings.haptics&&tier&&!send('haptic',String(tier)))navigator.vibrate?.(tier===2?22:10)
    if(!settings.sound||!ctx||document.hidden)return
    const signatures={windmill:440,steam_station:330,lighthouse:294,clock_tower:660,sakura_shrine:880,river:493}
    const base=signatures[kind]||392
    if(!tier){note(245,0,.115,.15,'triangle');note(630,.014,.08,.05)}
    else (tier===1?[1,1.25,1.5]:[1,1.25,1.5,2,2.5]).forEach((ratio,i)=>{
      note(base*ratio,i*.074,tier===1?.55:1.15,.085)
      note(base*ratio*2,i*.074,.15,.016,'triangle')
    })
  }
  document.addEventListener('pointerdown',wake,{capture:true})
  document.addEventListener('visibilitychange',()=>{
    if(document.hidden){clearInterval(loop);loop=null;ctx?.suspend().catch(()=>{})}
    else if(ctx) for(const delay of [0,300,1000,2500])setTimeout(wake,delay)
  })
  return {play,setBiome:b=>biome=b,update(){
    if(music)music.gain.value=settings.music?1:0
    wake()
  }}
}
