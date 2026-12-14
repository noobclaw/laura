export function audio(prefs,vibrate){
  let ctx,idx=0,last=0,beat=0
  const notes=[0,2,4,7,9]
  function wake(){
    if(document.hidden)return
    try{
      ctx??=new AudioContext()
      if(ctx.state!=='running')ctx.resume().catch(()=>{})
    }catch{}
  }
  function tone(n,volume,decay,delay=0,ratio=1){
    if(!ctx||ctx.state!=='running')return
    const o=ctx.createOscillator(),g=ctx.createGain(),at=ctx.currentTime+delay
    o.frequency.value=261.63*ratio*2**(n/12)
    o.connect(g);g.connect(ctx.destination)
    g.gain.setValueAtTime(0,at);g.gain.linearRampToValueAtTime(volume,at+.007)
    g.gain.exponentialRampToValueAtTime(.0001,at+decay)
    o.start(at);o.stop(at+decay+.02)
    o.onended=()=>{o.disconnect();g.disconnect()}
  }
  function play(e={}){
    const now=performance.now(),big=e.tier==='large',med=e.tier==='medium'
    if(now-last<50&&!big)return
    if(now-last>1250)idx=0
    last=now
    if(prefs.haptics&&(big||med||e.type==='LAUNCH'))vibrate(big?30:12)
    if(!prefs.sound)return
    const n=notes[idx%5]+12*Math.floor(idx/5)
    idx=(idx+1)%15
    tone(n,.088,.27)
    tone(n,.023,.12,0,3.98)
    if(med||big)tone(19,.045,.65)
    if(big)[0,4,7,12,19].forEach((v,i)=>tone(v,.055,.82,.045*i))
    if(e.type==='LAUNCH')for(let i=0;i<5;i++)tone(5*i-12,.075,.08,i*.025)
  }
  document.addEventListener('pointerdown',wake,true)
  document.addEventListener('visibilitychange',()=>{
    if(document.hidden)ctx?.suspend()
    else for(const ms of [0,300,1000,2500])setTimeout(wake,ms)
  })
  setInterval(()=>{
    if(prefs.music&&!document.hidden){
      tone([-12,-5,-3,-8,-12,-5,-1,-8][beat++%8],.025,1.15)
      if(beat%4===1)tone(-24,.025,2)
    }
  },670)
  return play
}
