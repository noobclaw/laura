import {starter,start} from './engine.js'
import {puzzle} from './logic.js'
import {utcDay} from './rng.js'
import products from './products.json'
export {products}
const DAY=86400000
export function fresh(now=Date.now()){
  return {schemaVersion:1,contentVersion:'1.0.0',settings:{sound:true,music:true,haptics:true},
    installed:now,last:now,receipts:{},wallet:starter(),owned:{},wins:{},xp:0,streak:0,active:null}
}
export function tick(data,now=Date.now(),verified=false) {
  const delta=now-data.last
  if(!Number.isSafeInteger(now)||now<0||now>=8.64e15)return false
  if(!verified&&(delta < -300000||delta>36*3600000))return false
  if(verified||delta>0)data.last=now
  return true
}
export function credit(d,key,grant){
  if(Object.hasOwn(d.receipts,key))return false
  for(const [k,v] of Object.entries(grant))d.wallet[k]+=v
  d.receipts[key]=d.last
  return true
}
export function purchase(d,id,transaction){
  const sku=products.find(a=>a.id===id)
  if(!sku||!transaction)return false
  if(!sku.consumable&&d.owned[id])return false
  if(!credit(d,'iap:'+transaction,sku.grant))return false
  if(!sku.consumable)d.owned[id]=true
  return true
}
export const dayKey=d=>utcDay(d.last)
export const adsToday=d=>Object.keys(d.receipts).filter(k=>k.startsWith('ad:'+dayKey(d)+':')).length
export function reward(d,key){
  const n=adsToday(d)
  return n<6&&Object.hasOwn(starter(),key)&&credit(d,'ad:'+dayKey(d)+':'+n,{[key]:1})
}
export function checkIn(d){
  const n=Object.keys(d.receipts).filter(k=>k.startsWith('day:')).length
  return credit(d,'day:'+dayKey(d),{hints:n%7===6?3:1})
}
export function win(d,s){
  const key=s.p.key
  if(key==='practice'||d.wins[key])return false
  d.wins[key]={time:s.elapsed,errors:s.errors}
  d.streak=s.errors?0:d.streak+1
  d.xp+=100+s.p.rows*5+s.p.cols*5
  const count=Object.keys(d.wins).length
  if(count%5===0)credit(d,'mile:'+count,{hints:2})
  if(!s.errors&&count>=5&&d.last-d.installed>=3*DAY&&(!d.review||d.last-d.review>=30*DAY)){
    d.review=d.last
    return true
  }
  return false
}
export function repair(raw,now=Date.now()){
  const d=fresh(now)
  if(!raw||typeof raw!=='object')return d
  for(const k of ['installed','last','xp','review','streak'])if(Number.isSafeInteger(raw[k])&&raw[k]>=0&&raw[k]<8.64e15)d[k]=raw[k]
  for(const k of ['settings','receipts','wins','owned'])if(raw[k]?.constructor===Object)d[k]={...d[k],...raw[k]}
  for(const k in d.wallet)if(Number.isSafeInteger(raw.wallet?.[k])&&raw.wallet[k]>=0)d.wallet[k]=raw.wallet[k]
  d.trained=raw.trained===true
  try{
    if(raw.active){
      const a=raw.active,p=puzzle(a.key)
      const valid=b=>b&&['marks','notes'].every(k=>b[k]?.constructor===Object&&Object.entries(b[k]).every(([id,t])=>
        p.cells[id]&&(k==='marks'?t===p.cells[id].truth:!b.marks[id]&&['INNOCENT','GUILTY'].includes(t))))
      if(valid(a.board)){
        const {p:_,wallet,...base}=start(p)
        const safe={...base,key:p.key,board:a.board}
        for(const k of ['past','future'])if(Array.isArray(a[k])&&a[k].every(valid))safe[k]=a[k]
        for(const k of ['elapsed','strikes','errors'])if(Number.isFinite(a[k])&&a[k]>=0)safe[k]=a[k]
        safe.strikes=Math.min(3,Math.floor(safe.strikes))
        safe.shield=!!a.shield
        if(a.coached?.constructor===Object)safe.coached=a.coached
        d.active=safe
      }
    }
  }catch{/* Discard only the damaged file. */}
  return d
}
const slot='cluegrid.1'
function decode(s){
  if(!s)return null
  try{
    const raw=JSON.parse(s)
    if(!raw||typeof raw!=='object'||!('wallet' in raw||'settings' in raw||'schemaVersion' in raw))return null
    return repair(raw)
  }catch{return null}
}
export function read(store){
  const main=decode(store.getItem(slot))
  if(main)return main
  const backup=decode(store.getItem(slot+'.bak'))
  if(backup)store.setItem(slot,JSON.stringify(backup))
  return backup||fresh()
}
export function commit(store,d){
  const json=JSON.stringify(d)
  const old=store.getItem(slot)
  if(old&&old!==json)store.setItem(slot+'.bak',old)
  store.setItem(slot,json)
}
