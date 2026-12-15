import {key,neighbor,opposite,rotate,cluster,frontier} from './hex.js'
import {dateSeed,mulberry32} from './rng.js'
export const terrain=['meadow','forest','village','wheat','river','rail']
export const wonders=['sakura_shrine','windmill','clock_tower','lighthouse','steam_station']
const types=['forest','wheat','village','river','rail']
export const freeChapters=5
export const biomeSize=25
export const chapters=Array.from({length:100},(_,i)=>{
  const chapter=i+1,biome=Math.floor(i/biomeSize)
  const tiles=i<3?12+i:18+Math.floor(i/9)
  // Ease up halfway through each ten-chapter arc, then raise the target.
  const pace=18+i*.026+(chapter%10===0?1.5:chapter%5===0?-2:0)
  const goal=[180,300,470][i]??5*Math.round(tiles*pace/5)
  return {chapter,biome,tiles,goal,focus:types[i%5]}
})
function quest(type,id,kind='open'){
  const i=types.indexOf(type)
  return {type,id,kind,goal:[6,5,4,4,4][i],wonder:wonders[i],bonus:4+i%3}
}
const opening=['333333','331113','333333']
export function draw(s,index){
  if(s.starter&&index<3){
    const deck=s.fields?opening:['000020','000101','333333']
    return [...deck[index]].map(i=>terrain[i])
  }
  if(s.fields&&s.level===2&&index===0)return [...'111311'].map(i=>terrain[i])
  if(s.hole && index===0) return rotate(s.hole,s.level===3?0:s.seed%6)
  const rng=mulberry32(s.seed+Math.imul(index,7919)), pick=n=>Math.floor(rng()*n)
  const main=index%2===0?s.focus:terrain[pick(4)], side=terrain[pick(4)]
  let edges=[main,main,side,side,terrain[pick(4)],main]
  if(s.level>=3 && (index%4===2 || ['rail','river'].includes(main))){
    const route=['rail','river'].includes(main)?main:index%8===2?'river':'rail'
    edges=Array(6).fill(side)
    edges[0]=edges[2+pick(3)]=route
  }
  return rotate(edges,pick(6))
}
export function newGame({mode='chapter',chapter=1,day,biome}={}){
  const seed=mode==='daily'?dateSeed(day):chapter*1879+(mode==='zen'?830:0)
  const level=mode==='chapter'?chapter:mode==='daily'?3+seed%(chapters.length-2):chapters.length
  const config=chapters[level-1],focus=config.focus,board={}
  const add=(q,r,code)=>{board[key(q,r)]={q,r,edges:[...code.padEnd(6,code)].map(i=>terrain[i])}}
  const starter=level===1
  const hole=level===3?['meadow','wheat','meadow','village','forest','forest']:null
  let task
  if(starter){
    add(0,0,'3')
    add(1,-1,'1')
    add(0,1,'2')
    task={...quest('wheat','0,0'),goal:3,whole:true}
  }else if(level===2){
    // One open wheat edge. Sealing it with the first hand also pays the closure bonus.
    add(0,0,'311113')
    add(1,0,'322332')
    add(1,-1,'133111')
    add(-1,1,'2')
    add(0,1,'1')
    task={...quest('wheat','0,0','exact'),goal:4}
  }else if(hole){
    hole.forEach((type,i)=>add(...neighbor(0,0,i),String(terrain.indexOf(type))))
    add(2,-1,'050050')
    add(-2,0,'004040')
    task=quest(focus,'-1,0')
  }else{
    const rng=mulberry32(seed),size=5+Math.floor(rng()*4)
    const code=t=>String(terrain.indexOf(t))
    add(0,0,focus==='river'?'400400':focus==='rail'?'500500':code(focus))
    for(let i=1;i<size;i++){
      const sites=frontier(board).filter(p=>inspect(board,...p,Array(6).fill('meadow')).valid)
      const [q,r]=sites[Math.floor(rng()*sites.length)]
      const land=String(1+Math.floor(rng()*3))
      add(q,r,i%3?land:land.repeat(3)+String(Math.floor(rng()*4)).repeat(3))
    }
    task=quest(focus,'0,0')
  }
  const s={mode,chapter,starter,fields:true,day:day||'',level,seed,focus,hole,biome:biome??config.biome,board,
    goal:config.goal,tiles:config.tiles,score:0,index:0,matches:0,miracles:0,
    quests:[task],landmarks:{},status:'playing',history:[]}
  return {...s,active:draw(s,0),next:draw(s,1),next2:draw(s,2)}
}
export function inspect(board,q,r,edges){
  const hits=[],bad=[]
  let adjacent=0
  for(let i=0;i<6;i++){
    const other=board[key(...neighbor(q,r,i))]?.edges[opposite(i)]
    if(!other) continue
    adjacent++
    if(other==='wild'||edges[i]==='wild'||other===edges[i]) hits.push(i)
    else if([other,edges[i]].some(t=>t==='rail'||t==='river')) bad.push(i)
  }
  return {valid:Number.isInteger(q)&&Number.isInteger(r)&&!board[key(q,r)]&&adjacent>0&&!bad.length,
    hits,bad,points:5+hits.length*10+(hits.length===6?120:0)}
}
// The starter counts full fields. Mixed edges still connect and score normally.
export function progress(s,q,members=cluster(s.board,q.id,q.type)){
  return q.whole?members.filter(id=>s.board[id].edges.every(t=>t===q.type||t==='wild')).length:members.length
}
export function enclosed(board,members,type){
  return members.every(id=>{
    const {q,r,edges}=board[id]
    return edges.every((edge,i)=>(edge!==type&&edge!=='wild')||!!board[key(...neighbor(q,r,i))])
  })
}

// Only components with an edge pointing into this slot can become closed.
// A nonmatching land edge also seals a border. Count each resulting cluster once.
function closures(board,q,r){
  const found=[],seen=new Set()
  for(let i=0;i<6;i++){
    const id=key(...neighbor(q,r,i)),edge=board[id]?.edges[opposite(i)]
    const land=['forest','wheat','village']
    for(const type of edge==='wild'?land:[edge]){
      if(!land.includes(type)||seen.has(type+id))continue
      const members=cluster(board,id,type)
      for(const k of members)seen.add(type+k)
      if(members.length>=4&&enclosed(board,members,type)&&members.some(k=>board[k].edges.includes(type))){
        found.push({type:'CLUSTER_CLOSED',terrain:type,size:members.length,points:50,bonus:1})
      }
    }
  }
  return found
}

// Preview and commit share the same calculation, including simultaneous closures.
export function placement(board,q,r,edges){
  const check=inspect(board,q,r,edges)
  if(!check.valid)return check
  const placed={...board,[key(q,r)]:{q,r,edges}}
  const closed=closures(placed,q,r)
  const points=closed.reduce((sum,event)=>sum+event.points,check.points)
  return {...check,points,placed,closed}
}

function advance(s){
  s.index++
  s.active=s.next
  s.next=s.next2
  s.next2=draw(s,s.index+2)
}

export function apply(state,action){
  const events=[],same={state,events}
  if(action.type==='RESET') return {state:newGame(state),events:[{type:'RESET'}]}
  if(action.type==='UNDO'){
    if(!state.history.length) return same
    const {id,...old}=state.history.at(-1),board={...state.board}
    if(id) delete board[id]
    return {state:{...state,...old,board,history:state.history.slice(0,-1)},events:[{type:'UNDO'}]}
  }
  if(action.type==='RESCUE' && state.status==='lost')
    return {state:{...state,tiles:5,status:'playing'},events:[{type:'RESCUE'}]}
  if(state.status!=='playing') return same
  if(action.type==='WILD'){
    if(state.active[0]==='wild')return same
    return {state:{...state,active:Array(6).fill('wild')},events:[{type:'WILD'}]}
  }
  if(action.type==='ROTATE') return {state:{...state,active:rotate(state.active)},events:[{type:'ROTATE'}]}
  const {board,history,hinted,...before}=state,s={...state}
  if(action.type==='REDRAW'){
    s.history=history.concat([before])
    advance(s)
    return {state:s,events:[{type:'REDRAW'}]}
  }
  if(action.type!=='PLACE') return same
  const {q,r}=action,id=key(q,r)
  const edges=rotate(state.active,Number.isInteger(action.turns)?action.turns:0)
  const check=placement(board,q,r,edges)
  if(!check.valid) return same
  s.history=history.concat([{...before,id}])
  s.board=check.placed
  s.score+=check.points
  s.matches+=check.hits.length
  if(s.mode!=='zen') s.tiles--
  events.push({type:'PLACED',hits:check.hits.length,points:check.points})
  if(edges[0]==='wild')events.push({type:'WILD_PLACED'})
  if(check.hits.length===6){
    s.tiles+=3
    s.miracles++
    events.push({type:'GOLDEN_MIRACLE',points:120,bonus:3})
  }
  for(const event of check.closed){
    s.tiles+=event.bonus
    events.push(event)
  }
  s.quests=s.quests.filter(task=>{
    const members=cluster(s.board,task.id,task.type)
    if(task.kind==='exact'){
      const sealed=enclosed(s.board,members,task.type)
      if(members.length>task.goal||(sealed&&members.length<task.goal)){
        events.push({type:'QUEST_EXPIRED',id:task.id})
        return false
      }
      if(!sealed)return true
    }
    if(progress(s,task,members)<task.goal) return true
    const site=members.find(k=>!s.landmarks[k])
    if(!site) return false
    s.landmarks={...s.landmarks,[site]:task.wonder}
    s.tiles+=task.bonus
    events.push({type:'QUEST_COMPLETE',bonus:task.bonus,task},{type:'WONDER',site,wonder:task.wonder})
    return false
  })
  advance(s)
  if(s.level>1 && s.index%4===0 && s.quests.length<2){
    const type=edges.find(t=>types.includes(t)&&!s.quests.some(a=>a.type===t))
    if(type){
      const task=quest(type,id)
      if(s.level>=4&&s.index%8===4&&['forest','wheat','village'].includes(type)){
        const members=cluster(s.board,id,type)
        if(members.length<=task.goal&&!enclosed(s.board,members,type))task.kind='exact'
      }
      s.quests=s.quests.concat(task)
    }
  }
  if(s.mode!=='zen'){
    if(s.score>=s.goal) s.status='won'
    else if(!s.tiles) s.status='lost'
    if(s.status!=='playing') events.push({type:s.status.toUpperCase()})
  }
  return {state:s,events}
}
// Simulate legal moves through the same rules used to commit them. Ties favor
// fewer turns, then frontier order. No randomness or inventory in the kernel.
export function bestMove(s){
  if(s.status!=='playing')return null
  const slots=frontier(s.board),seen=new Set()
  let best=null,rank=-1
  for(let turns=0;turns<6;turns++){
    const edges=rotate(s.active,turns),id=edges.join()
    if(seen.has(id))continue
    seen.add(id)
    for(const [q,r] of slots){
      const move={type:'PLACE',q,r,turns}
      const {events}=apply(s,move)
      if(!events.length)continue
      const count=type=>events.filter(e=>e.type===type).length
      const value=count('QUEST_COMPLETE')*10000+count('GOLDEN_MIRACLE')*1000+
        count('CLUSTER_CLOSED')*100+events[0].hits
      if(value>rank){best=move;rank=value}
    }
  }
  return best
}

export function computeStateHash(s){
  let hash=2166136261
  for(const c of JSON.stringify(s)) hash=Math.imul(hash^c.charCodeAt(0),16777619)
  return (hash>>>0).toString(16).padStart(8,'0')
}
