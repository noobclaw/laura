import {I,G,forced,possible,nextStep} from './logic.js'
export const starter=()=>({hints:3,checks:2,reveals:1,shields:1})
export const start=(p,wallet=starter())=>({
  p,wallet,board:{marks:{},notes:{}},past:[],future:[],strikes:3,errors:0,
  shield:false,coached:{},elapsed:0
})
export function conflicts(p,{marks,notes}){
  if(possible(p,marks,notes))return []
  // Keep a minimal inconsistent subset, even with unrelated hypotheses.
  const set={...notes}
  for(const id of Object.keys(notes)){
    const rest={...set}
    delete rest[id]
    if(!possible(p,marks,rest))delete set[id]
  }
  return Object.keys(set).map(Number)
}
export function apply(state,{type,id,truth}) {
  const {p,board,past,future,wallet}=state
  const {marks,notes}=board
  const s={...state,wallet:{...wallet}},events=[]
  function done(kind,data={}){
    if(kind)events.push({kind,...data})
    return {state:s,events}
  }
  function spend(key){
    if(p.key==='practice')return true
    if(!wallet[key]){events.push({kind:'empty',key});return false}
    s.wallet[key]--
    return true
  }
  function commit(next){
    s.past=[...past,board];s.future=[];s.board=next
  }
  if(type==='rescue'&&!s.strikes&&spend('shields')){s.strikes=3;return done('rescued')}
  if(!s.strikes)return done()
  if(type==='undo'&&past.length){
    s.board=past.at(-1);s.past=past.slice(0,-1);s.future=[...future,board]
    return done('paper')
  }
  if(type==='redo'&&future.length){
    s.board=future.at(-1);s.future=future.slice(0,-1);s.past=[...past,board]
    return done('paper')
  }
  if(Object.keys(marks).length===p.cells.length)return done()
  if(type==='shield'&&!s.shield&&spend('shields')){s.shield=true;return done('protected')}
  if(type==='hint'){
    const step=nextStep(p,marks)
    if(!step)return done()
    const key=String(step.id)
    if(!s.coached[key]&&!spend('hints'))return done()
    s.coached={...s.coached,[key]:true}
    return done('coach',{id:step.id,proof:step.proof})
  }
  if(type==='check'){
    if(!Object.keys(notes).length)return done('noNotes')
    if(!spend('checks'))return done()
    const ids=conflicts(p,board)
    return done(ids.length?'conflict':'consistent',{ids})
  }
  if(type==='revert'&&Object.keys(notes).length){commit({marks,notes:{}});return done('paper')}
  if(type==='reveal'&&id==null){
    const free=p.cells.filter(c=>!marks[c.id])
    id=(free.find(c=>!forced(p,marks,c.id))||free[0]).id
  }
  if(!p.cells[id]||marks[id])return done()
  const left={...notes}
  delete left[id]
  if(type==='pencil'&&[I,G].includes(truth)){
    if(notes[id]!==truth)left[id]=truth
    commit({marks,notes:left})
    const ids=conflicts(p,s.board)
    return done(ids.length?'conflict':'paper',{ids})
  }
  if(type==='reveal'){
    if(!spend('reveals'))return done()
    truth=p.cells[id].truth
  }else if(type==='mark'&&[I,G].includes(truth)){
    const proof=forced(p,marks,id)
    if(!proof)return done('unproven',{id})
    if(proof!==truth){
      if(s.shield){s.shield=false;return done('saved',{id})}
      if(p.key!=='practice'){s.errors++;s.strikes--}
      return done(s.strikes?'mistake':'out',{id})
    }
  }else return done()
  const stamped={...marks,[id]:truth}
  commit({marks:stamped,notes:left})
  events.push({kind:'stamp',id,truth})
  const line=['row','col'].filter(k=>p.cells.every(c=>c[k]!==p.cells[id][k]||stamped[c.id]))
  return done(Object.keys(stamped).length===p.cells.length?'closed':line.length?'line':null,{line})
}
