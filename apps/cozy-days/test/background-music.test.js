import test from 'node:test';
import assert from 'node:assert/strict';
import {createBackgroundMusic,scoreStep} from '../src/background-music.js';
const flush=()=>new Promise(resolve=>setImmediate(resolve));
function fixture({deferred=false}={}){
 let enabled=true,visible=true,resolve;const contexts=[],timers=new Set(),voices=[];
 const param=()=>({value:0,setValueAtTime(){},linearRampToValueAtTime(){},exponentialRampToValueAtTime(){}});
 const player=createBackgroundMusic({enabled:()=>enabled,visible:()=>visible,
  setTimer(fn){timers.add(fn);return fn;},clearTimer(fn){timers.delete(fn);},
  createContext(){const c={state:'suspended',currentTime:0,destination:{},
   resume(){const run=()=>{c.state='running';};if(deferred)return new Promise(yes=>{resolve=()=>{run();yes();};});run();return Promise.resolve();},
   suspend(){c.state='suspended';return Promise.resolve();},
   createGain:()=>({gain:param(),connect(){},disconnect(){}}),
   createOscillator(){const v={frequency:param(),stopped:0,connect(){},disconnect(){},start(){voices.push(v);},stop(){this.stopped++;}};return v;}};contexts.push(c);return c;}
 });
 return {player,contexts,timers,voices,setEnabled:v=>enabled=v,setVisible:v=>visible=v,resolve:()=>resolve()};
}
test('music does not initialize while muted or hidden, and never duplicates its loop',async()=>{
 const f=fixture();f.setEnabled(false);f.player.recover();assert.equal(f.contexts.length,0);
 f.setEnabled(true);f.setVisible(false);f.player.recover();assert.equal(f.contexts.length,0);
 f.setVisible(true);f.player.recover();f.player.recover();await flush();assert.equal(f.timers.size,1);assert.ok(f.voices.length>0);
 f.player.recover();await flush();assert.equal(f.timers.size,1);
});
test('muting or backgrounding stops voices and scheduling; foreground resumes one loop',async()=>{
 for(const setting of ['mute','hide']){
  const f=fixture();f.player.recover();await flush();const voices=[...f.voices];
  if(setting==='mute')f.setEnabled(false);else f.setVisible(false);
  f.player.recover();assert.equal(f.timers.size,0);assert.ok(voices.every(v=>v.stopped>=2));
  f.setEnabled(true);f.setVisible(true);f.player.recover();await flush();assert.equal(f.timers.size,1);assert.equal(f.contexts.length,1);
 }
});
test('a delayed resume cannot start music after the user mutes it',async()=>{
 const f=fixture({deferred:true});f.player.recover();f.setEnabled(false);f.player.stop();f.resolve();await flush();
 assert.equal(f.timers.size,0);assert.equal(f.voices.length,0);
});
test('closed context is recreated; the original score loops without invalid notes',async()=>{
 const f=fixture();f.player.recover();await flush();f.player.stop();f.contexts[0].state='closed';f.player.recover();await flush();assert.equal(f.contexts.length,2);assert.equal(f.timers.size,1);
 for(let step=0;step<128;step++){
  const notes=scoreStep(step);assert.deepEqual(notes,scoreStep(step+128));
  assert.ok(notes.every(n=>n.midi>=24&&n.midi<=96&&n.duration>0&&n.volume>0&&n.volume<.1));
 }
});
test('scene scores are distinct and scene switches keep exactly one music loop',async()=>{
 assert.notDeepEqual(Array.from({length:16},(_,i)=>scoreStep(i,'home')),Array.from({length:16},(_,i)=>scoreStep(i,'game')));
 assert.notDeepEqual(Array.from({length:16},(_,i)=>scoreStep(i,'game')),Array.from({length:16},(_,i)=>scoreStep(i,'events')));
 const f=fixture();f.player.setTheme('game');assert.equal(f.contexts.length,0);
 f.player.recover();await flush();
 for(const theme of ['events','home','game']){f.player.setTheme(theme);await flush();assert.equal(f.timers.size,1);assert.equal(f.contexts.length,1);}
 f.setEnabled(false);f.player.recover();f.player.setTheme('events');await flush();assert.equal(f.timers.size,0);
});
// C-24 (TestFlight 179): music stayed silent after returning from the background.
test('a resume that settles without starting the context does not block the next attempt',async()=>{
 let state='suspended',calls=0,clock=0;const timers=new Set();
 const param=()=>({value:0,setValueAtTime(){},linearRampToValueAtTime(){},exponentialRampToValueAtTime(){}});
 const context={get state(){return state;},currentTime:0,destination:{},
  resume(){calls++;if(calls>1)state='running';return Promise.resolve();}, // first call: still interrupted
  suspend(){state='suspended';return Promise.resolve();},
  createGain:()=>({gain:param(),connect(){},disconnect(){}}),
  createOscillator:()=>({frequency:param(),connect(){},disconnect(){},start(){},stop(){}})};
 const player=createBackgroundMusic({enabled:()=>true,visible:()=>true,now:()=>clock,createContext:()=>context,
  setTimer(fn){timers.add(fn);return fn;},clearTimer(fn){timers.delete(fn);}});
 player.recover();await flush();assert.equal(timers.size,0,'context still interrupted');
 player.recover();await flush();assert.equal(calls,2);assert.equal(timers.size,1,'second attempt starts the loop');
});
test('a resume that never settles is retried after a moment',async()=>{
 let state='suspended',calls=0,clock=0;const timers=new Set();
 const param=()=>({value:0,setValueAtTime(){},linearRampToValueAtTime(){},exponentialRampToValueAtTime(){}});
 const context={get state(){return state;},currentTime:0,destination:{},
  resume(){calls++;if(calls===1)return new Promise(()=>{});state='running';return Promise.resolve();},
  suspend(){state='suspended';return Promise.resolve();},
  createGain:()=>({gain:param(),connect(){},disconnect(){}}),
  createOscillator:()=>({frequency:param(),connect(){},disconnect(){},start(){},stop(){}})};
 const player=createBackgroundMusic({enabled:()=>true,visible:()=>true,now:()=>clock,createContext:()=>context,
  setTimer(fn){timers.add(fn);return fn;},clearTimer(fn){timers.delete(fn);}});
 player.recover();await flush();
 clock=500;player.recover();await flush();assert.equal(calls,1,'too soon: no duplicate resume');
 clock=1300;player.recover();await flush();assert.equal(calls,2);assert.equal(timers.size,1);
});
