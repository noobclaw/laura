import {random} from '../core/rng.js'
export function surface(w,h,d=2){
  const c=document.createElement('canvas')
  c.width=Math.round(w*d);c.height=Math.round(h*d)
  const g=c.getContext('2d')
  g.scale(d,d)
  return g
}
export function ramp(g,y,h,colors){
  const f=g.createLinearGradient(0,y,0,y+h)
  colors.forEach((color,i)=>f.addColorStop(i/(colors.length-1),color))
  return f
}
export const brass=['#fff1ad','#bd803d','#69401f','#d89c50','#ffe6a0','#a86b30']
export function path(g,p,fill,stroke,width=1){
  if(fill){g.fillStyle=fill;g.fill(p)}
  if(stroke){g.strokeStyle=stroke;g.lineWidth=width;g.stroke(p)}
}
export function box(g,x,y,w,h,r,...args){
  const p=new Path2D()
  p.roundRect(x,y,w,h,r);path(g,p,...args)
}
export function dot(g,x,y,r,...args){
  const p=new Path2D()
  p.arc(x,y,r,0,Math.PI*2);path(g,p,...args)
}
export function halo(g,x,y,r,rgb,a=1){
  const grad=g.createRadialGradient(x,y,0,x,y,r)
  grad.addColorStop(0,'rgba('+rgb+','+a+')')
  grad.addColorStop(1,'rgba('+rgb+',0)')
  g.fillStyle=grad;g.fillRect(x-r,y-r,r*2,r*2)
}
export function glowText(g,str,x,y,size,w,burst=false){
  g.save()
  g.translate(x,y)
  if(burst){g.rotate(-.115);g.transform(1,0,-.15,1,0,0)}
  g.textAlign='center';g.textBaseline='middle'
  g.font='1000 '+size+'px "Arial Black", "Segoe UI", sans-serif'
  g.lineJoin='round'
  g.lineWidth=size*.11;g.strokeStyle='#371704'
  g.shadowColor=burst?'#ffa722':'#160800';g.shadowBlur=burst?22:8;g.shadowOffsetY=5
  g.strokeText(str,0,2,w)
  g.shadowBlur=g.shadowOffsetY=0
  g.fillStyle='#975124';g.fillText(str,0,2.5,w)
  g.fillStyle=ramp(g,-size*.43,size*.8,['#fffce3','#ffe18b','#ebb355','#ffeb9b'])
  g.fillText(str,0,0,w)
  g.strokeStyle='#ffefa480';g.lineWidth=.65;g.strokeText(str,0,0,w)
  g.restore()
}
// Grain follows a warped field of growth rings around knots, with independent pores.
export function walnut(w,h,seed='cabinet'){
  const g=surface(w,h),rand=random(seed),W=g.canvas.width,H=g.canvas.height
  const img=g.createImageData(W,H),d=img.data
  const grain=Array.from({length:2048},()=>rand()-.5)
  for(let j=0;j<H;j++){
    const y=j/2,wave=Math.sin(y*.019)*4.5+Math.sin(y*.07)*.43
    for(let i=0;i<W;i++){
      const x=i/2,dx=x-121,dy=(y-360)*.42,rad=dx*dx+dy*dy
      const v=x+wave*Math.sin(x*.037)+4*Math.sin(y*.007+x*.044)+
        17*dx/(5+Math.sqrt(rad))*Math.exp(-rad/1100)+.27*rand()
      const phase=v*.75+2*Math.sin(v*.28)+.45*Math.cos(v*.54+y*.026)
      const l=1-.41*((x/w-.5)**2*4+(y/h-.43)**2*2)
      const t=(grain[(Math.floor(v*2)+2048)%2048]*13+grain[Math.floor(x/38)]*9+
        Math.sin(phase)*3+Math.sin(v*5)*2-13*Math.max(0,Math.cos(phase))**14+
        Math.sin(v*.14)*4+rand()*13-6-30*Math.exp(-rad/54))*l
      const k=(j*W+i)*4
      d[k]=109*l+t;d[k+1]=61*l+t*.75;d[k+2]=39*l+t*.54;d[k+3]=255
    }
  }
  g.putImageData(img,0,0)
  const shade=g.createRadialGradient(w*.52,h*.4,40,w*.5,h*.43,h*.69)
  shade.addColorStop(0,'#ffcd8217');shade.addColorStop(1,'#100402ba')
  g.fillStyle=shade;g.fillRect(0,0,w,h)
  return g.canvas
}
export function rivet(g,x,y,r=3){
  dot(g,x,y+.7,r+.8,'#3a1a0a')
  dot(g,x,y,r,ramp(g,y-r,r*2,['#ffecac','#ac7137','#714527','#daa460']))
  dot(g,x-.7,y-r*.44,r*.29,'#fff1c5')
}
export function bevel(g,p,y,h,w=6){
  g.save()
  g.lineCap=g.lineJoin='round'
  g.shadowColor='#180600';g.shadowBlur=12;g.shadowOffsetY=6
  path(g,p,null,'#2d1305',w+3)
  g.shadowBlur=g.shadowOffsetY=0
  path(g,p,null,'#ffdb86',w+1)
  path(g,p,null,'#74421f',w-.4)
  path(g,p,null,ramp(g,y,h,brass),w-2)
  g.restore()
}
export function emblem(g){
  const plaque=new Path2D('M24 137V74 Q38 72 42 59H69L76 51H99 Q180 4 261 51H284L291 59H318Q322 72 336 74V137 Q322 140 318 155H280L273 163H256 Q180 204 104 163H87L80 155H42 Q38 141 24 137Z')
  g.save()
  g.shadowBlur=19;g.shadowOffsetY=12;g.shadowColor='#160701'
  path(g,plaque,'#230e06','#210c05',9)
  g.shadowBlur=g.shadowOffsetY=0
  path(g,plaque,ramp(g,28,155,['#a56838','#693317','#4a210e','#723518','#451d0b']),'#ac7345',6)
  const rand=random('plaque')
  g.save();g.clip(plaque)
  for(let n=0;n<480;n++){
    const y=rand()*190
    path(g,new Path2D('M10 '+y+'q120 '+(rand()*10-5)+' 340 0'),null,rand()<.5?'#35120129':'#ffb55715',rand())
  }
  g.restore()
  path(g,plaque,null,'#421c0f',3)
  path(g,plaque,null,'#efb76a',1)
  for(const reverse of [false,true]){
    g.save()
    if(reverse){g.translate(0,212);g.scale(1,-1)}
    for(const flip of [false,true]){
      g.save()
      if(flip){g.translate(360,0);g.scale(-1,1)}
      const curl=new Path2D('M98 65 C122 72 143 41 159 54 C166 63 153 65 154 58 M132 61 Q141 53 144 61')
      bevel(g,curl,51,16,3)
      g.restore()
    }
    gem(g,180,54,10,1,'',true)
    g.restore()
  }
  for(const x of [39,321])rivet(g,x,106,3.5)
  glowText(g,'PegBurst',180,101,62,254)
  g.restore()
}
const palettes=[
 ['#abcfff','#539ffe','#1949bb','#102377','56,113,255'],
 ['#d1ffff','#56f7ff','#009fb7','#00506e','44,236,255'],
 ['#ffffb8','#ffca42','#f6880a','#ae3800','255,161,11'],
 ['#ffe4ae','#ff9360','#ea4328','#881317','255,80,12']
]
export const marks={split:'✧',magnet:'◎',flame:'♨',crit:'ϟ',meteor:'☄',nova:'✦',solar:'☀',coil:'ϟ'}
function polygon(r,n,rot){
  return Array.from({length:n},(_,i)=>[r*Math.sin(rot+i*2*Math.PI/n),-r*Math.cos(rot+i*2*Math.PI/n)])
}
function facet(g,pts,color,stroke){
  const p=new Path2D()
  for(const [x,y] of pts)p.lineTo(x,y)
  p.closePath()
  path(g,p,color,stroke,.45)
}
const gems=new Map()
export function gem(g,x,y,r,color,kind='',free=false){
  const id=[color,kind,free].join()
  if(!gems.has(id)){
    const c=surface(88,88,2.5),a=palettes[color],R=16
    c.translate(44,44)
    halo(c,0,1,42,'16,5,2',1)
    halo(c,0,0,38,a[4],free?.65:.43)
    if(!free){
      dot(c,0,2,R+4,'#1f0a02')
      dot(c,0,0,R+3,ramp(c,-18,36,brass),'#371a06',1)
      dot(c,0,0,R+.2,'#2c1409','#ffdf8e',.95)
    }
    const n=free?6:10,outer=polygon(R,n,0),inner=polygon(10,n,.28)
    facet(c,outer,ramp(c,-16,32,[a[0],a[2],a[3],a[1]]),a[0])
    for(let i=0;i<n;i++){
      const j=(i+1)%n
      facet(c,[outer[i],inner[i],outer[j]],a[[0,2,1,0,1,2,3,2,1,2][i]]+'c9',a[0]+'bb')
      facet(c,[inner[i],inner[j],outer[j]],a[(i+2)%4]+'a0',a[0]+'80')
    }
    facet(c,inner,ramp(c,-10,19,[a[3],a[2],a[1]]),a[0])
    halo(c,-5,-7,10,'255,255,255',.85)
    dot(c,-6,-9,1.7,'#fff')
    halo(c,5,9,9,a[4])
    if(marks[kind]){
      c.font='bold 23px Segoe UI Symbol, sans-serif'
      c.textAlign='center';c.textBaseline='middle'
      c.lineWidth=3;c.strokeStyle='#381907'
      c.strokeText(marks[kind],0,0,25)
      c.fillStyle='#fffada';c.fillText(marks[kind],0,0,25)
    }
    gems.set(id,c.canvas)
  }
  g.drawImage(gems.get(id),x-r*2.75,y-r*2.75,r*5.5,r*5.5)
}
export function star(g,x,y,r){
  g.save();g.translate(x,y)
  halo(g,0,0,r*2,'255,172,30',.7)
  facet(g,polygon(r,8,0).map(([x,y],i)=>i%2?[x*.18,y*.18]:[x,y]),'#fff6bd')
  g.restore()
}
export function ball(g,x,y,r=11,dx=0,dy=0){
  g.save();g.translate(x,y);g.rotate(Math.atan2(dy,dx))
  const length=Math.min(85,Math.hypot(dx,dy))
  if(length>2){
    const grad=g.createLinearGradient(-length,0,0,0)
    grad.addColorStop(0,'#ffad2200');grad.addColorStop(1,'#ffdd66dc')
    for(const w of [1.15,.61,.16]){
      const p=new Path2D()
      p.moveTo(0,r*w);p.quadraticCurveTo(-length*.72,r*w*.7,-length,-10)
      p.quadraticCurveTo(-length*.72,-r*w*1.4,0,-r*w)
      g.globalAlpha*=.73;path(g,p,grad);g.globalAlpha/=.73
    }
    for(let i=1;i<8;i++)star(g,-length*i/8,Math.sin(i*13.6)*7-5,1.9-i*.12)
  }
  g.restore()
  halo(g,x,y,r*3.4,'255,159,10',.85)
  const grad=g.createRadialGradient(x-r*.4,y-r*.45,0,x,y,r)
  ;['#fff','#ffef93','#ffc542','#ae570c','#ffdd6c'].forEach((v,i)=>grad.addColorStop(i/4,v))
  dot(g,x,y,r,grad,'#fff1a3',1.3)
  star(g,x-r*.45,y-r*.48,r*.47)
}
