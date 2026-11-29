import test from 'node:test';
import assert from 'node:assert/strict';
import {starScore,createGameCenterBridge} from '../src/game-center.js';
test('score uses best saved stars and refuses malformed entries',()=>{
 assert.equal(starScore({1:3,2:2,160:1}),6);
 for(const ratings of [{0:3},{161:3},{1:4},{1:-1},{1:1.5},{abc:3}])assert.throws(()=>starScore(ratings));
});
test('web preview never submits or fabricates a leaderboard',async()=>{
 const bridge=createGameCenterBridge({});assert.equal(bridge.available(),false);
 await assert.rejects(bridge.open(6),/unavailable/);
});
test('native score submission correlates replies and cleans up',async()=>{
 const target=new EventTarget();let sent,cleared=0;
 const host={CozyGameCenter:{postMessage:value=>sent=JSON.parse(value)},setTimeout:()=>123,clearTimeout:()=>cleared++,addEventListener:target.addEventListener.bind(target),removeEventListener:target.removeEventListener.bind(target)};
 const bridge=createGameCenterBridge(host);const result=bridge.open(6);
 assert.equal(sent.score,6);assert.equal(sent.action,'open');
 target.dispatchEvent(new CustomEvent('cozy-game-center-result',{detail:{id:'wrong',ok:true}}));assert.equal(cleared,0);
 target.dispatchEvent(new CustomEvent('cozy-game-center-result',{detail:{id:sent.id,ok:true}}));await result;assert.equal(cleared,1);
 await assert.rejects(bridge.open(481),/invalidScore/);
});
