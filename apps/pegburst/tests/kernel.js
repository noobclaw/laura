import {runUndoStressTest,runTableBotSuite,runEconomy30DaySim} from '../src/core/bot.js'
import {step,orb} from '../src/core/physics.js'
import {newGame,apply,computeStateHash,pool,combos} from '../src/core/engine.js'
import {fresh,claim,useBooster,boosters,load,commit,repair,products,KEY,settle} from '../src/core/save.js'
import {utcSeed} from '../src/core/rng.js'

const boosterCounts=d=>boosters.map(k=>d[k]).join(',')
let checks=0
function check(ok,label){checks++;if(!ok)throw Error(label)}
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
  check(claim(d,'iap','token',now,products[3])&&!claim(d,'iap','token',now,products[3])&&d.rerolls===8,'duplicate iap')
  const repaired=repair({...d,schemaVersion:0,badges:-1,best:NaN})
  check(repaired.badges===0&&repaired.best===0&&repaired.schemaVersion===1,'repair')
  d.game=newGame('checkpoint')
  commit(localStorage,d);localStorage.setItem(KEY,'{')
  check(load(localStorage).game.seed==='checkpoint','backup')
  const review=fresh(now)
  review.last=now+day*4
  const win={phase:'won',total:100,table:1}
  check(settle(review,win,review.last)&&!settle(review,{...win,table:2},review.last),'review gate')
  const old=repair({contentVersion:'1.0.0',rerolls:1,game:newGame('legacy'),receipts:{'iap:old':products[1]}},now)
  check(old.contentVersion==='1.2.0'&&old.game.seed==='legacy'&&old.receipts['iap:old']===products[1],'migration')
  check(boosterCounts(old)==='3,2,1,1'&&repair({rerolls:24},now).rerolls===24,'starter balances')
  let shot=useBooster(old,old.game,'rerolls')
  check(old.rerolls===1&&shot.offers.some(k=>!old.game.offers.includes(k)),'reroll')
  shot=apply(apply(shot,{type:'PICK',kind:shot.offers[0]}).state,{type:'PLACE',i:7}).state
  for(let i=0;i<2;i++){
    shot=useBooster(old,shot,'guides')
    shot=useBooster(old,shot,'multiballs')
  }
  check(shot.guide.value>0&&shot.armed&&boosterCounts(old)==='2,1,0,1','no double charge')
  shot=apply(shot,{type:'DROP',x:shot.guide.x}).state
  check(!shot.armed&&!shot.guide&&shot.balls.length===3&&shot.balls.every(b=>b.value===2),'golden multiball')
  const revived=useBooster(old,{...shot,phase:'lost',balls:[],score:500,left:0},'rescues')
  check(revived.phase==='ready'&&revived.left===3&&revived.score===500&&!old.rescues,'rescue')
  check(boosterCounts(repair(old,now))==='2,1,0,0','no restock on reload')
  check(claim(old,'wonder','meteor',now)&&!claim(old,'wonder','meteor',now),'discovery')
  const awards=['13,12,4,4','3,2,1,1','3,2,1,1','13,7,1,1','3,2,9,5','38,22,4,4','103,62,11,11']
  for(const [i,p] of products.entries()){
    const balance=fresh(now)
    check(claim(balance,'iap','purchase',now,p)&&!claim(balance,'iap','purchase',now,p)&&boosterCounts(balance)===awards[i],p)
    check(claim(balance,'iap','other',now,p)===(i>=3),'product type '+p)
  }
  const tables=runTableBotSuite()
  check(tables.length===10&&tables.every(r=>r.roundsCleared===r.n*10&&r.synergyWinRate===1&&r.gap>=.30),'table balance '+JSON.stringify(tables))
  const economy=runEconomy30DaySim()
  check(economy.every(p=>p.criteria.every(Boolean)),'economy')
  const costs=economy[0].unitCosts
  check(costs.aimLine&&costs.goldLine&&costs.weightedMonotonic&&costs.megaLowest,'pack costs')
  return {checks,undo,tables,economy}
}
