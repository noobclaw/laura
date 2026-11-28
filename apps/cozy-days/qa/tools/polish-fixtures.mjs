// Deterministic QA setup only. No game rules or level data are changed.
import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {Playthrough} from '../../src/playthrough.js';
import {PlayerJournal} from '../../src/progress.js';
import {balanceStage,CAMPAIGN_EDITION} from '../../src/campaign.js';
import {applyAmericanArt} from '../../src/art.js';
const root=new URL('../../',import.meta.url);
const load=async n=>applyAmericanArt(balanceStage(JSON.parse(await readFile(new URL(`data/stage-${String(n).padStart(3,'0')}.json`,root))),n));
await mkdir(new URL('verification/fixtures/',root),{recursive:true});
for(const n of [1,2,3,4,5,6,21]){
 const player=new PlayerJournal().inspect();player.frontier=n;player.cursor=n;
 const game=await new Playthrough({record:{schema:1,zone:'UTC',player,tries:{},album:null,result:null},loadStage:load,contentEdition:CAMPAIGN_EDITION}).initialize();
 await game.start(n);
 await writeFile(new URL(`verification/fixtures/stage-${n}.json`,root),JSON.stringify(game.inspect()));
 if(![1,21].includes(n))continue;
 const keys=[];
 const route=n===21?JSON.parse(await readFile(new URL('qa/evidence/repair-verification/stage-021.json',root))).solution:null;
 while(game.round.inspect().phase==='live'){
  const s=game.round.inspect(),need=new Set(s.bays.filter(b=>b.available&&b.group!==-1&&b.filled<b.required).map(b=>b.group));
  const choices=s.board.filter(id=>!game.round.isObstructed(id));
  const id=route?route[keys.length]:choices.find(id=>need.has(game.round.tokenInfo(id).group));
  if(id===undefined)throw new Error('No requested exposed object');
  if(route?keys.length===route.length-1:s.board.length===1)await writeFile(new URL(`verification/fixtures/${n===1?'near-win':'near-win-21'}.json`,root),JSON.stringify(game.inspect()));
  keys.push({arrows:choices.indexOf(id)+1,token:id,remaining:s.board.length});
  await game.move({kind:'collect',tokenId:id});
 }
 await writeFile(new URL(`verification/fixtures/${n===1?'key-route':'key-route-21'}.json`,root),JSON.stringify(keys));
}
console.log('QA fixtures: six unmodified opening stages, one near-win checkpoint, real-rule keyboard route.');
