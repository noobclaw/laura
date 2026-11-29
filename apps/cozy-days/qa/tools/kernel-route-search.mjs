// Bounded search using the real session state transitions, without a rule mirror or forced-move pruning.
import { readFile,writeFile,mkdir } from 'node:fs/promises';
import { balanceStage } from '../../src/campaign.js';
import { applyAmericanArt } from '../../src/art.js';
import { SortingSession } from '../../src/session.js';
const list=JSON.parse(await readFile(new URL('../evidence/repair-verification/summary.json',import.meta.url))).stages.filter(x=>x.result==='unknown').map(x=>x.n);
const out=new URL('../evidence/kernel-search/',import.meta.url);await mkdir(out,{recursive:true});
for(const n of list){
 const raw=JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url))),p=applyAmericanArt(balanceStage(raw,n,'neighborhood-3'));
 const game=new SortingSession(p.stage,p.forms),stack=[{save:game.save(),path:[]}],seen=new Set();let nodes=0,solution=null;
 const start=performance.now();
 while(stack.length&&performance.now()-start<1500){
  const state=stack.pop(),real=SortingSession.resume(p.stage,p.forms,state.save),s=real.inspect();
  if(s.phase==='done'){solution=state.path;break;}if(s.phase!=='live')continue;
  const key=JSON.stringify(state.save.model);if(seen.has(key))continue;seen.add(key);nodes++;
  const moves=s.board.filter(id=>!real.isObstructed(id));moves.sort((a,b)=>Number(s.bays.some(x=>x.available&&x.group===real.tokenInfo(a).group))-Number(s.bays.some(x=>x.available&&x.group===real.tokenInfo(b).group)));
  for(const id of moves){if(performance.now()-start>=1500)break;const child=SortingSession.resume(p.stage,p.forms,state.save);child.dispatch({kind:'collect',tokenId:id});if(child.inspect().phase!=='lost')stack.push({save:child.save(),path:[...state.path,id]});}
 }
 const report={n,edition:'neighborhood-3',method:'real-kernel bounded dfs, no move pruning',nodes,ms:Math.round(performance.now()-start),result:solution?'solved':'unknown',...(solution?{solution}:{})};
 await writeFile(new URL(`stage-${String(n).padStart(3,'0')}.json`,out),JSON.stringify(report));console.log(JSON.stringify({...report,solution:solution?.length}));
}
