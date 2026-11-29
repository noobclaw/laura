// WebKit can report "interrupted" after backgrounding, in addition to "suspended".
// Keep presentation failures isolated from gameplay and never queue stale feedback.
export function createAudioChannel({createContext,enabled,visible,now=()=>performance.now()}){
  let context,master,epoch=0;
  const allowed=()=>enabled()&&visible();
  function acquire(){
    if(!context||context.state==='closed'){
      context=createContext();master=undefined;epoch++;
    }
    return context;
  }
  function resume(current){
    // Call synchronously inside the gesture; only playback waits for its result.
    return current.state==='running'?Promise.resolve():Promise.resolve(current.resume());
  }
  function recover(){
    if(!context||!allowed())return;
    try{const current=acquire();void resume(current).catch(()=>{});}catch{/* Retry on the next gesture. */}
  }
  function play(render){
    if(!allowed())return;
    try{
      const current=acquire(),generation=epoch,started=now();
      const emit=()=>{
        if(!allowed()||generation!==epoch||context!==current||current.state!=='running'||now()-started>350)return;
        try{
          if(!master){master=current.createGain();master.gain.value=.55;master.connect(current.destination);}
          render(current,master);
        }catch{/* Optional feedback must not interrupt input or saving. */}
      };
      if(current.state==='running')emit();else void resume(current).then(emit,()=>{});
    }catch{/* Unsupported audio or an interrupted session stays silent until retry. */}
  }
  return {play,recover,invalidate(){epoch++;}};
}
