import {rng,shuffled,utcDay} from './rng.js'
export const I='INNOCENT'
export const G='GUILTY'
export const roles='baker doctor guard artist pilot chef tailor botanist'.split(' ')
const names='Alma Otto Iris Theo Vera Hugo Leon June Rosa Ezra Nora Arlo Ruth Max Ella Luca Ada Remy Cleo Finn'.split(' ')
const other=t=>t===I?G:I
export function scope(p,a) {
  const center=p.cells[a.id]
  if(a.type.startsWith('PAIR_')) return [a.idA,a.idB]
  return p.cells.filter(c=>{
    switch(a.type){
      case 'ROW_COUNT':return c.row===a.row
      case 'COL_COUNT':return c.col===a.col
      case 'CORNERS_COUNT':return [1,p.rows].includes(c.row)&&[1,p.cols].includes(c.col)
      case 'NEIGHBOR_COUNT':return Math.abs(c.row-center.row)+Math.abs(c.col-center.col)===1
      case 'ALL_ROLE':return c.role===a.role
      case 'ALL_ROLE_IN_ROW':return c.role===a.role&&c.row===a.row
      default:throw Error('Unknown clue')
    }
  }).map(c=>c.id)
}
export function clues(p,m) {
  return p.initial.concat(p.cells.filter(c=>m[c.id]).map(c=>c.clueAST))
}
// A residual equation is a set of cells and the admissible guilty totals.
function residual(p,a,m) {
  const ids=scope(p,a), free=ids.filter(i=>!m[i])
  if(!ids.length||ids.some(i=>!p.cells[i])||new Set(ids).size!==ids.length) throw Error('Invalid scope')
  const known=ids.filter(i=>m[i]===G).length
  const n=a.type.startsWith('ALL_')?ids.length:a.count
  let totals
  if(a.type==='PAIR_SAME') totals=[0,2]
  else if(a.type==='PAIR_DIFF') totals=[1]
  else {
    if(!Number.isInteger(n)||n<0||n>ids.length||![I,G].includes(a.truth)) throw Error('Invalid count')
    totals=[a.truth===G?n:ids.length-n]
  }
  return {free,allowed:totals.map(x=>x-known).filter(x=>x>=0&&x<=free.length),ast:a}
}
function direct(r) {
  if(!r.free.length||r.allowed.length!==1) return
  const n=r.allowed[0]
  if(n===0||n===r.free.length) return {id:r.free[0],truth:n?G:I,proof:[r.ast],order:1}
}
// Partition two equations into shared and private cells. Count extrema
// over feasible intersections, never select an arbitrary assignment.
function combined(a,b) {
  const overlap=a.free.filter(i=>b.free.includes(i))
  if(!overlap.length)return
  const groups=[overlap,a.free.filter(i=>!overlap.includes(i)),b.free.filter(i=>!overlap.includes(i))]
  const options=[]
  for(let x=0;x<=overlap.length;x++) for(const y of a.allowed) for(const z of b.allowed) {
    if(y>=x&&z>=x&&y-x<=groups[1].length&&z-x<=groups[2].length) options.push([x,y-x,z-x])
  }
  if(!options.length) return
  const proof=[a.ast,b.ast]
  const order=proof.some(c=>c.type==='PAIR_SAME')?4:proof.some(c=>c.type==='NEIGHBOR_COUNT')?3:2
  for(let j=0;j<3;j++){
    const n=groups[j].length
    if(!n)continue
    for(const k of [0,n]) if(options.every(v=>v[j]===k))return {id:groups[j][0],truth:k?G:I,proof,order}
  }
}
// Exact consistency oracle for free-form theories and arbitrary player choices.
// Hidden testimonies and the stored solution are deliberately absent.
function consistent(p,active,marks) {
  const m={...marks}
  while(true){
    let changed=false, branch=null
    for(const a of active){
      const r=residual(p,a,m)
      if(!r.allowed.length)return false
      const step=direct(r)
      if(step){
        for(const id of r.free)m[id]=step.truth
        changed=true
      }else if(r.free.length&&(!branch||branch.length>r.free.length))branch=r.free
    }
    if(!changed){
      if(!branch)return true
      return [I,G].some(t=>consistent(p,active,{...m,[branch[0]]:t}))
    }
  }
}
export const possible=(p,m,theory)=>consistent(p,clues(p,m),{...m,...theory})
export function forced(p,m,id){
  if(m[id]||!p.cells[id])return null
  for(const t of [I,G])if(!possible(p,m,{[id]:t}))return other(t)
  return null
}
export function nextStep(p,m={}) {
  const active=clues(p,m)
  const eq=active.map(a=>residual(p,a,m)).filter(r=>r.free.length)
  for(const r of eq){const step=direct(r);if(step)return step}
  let best
  for(let i=0;i<eq.length;i++)for(let j=i+1;j<eq.length;j++){
    const s=combined(eq[i],eq[j])
    if(s&&(!best||s.order<best.order))best=s
  }
  return best
}
export function solveByLogic(p) {
  const m={},steps=[]
  while(steps.length<p.cells.length){
    const s=nextStep(p,m)
    if(!s||s.truth!==p.cells[s.id].truth)break
    steps.push(s)
    m[s.id]=s.truth
  }
  const unique=steps.length===p.cells.length&&consistent(p,clues(p,m),m)
  return {unique,zeroGuess:unique,steps,difficulty:Math.max(0,...steps.map(s=>s.order))}
}
function construct(key,cols,rows,tier,random,lesson) {
  const pick=a=>a[Math.floor(random()*a.length)]
  const order=shuffled(names,random)
  const jobs=shuffled(Array.from({length:rows*cols},(_,i)=>roles[i%8]),random)
  const cells=jobs.map((role,id)=>({id,role,name:order[id],row:1+Math.floor(id/cols),col:1+id%cols,truth:pick([I,G])}))
  const p={key,cols,rows,cells,initial:[]}
  const pair=(i,j)=>({type:cells[i].truth===cells[j].truth?'PAIR_SAME':'PAIR_DIFF',idA:i,idB:j})
  const count=a=>{
    const truth=pick([I,G])
    return {...a,truth,count:scope(p,a).filter(i=>cells[i].truth===truth).length}
  }
  const groups=[{type:'CORNERS_COUNT'}]
  for(const {id,row,col,role} of cells){
    if(col===1)groups.push({type:'ROW_COUNT',row})
    if(row===1)groups.push({type:'COL_COUNT',col})
    groups.push({type:'NEIGHBOR_COUNT',id},{type:'ALL_ROLE_IN_ROW',role,row},{type:'ALL_ROLE',role})
  }
  if(key==='practice'){
    cells[0].role='baker';cells[1].role='doctor';cells[2].role='artist'
    cells[0].truth=I;cells[1].truth=G
    p.initial=[{type:'ALL_ROLE_IN_ROW',role:'baker',row:1,truth:I}]
  }else if(tier===1){
    const type=['ROW_COUNT','COL_COUNT','ALL_ROLE_IN_ROW','ALL_ROLE','CORNERS_COUNT','NEIGHBOR_COUNT'][lesson]||pick(['ROW_COUNT','COL_COUNT','ALL_ROLE','NEIGHBOR_COUNT'])
    const a=pick(groups.filter(g=>g.type===type)),truth=pick([I,G])
    for(const id of scope(p,a))cells[id].truth=truth
    p.initial=[type.startsWith('ALL')?{...a,truth}:count(a)]
  }else{
    const a=pick(groups.filter(g=>(tier===3?g.type==='NEIGHBOR_COUNT':g.type.endsWith('_COUNT')&&g.type!=='NEIGHBOR_COUNT')&&scope(p,g).length>=3))
    const ids=shuffled(scope(p,a),random),t=pick([I,G])
    for(const i of ids)cells[i].truth=t
    cells[ids[tier===4?2:0]].truth=other(t)
    p.initial=[count(a),pair(ids[0],ids[1])]
  }
  // Attach the next useful statement to the witness just cleared.
  const m={}, pool=[]
  for(const g of groups) {
    const ids=scope(p,g),truth=cells[ids[0]].truth
    if(g.type.startsWith('ALL')){
      if(ids.every(i=>cells[i].truth===truth))pool.push({...g,truth})
    }else pool.push(count(g))
  }
  const used=new Set(p.initial.map(a=>JSON.stringify(a)))
  for(let n=0;n<cells.length;n++){
    const s=nextStep(p,m)
    if(!s)throw Error('Incomplete construction')
    m[s.id]=s.truth
    const remaining=cells.filter(c=>!m[c.id])
    const unused=pool.filter(a=>!used.has(JSON.stringify(a)))
    const viable=unused.filter(a=>direct(residual(p,a,m)))
    const live=clues(p,m).filter(Boolean).map(a=>residual(p,a,m)).filter(r=>r.free.length)
    const linked=tier>1?unused.filter(a=>{
      const r=residual(p,a,m)
      return r.free.length&&!direct(r)&&live.some(b=>{
        const proof=combined(r,b)
        return !direct(b)&&proof&&proof.order<=tier
      })
    }):[]
    let a
    if(key==='practice'&&n===0)a=pair(0,1)
    else if(!remaining.length)a=pick(pool)
    else if(linked.length&&random()<.82)a=pick(linked)
    else if(tier>1&&live.some(direct)&&random()<.64){
      const open=unused.filter(a=>!a.type.startsWith('ALL')&&residual(p,a,m).free.length>1)
      a=open.length?pick(open):pair(s.id,pick(remaining).id)
    }
    else if(viable.length&&random()<0.69)a=pick(viable)
    else a=pair(pick(cells.filter(c=>m[c.id])).id,pick(remaining).id)
    cells[s.id].clueAST=a
    used.add(JSON.stringify(a))
  }
  const proof=solveByLogic(p)
  if(!proof.unique||proof.difficulty!==tier)throw Error('Unverified puzzle '+key)
  p.difficulty=proof.difficulty
  return p
}
export function puzzle(key=utcDay()) {
  const random=rng('case-v1/'+key)
  if(key==='practice')return construct(key,3,3,1,random)
  const m=/^(free|archive)-(\d+)$/.exec(key)
  if(m){
    const n=Number(m[2]),free=m[1]==='free'
    if(n<1||n>(free?30:300))throw Error('Unknown file')
    const tier=free? n<=7?1:n<=12?2:n<=20?3:4 : 1+Math.floor(((n-1)%100)/25)
    return construct(key,free&&n<=12?3:4,free&&n<=6?3:free&&n<=12?4:5,tier,random,free?n-1:undefined)
  }
  if(!/^\d{4}-\d\d-\d\d$/.test(key)||utcDay(Date.parse(key))!==key)throw Error('Invalid day')
  return construct(key,4,5,1+Math.floor(random()*4),random)
}
