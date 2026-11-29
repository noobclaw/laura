// Pinned to neighborhood-4 (Codex repair) since neighborhood-5 became the campaign edition (Claude, 2026-11-28).
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';
import { REPAIRED_STAGES } from '../../src/stage-repair.js';
import { applyAmericanArt } from '../../src/art.js';
import { SortingSession } from '../../src/session.js';
const root=new URL('../evidence/repair-verification/',import.meta.url);await mkdir(root,{recursive:true});
const summary=[];
const hash=p=>createHash('sha256').update(JSON.stringify(p)).digest('hex');
for(let n=1;n<=160;n++){
 const raw=JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url)));
 const previous=balanceStage(raw,n,'neighborhood-3'),current=balanceStage(raw,n,'neighborhood-4'),changed=REPAIRED_STAGES.includes(n);
 if(!changed)assert.deepEqual(current.stage,previous.stage,`unchanged stage ${n}`);
 else {
  assert.deepEqual(current.stage.shipments,previous.stage.shipments);assert.deepEqual(current.stage.rating,previous.stage.rating);
  assert.deepEqual(current.stage.specimens.map(JSON.stringify).sort(),previous.stage.specimens.map(JSON.stringify).sort());
 }
 const payload=applyAmericanArt(current),game=new SortingSession(payload.stage,payload.forms);
 let solution=null,method='previous solution';
 if(changed||n<=20){
  method='real-kernel requested-item route';solution=[];
  while(game.inspect().phase==='live'){
   const state=game.inspect();const id=[...state.board].reverse().find(id=>state.bays.some(b=>b.available&&b.group===game.tokenInfo(id).group)&&!game.isObstructed(id));
   assert.notEqual(id,undefined,`Stage ${n}: no requested object reachable`);
   game.dispatch({kind:'collect',tokenId:id});solution.push(id);
  }
 }else{
  for(const dir of ['solver2','solver2-beam','repair-search']){
   try{const saved=JSON.parse(await readFile(new URL(`../evidence/${dir}/stage-${String(n).padStart(3,'0')}.json`,import.meta.url)));if(saved.result==='solved'){solution=saved.solution;break;}}catch{}
  }
  if(solution)for(const id of solution){assert.equal(game.isObstructed(id),false,`stage ${n}, token ${id}`);game.dispatch({kind:'collect',tokenId:id});}
 }
 if(solution){assert.equal(game.inspect().phase,'done',`replay stage ${n}`);await writeFile(new URL(`stage-${String(n).padStart(3,'0')}.json`,root),JSON.stringify({n,edition:'neighborhood-4',changed,method,stageHash:hash(payload.stage),formsHash:hash(payload.forms),solution,phase:'done',tools:0}));}
 summary.push({n,changed,result:solution?'replayed':'unknown',items:current.stage.specimens.length,orders:current.stage.shipments.length});
}
await writeFile(new URL('summary.json',root),JSON.stringify({edition:'neighborhood-4',changed:REPAIRED_STAGES.length,replayed:summary.filter(x=>x.result==='replayed').length,stages:summary},null,2));console.log(JSON.stringify({changed:REPAIRED_STAGES.length,replayed:summary.filter(x=>x.result==='replayed').length,unknown:summary.filter(x=>x.result==='unknown').map(x=>x.n)}));
