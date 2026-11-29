import test from 'node:test';
import assert from 'node:assert/strict';
import {createAudioChannel} from '../src/audio-channel.js';
function fixture(state='running'){
  let enabled=true,visible=true,time=0,resolve,reject;
  const contexts=[],played=[];
  const createContext=()=>{
    const context={state,resumes:0,destination:{},createGain:()=>({gain:{},connect(){}}),resume(){
      this.resumes++;
      return new Promise((yes,no)=>{resolve=()=>{this.state='running';yes();};reject=no;});
    }};
    contexts.push(context);return context;
  };
  const channel=createAudioChannel({createContext,enabled:()=>enabled,visible:()=>visible,now:()=>time});
  return {channel,contexts,played,play:()=>channel.play((context,master)=>played.push({context,master})),
    enable:value=>enabled=value,show:value=>visible=value,tick:value=>time=value,
    resolve:()=>resolve(),reject:()=>reject(new Error('gesture required'))};
}
const flush=()=>new Promise(resolve=>setImmediate(resolve));
test('running audio plays immediately; suspended and interrupted wait for resume',async()=>{
  for(const state of ['running','suspended','interrupted']){
    const f=fixture(state);f.play();assert.equal(f.played.length,state==='running'?1:0);
    if(state!=='running'){assert.equal(f.contexts[0].resumes,1);f.resolve();await flush();assert.equal(f.played.length,1);}
  }
});
test('foreground recovery retries a rejected resume without generating a sound',async()=>{
  const f=fixture('interrupted');f.play();f.reject();await flush();
  f.channel.recover();assert.equal(f.contexts[0].resumes,2);f.resolve();await flush();
  assert.equal(f.played.length,0);f.play();assert.equal(f.played.length,1);
});
test('closed audio creates a fresh output graph',()=>{
  const f=fixture();f.play();f.contexts[0].state='closed';f.play();
  assert.equal(f.contexts.length,2);assert.notEqual(f.played[0].master,f.played[1].master);
});
test('muted or background audio is not initialized',()=>{
  const f=fixture();f.enable(false);f.play();f.channel.recover();
  f.enable(true);f.show(false);f.play();assert.equal(f.contexts.length,0);
});
test('pending feedback is dropped after mute, hide, lifecycle invalidation or slow resume',async()=>{
  for(const change of [f=>f.enable(false),f=>f.show(false),f=>f.channel.invalidate(),f=>f.tick(351)]){
    const f=fixture('suspended');f.play();change(f);f.resolve();await flush();assert.equal(f.played.length,0);
  }
});
test('unsupported audio and synchronous resume errors never break input',()=>{
  for(const createContext of [()=>{throw Error('unsupported');},()=>({state:'interrupted',resume(){throw Error('interrupted');}})]){
    const channel=createAudioChannel({createContext,enabled:()=>true,visible:()=>true});
    assert.doesNotThrow(()=>{channel.play(()=>assert.fail());channel.recover();});
  }
});
