import {surface,walnut,bevel,brass,box,ramp,gem,rivet,ball,emblem,glowText,star,halo,dot,path} from './craft.js'
import {tables,types,adjacent,fusion,gravity} from '../core/engine.js'
import {orb,step} from '../core/physics.js'
import {random} from '../core/rng.js'
const W=360,H=780
function cabinet(home){
  const g=surface(W,H)
  g.drawImage(walnut(W,H),0,0,W,H)
  if(home){
    for(let i=0;i<2;i++){
      g.save()
      if(i){g.translate(360,0);g.scale(-1,1)}
      bevel(g,new Path2D('M60 -8Q62 34 95 59M-10 169L23 132M-12 332Q22 366 78 383M-16 447Q32 486 78 496'),0,490,6)
      g.restore()
    }
    bevel(g,new Path2D('M-5 601H365'),596,10,5)
    const positions=[[65,103,0],[114,139,1],[49,166,2],[247,111,1],[306,161,0],
      [49,424,0],[117,473,0],[179,432,1],[235,388,0],[310,427,2]]
    for(const [x,y,c] of positions)gem(g,x,y,16,c,'',true)
    g.save();g.translate(0,147);emblem(g);g.restore()
  }else{
    box(g,0,68,360,646,8,'#19090138')
    const rim=new Path2D('M10 641V105Q10 82 33 82H327Q350 82 350 105V641')
    bevel(g,rim,75,568,15)
    for(let x=34;x<340;x+=48)rivet(g,x,82)
    for(const x of [10,350])for(let y=103;y<646;y+=48)rivet(g,x,y)
    for(let i=0;i<2;i++){
      g.save()
      if(i){g.translate(360,0);g.scale(-1,1)}
      bevel(g,new Path2D('M6 610 Q8 637 34 640 M7 115 Q8 81 42 80'),74,576,9)
      rivet(g,11,631,4);rivet(g,13,88,4)
      g.restore()
    }
    bevel(g,new Path2D('M10 705H350V658 M228 704V670 M285 704V670'),661,45,9)
    box(g,7,717,346,55,14,'#210c066b','#906138',2)
    bevel(g,new Path2D('M29 745H331'),736,18,12)
    for(let x=35;x<328;x+=10)box(g,x,739,1,x%50===5?11:7,0,'#42200d')
  }
  return g.canvas
}
function drawPeg(g,p,size){
  const color=p.wonder?2:({split:1,crit:2,magnet:0,flame:3})[p.kind]??p.color
  gem(g,p.x,p.y,size,color,p.kind)
}
function arc(g,p,q,t){
  const r=random(Math.floor(t/68)+':'+q.x)
  const line=new Path2D()
  line.moveTo(p.x,p.y)
  for(let i=1;i<12;i++){
    const x=p.x+(q.x-p.x)*i/12+(r()-.5)*10,y=p.y+(q.y-p.y)*i/12+(r()-.5)*10
    line.lineTo(x,y)
    if(i===5){line.lineTo(x+8,y+12);line.lineTo(x+17,y+11);line.moveTo(x,y)}
  }
  line.lineTo(q.x,q.y)
  g.save()
  g.shadowBlur=14;g.shadowColor=q.color===1?'#25faff':'#ffba16'
  path(g,line,null,q.color===1?'#52fcff94':'#ffbe379a',4)
  path(g,line,null,'#fffdda',1.6)
  g.restore()
}
function paddle(g,x){
  g.save()
  g.translate(x,568)
  g.rotate((180-x)*.0016)
  box(g,-5,0,10,40,3,ramp(g,0,40,brass),'#331303',2)
  halo(g,0,0,51,'39,227,255',.33)
  box(g,-37,-11,74,22,11,'#205760','#74efff',2)
  box(g,-35,-9,70,18,10,ramp(g,-10,19,['#ffe8a2','#bc813e','#fff0b3']),'#6b3610',2)
  for(const dx of [-26,26])rivet(g,dx,0,4)
  g.restore()
}
export function makeScene(canvas){
  const g=canvas.getContext('2d'),home=cabinet(true),board=cabinet(false)
  canvas.width=720;canvas.height=1560
  const sparks=[],hits=[],arcs=[]
  let burst=null,shake=0,freeze=0,lastFlash=-1000,lastStop=-1000,previous=null
  function push(e,prefs,t=performance.now()){
    const big=e.tier==='large',med=e.tier==='medium',x=e.x??180,y=e.y??300
    if(!prefs.reducedMotion){
      if(big && t-lastStop>500){freeze=8;shake=t+135;lastStop=t}
      if(!med&&!big&&t-lastStop>420){freeze=2;lastStop=t}
      const n=big?32:med?10:3
      for(let i=0;i<n&&sparks.length<144;i++){
        const a=i*2.4,r=10+Math.random()*(big?100:38)
        sparks.push({x,y,dx:Math.cos(a)*r,dy:Math.sin(a)*r,t})
      }
    }
    if(e.i!=null){
      const flash=!prefs.reducedFlash && t-lastFlash>=340
      if(flash)lastFlash=t
      hits.push({...e,t,flash})
      if(hits.length>20)hits.shift()
      if((med||big)&&!prefs.reducedFlash){
        arcs.push({...e,t,big})
        if(arcs.length>8)arcs.shift()
      }
    }
    if(big || (med&&e.gain&&(!burst||t-burst.t>800)))burst={...e,t}
  }
  function draw(s,t,prefs,aim,drag,label){
    if(previous!==s?.seed){previous=s?.seed;hits.length=arcs.length=sparks.length=0;burst=null}
    const motion=!prefs.reducedMotion
    g.setTransform(2,0,0,2,0,0)
    if(!s){
      g.drawImage(home,0,0,W,H)
      const time=motion?t:500
      for(const [x,y,dx,dy,offset] of [[214,58,-92,73,0],[181,114,91,58,.55],[76,347,63,72,.36],[280,440,-68,91,.52]]){
        const u=(time/2300+offset)%1
        g.globalAlpha=Math.min(1,Math.sin(u*Math.PI)*1.7)
        ball(g,x+dx*u,y+dy*u*u,12,dx*.65,dy*u)
      }
      g.globalAlpha=1
      return
    }
    g.drawImage(board,0,0,W,H)
    g.translate(0,96)
    if(s.practice){g.translate(0,32);g.scale(1,.95)}
    if(motion&&shake>t)g.translate(Math.sin(t)*2,Math.cos(t)*2)
    if(s.table>1){
      box(g,19,0,322,541,10,['','','#ff740039','#76064254','#d9982738','#17137252','#e95c9c51','#2d93a846','#12217670','#b6841a50','#6e3bcc50'][s.table])
    }
    for(const p of s.pegs){
      if(s.practice){
        const lit=s.practice===1?[1,2,3].includes(s.pegs.indexOf(p)):s.pegs[7]===p
        if(lit){
          halo(g,p.x,p.y,42,'255,201,48',.99)
          dot(g,p.x,p.y,21+(motion?2*Math.sin(t/220):0),null,'#fff99a',2.4)
        }
      }else if(s.phase==='place'&&p.kind==='base'){
        const good=s.pegs.some(q=>adjacent(p,q)&&fusion(s.choice,q.kind))
        dot(g,p.x,p.y,18,good?'#ffcf5444':null,good?'#ffe489':'#fff2c16b',good?2:1)
      }
      if(p.wonder)halo(g,p.x,p.y,33,'255,185,33',.85)
      drawPeg(g,p,p.wonder?16:p.kind==='base'?11:13)
    }
    if(['ready','aim'].includes(s.phase)){
      let b=orb(aim,s.guide?.vx||0)
      if(s.guide){
        halo(g,s.guide.x,10,32,'59,250,242')
        dot(g,s.guide.x,10,14,null,'#79fff2',2)
      }
      for(let i=0;i<(s.guide?110:36);i++){
        const next=step(b,s.pegs,null,gravity(s.table))
        b=next.ball
        if(!next.alive||(!s.guide&&next.hit>=0))break
        if(next.hit>=0)dot(g,s.pegs[next.hit].x,s.pegs[next.hit].y,17,null,'#6bfff4',2)
        if(i%3===0)dot(g,b.x,b.y,1.75,s.guide?'#7dfff7':'#ffe8a8')
      }
      if(s.armed)for(const dir of [-1,1])ball(g,Math.min(335,Math.max(25,aim+dir*20)),10,8)
      ball(g,aim,10,10)
    }
    for(const a of arcs){
      if(t-a.t>480||prefs.reducedFlash)continue
      const p=s.pegs[a.i]
      const targets=a.big?s.pegs.filter(q=>q!==p&&Math.hypot(q.x-p.x,q.y-p.y)<125):[s.pegs[a.from]]
      for(const q of targets)if(q&&q!==p)arc(g,p,q,motion?t:0)
    }
    for(const a of hits){
      const age=t-a.t
      if(s.practice&&a.gain&&age<700){
        glowText(g,'+'+a.gain,Math.max(48,Math.min(312,a.x)),a.y+34-(motion?age/23:0),21,92,true)
      }
      if(age>300)continue
      const p=s.pegs[a.i]
      if(a.flash && age<80&&!prefs.reducedFlash)halo(g,p.x,p.y,25,'255,250,203')
      if(motion){
        dot(g,p.x,p.y,12+age/13,null,'rgba(255,219,101,'+(1-age/300)+')')
        g.save();g.translate(p.x,p.y);g.scale(1+.2*Math.sin(age/46),1-.19*Math.sin(age/46));g.translate(-p.x,-p.y)
        drawPeg(g,p,p.wonder?16:12);g.restore()
      }
    }
    for(const b of s.balls)ball(g,b.x,b.y,9,b.vx*.2,b.vy*.2)
    paddle(g,s.paddle??115)
    if(!['place','draft'].includes(s.phase)){
      const x=Math.max(30,Math.min(330,aim)),y=drag?658:649
      box(g,x-27,y-19,54,38,12,ramp(g,y-19,38,brass),'#462108',3)
      ball(g,x,y,13)
      for(const d of [-1,1])for(let i=0;i<3;i++)box(g,x+d*(17+i*3),y-8,1.4,16,1,'#5c331b')
    }
    for(let i=sparks.length-1;i>=0;i--){
      const p=sparks[i],u=(t-p.t)/570
      if(u>=1){sparks.splice(i,1);continue}
      star(g,p.x+p.dx*u,p.y+p.dy*u+24*u*u,4*(1-u))
    }
    if(burst&&t-burst.t<1000){
      const u=(t-burst.t)/1000
      const y=burst.y<295?378:204
      g.globalAlpha=Math.min(1,(1-u)*4)
      halo(g,180,y,116,'255,163,26',.5)
      if(burst.kind){
        glowText(g,label('evolution'),180,y-22,26,290)
        glowText(g,label(burst.kind),180,y+20,37,286)
      }else if(burst.gain){
        glowText(g,'+'+burst.gain.toLocaleString('en'),180,y-16,48,268,true)
        glowText(g,'×'+burst.mult+'!',180,y+32,42,238,true)
      }else glowText(g,label(burst.type==='BOSS'?'won':'clear'),180,y,39,288,true)
      g.globalAlpha=1
    }
  }
  return {draw,push,stopped:()=>freeze>0?!!freeze--:false}
}
export function postcard(s,t){
  const g=surface(360,450,3)
  g.drawImage(walnut(360,450),0,0,360,450)
  box(g,10,10,340,430,16,'#1505014d',ramp(g,10,420,brass),4)
  glowText(g,'PegBurst',180,47,46,265)
  glowText(g,t(tables[s.table-1]),180,87,19,306)
  g.save();g.translate(20,118);g.scale(.45,.45)
  box(g,0,-8,360,580,26,'#220e0ac4','#c29358',5)
  for(const p of s.pegs)drawPeg(g,p,p.wonder?21:16)
  g.restore()
  const mvp=s.pegs.filter(p=>p.kind!=='base').reduce((a,b)=>b.hits>a.hits?b:a)
  for(const [i,str] of [t('score'),s.total.toLocaleString('en'),t('peak'),'×'+s.peak,'MVP',t(mvp.kind)].entries()){
    glowText(g,str,261,148+i*37,i%2?24:15,143)
  }
  glowText(g,t('drop'),180,404,19,290)
  return g.canvas
}
