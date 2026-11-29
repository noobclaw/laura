import {createBackgroundMusic} from '../src/background-music.js';
const player=createBackgroundMusic({
 createContext:()=>new (globalThis.AudioContext??globalThis.webkitAudioContext)(),
 enabled:()=>localStorage.getItem('sorting-music')!=='off',
 visible:()=>!document.hidden,
});
let unlocked=false;
export const updateMusic=()=>{unlocked=true;player.recover();};
export const setMusicScene=view=>player.setTheme(view==='game'?'game':view==='events'?'events':'home');
const recover=()=>{if(unlocked)player.recover();};
// Audio starts only after a user gesture; music and effects have separate preferences.
document.addEventListener('pointerdown',updateMusic,{capture:true,passive:true});
document.addEventListener('keydown',updateMusic,{capture:true,passive:true});
document.addEventListener('visibilitychange',()=>document.hidden?player.stop():recover());
// C-24: on return from the background WKWebView may still report hidden, or an interrupted audio context, for a
// moment. Do not stop on these events (visibilitychange handles hiding); try now and again shortly after.
let retries=[];
const comeBack=()=>{
 for(const id of retries)clearTimeout(id);
 recover();
 retries=[300,1000,2500].map(delay=>setTimeout(recover,delay));
};
for(const event of ['pageshow','focus','cozy-resume'])globalThis.addEventListener(event,comeBack);
globalThis.addEventListener('pagehide',()=>player.stop());
