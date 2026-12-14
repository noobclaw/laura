import {mulberry32} from '../core/rng.js'
export const pi=Math.PI, sin=Math.sin,cos=Math.cos
export function surface(w,h,d=2){
  const canvas=document.createElement('canvas')
  canvas.width=w*d
  canvas.height=h*d
  const c=canvas.getContext('2d')
  c.scale(d,d)
  return c
}
export function brush(c,seed=73,biome=0){
  const rnd=mulberry32(seed)
  const ink='#643d29',sun='#fff5bc',cream='#fff2d3'
  c.lineCap=c.lineJoin='round'
  function local(x,y,s,fn,a=0){
    c.save();c.translate(x,y);c.scale(s,s);c.rotate(a);fn();c.restore()
  }
  function grad(x,y,X,Y,...colors){
    const g=c.createLinearGradient(x,y,X,Y)
    colors.forEach((v,i)=>g.addColorStop(i/(colors.length-1),v))
    return g
  }
  function fill(v){c.fillStyle=v;c.fill()}
  function line(v,w=1){c.strokeStyle=v;c.lineWidth=w;c.stroke()}
  function oval(x,y,w,h,v,a=0){
    c.beginPath();c.ellipse(x,y,w,h,a,0,pi*2);fill(v)
  }
  function path(p,v,w=0,b=ink){
    c.beginPath()
    for(let i=0;i<p.length;i+=2)c.lineTo(p[i],p[i+1])
    if(v){c.closePath();fill(v)}
    if(w)line(b,w)
  }
  function stick(p,v,w=1){path(p,null,w,v)}
  function box(x,y,w,h,v){c.fillStyle=v;c.fillRect(x,y,w,h)}
  function shadow(x,y,w){
    for(let i=0;i<4;i++) oval(x+w*.23,y+1,w*(1-i*.12),w*(.37-i*.04),'#40250e28',.16)
  }
  function tree(x,y,s,round=false){
    local(x,y,s,()=>{
      shadow(0,0,12)
      stick([0,1,0,-23],ink,4);stick([-1,0,-1,-20],'#ad783e',1)
      if(round||biome===1||biome===4){
        const pink=biome===1||biome===4
        for(let i=0;i<12;i++){
          const u=8*cos(i*2.4)*(1-i/16),v=-16-i
          oval(u,v,7,8,grad(u-4,v-6,u+5,v+7,...(pink?['#ffe7df','#f59caa','#a6546a']:['#dae168','#85a943','#406134'])))
        }
      }else for(let i=0;i<4;i++){
        const y=-6-7*i,w=13-1.8*i
        path([-w,y-3,-w*.6,y-9,-w*.7,y-8,0,y-22,w*.55,y-9,w*.4,y-10,w,y-2,w*.48,y-3,w*.65,y,0,y+1,-w*.55,y,-w*.4,y-3],
          grad(-w,y-8,w*.6,y+1,biome===2?'#fff':'#acc958','#56843e','#244e36'),.55,'#31482777')
        stick([-w*.79,y-5,-w*.4,y-10,-w*.56,y-9,0,y-21],biome===2?'#fffdf4':'#e5e77666',1.6)
      }
    })
  }
  function windowPane(x,y){
    box(x-1,y-1,8,11,'#fff1ba');box(x,y,6,9,ink);box(x+1,y+1,4,7,'#ffc459')
    box(x+3,y,1,9,ink);box(x,y+4,6,1,ink)
  }
  function house(x,y,s,roof='#c35330'){
    local(x,y,s,()=>{
      shadow(0,-1,36)
      path([-26,-31,2,-25,2,3,-26,-4],'#edc488',1.5)
      path([2,3,2,-25,15,-43,27,-24,27,-4],grad(2,0,28,0,cream,'#edbd7d'),1.6)
      for(const u of [-25,1,26])stick([u,-26,u,u===1?2:-5],ink,2.5)
      for(const d of [0,4,23])stick([-26,-4-d,2,3-d,27,-4-d],ink,1.6)
      windowPane(-21,-21);windowPane(-10,-18)
      box(11,-16,8,16,ink);box(13,-14,5,13,'#935932');oval(17,-6,.9,.9,sun)
      windowPane(12,-31)
      path([-31,-28,-15,-51,16,-44,0,-21],grad(-19,-49,-11,-22,'#ffb362',roof,'#8b4023'),2)
      for(let j=1;j<6;j++){
        const u=-15-j*2.7,v=-51+j*3.8
        stick([u,v,u+30,v+7],'#79342299')
        for(let k=0;k<5;k++)stick([u+k*6,v+k*1.4,u+k*6+2.6,v+k*1.4-3.7],'#ffdd9555')
      }
      stick([-1,-21,15,-44,31,-24],ink,4)
      stick([-1,-23,15,-46,31,-26],biome===2?'white':'#ffc576',1.8)
      box(-10,-58,6,14,ink);box(-10,-58,4,13,'#e8b381');box(-12,-59,10,3,ink)
      stick([-12,-59,-3,-59],cream,1.3)
      for(const u of [-27,-23,25,29])oval(u,-4,4,3,'#728635')
    })
  }
  function fence(x,y,n,dx=10,dy=3){
    for(let i=0;i<=n;i++){
      const u=x+i*dx,v=y+i*dy
      if(i<n)for(const h of [3,7])stick([u,v-h,u+dx,v+dy-h],'#85502e',2.2)
      stick([u,v,u,v-10],ink,3);stick([u-1,v-4,u-1,v-10],'#ecb477',1)
    }
  }
  function steam(x,y,s,t){
    for(let i=0;i<6;i++){
      const f=(t*.36+i/6)%1
      c.globalAlpha=.68*(1-f)
      oval(x+s*(13*f+4*sin(8*f)),y-42*s*f,s*(3+10*f),s*(3+9*f),cream)
    }
    c.globalAlpha=1
  }
  function building(x,y,s,kind,t){
    local(x,y,s,()=>{
      shadow(0,0,27)
      if(kind==='steam_station'){
        house(-8,0,.86,'#53696b');train(13,-2,.55,t);return
      }
      if(kind==='sakura_shrine'){
        tree(-11,0,1,true)
        for(const u of [-11,11])stick([u,0,u,-35],'#b83c29',5)
        stick([-23,-39,-14,-36,14,-36,23,-39],ink,6)
        stick([-17,-27,17,-27],'#e65135',4)
        oval(3*sin(t*3),-22,4,6,'#ffc559');return
      }
      path([-17,0,-10,-48,10,-48,17,0,0,4],grad(-14,0,15,0,'#f4c889',cream,'#a9653f'),2)
      path([-16,-44,0,-65,16,-44,0,-40],'#b7482d',2)
      box(-3,-10,7,12,ink)
      if(kind==='windmill'){
        windowPane(-4,-24)
        local(0,-40,1,()=>{
          for(let i=0;i<4;i++){
            c.rotate(pi/2)
            path([1,-6,1,-40,9,-40,9,-9],'#ffe3a6',1.6)
            for(let j=10;j<40;j+=5)stick([2,-j,9,-j],'#a56935')
            stick([0,0,0,-42],ink,2.5)
          }
          oval(0,0,4,4,ink);oval(-1,-1,2,2,sun)
        },t*.54+.7)
      }else if(kind==='clock_tower'){
        oval(0,-32,11,11,ink);oval(0,-32,9,9,cream)
        stick([-5,-32,0,-32,7*sin(t),-32-7*cos(t)],ink,2)
      }else{
        box(-12,-26,24,9,'#c3462b')
        oval(0,-40,7,6,sun)
        path([0,-40,60*cos(t),-51,60*cos(t),-30],'#fff99899')
      }
    })
  }
  function train(x,y,s,t,a=0){
    local(x,y,s,()=>{
      shadow(0,0,24)
      box(-18,-8,36,6,'#ad4220')
      box(-12,-17,30,10,'#453635')
      box(-18,-24,13,17,'#973c24');box(-20,-26,17,4,ink)
      box(-16,-22,8,7,'#ffe991')
      box(8,-24,5,9,ink);box(6,-25,9,4,'#473730')
      for(const u of [-12,-2,11]){
        oval(u,-3,5,5,ink);oval(u,-3,3,3,'#cc7636');oval(u,-3,1,1,sun)
      }
      stick([-12,-3+sin(12*t),10,-3+sin(12*t)],cream,1.2)
      oval(17,-13,3,3,sun);steam(11,-26,1,t)
    },a)
  }
  function boat(x,y,s,t){
    local(x,y+sin(t*2)*s,s,()=>{
      oval(0,2,19,7,'#214b5266');oval(0,0,17,6,ink);oval(0,-2,17,6,'#efac52');oval(0,-2,14,4,ink)
      for(const u of [-7,0,7])stick([u,-6,u,2],'#de994c',2)
      stick([-3,-8,7,11],'#ffca6d',1.6)
    },-.37+.07*sin(t))
  }
  function rail(points,width=1){
    stick(points,'#f2cd8d',24*width);stick(points,'#a9815a',19*width)
    let last=-9
    const left=[],right=[]
    for(let i=2;i<points.length;i+=2){
      const [x,y]=points.slice(i,i+2),dx=x-points[i-2],dy=y-points[i-1]
      const l=Math.hypot(dx,dy)||1,nx=dy/l*width,ny=-dx/l*width
      last+=l
      if(last>4*width){stick([x-8*nx,y-8*ny,x+8*nx,y+8*ny],ink,2.6*width);last=0}
      left.push(x-5*nx,y-5*ny);right.push(x+5*nx,y+5*ny)
    }
    for(const side of [left,right]){stick(side,'#503930',3*width);stick(side,'#ffe4b4',1.35*width)}
  }
  function flowers(x,y,s=1){
    for(let i=0;i<7;i++){
      const u=x+rnd()*10*s,v=y+rnd()*6*s
      stick([u,v,u-1,v-3*s],'#608332',s)
      oval(u-1,v-3*s,1.45*s,1.2*s,i%2?'#fff9da':'#ffbf23')
    }
  }
  return {rnd,local,grad,oval,box,stick,path,fill,line,tree,house,building,train,steam,boat,fence,rail,flowers,shadow}
}
