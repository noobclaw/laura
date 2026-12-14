import {runUndoStressTest,runTableBotSuite,runEconomy30DaySim} from '../src/core/bot.js'
import {step,orb} from '../src/core/physics.js'
import {newGame,apply,computeStateHash,pool,combos} from '../src/core/engine.js'
import {fresh,claim,load,commit,repair,products,KEY,settle} from '../src/core/save.js'
import {utcSeed} from '../src/core/rng.js'

function check(ok,label){if(!ok)throw Error(label)}
export function verify(){
  const undo=runUndoStressTest(1000)
  check(undo.matches===1000,'undo hash')
  for(const [pair,kind] of Object.entries(combos)){
    const s=newGame('trial')
    const [a,b]=pair.split('+')
    s.pegs[2].kind=a
    s.offers[0]=b
    const p=apply(s,{type:'PICK',kind:b}).state
    const result=apply(p,{type:'PLACE',i:7})
    check(result.events.some(e=>e.type==='EVOLUTION'&&e.kind===kind&&e.tier==='large'),kind)
    const g=apply(result.state,{type:'DROP',x:154}).state
    const hash=computeStateHash(g)
    const fast=apply(g,{type:'SKIP'}).state
    let slow=g
    while(slow.phase==='flight')slow=apply(slow,{type:'STEP',count:4}).state
    check(computeStateHash(slow)===computeStateHash(fast)&&hash===computeStateHash(g),'fixed step and purity')
  }
  const r=step(orb(180,0,567,180),[],180,600)
  check(r.rescue&&r.ball.vy<0&&!step({...r.ball,y:567,vy:180},[],180,600).rescue,'one rescue')
  const g=newGame('overflow'),events=[]
  pool(g,Array.from({length:60},()=>orb(180)),events)
  check(g.balls.length===48&&events[0].type==='PULSE'&&g.total>0,'pool')
  const now=Date.UTC(2026,1,1),day=86400000,d=fresh(now)
  check(utcSeed(now)==='2026-02-01','UTC')
  check(claim(d,'daily','',now)&&!claim(d,'daily','',now),'daily')
  check(!claim(d,'daily','',now-day)&&!claim(d,'daily','',now+day*300),'clock jump')
  check(claim(d,'milestone','a',now)&&!claim(d,'milestone','a',now),'milestone')
  check(claim(d,'iap','token',now,products[2])&&!claim(d,'iap','token',now,products[2])&&d.rerolls===6,'duplicate iap')
  const repaired=repair({...d,schemaVersion:0,badges:-1,best:NaN})
  check(repaired.badges===0&&repaired.best===0&&repaired.schemaVersion===1,'repair')
  d.game=newGame('checkpoint')
  commit(localStorage,d);localStorage.setItem(KEY,'{')
  check(load(localStorage).game.seed==='checkpoint','backup')
  const review=fresh(now)
  review.last=now+day*4
  const win={phase:'won',total:100,table:1}
  check(settle(review,win,review.last)&&!settle(review,{...win,table:2},review.last),'review gate')
  const tables=runTableBotSuite()
  check(tables.every(r=>r.synergyWinRate>=.45&&r.gap>=.35),'table balance '+JSON.stringify(tables))
  const economy=runEconomy30DaySim()
  check(economy.every(p=>p.criteria.every(Boolean)),'economy')
  return {undo,tables,economy}
}
