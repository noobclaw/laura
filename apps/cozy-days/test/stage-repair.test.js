import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { balanceStage,CAMPAIGN_EDITION,isNeighborhood } from '../src/campaign.js';
import { REPAIRED_STAGES } from '../src/stage-repair.js';
import { applyAmericanArt } from '../src/art.js';
import { Playthrough } from '../src/playthrough.js';
const raw=async n=>JSON.parse(await readFile(new URL(`../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url)));
const loadStage=async(n,{edition}={})=>applyAmericanArt(isNeighborhood(edition)?balanceStage(await raw(n),n,edition):await raw(n));
// Pinned to neighborhood-4 (Codex repair). neighborhood-5 tuning has its own tests in stage-tuning.test.js.
test('repair changes only selected stacking order and preserves every placement, request and rating',async()=>{
 for(let n=1;n<=160;n++){
  const p=await raw(n),before=balanceStage(p,n,'neighborhood-3'),after=balanceStage(p,n,'neighborhood-4');
  if(!REPAIRED_STAGES.includes(n))assert.deepEqual(after.stage,before.stage);
  else{assert.deepEqual(after.stage.shipments,before.stage.shipments);assert.deepEqual(after.stage.rating,before.stage.rating);assert.deepEqual(after.stage.specimens.map(JSON.stringify).sort(),before.stage.specimens.map(JSON.stringify).sort());}
 }
});
test('neighborhood-3 round resumes unchanged after content upgrade; restart selects the repaired edition',async()=>{
 const seed=await new Playthrough({loadStage,contentEdition:'neighborhood-3'}).initialize(),record=seed.inspect();record.player.frontier=160;
 const old=await new Playthrough({record,loadStage,contentEdition:'neighborhood-3'}).initialize();await old.start(21);
 const id=[...old.round.inspect().board].reverse().find(id=>!old.round.isObstructed(id));await old.move({kind:'collect',tokenId:id});
 const checkpoint=old.inspect(),model=old.round.save(),payload=old.payload.stage;
 const fresh=await new Playthrough({record:checkpoint,loadStage,contentEdition:'neighborhood-4'}).initialize();
 assert.equal(fresh.inspect().roundEdition,'neighborhood-3');assert.deepEqual(fresh.payload.stage,payload);assert.deepEqual(fresh.round.save(),model);
 const energy=fresh.powerStatus().amount;assert.equal(await fresh.start(21),'resumed');assert.equal(fresh.powerStatus().amount,energy);
 await fresh.start(21,{restart:true});assert.equal(fresh.inspect().roundEdition,'neighborhood-4');assert.notDeepEqual(fresh.payload.stage,payload);
});
