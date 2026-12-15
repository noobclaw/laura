import {key,neighbor,opposite,rotate,cluster} from './hex.js'
import {dateSeed,mulberry32} from './rng.js'
export const terrain=['meadow','forest','village','wheat','river','rail']
export const wonders=['sakura_shrine','windmill','clock_tower','lighthouse','steam_station']
const types=['forest','wheat','village','river','rail']
export const chapters=Array.from({length:40},(_,i)=>{
  const tiles=12+Math.floor(i/4)+i%4
  return {chapter:i+1,biome:Math.floor(i/10),tiles,
    goal:[180,300,470][i]??tiles*(18+Math.floor(i/10))+130,focus:types[i%5]}
})
function quest(type,id,kind='open'){
  const i=types.indexOf(type)
  return {type,id,kind,goal:[6,5,4,4,4][i],wonder:wonders[i],bonus:4+i%3}
}
// No wheat in the first two hands. The third extends the starter field.
const opening=['000020','000101','333333']
export function draw(s,index){
  if(s.starter&&index<opening.length)return [...opening[index]].map(i=>terrain[i])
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
  const level=mode==='chapter'?chapter:mode==='daily'?3+seed%38:40
  const config=chapters[level-1],focus=config.focus,board={}
  const add=(q,r,code)=>{board[key(q,r)]={q,r,edges:[...code.padEnd(6,code)].map(i=>terrain[i])}}
  const hole=level>=3?['meadow','wheat','village','meadow','forest','forest']:null
  if(level===3){
    add(0,-2,'1')
    add(1,-2,'0')
    add(-2,2,'1')
    add(-1,2,'0')
    add(0,2,'3')
    add(-2,-1,'040400')
  }
  if(level>3){
    const rng=mulberry32(seed)
    for(const i of [0,3,5])hole[i]=terrain[Math.floor(rng()*4)]
    // Vary the outer silhouette while leaving both transport exits clear.
    for(const [q,r] of [[0,-2],[1,-2],[-2,2],[-1,2],[0,2]]){
      if(rng()>.34)add(q,r,String(Math.floor(rng()*4)))
    }
  }
  if(hole) hole.forEach((type,i)=>add(...neighbor(0,0,i),String(terrain.indexOf(type))))
  else {
    add(0,0,'0')
    add(-1,0,'3')
    add(0,-1,'1')
    add(1,-1,'1')
    add(0,1,'2')
    add(-1,1,'3')
    add(1,0,'200033')
    add(0,-2,'0')
    add(1,-2,'1')
    add(-2,2,'1')
    add(-1,2,level===2?'3':'0')
    add(0,2,'2')
    add(2,0,'000055')
    add(2,-1,'050050')
    add(-2,0,'004040')
    add(-2,-1,'040400')
  }
  add(-1,-1,'1')
  add(-2,1,'2')
  add(1,1,'0')
  if(level>=3){
    add(2,-1,'050050')
    add(2,0,'000055')
    add(-2,0,'004040')
    if(focus==='river') add(-2,-1,'040400')
  }
  const starter=level===1
  if(starter){
    delete board['0,2']
    add(0,-2,'3')
    add(0,-1,'3')
    add(1,-1,'3')
    add(-1,0,'1')
    add(-1,1,'1')
    add(1,0,'200000')
  }
  const anchor={forest:'0,-1',wheat:hole?'0,1':'-1,1',village:'-2,1',river:'-2,0',rail:'2,0'}[focus]
  const s={mode,chapter,starter,day:day||'',level,seed,focus,hole,biome:biome??config.biome,board,
    goal:config.goal,tiles:config.tiles,score:0,index:0,matches:0,miracles:0,
    quests:starter?[{...quest('wheat','0,-2'),goal:4}]:[quest(focus,anchor)],landmarks:{},status:'playing',history:[]}
  return {...s,active:draw(s,0),next:draw(s,1),next2:draw(s,2)}
}
export function inspect(board,q,r,edges){
  const hits=[],bad=[]
  let adjacent=0
  for(let i=0;i<6;i++){
    const other=board[key(...neighbor(q,r,i))]?.edges[opposite(i)]
    if(!other) continue
    adjacent++
    if(other===edges[i]) hits.push(i)
    else if([other,edges[i]].some(t=>t==='rail'||t==='river')) bad.push(i)
  }
  return {valid:Number.isInteger(q)&&Number.isInteger(r)&&!board[key(q,r)]&&adjacent>0&&!bad.length,
    hits,bad,points:5+hits.length*10+(hits.length===6?120:0)}
}
export const progress=(s,q)=>cluster(s.board,q.id,q.type).length
export function enclosed(board,members,type){
  return members.every(id=>{
    const {q,r,edges}=board[id]
    return edges.every((edge,i)=>edge!==type||!!board[key(...neighbor(q,r,i))])
  })
}

// Only components with an edge pointing into this slot can become closed.
// A nonmatching land edge also seals a border. Count each resulting cluster once.
function closures(board,q,r){
  const found=[],seen=new Set()
  for(let i=0;i<6;i++){
    const id=key(...neighbor(q,r,i)),type=board[id]?.edges[opposite(i)]
    if(!['forest','wheat','village'].includes(type)||seen.has(type+id))continue
    const members=cluster(board,id,type)
    for(const k of members)seen.add(type+k)
    if(members.length>=4&&enclosed(board,members,type)){
      found.push({type:'CLUSTER_CLOSED',terrain:type,size:members.length,points:50,bonus:1})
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
    return {state:{...state,tiles:3,status:'playing'},events:[{type:'RESCUE'}]}
  if(state.status!=='playing') return same
  if(action.type==='ROTATE') return {state:{...state,active:rotate(state.active)},events:[{type:'ROTATE'}]}
  const {board,history,...before}=state,s={...state}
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
    if(members.length<task.goal) return true
    const site=members.find(k=>!s.landmarks[k])
    if(!site) return false
    s.landmarks={...s.landmarks,[site]:task.wonder}
    s.tiles+=task.bonus
    events.push({type:'QUEST_COMPLETE',bonus:task.bonus},{type:'WONDER',site,wonder:task.wonder})
    return false
  })
  advance(s)
  if(s.level>1 && s.index%4===0 && s.quests.length<2){
    const type=edges.find(t=>t!=='meadow'&&!s.quests.some(a=>a.type===t))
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
    if(s.score>=s.goal && (s.level!==2||Object.values(s.landmarks).includes('windmill')) &&
       (s.level!==3||s.miracles)) s.status='won'
    else if(!s.tiles) s.status='lost'
    if(s.status!=='playing') events.push({type:s.status.toUpperCase()})
  }
  return {state:s,events}
}
export function computeStateHash(s){
  let hash=2166136261
  for(const c of JSON.stringify(s)) hash=Math.imul(hash^c.charCodeAt(0),16777619)
  return (hash>>>0).toString(16).padStart(8,'0')
}
