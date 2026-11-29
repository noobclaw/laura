import {readFile,writeFile} from 'node:fs/promises';import {Playthrough} from '../../src/playthrough.js';import {applyAmericanArt} from '../../src/art.js';import {balanceStage,CAMPAIGN_EDITION} from '../../src/campaign.js';
const base=JSON.parse(await readFile(new URL('../evidence/polish-20261129/scene-fixtures.json',import.meta.url)))['1'];
const loadStage=async(n,{edition}={})=>applyAmericanArt(balanceStage(JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url))),n,edition));
const fixtures={};
for(const n of [1,5,21,30,60,100,160]){
 const record=structuredClone(base);record.player.attempt=null;record.player.frontier=n===1?1:160;record.player.power=5;record.player.powerAt=Date.now();record.result=null;
 let save;const game=await new Playthrough({record,contentEdition:CAMPAIGN_EDITION,loadStage,persist:async s=>{save=structuredClone(s);}}).initialize();await game.start(n);await game.save();fixtures['Stage '+n]=structuredClone(save);
 if(n!==21)continue;
 for(let k=0;k<300&&game.round.inspect().phase==='live';k++){
  const state=game.round.inspect(),id=[...state.board].reverse().find(t=>!game.round.isObstructed(t)&&!state.bays.some(b=>b.available&&b.group===game.round.tokenInfo(t).group&&b.filled<b.required));
  if(id===undefined)break;
  await game.move({kind:'collect',tokenId:id});await game.save();
  const free=game.round.inspect().tray.filter(c=>c.available&&c.tokenId===null).length;
  if(free===1)fixtures['Last slot']=structuredClone(save);
  if(game.round.inspect().phase==='lost')fixtures['Lost']=structuredClone(save);
 }
}
fixtures['Fresh home']=structuredClone(fixtures['Stage 1']);fixtures['Fresh home'].player.attempt=null;
// Engine-produced first-clear reward, without changing a real player's save.
{
 const record=structuredClone(base);record.player.attempt=null;record.player.frontier=160;record.player.power=5;record.player.powerAt=Date.now();record.result=null;delete record.player.ratings['10'];
 let save;const game=await new Playthrough({record,contentEdition:CAMPAIGN_EDITION,loadStage,persist:async s=>{save=structuredClone(s);}}).initialize();await game.start(10);
 for(let step=0;step<300&&game.round.inspect().phase==='live';step++){
  const state=game.round.inspect();const id=[...state.board].reverse().find(t=>!game.round.isObstructed(t)&&state.bays.some(b=>b.available&&b.group===game.round.tokenInfo(t).group&&b.filled<b.required));
  if(id===undefined)throw Error('Stage 10 reward fixture cannot clear');
  if(state.board.length===1){await game.save();fixtures['Reward finish']=structuredClone(save);}
  await game.move({kind:'collect',tokenId:id});
 }
 await game.save();if(!save.result?.gift)throw Error('Missing actual stage gift');fixtures['Reward result']=structuredClone(save);
}
await writeFile(new URL('../evidence/ux-20261129/fixtures.json',import.meta.url),JSON.stringify(fixtures));console.log(Object.keys(fixtures));
