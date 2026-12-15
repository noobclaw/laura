import {utcSeed} from './rng.js'
import {combos,types,apply,tables} from './engine.js'
export const KEY='pegburst.v1'
export const boosters=['guides','rerolls','multiballs','rescues']
export const grants={
  starter_pack:[10,10,3,3],
  full_unlock:[0,0,0,0],
  table_pack_1:[0,0,0,0],
  reroll_pack_s:[10,5,0,0],
  multiball_pack:[0,0,8,4],
  reroll_pack_m:[35,20,3,3],
  reroll_pack_l:[100,60,10,10]
}
export const skus=Object.keys(grants)
export const products=skus.map(k=>'com.laura.pegburst.'+k)
export function useBooster(d,s,k){
  if(!boosters.includes(k)||s.daily||s.practice)return s
  const action={guides:'GUIDE',rerolls:'REROLL',multiballs:'MULTIBALL',rescues:'REVIVE'}[k]
  if((k==='guides'&&s.guide)||(k==='multiballs'&&s.armed))return s
  if(!d[k])return s
  const next=apply(s,{type:action}).state
  if(next.phase!==s.phase||next.rerolls!==s.rerolls||next.guide!==s.guide||next.armed!==s.armed)d[k]--
  return next
}
const day=86400000
const valid=n=>Number.isSafeInteger(n)&&n>=0
export function fresh(now=Date.now()){
  return {schemaVersion:1,contentVersion:'1.2.0',installed:now,last:now,review:0,jump:0,
    lang:'',sound:true,music:true,haptics:true,reducedMotion:false,reducedFlash:false,
    receipts:{},badges:0,guides:3,rerolls:2,multiballs:1,rescues:1,trained:false,gold:true,records:{},best:0,dailyBest:{},game:null}
}
function sane(g){
  const board=pegs=>Array.isArray(pegs)&&pegs.length===49&&pegs.every(p=>p&&
    Number.isFinite(p.x)&&Number.isFinite(p.y)&&valid(p.hits)&&[0,1,2].includes(p.color)&&
    (p.wonder?Array.isArray(p.parts)&&p.parts.length===2&&combos[[...p.parts].sort().join('+')]===p.kind:
      p.kind==='base'||types.includes(p.kind)))
  return g && typeof g.seed==='string' && board(g.pegs) && (!g.before||board(g.before))
    && Array.isArray(g.balls) && g.balls.length<=48 && g.balls.every(b=>b&&[b.x,b.y,b.vx,b.vy].every(Number.isFinite)&&
      [b.value,b.age,b.generation].every(valid))
    && ['draft','place','ready','aim','flight','clear','lost','won'].includes(g.phase)
    && Array.isArray(g.offers) && g.offers.length===3 && g.offers.every(k=>types.includes(k))
    && (g.phase!=='place'||g.offers.includes(g.choice)) && g.table>=1 && g.table<=tables.length && g.round>=1
    && [g.table,g.round,g.total,g.left,g.target,g.score,g.mult,g.elapsed,g.peak,g.combo,g.shot,g.rerolls].every(valid)
}
export function repair(data,now=Date.now()){
  const d=fresh(now)
  if(!data||typeof data!=='object')return d
  for(const k of Object.keys(d)){
    if(k==='schemaVersion')continue
    if(typeof d[k]==='boolean' && typeof data[k]==='boolean')d[k]=data[k]
    if(typeof d[k]==='number' && valid(data[k])&&data[k]<8.64e15)d[k]=data[k]
  }
  if(typeof data.lang==='string')d.lang=data.lang
  if(sane(data.game)&&!data.game.practice)d.game=data.game
  for(const [k,v] of Object.entries(data.records||{})){
    if(+k>=1&&+k<=10&&valid(v?.best)&&valid(v.stars))d.records[k]={best:v.best,stars:Math.min(3,v.stars)}
  }
  if(data.contentVersion!=='1.2.0'){
    d.rerolls=Math.max(2,d.rerolls)
    if(d.game||d.best||d.badges)d.trained=true
    if(d.game?.daily)d.receipts['play:'+d.game.seed]=d.game.seed
    if(Object.values(data.receipts||{}).includes(products[2]))d.legacyPack=true
  }else d.legacyPack=data.legacyPack===true
  for(const key of ['receipts','dailyBest']){
    for(const [id,v] of Object.entries(data[key]||{})){
      if((key==='receipts'?typeof v==='string':valid(v))&&id!=='__proto__')d[key][id]=v
    }
  }
  return d
}
export function load(storage,now=Date.now()){
  let salvage=null
  for(const key of [KEY,KEY+'.bak']){
    try{
      const raw=JSON.parse(storage.getItem(key))
      if(raw?.schemaVersion&&!salvage)salvage=raw
      if(raw&&typeof raw==='object'&&!Array.isArray(raw)&&('schemaVersion' in raw||'badges' in raw)&&(!raw.game||sane(raw.game)))
        return repair(raw,now)
    }catch{}
  }
  return repair(salvage,now)
}
export function commit(storage,d){
  const data=JSON.stringify(d)
  // setItem replaces one whole record atomically. A rejected primary never acknowledges a purchase.
  storage.setItem(KEY,data)
  storage.setItem(KEY+'.bak',data)
}
export function clock(d,now){
  if(!valid(now)||now<d.last-60000)return false
  if(now>d.last+day*2){
    if(!d.jump||now<d.jump||now>d.jump+2*day)d.jump=now
    if(now<d.jump+day)return false
  }
  d.jump=0
  d.last=Math.max(now,d.last)
  return true
}
export const owns=(d,sku)=>Object.values(d.receipts).includes(products[skus.indexOf(sku)])
export const adCount=(d,now=Date.now())=>Object.keys(d.receipts).filter(k=>k.startsWith('ad:'+utcSeed(now)+':')).length
export function canDaily(d,now=Date.now()){
  const date=utcSeed(now)
  return owns(d,'full_unlock')||(!d.receipts['play:'+date]&&!Object.hasOwn(d.dailyBest,date))
}
export function claim(d,type,id='',now=Date.now(),product=''){
  const date=utcSeed(now)
  let key=type+':'+id
  if(type==='iap'){
    if(!products.includes(product)||!id)return false
    if(products.indexOf(product)<3&&owns(d,skus[products.indexOf(product)]))return false
  }else{
    if(!clock(d,now))return false
    if(type==='daily')key='daily:'+date
    else if(type==='play')key='play:'+date
    else if(type==='ad'){
      const prefix='ad:'+date+':'
      if(!id||!boosters.includes(product)||adCount(d,now)>=6)return false
      key=prefix+id
    }else if(!['milestone','wonder'].includes(type)||!id)return false
  }
  if(Object.hasOwn(d.receipts,key))return false
  d.receipts[key]=type==='iap'?product:date
  if(type==='iap'){
    const amounts=grants[skus[products.indexOf(product)]]
    boosters.forEach((k,i)=>d[k]+=amounts[i])
  }
  if(type==='ad')d[product]+=2
  if(type==='daily'){d.badges+=2;d.rerolls++;d.guides++}
  if(type==='milestone'){d.badges+=5;d.rescues++;d.multiballs++}
  if(type==='wonder'){d.guides++;d.multiballs++}
  return true
}
export function settle(d,g,now){
  if(g.practice)return false
  if(!g.daily&&!g.endless){
    const old=d.records[g.table]||{stars:0,best:0}
    const stars=g.phase==='won'?1+Math.min(2,g.left||0):0
    d.records[g.table]={stars:Math.max(stars,old.stars),best:Math.max(old.best,g.total)}
  }
  d.best=Math.max(d.best,g.total)
  if(g.daily)d.dailyBest[g.seed]=Math.max(d.dailyBest[g.seed]||0,g.total)
  d.badges+=Math.min(12,1+Math.floor(g.total/5000))
  if(g.phase==='won' && claim(d,'milestone','table'+g.table,now) &&
      now-d.installed>=day*3 && (!d.review||now-d.review>=day*30)){
    d.review=now
    return true
  }
  return false
}
