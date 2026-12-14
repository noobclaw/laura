import {newGame,apply,adjacent,fusion,computeStateHash} from './engine.js'
import {random} from './rng.js'
import {fresh,claim,settle} from './save.js'
const go=(s,type,args={})=>apply(s,{type,...args}).state
const pick=(items,r)=>items[Math.floor(r()*items.length)]
function place(s,r,smart){
  const slots=s.pegs.map((p,i)=>i).filter(i=>s.pegs[i].kind==='base')
  let kind=pick(s.offers,r),i=pick(slots,r)
  if(smart){
    let best=-Infinity
    for(const k of s.offers)for(const j of slots){
      const p=s.pegs[j]
      const combo=s.pegs.find(q=>adjacent(p,q)&&fusion(k,q.kind))
      const score=(combo?1000:0)-p.y-Math.abs(p.x-180)+(k==='split'?110:k==='flame'?80:0)+r()*10
      if(score>best){best=score;kind=k;i=j}
    }
  }
  return go(go(s,'PICK',{kind}),'PLACE',{i})
}
export function runUndoStressTest(n=1000){
  const r=random('undo')
  let matches=0
  for(let i=0;i<n;i++){
    const s=newGame('trial-'+i,1+i%5)
    const before=computeStateHash(s),placed=place(s,r,false)
    if(placed.phase!=='ready'||computeStateHash(s)!==before)throw Error('placement')
    if(computeStateHash(go(placed,i%2?'RESET':'UNDO'))===before)matches++
  }
  return {matches,n}
}
export function play(seed,table,smart,starter=0){
  const r=random(seed)
  let s=newGame(seed,table,{starter}),shots=0,steps=0
  while(!['won','lost'].includes(s.phase)){
    if(s.phase==='draft')s=place(s,r,smart)
    if(s.phase==='clear'){s=go(s,'NEXT');continue}
    const aim=s.pegs.filter(p=>p.wonder||p.kind!=='base').sort((a,b)=>(a.y-b.y)+(!!b.wonder-!!a.wonder)*120)[0]
    const x=smart?aim.x+r()*22-11:25+r()*310
    s=go(s,'DROP',{x})
    if(!smart)s=go(s,'PADDLE',{x:55+r()*250})
    shots++
    while(s.phase==='flight'){
      if(smart){
        const near=s.balls.find(b=>!b.rescued&&b.y>490)
        if(near)s=go(s,'PADDLE',{x:near.x})
      }
      s=go(s,'STEP',{count:8})
      steps+=8
    }
  }
  return {phase:s.phase,round:s.round,total:s.total,hash:computeStateHash(s),steps,shots}
}
export function runTableBotSuite(n=40){
  return Array.from({length:5},(_,i)=>{
    let randomWins=0,smartWins=0,shots=0,steps=0
    for(let j=0;j<n;j++){
      const args=['bot'+j,i+1]
      const a=play(...args,false,j%4),b=play(...args,true,j%4)
      if(!j&&b.hash!==play(...args,true,j%4).hash)throw Error('replay')
      randomWins+=a.phase==='won'
      smartWins+=b.phase==='won'
      steps+=b.steps;shots+=b.shots
    }
    return {table:i+1,n,randomWinRate:randomWins/n,synergyWinRate:smartWins/n,gap:(smartWins-randomWins)/n,shots,steps}
  })
}
export function runEconomy30DaySim(){
  return [false,true].map(rewarded=>{
    const start=Date.UTC(2026,0,1),d=fresh(start)
    let ads=0,daily=0,duplicates=0,wins=0
    for(let i=0;i<30;i++){
      const now=start+86400000*i
      daily+=claim(d,'daily','',now)
      duplicates+=claim(d,'daily','',now)
      if(rewarded)for(let j=0;j<8;j++)ads+=claim(d,'ad',String(j),now)
      const game=play('day'+i,1,true)
      wins+=game.phase==='won'
      settle(d,{...game,table:1},now)
    }
    return {rewarded,ads,daily,duplicates,wins,badges:d.badges,criteria:[wins>0,daily===30&&duplicates===0,
      ads===(rewarded?180:0),d.badges>=60&&d.rerolls===30]}
  })
}
