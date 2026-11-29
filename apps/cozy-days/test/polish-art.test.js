import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {createHash} from 'node:crypto';
import manifest from '../presentation/american-v1/manifest.json' with {type:'json'};
import {applyAmericanArt} from '../src/art.js';
import {balanceStage,CAMPAIGN_EDITION} from '../src/campaign.js';
import {SortingSession} from '../src/session.js';
const load=async n=>JSON.parse(await readFile(new URL(`../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url)));
test('HD family uses individually generated native detail, actual alpha and matching geometry',async()=>{
 const rows=JSON.parse(await readFile(new URL('../presentation/american-v1/polish-20261129/technical-report.json',import.meta.url)));
 assert.equal(rows.length,17);
 for(const row of rows){
  const asset=manifest.items[row.key];
  assert.equal(Math.max(...asset.pixels),768);assert.ok(Math.max(...row.native)>1000);
  assert.deepEqual(row.alpha,[0,255]);assert.equal(Buffer.from(asset.grid.bits,'base64').length,288);
  assert.equal(createHash('sha256').update(await readFile(new URL(`../${asset.path}`,import.meta.url))).digest('hex'),asset.sha256);
 }
 for(const n of [1,8]){
  const p=applyAmericanArt(balanceStage(await load(n),n));
  assert.ok(Object.values(p.scene.sprites).every(path=>path.includes('/polish-20261129/')),`stage ${n} HD coverage`);
 }
});
test('neighborhood-5: all 160 stages clear with refreshed alpha geometry without changing stage configuration',async()=>{
 const overrides=JSON.parse(await readFile(new URL('../qa/evidence/polish-20261129/solutions.json',import.meta.url)));
 for(let n=1;n<=160;n++){
  const base=balanceStage(await load(n),n,'neighborhood-5'),p=applyAmericanArt(base);
  assert.deepEqual(p.stage,base.stage);
  const r=new SortingSession(p.stage,p.forms,{});
  let path=overrides[n]?.path;
  if(!path&&n>20)path=JSON.parse(await readFile(new URL(`../qa/evidence/tuning/stage-${String(n).padStart(3,'0')}.json`,import.meta.url))).solution;
  if(path)for(const tokenId of path)r.dispatch({kind:'collect',tokenId});
  else while(r.inspect().phase==='live'){
   const s=r.inspect(),id=[...s.board].reverse().find(t=>s.bays.some(b=>b.available&&b.group===r.tokenInfo(t).group&&b.filled<b.required)&&!r.isObstructed(t));
   assert.notEqual(id,undefined,`stage ${n}`);r.dispatch({kind:'collect',tokenId:id});
  }
  assert.equal(r.inspect().phase,'done',`stage ${n}`);
 }
});
