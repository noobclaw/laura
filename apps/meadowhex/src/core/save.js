import {terrain,wonders,newGame,apply,draw} from './engine.js'
export const products=['full_unlock','biome_sakura','hint_pack_s','hint_pack_l']
export const prefix='com.laura.meadowhex.'
const validCount=n=>Number.isSafeInteger(n)&&n>=0
const count=n=>validCount(n)?n:0
const edges=a=>Array.isArray(a)&&a.length===6&&a.every(x=>terrain.includes(x))
const object=o=>o&&typeof o==='object'&&!Array.isArray(o)
function frame(g){
  return object(g)&&['chapter','daily','zen'].includes(g.mode)&&validCount(g.chapter)&&
    g.chapter>=1&&g.chapter<=40&&validCount(g.biome)&&g.biome<=4&&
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
    return g.seed===base.seed&&base.level===g.level&&base.goal===g.goal&&base.focus===g.focus&&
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
  return {schemaVersion:1,contentVersion:'1.1.0',settings,games,receipts,
    guideDone:d.guideDone===true||(!Object.hasOwn(d,'guideDone')&&(d.chapter>1||!!games.chapter)),
    lang:typeof d.lang==='string'?d.lang:'',chapter:Math.min(40,count(d.chapter)||1),
    last:count(d.last)<=8640000000000000?count(d.last):0,installed:count(d.installed),reviewed:count(d.reviewed),
    stamps:count(d.stamps),stars:count(d.stars),redraws:count(d.redraws),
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
export function checkIn(d,day){
  if(!day||day!==dayOf(d.last)) return false
  return claim(d,'stamp:'+day,p=>{p.redraws+=[1,1,2,1,2,2,3][p.stamps++%7]})
}
export function adCount(d,day){
  return Object.keys(d.receipts).filter(k=>k.startsWith('ad:'+day+':')).length
}
export function adReward(d,day,id,complete){
  if(complete!==true||!day||day!==dayOf(d.last)||d.full||!id||adCount(d,day)>=6) return false
  return claim(d,'ad:'+day+':'+id,()=>{})
}
export function rescue(d,game,day,id,complete){
  if(game.status!=='lost'||!adReward(d,day,id,complete))return game
  return apply(game,{type:'RESCUE'}).state
}
export function grantPurchase(d,sku,transaction){
  if(!products.includes(sku)||!transaction) return false
  return claim(d,'iap:'+transaction,p=>{
    if(sku===products[0]) p.full=true
    else if(sku===products[1]) p.sakura=true
    else p.redraws+=sku===products[2]?8:32
  })
}
export function collect(d,s){
  for(const w of Object.values(s.landmarks)) claim(d,'atlas:'+w,p=>p.redraws+=2)
  if(s.miracles) claim(d,'atlas:gold',p=>p.redraws++)
  if(s.status==='playing') return
  const won=s.status==='won'
  claim(d,s.status+':'+s.mode+':'+(s.day||s.chapter),p=>p.stars+=won?3:1)
  if(won&&s.mode==='chapter'){
    d.chapter=Math.max(d.chapter,Math.min(40,s.chapter+1))
    if(s.chapter%5===0) claim(d,'milestone:'+s.chapter,p=>p.redraws+=5)
  }
}
