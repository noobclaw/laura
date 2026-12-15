import {terrain,wonders,newGame,apply,draw,bestMove,computeStateHash,chapters} from './engine.js'
export const products=["starter_pack","full_unlock","biome_sakura","hint_pack_s","wild_pack","hint_pack_m","hint_pack_l"]
export const prefix='com.laura.meadowhex.'
const validCount=n=>Number.isSafeInteger(n)&&n>=0
const count=n=>validCount(n)?n:0
const edges=a=>Array.isArray(a)&&a.length===6&&(a.every(x=>terrain.includes(x))||a.every(x=>x==='wild'))
const object=o=>o&&typeof o==='object'&&!Array.isArray(o)
function frame(g){
  return object(g)&&['chapter','daily','zen'].includes(g.mode)&&validCount(g.chapter)&&
    g.chapter>=1&&g.chapter<=chapters.length&&validCount(g.biome)&&g.biome<=4&&
    ['score','tiles','index','matches','miracles','goal','seed'].every(k=>validCount(g[k]))&&
    edges(g.active)&&edges(g.next)&&Array.isArray(g.quests)&&object(g.landmarks)&&
    g.quests.every(q=>q&&terrain.includes(q.type)&&validCount(q.goal)&&wonders.includes(q.wonder))&&
    ['playing','lost','won'].includes(g.status)&&(g.tiles>0||g.status!=='playing')
}
function boardOK(g){
  if(!frame(g)||!object(g.board)||!Object.keys(g.board).length||
      !Array.isArray(g.history)||!g.history.every(frame)) return false
  try{
    const base=newGame(g)
    // Keep an in-flight Build 6 target and deck until this board ends.
    const oldLevel=g.mode==='daily'?3+g.seed%38:g.mode==='zen'?40:g.chapter
    const i=oldLevel-1
    const oldGoal=[180,300,470][i]??(12+Math.floor(i/4)+i%4)*(18+Math.floor(i/10))+130
    const legacy=oldLevel<=40&&g.level===oldLevel&&g.goal===oldGoal
    return g.seed===base.seed&&(legacy||base.level===g.level&&base.goal===g.goal)&&chapters[g.level-1].focus===g.focus&&
      Object.entries(g.board).every(([k,t])=>t&&k===t.q+','+t.r&&Number.isSafeInteger(t.q)&&Number.isSafeInteger(t.r)&&edges(t.edges))&&
      g.quests.every(q=>g.board[q.id])&&Object.keys(g.landmarks).every(k=>g.board[k]&&wonders.includes(g.landmarks[k]))
  }catch{return false}
}
// The old deck had no scripted opener. Keep the visible hand and every undo
// frame, deriving only the new second preview from each frame's original seed.
function migrateFrame(frame){
  const next2=edges(frame.next2)?frame.next2:draw(frame,frame.index+2)
  const quests=frame.quests.map(q=>({...q,kind:q.kind==='exact'?'exact':'open'}))
  return {...frame,next2,quests}
}
export function repair(raw={}){
  let d=raw
  try{if(typeof d==='string') d=JSON.parse(d)}catch{d={}}
  if(!object(d)) d={}
  const receipts=Object.fromEntries(Object.entries(object(d.receipts)?d.receipts:{}).filter(([,v])=>v===true))
  const settings={sound:true,music:true,haptics:true,motion:false,flash:false}
  for(const k in settings) if(typeof d.settings?.[k]==='boolean') settings[k]=d.settings[k]
  const games={}
  for(const mode of ['chapter','daily','zen']){
    const g=d.games?.[mode]
    if(g?.mode===mode&&boardOK(g))games[mode]={...migrateFrame(g),history:g.history.map(migrateFrame)}
  }
  return {schemaVersion:1,contentVersion:'1.3.0',settings,games,receipts,
    guideDone:d.guideDone===true||(!Object.hasOwn(d,'guideDone')&&(d.chapter>1||!!games.chapter)),
    lang:typeof d.lang==='string'?d.lang:'',chapter:Math.min(chapters.length,count(d.chapter)||1),
    last:count(d.last)<=8640000000000000?count(d.last):0,installed:count(d.installed),reviewed:count(d.reviewed),
    hints:Object.hasOwn(d,'hints')?count(d.hints):3,stamps:count(d.stamps),stars:count(d.stars),
    redraws:Object.hasOwn(d,'redraws')?count(d.redraws):2,
    wilds:Object.hasOwn(d,'wilds')?count(d.wilds):1,rescues:Object.hasOwn(d,'rescues')?count(d.rescues):1,
    full:d.full===true,sakura:d.sakura===true,skin:d.skin===true&&(d.full===true||d.sakura===true)}
}
const slot='meadowhex.v1'
export function readSave(storage){
  for(const k of [slot,slot+'.bak']){
    try{
      const raw=storage.getItem(k), o=JSON.parse(raw)
      if(object(o)&&(!o.schemaVersion||o.schemaVersion===1)) return repair(o)
    }catch{}
  }
  return repair()
}
export function commit(storage,d){
  const raw=JSON.stringify(d)
  // Each setItem is atomic. Keep the last committed ledger even if one copy tears.
  storage.setItem(slot,raw)
  try{storage.setItem(slot+'.bak',raw)}catch{}
}
export const dayOf=ms=>new Date(ms).toISOString().slice(0,10)
const DAY=86400000
// A trusted platform timestamp can also validate a long offline gap.
export function clock(d,now,expected){
  if(!validCount(now)||now<d.last-3000||now>8640000000000000||
    (expected!=null?Math.abs(now-expected)>120000:d.last&&now-d.last>DAY*2)) return null
  d.last=Math.max(now,d.last)
  d.installed ||= d.last
  return dayOf(d.last)
}
export function claim(d,id,grant){
  if(!id||Object.hasOwn(d.receipts,id)) return false
  grant(d)
  d.receipts[id]=true
  return true
}
export const packs={
  starter_pack:{wilds:3,hints:10,redraws:10,rescues:3},
  hint_pack_s:{hints:10,redraws:5},
  wild_pack:{wilds:8,rescues:4},
  hint_pack_m:{hints:35,redraws:20,wilds:3,rescues:3},
  hint_pack_l:{hints:100,redraws:60,wilds:10,rescues:10}
}
export function owned(d,sku){
  return sku==='starter_pack'?!!d.receipts['owned:starter_pack']:
    sku==='full_unlock'?d.full:sku==='biome_sakura'&&d.sakura
}
function award(d,items){
  for(const [k,n] of Object.entries(items))d[k]+=n
}
export function spend(d,game,type){
  const key={WILD:'wilds',REDRAW:'redraws',RESCUE:'rescues'}[type]
  if(!key||!d[key])return game
  const next=apply(game,{type}).state
  if(next!==game)d[key]--
  return next
}
// Keep paid indices on the board, outside undo frames. Recompute on a changed
// branch, but never charge for another look at the same draw.
export function reveal(d,game,practice=false){
  const paid=game.hinted?.[game.index]
  if(!practice&&!paid&&!d.hints)return null
  const hash=computeStateHash([game.board,game.active[0]==='wild'])
  if(paid?.hash===hash&&edges(paid.active)&&Number.isInteger(paid.q)&&Number.isInteger(paid.r)){
    return {state:{...game,active:paid.active},q:paid.q,r:paid.r}
  }
  const move=bestMove(game)
  if(!move)return null
  if(!practice&&!paid)d.hints--
  let state=game
  for(let i=0;i<move.turns;i++)state=apply(state,{type:'ROTATE'}).state
  const spot={hash,q:move.q,r:move.r,active:state.active}
  state={...state,hinted:{...game.hinted,[game.index]:spot}}
  return {state,q:move.q,r:move.r}
}
export function checkIn(d,day){
  if(!day||day!==dayOf(d.last)) return false
  return claim(d,'stamp:'+day,p=>{
    const n=p.stamps++%7
    // The first stamp is included in the starting inventory.
    if(p.stamps>1)award(p,{hints:[1,1,1,2,1,1,2][n],redraws:[1,1,2,1,2,2,3][n],
      wilds:n===2||n===6?1:0,rescues:n===4||n===6?1:0})
  })
}
export function adCount(d,day){
  return Object.keys(d.receipts).filter(k=>k.startsWith('ad:'+day+':')).length
}
export function adReward(d,day,id,complete){
  if(complete!==true||!day||day!==dayOf(d.last)||d.full||!id||adCount(d,day)>=6) return false
  return claim(d,'ad:'+day+':'+id,()=>{})
}
export function videoReward(d,key,day,id,complete){
  if(!['hints','redraws','wilds','rescues'].includes(key)||!adReward(d,day,id,complete))return false
  d[key]+=key==='rescues'?1:2
  return true
}
export function grantPurchase(d,sku,transaction){
  if(!products.includes(sku)||!transaction||owned(d,sku))return false
  return claim(d,'iap:'+transaction,p=>{
    if(sku==='full_unlock')p.full=true
    else if(sku==='biome_sakura')p.sakura=true
    else{
      if(sku==='starter_pack')p.receipts['owned:starter_pack']=true
      award(p,packs[sku])
    }
  })
}
export function collect(d,s){
  for(const w of Object.values(s.landmarks)) claim(d,'atlas:'+w,p=>award(p,{hints:1,redraws:2,wilds:1,rescues:1}))
  if(s.miracles) claim(d,'atlas:gold',p=>award(p,{hints:1,redraws:1,wilds:1,rescues:1}))
  if(s.status==='playing') return
  const won=s.status==='won'
  claim(d,s.status+':'+s.mode+':'+(s.day||s.chapter),p=>p.stars+=won?3:1)
  if(won&&s.mode==='chapter'){
    d.chapter=Math.max(d.chapter,Math.min(chapters.length,s.chapter+1))
    if(s.chapter%5===0) claim(d,'milestone:'+s.chapter,p=>award(p,{hints:3,redraws:5,wilds:2,rescues:2}))
  }
}
