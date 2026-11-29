import { streakProfile, VICTORY_PARTICLES } from '../src/feedback-profile.js';
import { animate } from 'animejs';
import { createAudioChannel } from '../src/audio-channel.js';
let buzzed=false;
const audioChannel=createAudioChannel({
  createContext:()=>new (globalThis.AudioContext??globalThis.webkitAudioContext)(),
  enabled:()=>localStorage.getItem('sorting-sound')!=='off',
  visible:()=>!document.hidden,
});
document.addEventListener('visibilitychange',()=>{
  if(document.hidden)audioChannel.invalidate();else audioChannel.recover();
});
for(const event of ['pageshow','focus','cozy-resume']){
  globalThis.addEventListener?.(event,()=>{
    if(document.hidden)audioChannel.invalidate();else audioChannel.recover();
  });
}
// Retry in the user gesture too: WebKit may reject a foreground-only resume.
document.addEventListener('pointerdown',()=>audioChannel.recover(),{capture:true,passive:true});
const pops=new Map(), transient=new Set(), timers=new Set();
export const motionAllowed=()=>localStorage.getItem('sorting-motion')!=='off'&&!matchMedia('(prefers-reduced-motion: reduce)').matches;
export const flashAllowed=()=>localStorage.getItem('sorting-flash')!=='off';
export function haptic(pattern){
  if(localStorage.getItem('sorting-haptics')!=='on'||!motionAllowed()||document.hidden)return false;
  try{const ok=navigator.vibrate?.(pattern)??false;if(ok)buzzed=true;return ok;}catch{return false;}
}
const later=(fn,ms)=>{const id=setTimeout(()=>{timers.delete(id);fn();},ms);timers.add(id);return id;};
function transientAnimation(node,options){
  const effect={node,animation:null};transient.add(effect);
  const done=options.onComplete;
  effect.animation=animate(node,{...options,onComplete:()=>{transient.delete(effect);node.remove();done?.();}});
  return effect;
}
export function cleanupFeedback(){
  for(const [node,effect] of pops){effect.animation?.cancel();node.style.transform=effect.rest;}
  pops.clear();
  // C-14: cancel only a vibration we started; calling vibrate() with haptics off logs a blocked-call error in Chrome.
  if(buzzed){buzzed=false;try{navigator.vibrate?.(0);}catch{/* Unsupported devices keep visual feedback. */}}
  for(const effect of transient){effect.animation?.cancel();effect.node.remove();}
  transient.clear();for(const id of timers)clearTimeout(id);timers.clear();
}
export function sound(kind,material='soft',pitch=1){
  audioChannel.play((audio,master)=>{
    const hard=/metal|glass/.test(material),notes=kind==='win'?[523,659,784,1047]:kind==='combo'?[523,659,784]:kind==='box'?[392,587,784]:kind==='blocked'?[185,155]:kind==='tool'?[440,880]:[kind==='pickup'?(hard?920:620):520];
    notes.forEach((frequency,index)=>{
      const at=audio.currentTime+index*.065,osc=audio.createOscillator(),gain=audio.createGain();
      osc.type=kind==='blocked'?'triangle':'sine';osc.frequency.setValueAtTime(frequency*pitch,at);
      osc.frequency.exponentialRampToValueAtTime(frequency*pitch*(kind==='pickup'?1.14:.96),at+.12);
      gain.gain.setValueAtTime(0,at);gain.gain.linearRampToValueAtTime(kind==='tap'?.025:.065,at+.005);
      gain.gain.exponentialRampToValueAtTime(.0001,at+(hard?.22:.15));
      osc.connect(gain);gain.connect(master);osc.start(at);osc.stop(at+.24);
      osc.onended=()=>{osc.disconnect();gain.disconnect();};
    });
    if(kind==='box'){
      const size=Math.floor(audio.sampleRate*.09),buffer=audio.createBuffer(1,size,audio.sampleRate),data=buffer.getChannelData(0);
      for(let i=0;i<size;i++)data[i]=(Math.random()*2-1)*Math.exp(-i/(size*.15));
      const noise=audio.createBufferSource(),filter=audio.createBiquadFilter(),gain=audio.createGain();
      filter.type='lowpass';filter.frequency.value=700;gain.gain.value=.11;
      noise.buffer=buffer;noise.connect(filter);filter.connect(gain);gain.connect(master);noise.start();
      noise.onended=()=>{noise.disconnect();filter.disconnect();gain.disconnect();};
    }
  });
}
export function pop(node){
  if(!node||!motionAllowed())return;
  const previous=pops.get(node);previous?.animation.cancel();
  if(previous)node.style.transform=previous.rest;
  const effect={rest:node.style.transform,animation:null};pops.set(node,effect);
  effect.animation=animate(node,{scale:[1,.94,1.07,1],duration:280,ease:'out(3)',onComplete:()=>{
    if(pops.get(node)!==effect)return;node.style.transform=effect.rest;pops.delete(node);
  }});
}
function arrival(target){
  if(!target?.isConnected)return;
  pop(target);
  if(!motionAllowed())return;
  const r=target.getBoundingClientRect(),ring=document.createElement('i');
  ring.className='arrival-ring';ring.style.left=`${r.left+r.width/2}px`;ring.style.top=`${r.top+r.height/2}px`;
  ring.style.width=`${Math.min(r.width,r.height)*.85}px`;ring.style.height=ring.style.width;
  document.body.append(ring);
  transientAnimation(ring,{scale:[.65,1.25],opacity:[.6,0],duration:330,ease:'out(3)'});
}
export function correctCheck(target){
  if(!target?.isConnected)return;
  const r=target.getBoundingClientRect(),node=document.createElement('i');
  node.className='correct-check';node.setAttribute('aria-hidden','true');
  node.innerHTML='<svg viewBox="0 0 24 24" fill="none"><path d="m5 12 4.5 4.5L19 7" stroke="currentColor" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  Object.assign(node.style,{left:`${Math.min(innerWidth-20,r.right-8)}px`,top:`${Math.max(20,r.top+10)}px`});
  document.body.append(node);
  if(!motionAllowed()){const effect={node,animation:null};transient.add(effect);later(()=>{transient.delete(effect);node.remove();},450);return;}
  transientAnimation(node,{keyframes:[{scale:[.55,1.13],opacity:[0,1],duration:130,ease:'out(3)'},{scale:1,opacity:1,duration:210},{y:-9,opacity:0,duration:180,ease:'out(2)'}]});
}
export function fly(src,from,target,{correct=false}={}){
  if(!from||!target)return;
  const key=target.dataset.feedbackKey;
  if(!motionAllowed()){arrival(target);if(correct)correctCheck(target);return;}
  const to=target.getBoundingClientRect(),dx=to.left+to.width/2-from.x,dy=to.top+to.height/2-from.y;
  const image=document.createElement('img');image.className='flying-object';image.src=src;image.alt='';
  const width=from.width??from.size,height=from.height??from.size;
  Object.assign(image.style,{left:`${from.x}px`,top:`${from.y}px`,width:`${width}px`,height:`${height}px`,transform:`rotate(${from.rotation??0}deg)`});
  document.body.append(image);
  // A short lift precedes the accelerated curve; destination always resolves to
  // the same logical bay/cell after the HUD has refreshed.
  const landingScale=Math.min(1,Math.max(20,Math.min(to.width,to.height)*.55)/Math.max(width,height));
  transientAnimation(image,{keyframes:[
    {x:0,y:-14,scale:1.12,rotate:from.rotation??0,opacity:1,duration:100,ease:'out(3)'},
    {x:dx*.42,y:Math.min(-32,dy*.48-28),scale:1.06,rotate:(from.rotation??0)*.35,opacity:1,duration:190,ease:'inOut(2)'},
    {x:dx,y:dy,scale:landingScale,rotate:0,opacity:1,duration:220,ease:'in(2)'},
    {x:dx,y:dy+2,scale:landingScale*.9,opacity:0,duration:65,ease:'out(2)'}
  ],onComplete:()=>{const live=document.querySelector(`[data-feedback-key="${key}"]`)??target;arrival(live);if(correct)correctCheck(live);}});
  for(let i=0;i<4;i++){
    const dot=document.createElement('i');dot.className='pickup-trail';
    dot.style.left=`${from.x}px`;dot.style.top=`${from.y}px`;document.body.append(dot);
    transientAnimation(dot,{x:[0,dx*.36,dx],y:[0,Math.min(-30,dy*.45-40)+i*4,dy],scale:[.7,1,0],opacity:[0,.8,0],delay:25+i*30,duration:400,ease:'inOut(2)'});
  }
}
export function finishBox(key){
  later(()=>{const target=document.querySelector(`[data-feedback-key="${key}"]`);if(!target)return;
    arrival(target);if(!motionAllowed())return;
    const r=target.getBoundingClientRect();
    for(let i=0;i<7;i++){
      const leaf=document.createElement('i');leaf.className='box-ribbon';leaf.style.background=['#e8bc65','#88b7a0','#e99679'][i%3];
      leaf.style.left=`${r.left+r.width/2}px`;leaf.style.top=`${r.top+r.height/2}px`;document.body.append(leaf);
      const angle=(i/7)*Math.PI*2;
      transientAnimation(leaf,{x:[0,Math.cos(angle)*42],y:[0,Math.sin(angle)*30-12,24],rotate:[0,100+i*30],opacity:[1,1,0],duration:600,ease:'out(2)'});
    }
  },575);
}
export function praise(host,label,count=3){
  if(!host?.isConnected)return;
  for(const effect of [...transient]){
    if(effect.node.classList.contains('collection-praise')||effect.node.classList.contains('streak-spark')){effect.animation?.cancel();effect.node.remove();transient.delete(effect);}
  }
  const profile=streakProfile(count),r=host.getBoundingClientRect(),node=document.createElement('span');
  node.className=`collection-praise tier-${profile.tier}`;node.dataset.streak=String(count);
  node.textContent=label;node.setAttribute('role','status');node.style.fontSize=`${profile.fontSize}px`;
  node.style.left=`${r.left+r.width/2}px`;node.style.top=`${r.top+48}px`;document.body.append(node);
  sound('combo','soft',profile.pitch);haptic(profile.vibration);
  if(!motionAllowed()){const effect={node,animation:null};transient.add(effect);later(()=>{transient.delete(effect);node.remove();},1200);return;}
  transientAnimation(node,{y:[8,-4,-12],scale:[.92,profile.scale,1],opacity:[0,1,1,0],duration:1400,ease:'out(3)'});
  for(let i=0;i<profile.particles;i++){
    const star=document.createElement('i');star.className='streak-spark';star.textContent='✦';
    star.style.left=`${r.left+r.width/2}px`;star.style.top=`${r.top+66}px`;document.body.append(star);
    const angle=Math.PI*2*i/profile.particles,reach=28+profile.tier*12;
    transientAnimation(star,{x:[0,Math.cos(angle)*reach],y:[0,Math.sin(angle)*reach],scale:[.4,1,0],opacity:[0,1,0],duration:900+profile.tier*100,ease:'out(3)'});
  }
}
export function boardFeedback(host,kind){
  if(!host)return;
  host.dataset.feedback=kind;later(()=>{if(host.dataset.feedback===kind)delete host.dataset.feedback;},650);
}
export function celebrate(container){
  sound('win');haptic([18,65,26]);
  if(!motionAllowed())return;
  container.querySelectorAll('.result-stars .glyph:not(.unearned)').forEach((star,index)=>{
    const effect={rest:star.style.transform,animation:null};pops.set(star,effect);
    effect.animation=animate(star,{scale:[0,1.22,1],rotate:[-18,6,0],opacity:[0,1],delay:140+index*150,duration:520,ease:'outBack',onComplete:()=>pops.delete(star)});
  });
  const field=document.createElement('div');field.className='victory-field';field.setAttribute('aria-hidden','true');
  field.dataset.particles=String(VICTORY_PARTICLES);(container.closest('.app')??container).append(field);
  if(flashAllowed()){
    const light=document.createElement('i');light.className='victory-light';field.append(light);
    transientAnimation(light,{scale:[.9,1.1],opacity:[0,.28,0],duration:2000,ease:'inOut(2)'});
  }
  for(let i=0;i<VICTORY_PARTICLES;i++){
    const piece=document.createElement('i');piece.className='confetti';piece.style.background=['#e8bc65','#88b7a0','#e99679','#fff4cb'][i%4];
    piece.style.left=`${8+(i*31)%84}%`;field.append(piece);
    transientAnimation(piece,{y:[-30,field.clientHeight+35],x:[0,(i%2?1:-1)*(18+i%40)],rotate:[0,300+i*11],opacity:[1,1,0],delay:(i%6)*65,duration:1500+(i%4)*180,ease:'in(1.4)'});
  }
  const effect={node:field,animation:null};transient.add(effect);
  later(()=>{transient.delete(effect);field.remove();},2600);
}
document.addEventListener('click',event=>{
  const target=event.target.closest('button');if(target&&!target.disabled){pop(document.querySelector(`[data-feedback-key="${target.dataset.feedbackKey}"]`)??target);sound('tap');}
},{passive:true});
