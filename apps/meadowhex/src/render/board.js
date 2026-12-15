import {surface,brush,cos,sin,pi} from './craft.js'
import {key,frontier,cluster} from '../core/hex.js'
import {inspect,progress} from '../core/engine.js'
const angle=pi/3
const corner=i=>[50*cos((i-.5)*angle),42*sin((i-.5)*angle)]
const center=i=>[43.3*cos(i*angle),36.37*sin(i*angle)]
const verts=Array.from({length:6},(_,i)=>corner(i)).flat()
const position=(q,r)=>[86.6*(q+r/2),63*r]
const cache=new Map()
const grass=['#acc557','#bed173','#e6f3f0','#edc068','#b7d886']
function curve(edges,type,f){
  const [a,b]=[edges.indexOf(type),edges.lastIndexOf(type)].map(center)
  return a.map((v,i)=>(v*(1-f)**2+b[i]*f*f)*1.08)
}
function base(edges,biome,seed){
  const id=edges.join()+biome+':'+seed
  if(cache.has(id))return cache.get(id)
  const c=surface(120,142,2)
  c.translate(60,80)
  const {oval,grad,path,stick,line,fill,tree,house,flowers,rail,rnd}=brush(c,seed+167,biome)
  for(let i=0;i<3;i++){
    const [x,y]=corner(i),[u,v]=corner(i+1)
    path([x,y,u,v,u,v+12,x,y+12],grad(0,y,0,y+34,'#deae62','#9c5f38','#78432a'),1,'#704329')
    stick([x,y+3,u,v+3],'#779137',5)
    stick([x,y+8,u,v+8],'#eec07655')
  }
  path(verts,grass[biome])
  c.save();c.clip()
  const palette={forest:'#739342',village:'#c2b860',wheat:'#e9b949'}
  const dense=edges.every(e=>e===edges[0])
  edges.forEach((e,i)=>{
    const [x,y]=center(i)
    if(palette[e])path([0,0,...corner(i),...corner(i+1)],palette[e])
    if(e==='wheat'){
      c.save()
      path([0,0,...corner(i),...corner(i+1)],null)
      c.clip()
      for(let j=0;j<140;j++){
        const u=x*.67+42*(rnd()-.5),v=y*.7+42*(rnd()-.5)
        stick([u,v,u-2,v-7],j%3?'#ffdc64':'#b97d21',1.35)
        oval(u-2,v-6,1,2,'#ffec96')
      }
      c.restore()
      stick(corner(i).concat([0,0]),'#98642270',1.35)
    }
    if(e==='village')stick([x,y,0,0],'#efce80',6)
  })
  for(let i=0;i<380;i++)oval(rnd()*92-46,rnd()*85-42,rnd()*1.7,.8,i%3?'#fff6bb50':'#71492325')
  path(verts,grad(-26,-34,17,43,'#fff8ae5c','#ffffb600','#684e2c38'))
  for(const type of ['river','rail'])if(edges.includes(type)){
    const points=Array.from({length:72},(_,j)=>curve(edges,type,j/71)).flat()
    if(type==='river'){
      for(const [w,v] of [[23,'#876334'],[20,'#ffda94'],[17,'#438fa0'],[14,'#71c8d0']])stick(points,v,w)
      for(let i=1;i<70;i+=4)oval(points[2*i],points[2*i+1]+rnd()*10-5,2,.6,'#dcfffa')
    }else rail(points,.79)
  }
  c.restore()
  if(!dense)edges.forEach((e,i)=>{
    const p=corner(i).concat(corner(i+1)).map(a=>a*.945)
    if(!['rail','river'].includes(e))stick(p,{meadow:'#b5d961',forest:'#447942',village:'#cd6a3b',wheat:'#ffca34'}[e],4)
  })
  path(verts,null,2,'#5b532e99');path(verts,null,.8,'#fff5a390')
  flowers(-13,17,.67);flowers(22,-10,.48)
  edges.map((e,i)=>[e,...center(i)]).sort((a,b)=>a[2]-b[2]).forEach(([e,x,y])=>{
    if(e==='forest'){
      tree(x*.68,y*.68,.67+rnd()*.23)
      tree(x*.52-6,y*.57+5,.46+rnd()*.22,seed%4===0)
    }
    if(e==='village'&&!dense)house(x*.61,y*.63,.37)
  })
  if(dense&&edges[0]==='village'){house(-5,4,.84);brush(c).fence(1,16,3,7,-2)}
  if(dense&&edges[0]==='forest')tree(0,6,1.1)
  if(cache.size>192)cache.delete(cache.keys().next().value)
  cache.set(id,c.canvas)
  return c.canvas
}
function tile(c,edges,biome,t,seed,wonder,bounce=0){
  c.drawImage(base(edges,biome,seed),-60,-80,120,142)
  const {building,boat,train,steam,stick,oval}=brush(c,seed,biome)
  if(edges[0]==='wild'){
    const {grad,path,line}=brush(c)
    c.save()
    c.shadowColor='#ffbd21';c.shadowBlur=11+4*sin(3*t)
    path(verts,grad(-20,-39,17,41,'#fff1a2','#f8bb25','#d37b0d'),3,'#fff2b2')
    c.shadowBlur=0
    path(verts.map(v=>v*.87),null,2,'#995318')
    path(verts.map(v=>v*.79),null,1.5,'#fff9bf')
    for(let i=0;i<6;i++){
      const [x,y]=center(i)
      oval(x*.84,y*.84,3,3,'#fffbd1');line('#e3880a',1)
    }
    const star=[0,-26,6,-7,25,0,6,7,0,26,-6,7,-25,0,-6,-7]
    path(star,'#fff8ca',2,'#b6620b')
    path(star.map(v=>v*.47),'#ef9b12')
    for(let j=0;j<4;j++){
      const a=j*pi/2+.78
      const size=.075+.05*sin(4*t+j)
      path(star.map((v,i)=>v*size+20*(i%2?sin(a):cos(a))),'#fffde0')
    }
    c.restore()
  }
  if(wonder)building(0,8-bounce,.78,wonder,t)
  else if(edges.includes('rail')||edges.includes('river')){
    const isRail=edges.includes('rail'),type=isRail?'rail':'river'
    const f=.5+.34*sin(t*.74+seed),[x,y]=curve(edges,type,f),[u,v]=curve(edges,type,f+.01)
    if(isRail) train(x,y-bounce,.52,t,Math.atan((v-y)/(u-x||.001))*.58)
    else {
      boat(x,y-bounce,.41,t)
      for(let i=0;i<5;i++){
        const [u,v]=curve(edges,'river',(t*.12+i/5)%1)
        oval(u,v,2+sin(t*3+i),.64,'#ffffe2cc')
      }
    }
  }else if(edges.every(e=>e==='village'))steam(-11,-44,.55,t)
  if(edges.every(e=>e==='meadow')&&seed%2===0){
    const bob=sin(t*2+seed)
    oval(6,2,11,4,'#49321644')
    stick([-3,2,-3,-5,4,-5,4,2],'#5b402b',2)
    oval(0,-6,8,6,'#fff6d9')
    oval(6,-5+bob,4,4,'#664637')
    oval(7,-6+bob,1,1,'#fff')
  }
  edges.forEach((e,i)=>{
    if(e!=='wheat')return
    const [x,y]=center(i)
    for(let j=-3;j<=3;j++){
      const u=x*.67+j*2,v=y*.7+sin(j)*4
      stick([u,v,u+sin(t*2+j*.21)*2,v-5],'#fff596',1.25)
    }
  })
}
export function tray(canvas,edges,biome){
  const c=canvas.getContext('2d')
  canvas.width=240;canvas.height=240
  c.translate(120,120);c.scale(2.32,2.14)
  tile(c,edges,biome,0,0)
}
export function layout(s,w,h,cam,print=false){
  const all=Object.values(s.board).map(({q,r})=>position(q,r))
  const xs=all.map(v=>v[0]),ys=all.map(v=>v[1])
  const left=Math.min(...xs),right=Math.max(...xs),top=Math.min(...ys),bottom=Math.max(...ys)
  // Fit the touchable outer ring as well as the occupied tiles.
  const padding=print?152:272
  const z=Math.max(print?0:.28,Math.min(w/(right-left+padding),h*.6/(bottom-top+(print?146:240)),print?2.2:1.6))*cam.zoom
  cam.x=Math.min(w*.42+z*(right-left)/2,Math.max(-w*.42-z*(right-left)/2,cam.x))
  cam.y=Math.min(h*.26+z*(bottom-top)/2,Math.max(-h*.26-z*(bottom-top)/2,cam.y))
  const x=w*.5+cam.x-(left+right)/2*z,y=h*.49+cam.y-(top+bottom)/2*z
  return {z,print,project(q,r){const [u,v]=position(q,r);return [x+u*z,y+v*z]}}
}
export function closest(s,view,x,y,empty=true){
  let best=null,d=(empty?64:48)*view.z
  const items=pieces(s.board)
  const options=empty?available:items.map(v=>[v.q,v.r])
  for(const [q,r] of options){
    const [u,v]=view.project(q,r),dist=Math.hypot(x-u,(y-v)*1.13)
    if(dist<d){d=dist;best={q,r}}
  }
  return best
}
let paper,paperKey
let lastBoard,sorted,available
function pieces(map){
  if(lastBoard!==map){
    lastBoard=map
    sorted=Object.values(map).sort((a,b)=>a.r-b.r)
    available=frontier(map)
  }
  return sorted
}
function ground(w,h,b){
  const id=[w,h,b].join()
  if(id===paperKey)return paper
  const c=surface(w,h,1),{grad,box,rnd,oval,flowers}=brush(c)
  const tint=['#c8c876','#e8c093','#b6d4d8','#edbd68','#edb393'][b]
  box(0,0,w,h,grad(0,0,0,h,'#f4e6ce','#f1e1bd',tint,tint,tint,'#f1dfbe','#f9ebd1'))
  for(let i=0;i<16000;i++){
    const x=rnd()*w,y=rnd()*h
    c.globalAlpha=Math.max(0,1-Math.abs(y/h-.5)*2.6)
    oval(x,y,rnd()**10*w*.025+.8,rnd()*2.3,i%4?'#ffffd530':'#75662e20',-.3)
    if(i%160===0)flowers(x,y,w/580)
  }
  paperKey=id
  return paper=c.canvas
}
// A tap must land in the intended hex. Dragging uses a larger magnetic radius.
export function tappedSlot(s,view,x,y){
  const p=closest(s,view,x,y)
  if(!p)return null
  const [u,v]=view.project(p.q,p.r)
  const dx=Math.abs(u-x)/view.z,dy=Math.abs(v-y)/view.z
  return dx<=43.31&&dy<=42-dx*21/43.3?p:null
}

export function questBadges(s,view){
  return s.quests.map(task=>{
    const {q,r}=s.board[task.id]
    const [x,y]=view.project(q,r)
    const count=progress(s,task)
    return {x,y:y-30*view.z-21,task,count,
      label:task.kind==='exact'?'='+task.goal:count+'/'+task.goal}
  })
}

function badge(c,pen,info,t,highlight){
  const {x,y,task,count,label}=info
  const {local,oval,stick,path,tree,house,grad,line}=pen
  const near=count===task.goal-1
  local(x,y,1+(near?.045*sin(t*3):0),()=>{
    c.shadowColor='#50321670';c.shadowBlur=7;c.shadowOffsetY=3
    path([-7,15,0,29,7,15],'#fff1c9',2,'#96622f')
    oval(0,0,22,22,'#fff4d2')
    c.shadowBlur=c.shadowOffsetY=0
    line(highlight?'#fff7ad':'#83532d',1.4)
    if(highlight){
      const r=26+2*sin(t*4)
      oval(0,0,r,r,'#ffd74633');line('#ffb720',3)
    }
    oval(0,0,19,19,grad(0,-18,0,18,'#fffdf0','#ffecbd'));line('#dcc79a',3.2)
    c.beginPath();c.arc(0,0,19,-pi/2,-pi/2+2*pi*Math.min(1,count/task.goal))
    line('#e79b13',3.5)
    switch(task.type){
      case 'forest':tree(-2,1,.38);tree(4,1,.28);break
      case 'village':house(0,1,.31);break
      case 'wheat':
        local(0,-6,1,()=>{
          stick([0,8,0,-7],'#9b6221',1.5)
          for(const d of [-1,1])for(let j=0;j<3;j++){
            oval(d*3,4-j*4,2,3.5,'#efa91e',d*.8);line('#ab6817',.85)
          }
          oval(0,-7,2,3.2,'#ffd344');line('#ab6817',.85)
        },.45)
        break
      case 'river':
        for(const y of [-10,-5,0])stick([-9,y,-5,y-2,0,y,5,y-2,9,y],'#3498b7',2.6)
        break
      case 'rail':
        for(const y of [-11,-6,-1])stick([-8,y,8,y],'#ac7239',2.4)
        for(const d of [-1,1])stick([d*4,-13,d*5,1],'#443c32',2.3)
    }
    c.textAlign='center';c.fillStyle='#59351d';c.font='800 12px system-ui,sans-serif'
    c.fillText(label,0,13,27)
  })
}

function targetRing(c,pen,view,target,t){
  const pulse=(sin(t*3)+1)/2
  pen.local(...view.project(target.q,target.r),view.z,()=>{
    c.shadowColor='#ffad05';c.shadowBlur=9+8*pulse
    pen.path(verts,'#ffd35973',7,'#eca51b')
    pen.path(verts,null,3,'#fffad4')
    c.beginPath();c.arc(0,0,22+7*pulse,0,pi*2)
    pen.line('#fff6b8',3)
    pen.oval(0,0,7,7,'#fff8df')
  })
}

export function board(c,w,h,s,view,t,ghost,fx,guide=null){
  c.drawImage(ground(w,h,s.biome),0,0)
  const pen=brush(c)
  const {local,path,stick,oval,grad,box,rnd}=pen
  const z=view.z
  const items=pieces(s.board)
  for(const {q,r} of items){
    const [x,y]=view.project(q,r)
    oval(x+6*z,y+16*z,50*z,39*z,'#69391230')
  }
  if(!view.print){
    for(const [q,r] of available){
      const [x,y]=view.project(q,r)
      if(x<-50*z||x>w+50*z||y<-50*z||y>h+50*z)continue
      local(x,y,z,()=>{
        const legal=inspect(s.board,q,r,s.active).valid
        c.setLineDash([5/z,4/z])
        path(verts.map(n=>n*.92),legal?'#fff9dd45':'#e6c09925',1.45/z,legal?'#8463309e':'#9e794759')
      })
    }
  }
  for(const {q,r,edges} of items){
    const [x,y]=view.project(q,r),id=key(q,r)
    if(x<-65*z||x>w+65*z||y<-65*z||y>h+100*z)continue
    const f=fx?.id===id?fx.age:2
    const bounce=f<.55&&!fx?.still?sin(f*5.71)*Math.exp(-3*f):0
    local(x,y,z*(1+.12*bounce),()=>tile(c,edges,s.biome,t,(q*41+r*11)&7,s.landmarks[id],bounce*30))
  }
  if(guide?.target&&(!ghost||ghost.suggested))targetRing(c,pen,view,guide.target,t)
  if(ghost?.beacon)targetRing(c,pen,view,ghost,t)
  if(ghost&&s.quests.length){
    const task=s.quests[0]
    for(const id of cluster(s.board,task.id,task.type)){
      const {q,r}=s.board[id]
      local(...view.project(q,r),z,()=>path(verts,'#ffdf4328',2.5,'#fff7a1'))
    }
  }
  if(ghost?.free)local(ghost.x,ghost.y,z,()=>{
    c.globalAlpha=.75
    tile(c,s.active,s.biome,t,1)
  })
  else if(ghost)local(...view.project(ghost.q,ghost.r),z,()=>{
    const {hits,bad,valid}=inspect(s.board,ghost.q,ghost.r,s.active)
    c.globalAlpha=.78;tile(c,s.active,s.biome,t,1);c.globalAlpha=1
    path(verts,null,ghost.beacon?5:3,!valid?'#d75136':ghost.beacon?'#ffdb42':'#fff7c9')
    if(ghost.beacon){
      const y=-45-4*sin(4*t)
      path([-9,y-8,0,y,9,y-8,0,y-5],'#ffbc16',2,'#fffeda')
    }
    for(const i of hits){
      const p=corner(i).concat(corner(i+1))
      c.shadowColor=hits.length>=3?'#ffb600':'#28db61';c.shadowBlur=9
      stick(p,hits.length>=3?'#df9002':'#007245',Math.max(10,7/z))
      stick(p,hits.length>=3?'#fff371':'#75ff88',Math.max(6,4/z))
    }
    c.shadowBlur=0
    if(valid){
      const tag=(x,y,label,gold)=>local(x,y,Math.min(2,1/z),()=>{
        c.font='bold 11px system-ui';c.textAlign='center'
        oval(0,0,label==='+120'?21:15,9,gold?'#935610':'#00643c')
        pen.line(gold?'#ffe279':'#b0ff9b',1.5)
        c.fillStyle='#fffde3'
        c.fillText(label,0,4)
      })
      // Keep opposite badges apart when a six-way bonus fills the center.
      const spread=hits.length===6?Math.max(1,Math.min(2,1/z)):1
      for(const i of hits)tag(...center(i).map(v=>v*spread),'+10',hits.length>=3)
      if(hits.length===6)tag(0,0,'+120',true)
    }
    if(!valid){
      for(const i of bad){
        stick(corner(i).concat(corner(i+1)),'#ce362e',10)
        local(...center(i),1,()=>{
          for(const d of [-1,1])stick([-6,d*6,6,-d*6],'#fff1df',3)
        })
      }
      oval(0,0,17,17,'#fff7ebec')
      for(const d of [-1,1])stick([-8,d*8,8,-d*8],'#c54734',5)
    }
  })
  if(!view.print)for(const info of questBadges(s,view))badge(c,pen,info,t,guide?.step===3)
  if(!view.print&&fx?.finished?.whole&&fx.age<.95){
    const [done]=questBadges({...s,quests:[fx.finished]},view)
    done.y-=fx.still?24:fx.age*30
    badge(c,pen,done,t,true)
  }
  if(!fx||fx.age>1.6)return
  const [x,y]=view.project(fx.q,fx.r),a=fx.age
  local(x,y,Math.min(1.5,z),()=>{
    c.globalAlpha=Math.min(1,(1.6-a)*2)
    if(fx.tier===2&&!fx.dim){
      box(-49,-260,98,265,grad(0,-260,0,0,'#fff39900','#ffef83ab'))
      c.shadowColor='#ffbc15';c.shadowBlur=18
      path(verts,'#ffdd5b61',6,'#ffe251');path(verts,null,2,'#fff')
      if(!fx.still){oval(0,1,44+a*30,39+a*22,'#ffef831a');brush(c).line('#fff7bc',2)}
    }
    if(!fx.still&&!fx.dim)for(let j=0;j<[4,10,34][fx.tier];j++){
      const u=rnd()-.5,v=rnd()
      local(u*(65+a*56),-v*(40+110*a)-12,1+rnd()*3,()=>path([-1,0,-.18,-.19,0,-1.5,.2,-.2,1,0,.2,.2,0,1.5,-.2,.2],'#fffccd'))
    }
    if(fx.label){
      c.textAlign='center';c.font='bold 23px Georgia,serif';c.lineWidth=4
      c.strokeStyle='#965021';c.fillStyle='#fff3aa'
      const offset=fx.finished?.whole?-158:fx.wonder?-124:-96
      fx.label.split('|').forEach((line,i)=>{
        c.strokeText(line,0,offset+26*i,195);c.fillText(line,0,offset+26*i,195)
      })
    }
  })
}
export function postcard(s,t){
  const c=surface(1080,1350,1)
  board(c,1080,1350,s,layout(s,1080,1350,{x:0,y:0,zoom:1.02},true),2)
  c.textAlign='center';c.fillStyle='#704228'
  for(const [text,y,size] of [[t('title'),115,76],[t('artist'),204,46],[t('score')+'  '+s.score,1150,58],
      [t('matches')+'  '+s.matches+'     ·     '+t('atlas')+'  '+Object.keys(s.landmarks).length,1228,40]]){
    c.font='bold '+size+'px Georgia,serif';c.fillText(text,540,y,990)
  }
  return c.canvas.toDataURL('image/png')
}
