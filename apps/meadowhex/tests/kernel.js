import {apply,inspect,placement,draw,newGame,computeStateHash,progress} from '../src/core/engine.js'
import {runUndoStressTest,runChapterBotSuite,runEconomy30DaySim,play} from '../src/core/bot.js'
import {mulberry32,dateSeed} from '../src/core/rng.js'
import {neighbor,opposite,rotate,distance,cluster} from '../src/core/hex.js'
import * as save from '../src/core/save.js'

function assert(ok,label){if(!ok)throw Error(label)}
function checkQuests(){
  for(const type of ['forest','wheat','village']){
    const land=(q,...indices)=>({q,r:0,edges:Array.from({length:6},(_,i)=>indices.includes(i)?type:'meadow')})
    const board={'0,0':land(0,0),'1,0':land(1,0,3),'2,0':land(2,0,3)}
    const task={id:'0,0',type,goal:4,kind:'exact',wonder:'windmill',bonus:5}
    const start={...newGame({chapter:4}),board,quests:[task],active:land(3,0,3).edges}
    const place=(s,q)=>apply(s,{type:'PLACE',q,r:0})
    const open=place({...start,quests:[{...task,kind:'open'}]},3)
    assert(open.state.tiles===start.tiles+4&&open.state.landmarks['0,0']==='windmill','open quest')
    const four=place(start,3).state
    assert(progress(four,task)===4&&four.quests.length===1&&four.tiles===start.tiles-1,'exact waits for seal')
    const cap={...four,active:land(4).edges}
    const preview=placement(cap.board,4,0,cap.active),done=place(cap,4)
    assert(preview.points===55&&done.state.score===cap.score+preview.points&&done.state.tiles===cap.tiles+5,'closure bonus + exact')
    assert(done.events.filter(e=>e.type==='CLUSTER_CLOSED'&&e.points===50&&e.bonus===1&&e.terrain===type).length===1&&
      done.events.some(e=>e.type==='QUEST_COMPLETE')&&!done.state.quests.length,'closure events')
    assert(computeStateHash(apply(done.state,{type:'UNDO'}).state)===computeStateHash(cap),'undo closure')
    const over=place({...four,active:land(4,0,3).edges,goal:four.score+15},4)
    assert(over.events.some(e=>e.type==='QUEST_EXPIRED')&&over.state.status==='won'&&
      over.state.tiles===four.tiles-1&&!over.state.quests.length,'overfill does not block win')
  }
}

function checkDeckMigration(){
  const first=newGame({chapter:2}),s=apply(first,{type:'PLACE',q:0,r:3}).state
  assert(s.active===first.next&&s.next===first.next2&&s.next2.join()===draw(s,3).join(),'two upcoming')
  const legacy=JSON.parse(JSON.stringify(s))
  for(const frame of [legacy,...legacy.history]){
    delete frame.next2
    delete frame.starter
    for(const q of frame.quests)delete q.kind
  }
  const d=save.repair({contentVersion:'1.0.0',chapter:2,games:{chapter:legacy},full:true,receipts:{test:true}})
  const restored=d.games.chapter,undo=apply(restored,{type:'UNDO'}).state
  assert(d.contentVersion==='1.1.0'&&d.guideDone&&d.full&&d.receipts.test&&restored.score===s.score&&
    restored.next2.join()===s.next2.join()&&undo.next2.join()===first.next2.join()&&
    undo.quests[0].kind==='open'&&undo.index===0,'legacy save and undo frames')
}

export function run(){
  checkQuests()
  checkDeckMigration()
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
    assert(d.schemaVersion===1&&d.contentVersion==='1.1.0'&&d.chapter===1&&!d.games.chapter&&d.redraws===0&&d.stars===0,'repair')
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
