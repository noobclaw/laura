import {random,hash} from './rng.js'
import {step,orb,clamp,LIMIT} from './physics.js'

export const types=['split','crit','magnet','flame']
export const combos={'flame+split':'meteor','crit+magnet':'coil','flame+magnet':'solar','crit+split':'nova'}
export const tables=['sunlit','copper','velvet','clockwork','royal','sakura','alpine','starlight','oasis','celestial']
export const rounds=10
export const adjacent=(p,q)=>p!==q && (p.x-q.x)**2+(p.y-q.y)**2<65**2
export const fusion=(a,b)=>combos[[a,b].sort().join('+')]
export const computeStateHash=s=>hash(JSON.stringify(s))
export const target=(round,table)=>Math.round(([13,19,25,32,40,49,59,70,83,100][(round-1)%rounds] *
  (16+3*(table-1))*1.5**Math.floor((round-1)/rounds)))*100
export const gravity=table=>[640,730,570,800,395,620,750,480,705,665][table-1]

function deal(s){
  // Keep an endless board playable after the last empty socket is filled.
  if(!s.pegs.some(p=>p.kind==='base')){
    const least=s.pegs.reduce((a,b)=>a.hits<b.hits?a:b)
    s.pegs=s.pegs.map(p=>p===least?{x:p.x,y:p.y,color:p.color,hits:0,kind:'base'}:p)
  }
  const rand=random(s.seed+':'+s.round+':'+s.rerolls)
  const pool=types.slice()
  s.offers=Array.from({length:3},()=>pool.splice(Math.floor(rand()*pool.length),1)[0])
  s.armed=false
  s.guide=null
  s.phase='draft'
  s.choice=null
  s.before=null
  s.target=target(s.round,s.table)
  s.left=3
  s.score=0
}
export function newGame(seed,table=1,options={}) {
  const {daily=false,endless=false,character=0,variant=0,starter=0}=options
  const rand=random(seed+':'+table)
  let pegs=[]
  for(let row=0;row<9;row++){
    for(let col=0;col<5+row%2;col++){
      const x=180+(col-2-(row%2)/2)*54
      const y=56+row*56+(table===3?Math.cos(col*2)*8:table===4?(col%2)*10:0)
      pegs.push({x,y,kind:'base',color:Math.floor(rand()*3),hits:0})
    }
  }
  for(const [i,index] of [2,13,25,36].entries()) pegs[index].kind=types[(i+starter)%4]
  const s={seed,table,daily,endless,character,variant,starter,round:1,pegs,balls:[],total:0,
    rerolls:0,peak:1,combo:0,paddle:null,mult:1,elapsed:0,shot:0,revived:false}
  deal(s)
  return s
}
export function practiceGame(){
  const s=newGame('practice')
  s.phase='aim'
  s.practice=1
  s.target=252
  s.left=2
  s.offers=['crit','flame','magnet']
  return s
}

// Evaluate real opening bounces on a fixed grid. Retain the best entry point and
// angle until launch so a second tap can refocus without spending inventory.
export function recommend(s){
  let best={x:180,vx:0,value:-1}
  for(let x=30;x<=330;x+=10)for(const vx of [0,-55,55]){
    let b=orb(x,vx),value=0
    for(let n=0;n<110;n++){
      const r=step(b,s.pegs,null,gravity(s.table))
      b=r.ball
      if(!r.alive)break
      if(r.hit>=0){
        const p=s.pegs[r.hit]
        value+=(p.wonder?18:p.kind==='base'?1:6)*(111-n)
      }
    }
    if(value>best.value)best={x,vx,value}
  }
  return best
}
function award(s,points) {
  const gain=Math.min(1e12,Number.MAX_SAFE_INTEGER-s.total,Math.round(points*(s.character===2?1.1:1)))
  s.score+=gain
  s.total+=gain
  return gain
}
function impact(s,b,i,events,children,visited,depth=0){
  if(visited.has(i)) return
  visited.add(i)
  const p=s.pegs[i],k=p.kind
  const has=t=>k===t || (p.wonder && p.parts.includes(t))
  s.combo++
  p.hits++
  const prev=s.mult
  const bonus=s.variant && types[(s.variant-1)%4]===k?Math.ceil(s.variant/4):0
  s.mult=Math.min(10000,s.mult+(has('crit')?2:0)+(p.wonder?3:0)+(s.combo%4===0?1:0)+bonus)
  s.peak=Math.max(s.peak,s.mult)
  if(has('magnet')){b.value=Math.min(8,b.value*2);b.polarity=120}
  const gain=award(s,(k==='base'?36:p.wonder?180:85)*s.mult*b.value)
  const mega=prev<10 && s.mult>=10
  events.push({type:mega?'BURST':'HIT',tier:mega?'large':depth || s.combo%5===0 || p.wonder?'medium':'small',
    i,x:p.x,y:p.y,combo:s.combo,gain,mult:s.mult,from:s.lastHit})
  s.lastHit=i
  if(has('split') && b.generation<(p.wonder?4:2) && !depth && !b.split) {
    b.split=true
    for(const sign of [-1,1]) children.push(orb(p.x+sign*23,sign*126,p.y,-95,b.value,b.generation+1))
  }
  if(depth<2 && (has('flame')||has('crit'))){
    const neighbors=s.pegs.map((q,j)=>j).filter(j=>adjacent(p,s.pegs[j])&&!visited.has(j))
    const chain=has('flame')?neighbors:neighbors.slice(-2)
    for(const j of chain) impact(s,b,j,events,children,visited,depth+1)
  }
}
export function pool(s,children,events){
  const free=LIMIT-s.balls.length
  s.balls.push(...children.slice(0,free))
  const extra=children.length-free
  if(extra>0){
    s.mult=Math.min(10000,s.mult+extra)
    s.peak=Math.max(s.peak,s.mult)
    events.push({type:'PULSE',tier:'medium',gain:award(s,extra*s.mult*100),mult:s.mult,x:180,y:260})
  }
}
function tick(s,events){
  const children=[],live=[]
  s.elapsed++
  for(const b of s.balls){
    const r=step(b,s.pegs,s.paddle,gravity(s.table))
    if(r.hit>=0)impact(s,r.ball,r.hit,events,children,new Set())
    if(r.rescue){
      award(s,100*s.mult)
      events.push({type:'RESCUE',tier:'medium',x:r.ball.x,y:r.ball.y})
    }
    if(r.alive)live.push(r.ball)
  }
  s.balls=live
  pool(s,children,events)
  if(s.practice===1 && s.score>0){
    s.balls=[];s.practice=2;s.phase='draft'
    return
  }
  if(s.practice===3 && s.score>=s.target)s.balls=[]
  if(s.elapsed>=900)s.balls=[]
  if(s.balls.length)return
  s.phase='aim'
  if(s.score>=s.target){
    const boss=s.round%rounds===0||!!s.practice
    events.push({type:boss?'BOSS':'CLEAR',tier:boss?'large':'medium',x:180,y:250})
    s.phase=boss&&!s.endless?'won':'clear'
  }else if(!s.left)s.phase='lost'
}
export function apply(state,a){
  let s={...state}, events=[]
  const drafting=['draft','place','ready'].includes(s.phase)
  switch(a.type){
    case 'PICK':
      if(!drafting || !s.offers.includes(a.kind) || s.phase==='ready'||(s.practice&&a.kind!=='flame'))break
      s.choice=a.kind
      s.phase='place'
      break
    case 'PLACE': {
      if(s.phase!=='place' || s.pegs[a.i]?.kind!=='base'||(s.practice&&a.i!==7))break
      s.before=state.pegs
      s.pegs=s.pegs.map(p=>({...p}))
      const p=s.pegs[a.i]
      p.kind=s.choice
      const q=s.pegs.find(q=>adjacent(p,q)&&fusion(p.kind,q.kind))
      if(q){
        p.parts=[p.kind,q.kind]
        p.kind=fusion(...p.parts)
        p.wonder=true
        q.kind='base'
        events.push({type:'EVOLUTION',tier:'large',kind:p.kind,x:p.x,y:p.y,i:a.i})
      }
      s.phase='ready'
      if(s.practice)s.practice=3
      if(s.guide)s.guide=recommend(s)
      break
    }
    case 'RESET':
    case 'UNDO':
      if(drafting&&!s.practice&&(s.before||s.phase==='place')){s.pegs=s.before||s.pegs;s.phase='draft';s.choice=null;s.before=null}
      break
    case 'REROLL':
      if(s.phase==='draft'&&!s.daily&&!s.practice){
        const armed=s.armed,guide=s.guide
        do{s.rerolls++;deal(s)}while(s.offers.every(k=>state.offers.includes(k)))
        s.armed=armed;s.guide=guide
      }
      break
    case 'GUIDE':
      if(!s.practice&&!s.daily&&['ready','aim'].includes(s.phase)&&!s.guide)s.guide=recommend(s)
      break
    case 'MULTIBALL':
      if(!s.practice&&!s.daily&&['ready','aim'].includes(s.phase))s.armed=true
      break
    case 'DROP':
      if(!['ready','aim'].includes(s.phase)||!Number.isFinite(a.x))break
      s.before=null
      s.mult=s.character===1?2:1
      s.combo=0
      s.elapsed=0
      s.lastHit=null
      s.shot++
      s.left--
      s.paddle=null
      s.phase='flight'
      const x=s.practice===1?clamp(180+54*Math.round((a.x-180)/54),126,234):s.practice===3?153:clamp(a.x,25,335)
      const vx=s.guide?.vx||0
      s.balls=[orb(x,vx,10,45,s.character===3?2:1)]
      if(s.armed)s.balls=[0,-1,1].map(dir=>orb(clamp(x+dir*20,25,335),vx+dir*46,10,45,2))
      else if(s.character===4)s.balls.push(orb(360-s.balls[0].x))
      s.armed=false;s.guide=null
      events.push({type:'LAUNCH',tier:'small',x:a.x,y:10})
      break
    case 'PADDLE':
      if(s.phase==='flight'&&Number.isFinite(a.x))s.paddle=clamp(a.x,55,305)
      break
    case 'STEP':
    case 'SKIP':
      if(s.phase==='flight'){
        s.pegs=s.pegs.map(p=>({...p}))
        const steps=a.type==='SKIP'?900:clamp(a.count||1,1,900)
        for(let n=0;n<steps&&s.phase==='flight';n++)tick(s,events)
        if(a.type==='SKIP') events=events.filter(e=>e.type!=='HIT').slice(-4)
      }
      break
    case 'NEXT':
      if(s.phase==='clear'){s.round++;deal(s)}
      break
    case 'REVIVE':
      if(s.phase==='lost'&&!s.daily&&!s.practice){s.revived=true;s.left=3;s.phase='ready';s.before=null}
      break
  }
  return {state:s,events}
}
