import {frontier,rotate,key,neighbor,opposite,cluster} from './hex.js'
import {mulberry32} from './rng.js'
import {apply,newGame,computeStateHash,chapters} from './engine.js'
import {repair,collect,checkIn,clock,rescue,claim} from './save.js'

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
        if(t===edges[i]){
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
export function runChapterBotSuite(trials=12){
  const rng=mulberry32(87121)
  const rows=chapters.map(({chapter})=>{
    const wins=greedy=>Array.from({length:trials},()=>play({chapter},rng,greedy))
      .filter(s=>s.status==='won').length/trials
    const random=wins(false),greedy=wins(true)
    return {chapter,random,greedy,gap:greedy-random}
  })
  return {trials,rows,pass:rows.every(r=>r.greedy>=.35&&r.gap>=.30&&
    (!(r.chapter<=3||[10,11,20,21,30,31,40].includes(r.chapter))||r.greedy===1))}
}
export function runEconomy30DaySim(){
  return [false,true].map(ads=>{
    const profile=repair(),rng=mulberry32(17),days=[]
    let firstMoves,streak=0,maxStreak=0,videos=0,spent=0
    for(let i=0;i<30;i++){
      const day=clock(profile,Date.UTC(2026,0,1+i)),before=profile.stars
      checkIn(profile,day)
      if(profile.chapter<=3){
        const s=play({chapter:profile.chapter},rng)
        if(i===0&&s.status==='won') firstMoves=s.index
        collect(profile,s)
      }
      claim(profile,'play:'+day,()=>{})
      let s=newGame({mode:'daily',day})
      // Same mixed skill policy on both profiles, one optional rescue after a loss.
      const choices=mulberry32(541+i)
      let used=0
      while(s.status==='playing'&&s.index<150){
        if(s.tiles<=4&&profile.redraws&&used<2){
          profile.redraws--;used++;spent++
          s=apply(s,{type:'REDRAW'}).state
        }
        const move=choose(s,choices,choices()<.56)
        if(!move)break
        s=apply(s,move).state
        if(s.status==='lost'&&ads){
          const next=rescue(profile,s,day,'video',true)
          if(next!==s)videos++
          s=next
        }
      }
      collect(profile,s)
      const gain=profile.stars-before
      streak=gain?0:streak+1
      maxStreak=Math.max(streak,maxStreak)
      days.push({gain,result:s.status,inventory:profile.redraws})
    }
    const stuck=days.filter(d=>d.result==='playing').length
    const value=!profile.full&&!profile.sakura&&profile.chapter===4&&spent>0&&2.99/32<.99/8
    return {ads,stuck,maxStreak,value,firstMoves,days,videos,spent,pass:!stuck&&maxStreak<3&&value&&firstMoves>0&&(!ads||videos>0)}
  })
}
