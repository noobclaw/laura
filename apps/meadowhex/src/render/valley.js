import {surface,brush,cos,sin} from './craft.js'
const river=y=>183+sin(y*.034-.92)*38*Math.min(1,y/210)-Math.max(0,y-510)**1.15*.49
const track=y=>300+60*sin((y-405)/51+4.06)-Math.max(0,y-465)*.83
function landscape(){
  const c=surface(390,850,2)
  const {grad,box,tree,oval,stick,rnd,house,fence,rail,flowers}=brush(c)
  box(0,0,390,850,grad(0,0,150,810,'#cfe8ea','#f5dc80','#9dbc55','#acc758','#506c37'))
  for(let j=0;j<6;j++){
    oval(j%2?365:40,114+j*33,310,77,grad(0,35+j*32,0,150+j*32,'#dbe184','#789945'),j%2?-.17:.17)
    for(let i=0;i<65;i++){
      const x=rnd()*390
      tree(x,55+34*j+15*sin(x/55+j),.11+rnd()*.4)
    }
  }
  box(0,220,390,650,grad(0,220,0,830,'#acbf5200','#bed05d','#b4c559','#a8b949','#557635'))
  for(let i=0;i<42000;i++){
    const x=rnd()*390,y=90+rnd()*760
    oval(x,y,rnd()**6*16+.6,rnd()*1.4,i%3?'#ffffae30':'#514a151c',-.2)
  }
  for(const [x,y] of [[88,337],[94,488],[296,358]]){
    const p=[]
    for(let j=0;j<90;j++)p.push(x+22*sin(j/20),y+j)
    stick(p,'#b78246',20);stick(p,'#eec074',18);stick(p,'#ffe195',13)
  }
  const points=[]
  for(let y=65;y<780;y++)points.push(river(y),y)
  for(const [offset,color] of [[13,'#7c6a37'],[10,'#a77648'],[6,'#754a31'],[3,'#ffe1a0'],[0,'#479ba3'],[-4,'#69c0bd']]){
    for(let i=2;i<points.length;i+=2)stick(points.slice(i-2,i+2),color,Math.max(.4,offset+(i/2)**1.38*.009))
  }
  for(let i=0;i<3200;i++){
    const y=76+rnd()*560,w=(y-65)**1.38*.0045,x=river(y)+(rnd()-.5)*w*1.96
    oval(x,y,rnd()*5,.26,i%3?'#fffce762':'#00567d40',-.18)
  }
  function field(x,y,w,h){
    for(let j=0;j<h;j+=2){
      for(let i=0;i<w;i+=1.35){
        const u=x+i+j*.23,v=y+j+i*.27
        const a=4+rnd()*7
        stick([u,v,u-1,v-a],i%21<2?'#b77624':'#d99628',1.8)
        oval(u-1,v-a,.88,2.8,i%21<2?'#e5a02d':rnd()>.45?'#fff18b':'#ffcd46',-.18)
      }
    }
  }
  field(236,229,83,43);field(356,244,98,65);field(-25,337,78,62)
  field(316,551,112,75)
  const rails=[]
  for(let y=259;y<880;y++)rails.push(track(y),y)
  rail(rails,1.05)
  tree(track(259),272,1.23);tree(track(259)+12,286,.96)
  for(let i=0;i<178;i++){
    const x=rnd()*390,y=245+rnd()*565
    if(Math.abs(x-river(y))>32&&Math.abs(x-track(y))>19)flowers(x,y,.48+rnd()*.72)
  }
  house(47,135,.67);house(307,219,.7)
  for(let y=205;y<710;y+=9){
    tree(rnd()*38,y,.6+rnd()*.82,y%4===0)
    if(y<310||y>432)tree(369+rnd()*42,y,.7+rnd()*.9)
  }
  tree(61,321,1.12,true);tree(124,309,.95,true)
  fence(45,333,5,9,3);house(93,330,1.05)
  fence(241,325,5,9,3);tree(352,365,1.3,true)
  house(332,432,1.2,'#a65c30');fence(299,431,5,10,3)
  tree(53,466,1.5);house(91,491,1.33)
  fence(38,505,5,11,2);fence(93,515,2,8,-6)
  for(let j=0;j<15;j++) for(const x of [rnd()*55,302+rnd()*92])
    tree(x,636+j*17,1.3+rnd()*1.75,j%5===0)
  const light=c.createRadialGradient(72,28,0,119,76,286)
  light.addColorStop(0,'#ffefb7e8');light.addColorStop(1,'#ffed9600')
  box(0,0,390,550,light)
  box(0,0,390,850,grad(0,0,0,810,'#f4efc4aa','#ffebae12','#fff16700','#ffbd3922','#233a27bb'))
  // Fine paper grain remains fixed when the animated layers move.
  const pixels=c.getImageData(0,0,c.canvas.width,c.canvas.height)
  for(let i=0;i<pixels.data.length;i+=4){
    const v=rnd()*12-6
    for(let j=0;j<3;j++)pixels.data[i+j]+=v
  }
  c.putImageData(pixels,0,0)
  return c.canvas
}
let backdrop
export function home(c,w,h,t){
  backdrop ||= landscape()
  const {local,steam,building,train,boat,rnd,oval,stick}=brush(c)
  c.save();c.scale(w/390,h/850)
  c.drawImage(backdrop,0,0,390,850)
  building(277,324,1.14,'windmill',t)
  steam(86,270,.9,t);steam(82,413,1,t+1);steam(325,364,1.1,t+2)
  const y=543+43*sin(t*.35)
  train(track(y),y,1.15,t,-.69+.18*cos(t*.35))
  const b=565+24*sin(t*.29)
  boat(river(b),b,1.14,t)
  for(let i=0;i<85;i++){
    const y=245+(rnd()*350+t*8)%350,x=river(y)+(rnd()-.5)*(y-65)**1.38*.007
    oval(x,y,2.7,.67,'rgba(255,255,225,'+(.4+.4*sin(t*3+i))+')',-.22)
    const u=rnd()*49,v=346+rnd()*48
    stick([u,v,u+sin(t*2+i)*2,v-6],'#ffe880',1)
    oval(rnd()*390+sin(t+i)*9,180+rnd()*450+cos(i+t)*6,1.25,1.25,'#fff5abb0')
  }
  c.restore()
}
