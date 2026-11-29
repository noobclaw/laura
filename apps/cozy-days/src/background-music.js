// Original instrumental score: “A Little Room”, 78 BPM, 16 bars in C major.
// No recordings, samples, third-party melodies or network requests.
const CHORDS=[[48,52,55,59],[45,48,52,55],[41,45,48,52],[43,47,50,55]];
const MELODY=[[72,-1,76,79,76,-1,74,72],[69,-1,72,76,74,72,-1,69],[69,72,-1,77,76,72,69,-1],[67,-1,71,74,72,71,67,-1],[76,-1,79,81,79,76,74,-1],[72,76,-1,79,76,72,69,-1],[77,-1,76,72,69,72,74,-1],[74,71,67,-1,71,74,72,-1]];
export const MUSIC_TITLE='A Little Room';
export const MUSIC_THEMES=Object.freeze({home:{title:'A Little Room',bpm:78},game:{title:'Everything in Place',bpm:72},events:{title:'Saturday on Maple Street',bpm:96}});
const GAME_MELODY=[[67,-1,72,74,76,-1,72,-1],[64,-1,69,72,71,69,-1,64],[65,-1,69,72,74,72,-1,69],[67,71,-1,74,72,67,-1,-1],[72,-1,76,74,72,-1,67,64],[69,72,-1,76,74,72,-1,69],[65,69,72,-1,77,76,72,-1],[71,74,-1,72,67,71,72,-1]];
const EVENT_MELODY=[[72,76,79,-1,81,79,76,74],[72,-1,69,72,76,79,76,-1],[77,76,72,69,72,-1,77,79],[74,71,67,-1,71,74,79,-1],[76,79,84,-1,81,79,76,72],[69,72,76,79,81,-1,79,76],[77,-1,81,79,77,76,72,69],[71,74,79,77,74,71,72,-1]];
export function scoreStep(step,theme='home'){
 const bar=Math.floor(step/8)%16,beat=step%8,chord=CHORDS[bar%4];
 const notes=[{midi:chord[[0,2,1,3,0,2,1,2][beat]]+12,volume:.025,duration:.62}];
 if(beat===0)notes.push({midi:chord[0]-12,volume:.035,duration:1.9});
 const melody=(theme==='game'?GAME_MELODY:theme==='events'?EVENT_MELODY:MELODY)[bar%8][beat];
 if(melody>=0)notes.push({midi:melody+(bar>=8&&beat===3?12:0),volume:.045,duration:.85});
 return notes;
}
export function createBackgroundMusic({createContext,enabled,visible,setTimer=setInterval,clearTimer=clearInterval,now=()=>Date.now()}){
 let context,bus,timer=null,step=0,nextAt=0,epoch=0,pending=null,pendingAt=0,theme='home';
 const voices=new Set(),allowed=()=>enabled()&&visible();
 function note({midi,volume,duration},at){
  const oscillator=context.createOscillator(),gain=context.createGain();
  oscillator.type='sine';oscillator.frequency.value=440*2**((midi-69)/12);
  gain.gain.setValueAtTime(0,at);gain.gain.linearRampToValueAtTime(volume,at+.015);
  gain.gain.exponentialRampToValueAtTime(.0001,at+duration);
  oscillator.connect(gain);gain.connect(bus);voices.add(oscillator);
  oscillator.onended=()=>{voices.delete(oscillator);oscillator.disconnect();gain.disconnect();};
  oscillator.start(at);oscillator.stop(at+duration+.02);
 }
 function tick(){
  if(!allowed()){stop();return;}
  // Never replay a backlog after an interrupted or throttled WebKit context.
  if(context.state!=='running'){stop();return;}
  nextAt=Math.max(nextAt,context.currentTime+.025);
  while(nextAt<context.currentTime+.18){for(const n of scoreStep(step,theme))note(n,nextAt);step=(step+1)%128;nextAt+=60/MUSIC_THEMES[theme].bpm/2;}
 }
 function stop(){
  epoch++;pending=null;
  if(timer!==null){clearTimer(timer);timer=null;}
  for(const voice of voices){try{voice.stop();}catch{/* already ended */}}
  voices.clear();
  if(context?.state==='running')try{void Promise.resolve(context.suspend()).catch(()=>{});}catch{/* optional audio */}
 }
 function recover(){
  if(!allowed()){stop();return;}
  // A resume() that never settles (seen on iOS when called outside a gesture) must not block later attempts.
  if(timer!==null&&context?.state==='running')return;
  if(pending&&now()-pendingAt<1200)return;
  try{
   if(!context||context.state==='closed'){
    context=createContext();bus=context.createGain();bus.gain.value=.55;bus.connect(context.destination);
   }
   const current=context,version=epoch;
   const resume=Promise.resolve(current.resume());
   pending=resume;pendingAt=now();
   void resume.then(()=>{
    // C-24: always release the guard for this attempt. If the context is still not running (WebKit reports
    // "interrupted" after backgrounding and resume() can settle without starting it), the next gesture or
    // resume event must be able to try again; before, `pending` stayed set and music never came back.
    if(version===epoch&&pending===resume)pending=null;
    if(version!==epoch||current!==context||!allowed()||current.state!=='running')return;
    if(timer!==null)clearTimer(timer);
    nextAt=current.currentTime+.04;tick();timer=setTimer(tick,100);
   },()=>{if(version===epoch&&pending===resume)pending=null;});
  }catch{pending=null;}
 }
 return {recover,stop,setTheme(value){
  const next=MUSIC_THEMES[value]?value:'home';if(next===theme)return;
  const wasActive=context!==undefined;stop();theme=next;step=0;
  if(wasActive)recover();
 }};
}
