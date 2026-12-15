import {newGame,apply,adjacent,fusion,computeStateHash} from './engine.js'
import {random} from './rng.js'
import {fresh,claim,settle,grants} from './save.js'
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
    const s=newGame('trial-'+i,1+i%10)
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
    let x=smart?aim.x+r()*22-11:25+r()*310
    // After a miss, rank nearby entries by the opening ricochets. This uses
    // only ordinary launches and the public physics kernel, never inventory.
    if(smart&&s.left<3){
      let best=-1
      for(const dx of [0,-14,14,-26,26,-53,53,-81,81]){
        const candidate=Math.min(335,Math.max(25,aim.x+dx))
        const sample=go(go(s,'DROP',{x:candidate}),'STEP',{count:135})
        if(sample.score>best){best=sample.score;x=candidate}
        if(best>=s.target)break
      }
    }
    // On the last ball, check the full route along the rail including a
    // stationary rescue. Commit to that same paddle position on the live board.
    let catchX=null
    if(smart&&s.left===1){
      for(let rail=30;rail<=330;rail+=10){
        const shot=go(s,'DROP',{x:rail})
        const simulated=go(go(shot,'PADDLE',{x:rail}),'SKIP')
        if(simulated.score>=s.target){x=catchX=rail;break}
      }
    }
    s=go(s,'DROP',{x})
    if(catchX)s=go(s,'PADDLE',{x:catchX})
    if(!smart)s=go(s,'PADDLE',{x:55+r()*250})
    shots++
    while(s.phase==='flight'){
      if(smart&&!catchX){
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
  return Array.from({length:10},(_,i)=>{
    let roundsCleared=0,randomWins=0,smartWins=0,shots=0,steps=0
    for(let j=0;j<n;j++){
      const args=['bot'+j,i+1]
      const a=play(...args,false,j%4),b=play(...args,true,j%4)
      if(!j&&b.hash!==play(...args,true,j%4).hash)throw Error('replay')
      randomWins+=a.phase==='won'
      smartWins+=b.phase==='won'
      roundsCleared+=b.phase==='won'?b.round:b.round-1
      steps+=b.steps;shots+=b.shots
    }
    return {table:i+1,n,roundsCleared,randomWinRate:randomWins/n,synergyWinRate:smartWins/n,gap:(smartWins-randomWins)/n,shots,steps}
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
      if(rewarded)for(let j=0;j<8;j++)ads+=claim(d,'ad',String(j),now,'guides')
      const game=play('day'+i,1,true)
      wins+=game.phase==='won'
      settle(d,{...game,table:1},now)
    }
    return {rewarded,unitCosts:packCosts(),ads,daily,duplicates,wins,badges:d.badges,criteria:[wins>0,daily===30&&duplicates===0,
      ads===(rewarded?180:0),d.badges>=60&&d.rerolls===32&&d.guides===33+2*ads]}
  })
}
// Reference cents are simulation inputs only. One multiball or rescue provides
// three balls. Compare like-for-like packs at face count and all packs by units.
export function packCosts(){
  const packs=['reroll_pack_s','multiball_pack','reroll_pack_m','reroll_pack_l']
  const cost=[99,199,299,699]
  const counts=packs.map(k=>grants[k].reduce((a,b)=>a+b))
  const raw=counts.map((n,i)=>cost[i]/n)
  const weighted=packs.map((k,i)=>cost[i]/(counts[i]+2*(grants[k][2]+grants[k][3])))
  const decreasing=ns=>ns.every((v,i)=>!i||v<ns[i-1])
  return {packs,raw,weighted,rawMonotonic:decreasing(raw),weightedMonotonic:decreasing(weighted),
    aimLine:decreasing([raw[0],raw[2],raw[3]]),goldLine:decreasing(raw.slice(1)),
    megaLowest:raw.slice(0,3).every(v=>v>raw[3])&&199/26>raw[3]}
}
