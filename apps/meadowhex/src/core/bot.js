import {frontier,rotate,key,neighbor,opposite,cluster} from './hex.js'
import {mulberry32} from './rng.js'
import {apply,newGame,computeStateHash,chapters,freeChapters} from './engine.js'
import {repair,collect,checkIn,clock,spend,videoReward,claim,reveal,packs,grantPurchase} from './save.js'

export function choose(s,rng,greedy){
  const rotations=s.active.map((_,i)=>rotate(s.active,i))
  const targets=greedy?s.quests.map(q=>[q.type,new Set(cluster(s.board,q.id,q.type))]):[]
  let best=-Infinity, move
  for(const [q,r] of frontier(s.board)){
    const adjacent=rotations.map((_,i)=>key(...neighbor(q,r,i)))
    const neighbors=adjacent.map((k,i)=>s.board[k]?.edges[opposite(i)])
    for(let turns=0;turns<6;turns++){
      const edges=rotations[turns]
      let hits=0,bonus=0,ok=true
      for(let i=0;i<6;i++){
        const t=neighbors[i]
        if(!t) continue
        if(t==='wild'||edges[i]==='wild'||t===edges[i]){
          hits++
          if(targets.some(([type,ids])=>type===t&&ids.has(adjacent[i]))) bonus=18
        }else if(t==='rail'||t==='river'||edges[i]==='river'||edges[i]==='rail'){
          ok=false
          break
        }
      }
      if(!ok) continue
      const score=rng()+(greedy?hits*10+bonus:0)
      if(score>best){move={type:'PLACE',q,r,turns};best=score}
    }
  }
  return move
}
export function play(options,rng,greedy=true){
  let s=newGame(options)
  while(s.status==='playing'&&s.index<150){
    const move=choose(s,rng,greedy)
    if(!move) break
    s=apply(s,move).state
  }
  return s
}
export function runUndoStressTest(n=1000){
  let s=newGame({mode:'zen'}),rng=mulberry32(29)
  for(let i=0;i<n;i++){
    if(i%40===0) s=newGame({mode:'zen'})
    const hash=computeStateHash(s)
    const after=apply(s,choose(s,rng,false)).state
    if(after===s||hash!==computeStateHash(apply(after,{type:'UNDO'}).state)) throw Error('undo '+i)
    s=after
  }
  return n
}
export function runChapterBotSuite(trials=6){
  const rng=mulberry32(87121)
  const rows=chapters.map(({chapter})=>{
    const wins=greedy=>Array.from({length:trials},()=>play({chapter},rng,greedy))
      .filter(s=>s.status==='won').length/trials
    const random=wins(false),greedy=wins(true)
    return {chapter,random,greedy,gap:greedy-random}
  })
  return {trials,rows,pass:rows.length===100&&rows.every(r=>r.greedy===1&&r.gap>=.30)}
}
// US reference cents for QA only. This file is excluded from shipping targets.
function priceCheck(profile){
  const reference={starter_pack:199,hint_pack_s:99,wild_pack:199,hint_pack_m:299,hint_pack_l:699}
  const units={}
  for(const [sku,price] of Object.entries(reference)){
    const copy=repair(profile)
    if(!grantPurchase(copy,sku,'quote'))return false
    let total=0
    for(const [key,n] of Object.entries(packs[sku])){
      if(copy[key]-profile[key]!==n)return false
      total+=n
    }
    units[sku]=price/total
  }
  return units.hint_pack_s>units.hint_pack_m&&units.hint_pack_m>units.hint_pack_l&&
    Object.keys(units).every(k=>k==='hint_pack_l'||units[k]>units.hint_pack_l)
}
export function runEconomy30DaySim(){
  return [false,true].map(ads=>{
    const profile=repair(),rng=mulberry32(17),days=[]
    let firstMoves,streak=0,maxStreak=0,videos=0,spent=0,hintsSpent=0,wildsSpent=0,rescuesSpent=0
    for(let i=0;i<30;i++){
      const day=clock(profile,Date.UTC(2026,0,1+i)),before=profile.stars
      checkIn(profile,day)
      if(profile.chapter<=freeChapters){
        const s=play({chapter:profile.chapter},rng)
        if(i===0&&s.status==='won') firstMoves=s.index
        collect(profile,s)
      }
      claim(profile,'play:'+day,()=>{})
      let s=newGame({mode:'daily',day})
      // Same mixed skill policy on both profiles, refill empty Wild or Rescue stock only on the video profile.
      const choices=mulberry32(541+i)
      let used=0,helped=false,wild=false,revived=false
      while(s.status==='playing'&&s.index<150){
        if(s.tiles<=4&&profile.redraws&&used<2){
          used++;spent++
          s=spend(profile,s,'REDRAW')
        }
        if(!wild&&s.index>=7){
          wild=true
          if(!profile.wilds&&ads&&videoReward(profile,'wilds',day,'wild',true))videos++
          if(profile.wilds){
            s=spend(profile,s,'WILD')
            wildsSpent++
          }
        }
        const hint=!helped&&s.tiles<=6?reveal(profile,s):null
        if(hint){s=hint.state;hintsSpent++;helped=true}
        const move=hint?{type:'PLACE',q:hint.q,r:hint.r}:choose(s,choices,choices()<.42)
        if(!move)break
        s=apply(s,move).state
        if(s.status==='lost'&&!revived){
          if(!profile.rescues&&ads&&videoReward(profile,'rescues',day,'video',true))videos++
          if(profile.rescues){
            s=spend(profile,s,'RESCUE')
            revived=true;rescuesSpent++
          }
        }
      }
      collect(profile,s)
      const gain=profile.stars-before
      streak=gain?0:streak+1
      maxStreak=Math.max(streak,maxStreak)
      days.push({gain,result:s.status,inventory:profile.redraws,hints:profile.hints,wilds:profile.wilds,rescues:profile.rescues})
    }
    const stuck=days.filter(d=>d.result==='playing').length
    const unitPrices=priceCheck(profile)
    const value=!profile.full&&!profile.sakura&&profile.chapter===freeChapters+1&&
      [spent,hintsSpent,wildsSpent,rescuesSpent].every(n=>n>0)&&unitPrices
    const balances=days.every(d=>Math.min(d.inventory,d.hints,d.wilds,d.rescues)>=0)
    return {ads,stuck,maxStreak,value,unitPrices,firstMoves,days,videos,spent,hintsSpent,wildsSpent,rescuesSpent,
      pass:balances&&!stuck&&maxStreak<3&&value&&firstMoves>0&&(!ads||videos>0)}
  })
}
