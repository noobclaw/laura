import {puzzle,solveByLogic,scope,clues,possible,forced,nextStep,I,G} from './logic.js'
import {rng,utcDay} from './rng.js'
import {start,apply,conflicts} from './engine.js'
import {fresh,read,commit,repair,checkIn,tick,reward,win,purchase,products} from './save.js'
import {languages,describe} from '../ui/i18n.js'
const assert=(x,msg)=>{if(!x)throw Error(msg)}
const act=(s,type,id,truth)=>apply(s,{type,id,truth}).state
const opposite=t=>t===I?G:I
const daily=i=>utcDay(Date.UTC(2026,0,1+i))
function hash(b){
  let n=0
  for(const c of JSON.stringify(b))n=Math.imul(n^c.charCodeAt(0),16777619)
  return n>>>0
}
export function runUndoStressTest(n=1000){
  const random=rng('history')
  let s=start(puzzle('archive-96')), past=[],future=[],b=hash(s.board)
  for(let i=0;i<n;i++){
    const x=random(),id=Math.floor(random()*20)
    if(x<.33&&past.length){future.push(b);b=past.pop();s=act(s,'undo')}
    else if(x<.55&&future.length){past.push(b);b=future.pop();s=act(s,'redo')}
    else{
      const step=nextStep(s.p,s.board.marks)
      if(!step||Object.keys(s.board.marks).length>16){
        future.push(b);b=past.pop();s=act(s,'undo')
      }else{
        const before=s.board
        s=x>.89?act(s,'mark',step.id,step.truth):act(s,'pencil',id,random()<.5?I:G)
        if(before!==s.board){past.push(b);future=[];b=hash(s.board)}
      }
    }
    assert(hash(s.board)===b&&s.past.length===past.length&&s.future.length===future.length,'history '+i)
  }
  // Also exercise an uninterrupted thousand-edit stack in both directions.
  s=start(s.p)
  const hashes=[hash(s.board)]
  for(let i=0;i<n;i++){
    s=act(s,'pencil',Math.floor(random()*20),random()<.5?I:G)
    hashes.push(hash(s.board))
  }
  for(let i=n-1;i>=0;i--){s=act(s,'undo');assert(hash(s.board)===hashes[i],'undo')}
  for(let i=1;i<=n;i++){s=act(s,'redo');assert(hash(s.board)===hashes[i],'redo')}
  return {mixed:n,undo:n,redo:n}
}
export function runSolverAudit(){
  const keys=[...Array.from({length:30},(_,i)=>'free-'+(i+1)),...Array.from({length:300},(_,i)=>'archive-'+(i+1)),...Array.from({length:30},(_,i)=>daily(i))]
  let steps=0,guesses=0
  const random=rng('blind'),tiers=[0,0,0,0],types=new Set(),signatures=new Set()
  for(const key of keys){
    const p=puzzle(key),proof=solveByLogic(p)
    signatures.add(JSON.stringify(p.cells))
    assert(proof.unique&&proof.zeroGuess&&proof.steps.length===p.cells.length,key)
    tiers[proof.difficulty-1]++
    const marks={}
    for(const s of proof.steps){
      assert(s.proof.length<=2&&s.proof.every(a=>clues(p,marks).includes(a)),'hidden witness')
      const minimal={...p,initial:s.proof,cells:p.cells.map(c=>({...c,clueAST:s.proof[0]}))}
      assert(!possible(minimal,marks,{[s.id]:opposite(s.truth)})&&possible(minimal,marks,{[s.id]:s.truth}),'bad certificate '+key)
      marks[s.id]=s.truth;steps++
    }
    for(const a of clues(p,marks)){
      types.add(a.type)
      for(const lang of Object.keys(languages)){
        const line=describe(p,a,lang)
        assert(line.length&&!/[{}]|undefined/.test(line),'translation '+lang)
      }
    }
    let blind=start(p)
    for(let i=0;i<p.cells.length;i++){
      blind=act(blind,'mark',i,random()<.5?G:I)
      if(!blind.board.marks[i])break
    }
    if(Object.keys(blind.board.marks).length===p.cells.length)guesses++
  }
  assert(!guesses&&tiers.every(Boolean)&&types.size===8&&signatures.size===keys.length,'coverage')
  return {solved:keys.length,steps,tiers,blindWins:guesses,types:types.size}
}
export function runEconomy30DaySim(cents){
  const units=products.map(p=>Object.values(p.grant).reduce((a,b)=>a+b,0))
  const costs=[3,5,6].map(i=>cents[i]/units[i])
  assert(costs[0]>costs[1]&&costs[1]>costs[2]&&[0,3,4,5].every(i=>cents[i]/units[i]>costs[2]),'unit cost')
  return [false,true].map(ads=>{
    const d=fresh(Date.UTC(2026,0,1))
    let dailyWins=0,freeWins=0,minimum=Infinity,adCount=0
    for(let i=0;i<30;i++){
      if(i)tick(d,d.last+86400000)
      for(const key of [daily(i),'free-'+(i+1)]){
        let s=start(puzzle(key),d.wallet)
        if(key===daily(i))s=act(s,'hint')
        for(const step of solveByLogic(s.p).steps)s=act(s,'mark',step.id,step.truth)
        if(Object.keys(s.board.marks).length===s.p.cells.length)key===daily(i)?dailyWins++:freeWins++
        d.wallet=s.wallet;minimum=Math.min(minimum,...Object.values(d.wallet))
        win(d,s)
      }
      assert(checkIn(d)&&!checkIn(d),'check-in')
      if(ads){
        for(let j=0;j<6;j++)if(reward(d,'hints'))adCount++
        assert(!reward(d,'shields'),'ad cap')
      }
    }
    const criteria=[dailyWins===30,freeWins===30,minimum>=0&&d.wallet.hints>=3,adCount===(ads?180:0)&&!Object.keys(d.owned).length]
    assert(criteria.every(Boolean),'economy')
    return {ads,dailyWins,freeWins,adCount,passed:criteria.length,hints:d.wallet.hints}
  })
}
export function runStateTests(){
  const p=puzzle('archive-82'),step=nextStep(p)
  let s=start(p),n=0
  const check=(v,k)=>{assert(v,k);n++}
  const unknown=p.cells.find(c=>!forced(p,{},c.id)).id
  for(const truth of [I,G])check(apply(s,{type:'mark',id:unknown,truth}).events[0].kind==='unproven','spoiler')
  s=act(act(s,'hint'),'hint')
  check(s.wallet.hints===2,'coach')
  s=act(s,'pencil',step.id,opposite(step.truth))
  check(conflicts(p,s.board).includes(step.id),'contradiction')
  s=act(s,'check')
  check(s.wallet.checks===1,'check')
  s=act(s,'revert')
  check(!Object.keys(s.board.notes).length,'revert')
  s=act(s,'reveal',unknown)
  check(s.board.marks[unknown]===p.cells[unknown].truth&&s.wallet.reveals===0,'reveal')
  check(!apply(s,{type:'reveal',id:unknown}).events.length,'repeat reveal')
  s=act(start(p),'shield')
  s=act(s,'mark',step.id,opposite(step.truth))
  check(!s.errors&&s.strikes===3&&!s.shield,'shield')
  s=start(p)
  for(let j=0;j<3;j++)s=act(s,'mark',step.id,opposite(step.truth))
  check(!s.strikes,'out')
  s=act(s,'rescue')
  check(s.strikes===3&&!s.wallet.shields,'rescue')
  const map=new Map(),store={getItem:k=>map.get(k),setItem:(k,v)=>map.set(k,v)}
  const d=fresh()
  d.xp=72;commit(store,d);d.xp++;commit(store,d)
  map.set('cluegrid.1','{')
  check(read(store).xp===72,'backup')
  check(repair({wallet:{checks:-3},schemaVersion:0}).wallet.checks===2,'repair')
  check(!tick(d,d.last+86400000*15)&&!tick(d,d.last-86400000),'clock')
  check(checkIn(d)&&!checkIn(d),'daily ledger')
  for(const sku of products){
    check(purchase(d,sku.id,sku.id)&&!purchase(d,sku.id,sku.id),'receipt')
    check(purchase(d,sku.id,'second-'+sku.id)===sku.consumable,'ownership')
  }
  check(puzzle(daily(17)).cells.map(c=>c.name).join()===puzzle(daily(17)).cells.map(c=>c.name).join(),'daily replay')
  const awards=fresh(Date.UTC(2026,0,1))
  const schedule=[0,1,2,4,5,7,9]
  for(const offset of schedule){
    tick(awards,Date.UTC(2026,0,1+offset),true)
    check(checkIn(awards),'non-resetting attendance')
  }
  check(awards.wallet.hints===12,'seventh bonus')
  const reviews=fresh(Date.UTC(2026,0,1))
  for(let i=0;i<7;i++){
    tick(reviews,reviews.installed+i*86400000,true)
    check(win(reviews,{...start(puzzle('free-'+(i+1))),errors:i===4?1:0})===(i===5),'review timing')
  }
  check(reviews.wallet.hints===5,'milestone')
  const restored=repair({active:{key:p.key,board:s.board,past:[],future:[],strikes:500}})
  check(restored.active.strikes===3,'repair invalid strikes')
  for(let i=0;i<30;i++){
    const test=puzzle(daily(i))
    let partial=act(start(test),'reveal')
    while(Object.keys(partial.board.marks).length<test.cells.length){
      const step=nextStep(test,partial.board.marks)
      assert(step,'post-reveal dead end')
      const next=act(partial,'mark',step.id,step.truth)
      assert(next.board!==partial.board,'post-reveal stalled')
      partial=next
    }
    check(partial.errors===0,'post-reveal')
  }
  return n
}
