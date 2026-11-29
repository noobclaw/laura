import test from 'node:test';
import assert from 'node:assert/strict';
import {streakProfile,VICTORY_PARTICLES,neighborNoteKey} from '../src/feedback-profile.js';
import {translator} from '../examples/strings.js';
test('streak tiers increase visible size, musical pitch and particles at 3/5/8',()=>{
 const tiers=[3,5,8].map(streakProfile);
 assert.deepEqual(tiers.map(x=>x.tier),[1,2,3]);
 for(const key of ['fontSize','scale','pitch','particles'])assert.ok(tiers[0][key]<tiers[1][key]&&tiers[1][key]<tiers[2][key],key);
 assert.ok(VICTORY_PARTICLES>=20&&VICTORY_PARTICLES<=40);
});
test('neighbor notes and feedback settings are translated in all supported locales',()=>{
 for(const locale of ['zh-CN','zh-TW','en']){
  const t=translator(locale);
  for(const key of ['neighborFrom','neighborRetry','victoryPraise','trayFullHelp','haptics','reduceFlash',...Array.from({length:160},(_,i)=>neighborNoteKey(i+1))]){
   assert.notEqual(t(key),key);assert.ok(t(key).length>0);
  }
  for(const n of [3,5,8])assert.ok(t(`streakPraise${n}`,{n}).includes(String(n)));
 }
});
