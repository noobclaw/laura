import {apply,inspect,newGame,computeStateHash,progress} from '../src/core/engine.js'
import {runUndoStressTest,runChapterBotSuite,runEconomy30DaySim,play} from '../src/core/bot.js'
import {mulberry32,dateSeed} from '../src/core/rng.js'
import {neighbor,opposite,rotate,distance,cluster} from '../src/core/hex.js'
import * as save from '../src/core/save.js'

function assert(ok,label){if(!ok)throw Error(label)}
export function run(){
  const s=newGame({chapter:3})
  const before=computeStateHash(s)
  for(let i=0;i<6;i++)assert(neighbor(...neighbor(2,4,i),opposite(i)).join()==='2,4','neighbors')
  assert(distance(-1,4,0,0)===4&&rotate([0,1,2,3,4,5]).join()==='5,0,1,2,3,4','geometry')
  const result=apply(s,{type:'PLACE',q:0,r:0})
  assert(result.state.score===185&&result.state.tiles===s.tiles+2&&result.state.miracles===1&&
    result.events.some(e=>e.type==='GOLDEN_MIRACLE'&&e.points===120&&e.bonus===3),'miracle')
  assert(before===computeStateHash(s)&&computeStateHash(apply(result.state,{type:'RESET'}).state)===before,'immutable')
  assert(!inspect(s.board,2,-2,s.active).valid&&!inspect(s.board,-3,1,s.active).valid,'route ends')
  assert(!inspect(s.board,9,9,s.active).valid&&!inspect(s.board,1,0,s.active).valid,'placement')
  assert(cluster(s.board,'0,-1','forest').length>=2,'cluster')
  const wheat=play({chapter:2},mulberry32(44))
  assert(wheat.status==='won'&&Object.values(wheat.landmarks).includes('windmill'),'quest')
  const daily=day=>computeStateHash(newGame({day,mode:'daily'}))
  assert(daily('2026-02-01')===daily('2026-02-01')&&daily('2026-02-01')!==daily('2026-02-02'),'daily')
  let invalid=false
  try{dateSeed('2025-02-29')}catch{invalid=true}
  assert(invalid,'calendar')
  for(const corrupt of ['{"games":',{},null,{stars:-99,redraws:NaN,chapter:-2,games:{chapter:{...s,score:-1,tiles:NaN}}}]){
    const d=save.repair(corrupt)
    assert(d.schemaVersion===1&&d.contentVersion==='1.0.0'&&d.chapter===1&&!d.games.chapter&&d.redraws===0&&d.stars===0,'repair')
  }
  const d=save.repair(),now=Date.UTC(2026,0,10),day=save.clock(d,now)
  assert(save.checkIn(d,day)&&!save.checkIn(d,day)&&!save.clock(d,now-86400000)&&!save.clock(d,now+8*86400000)&&
    !save.clock(d,now+86400000,now)&&d.last===now,'time')
  for(let i=1;i<=7;i++)save.checkIn(d,save.clock(d,now+i*86400000))
  assert(d.stamps===8&&d.redraws===13,'checkin')
  for(const sku of save.products)assert(save.grantPurchase(d,sku,sku)&&!save.grantPurchase(d,sku,sku),'iap')
  assert(d.full&&d.sakura&&d.redraws===53,'grants')
  const fifth=play({chapter:5},mulberry32(9))
  save.collect(d,wheat);save.collect(d,fifth)
  const earned=d.redraws
  save.collect(d,wheat);save.collect(d,fifth)
  assert(d.receipts['milestone:5']&&d.receipts['atlas:windmill']&&earned===d.redraws,'receipts')
  const storage={setItem(k,v){this[k]=v},getItem(k){return this[k]}}
  d.games.chapter=wheat
  save.commit(storage,d)
  storage['meadowhex.v1']='{"'
  assert(computeStateHash(save.readSave(storage).games.chapter)===computeStateHash(wheat),'backup')
  const undo=runUndoStressTest(1000)
  const chapters=runChapterBotSuite(),economy=runEconomy30DaySim()
  return {undo,chapters,economy}
}
