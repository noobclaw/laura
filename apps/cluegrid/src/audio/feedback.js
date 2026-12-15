let ctx,music,beat=0
export function audio(settings,kind,paused=false) {
  if(!window.AudioContext)return
  if(!ctx&&kind)ctx=new AudioContext()
  if(!ctx)return
  if(paused||document.hidden){ctx.suspend();return}
  if(ctx.state==='suspended')ctx.resume().catch(()=>{})
  function note(freq,len,volume,delay=0){
    const at=ctx.currentTime+delay,g=ctx.createGain(),o=ctx.createOscillator()
    o.type='sine';o.frequency.value=freq
    g.gain.setValueAtTime(.0001,at)
    g.gain.exponentialRampToValueAtTime(volume,at+.009)
    g.gain.exponentialRampToValueAtTime(.0001,at+len)
    o.connect(g).connect(ctx.destination);o.start(at);o.stop(at+len)
  }
  if(settings.music&&!music)music=setInterval(()=>{
    if(!document.hidden){
      const root=[110,146.83,98,130.81][beat++%4]
      note(root,1.8,.034)
      note(root*2.38,1.1,.012,.52)
      note(root*3,1,.01,.58)
    }
  },3200)
  if(!settings.music){clearInterval(music);music=null}
  if(!settings.sound||!kind)return
  const buffer=ctx.createBuffer(1,Math.floor(ctx.sampleRate*.11),ctx.sampleRate),arr=buffer.getChannelData(0)
  for(let i=0;i<arr.length;i++)arr[i]=(Math.random()-.5)*Math.pow(1-i/arr.length,4)*(kind==='stamp'?.37:.085)
  const src=ctx.createBufferSource()
  src.buffer=buffer;src.connect(ctx.destination);src.start()
  if(kind==='stamp'){note(123,.12,.29);note(69,.23,.18,.016)}
  if(kind==='line'||kind==='closed')[130.81,196,233.08,293.66,329.63,440].forEach((f,i)=>note(f,1.8,.068,i*.042))
}
