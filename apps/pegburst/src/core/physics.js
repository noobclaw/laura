export const DT=1/60, LIMIT=48, FLOOR=568, WIDTH=360
export const clamp=(x,a,b)=>Math.max(a,Math.min(b,x))
export function orb(x,vx=0,y=10,vy=45,value=1,generation=0) {
  return {x,y,vx,vy,value,generation,age:0,rescued:false,last:-1,cool:0}
}
// Coordinates are in board units. Velocities are units per second.
export function step(ball,pegs,paddle,gravity) {
  const b={...ball}
  b.age++
  b.cool--
  if(b.polarity>0)b.polarity--
  b.vy+=gravity*DT
  for(const p of pegs) {
    if(b.polarity>0)break
    if(p.kind!=='magnet' && p.kind!=='solar' && p.kind!=='coil') continue
    const dx=p.x-b.x, dy=p.y-b.y, d=dx*dx+dy*dy
    if(d<9100 && d>1) {
      b.vx+=dx*DT*23
      b.vy+=dy*DT*12
    }
  }
  b.vx=clamp(b.vx,-320,320)
  b.vy=clamp(b.vy,-380,490)
  b.x+=b.vx*DT
  b.y+=b.vy*DT
  if(b.x<24 || b.x>336) {
    b.x=clamp(b.x,24,336)
    b.vx*=-.92
  }
  if(b.y<8){b.y=8;b.vy=Math.abs(b.vy)}
  let hit=-1,rescue=false
  for(let i=0;i<pegs.length;i++) {
    const p=pegs[i],dx=b.x-p.x,dy=b.y-p.y,d2=dx*dx+dy*dy
    const radius=p.wonder?24:19
    if(d2>=radius*radius)continue
    const d=Math.sqrt(d2)||1,nx=dx/d,ny=dy/d,v=nx*b.vx+ny*b.vy
    if(v>=0)continue
    b.x=p.x+nx*radius
    b.y=p.y+ny*radius
    b.vx-=1.67*v*nx
    b.vy-=1.67*v*ny
    if(Math.abs(b.vx)<32)b.vx+=((b.age+i)%2?1:-1)*53
    if(b.last!==i || b.cool<=0){hit=i;b.last=i;b.cool=12}
    break
  }
  if(!b.rescued && paddle!==null && ball.y<FLOOR && b.y>=FLOOR && Math.abs(b.x-paddle)<43){
    rescue=b.rescued=true
    b.y=FLOOR-1
    b.vy=-440
    b.vx=(b.x-paddle)*5
  }
  return {ball:b,hit,rescue,alive:b.y<614 && b.age<630}
}
