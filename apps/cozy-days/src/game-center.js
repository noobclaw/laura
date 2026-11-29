export const GAME_CENTER_BOARD='com.laura.cozydays.totalstars';
export function starScore(ratings){
  const values=Object.entries(ratings);
  if(values.some(([level,value])=>!/^\d+$/.test(level)||+level<1||+level>160||!Number.isInteger(value)||value<0||value>3))throw new RangeError('Invalid star score');
  return values.reduce((sum,[,value])=>sum+value,0);
}
export function createGameCenterBridge(host=globalThis){
  let serial=0;
  return {available:()=>typeof host.CozyGameCenter?.postMessage==='function',
    open(score){
      if(!Number.isInteger(score)||score<0||score>480)return Promise.reject(Error('invalidScore'));
      if(typeof host.CozyGameCenter?.postMessage!=='function')return Promise.reject(Error('unavailable'));
      const id=String(++serial);
      return new Promise((resolve,reject)=>{
        const done=event=>{if(event.detail?.id!==id)return;cleanup();event.detail.ok?resolve():reject(Error(event.detail.code??'unavailable'));};
        const timer=host.setTimeout(()=>{cleanup();reject(Error('timeout'));},90000);
        function cleanup(){host.clearTimeout(timer);host.removeEventListener('cozy-game-center-result',done);}
        host.addEventListener('cozy-game-center-result',done);
        try{host.CozyGameCenter.postMessage(JSON.stringify({id,action:'open',score}));}catch(error){cleanup();reject(error);}
      });
    }};
}
