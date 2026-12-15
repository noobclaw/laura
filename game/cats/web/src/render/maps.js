/* Shared metric plan. The local server reads only data and pure round helpers. */
(function (api) {
  'use strict';
  if(typeof module==='object')api.mapManifest=require('../../data/maps-manifest.js').mapManifest;
  api.maps=api.mapManifest.map(e=>e.id);
  if(typeof module==='object')api.layouts=require('./unity_scenes/plans.js').layouts;
  api.mapViews={
    house:[[3.55,2.65,8.41],[-.8,1.0,3.2],66],
    market:[[.25,3.18,8.25],[-2.4,2.1,-.45],73],
    gallery:[[-1.8,4.12,10.62],[0,.62,-3.8],63],
    garden:[[-2,6.8,11],[0,1.55,-2],70],
    street:[[11,5.0,2.8],[2.7,2.3,-2.3],77]
  };
  const cs=.25;
  // Test continuous slabs instead of three isolated rays (thin rails can
  // fall between rays). Only ordinary steps may enter the lower slab.
  api.bodyOverlap=function(p,y,height,step){
    const low=y+.001,high=y+height;
    if(p.y0>=high || p.y1<=low)return false;
    // Clip each slice against the solid. The head clearance is needed
    // even for a thin horizontal shelf between the usual sample heights.
    const knee=y+height*.30,shoulder=y+height*.78;
    const floor=p.noTop?low:y+step+.00001;
    return (p.y0<knee && p.y1>floor) ||
      (p.y0<shoulder && p.y1>Math.max(knee,floor)) ||
      (p.y0<high && p.y1>Math.max(shoulder,floor));
  };
  // A low cat moves out from under the edge before growing at the endpoint.
  api.restoreSweep=function(old,next,step){
    return old.pose!=='stand' && next.pose==='stand' && !old.cling && !next.cling &&
      old.height>=.18 && old.height<next.height && Math.abs(old.y-next.y)<=step+.08 &&
      Math.hypot(old.x-next.x,old.z-next.z)<=.580001;
  };
  api.pushOut=function(P, x, z, r, y0, y1, out, qx, qz, step) { // a circle against the solids between two heights: moved out along the shortest way
    var hit = null;
    for (var i = 0; i < P.length; i++) { var p = P[i]; if (!api.bodyOverlap(p,y0-step,y1-y0+step,step)) continue; if (x < p.x0 - r || x > p.x1 + r || z < p.z0 - r || z > p.z1 + r) continue;
      var cx = x < p.x0 ? p.x0 : x > p.x1 ? p.x1 : x, cz = z < p.z0 ? p.z0 : z > p.z1 ? p.z1 : z, ex = x - cx, ez = z - cz, d2 = ex * ex + ez * ez;
      if (d2 >= r * r) continue; hit = p;
      if (d2 > 1e-10) { var d = Math.sqrt(d2), k = (r - d) / d; x += ex * k; z += ez * k; }
      else { // the centre itself is inside (a thin post entered in one step): go back out on the side it came from, never pop through to the far side
        var done = false; if (qx != null) { var bx = qx < p.x0 ? p.x0 : qx > p.x1 ? p.x1 : qx, bz = qz < p.z0 ? p.z0 : qz > p.z1 ? p.z1 : qz, fx2 = qx - bx, fz2 = qz - bz, fl = Math.hypot(fx2, fz2); if (fl > 1e-6) { x = bx + fx2 / fl * r; z = bz + fz2 / fl * r; done = true; } }
        if (!done) { var l = x - p.x0, rr = p.x1 - x, n = z - p.z0, f = p.z1 - z, m = Math.min(l, rr, n, f); if (m === l) x = p.x0 - r; else if (m === rr) x = p.x1 + r; else if (m === n) z = p.z0 - r; else z = p.z1 + r; } } }
    out[0] = x; out[1] = z; return hit;
  };

  // Only structural faces can back a prop. Extending a box to one face
  // can expose a second seam at the corner. Repeat until bounds are stable.
  function sealGaps(blocks,bounds){
    const walls=blocks.filter(p=>p.wall||p.kind==='wall'||p.kind==='building');
    let changed;
    do {
      changed=false;
      for(const p of blocks){
        if(p.walkableTop||p.wall)continue;
        const box={...p};
        function seal(axis,side,face){
          const edge=axis+side,gap=(face-box[edge])*(side?1:-1);
          if(gap<0||gap>=.52-1e-8)return;
          const next=(side?Math.max:Math.min)(p[edge],face);
          if(next!==p[edge])changed=true;
          p[edge]=next;
          p.noTop=p.byWall=true;
        }
        for(const axis of ['x','z']){
          const other=axis==='x'?'z':'x';
          for(const side of [0,1])seal(axis,side,bounds[axis+side]);
          for(const w of walls){
            if(w===p||w.y0>=box.y1||w.y1<=box.y0||
               w[other+'1']<=box[other+'0']||w[other+'0']>=box[other+'1'])continue;
            seal(axis,0,w[axis+'1']);seal(axis,1,w[axis+'0']);
            if(w[axis+'0']<box[axis+'1']&&w[axis+'1']>box[axis+'0'])p.noTop=p.byWall=true;
          }
        }
        if(p.byWall)p.maxClimbY=Math.min(p.maxClimbY,p.y1-.06);
      }
    }while(changed);
  }
  function prepare(id,L){
    const b=L.bounds,nx=Math.round((b.x1-b.x0)/cs),nz=Math.round((b.z1-b.z0)/cs),layer=nx*nz;
    const ok=new Uint8Array(layer*2),g=new Float32Array(ok.length);
    const point=c=>[b.x0+(c%nx+.5)*cs,b.z0+(Math.floor(c%layer/nx)+.5)*cs,g[c]];
    const cells=(p,r,fn)=>{
      const i0=Math.max(0,Math.ceil((p.x0-r-b.x0)/cs-.5)),i1=Math.min(nx-1,Math.floor((p.x1+r-b.x0)/cs-.5));
      const j0=Math.max(0,Math.ceil((p.z0-r-b.z0)/cs-.5)),j1=Math.min(nz-1,Math.floor((p.z1+r-b.z0)/cs-.5));
      for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++)fn(i+j*nx);
    };
    L.blocks=L.boxes.map(([x0,y0,z0,x1,y1,z1,kind])=>{
      const walkableTop=['curb','island','deck','stair'].includes(kind);
      const overhang=kind==='building'&&y0>2.25&&y1-y0<.4;
      const noClimb=walkableTop||overhang||['slender','limit','canopy','rail'].includes(kind);
      const localGroundY=0;
      const noTop=!walkableTop&&(overhang||y1-localGroundY>2.25||kind==='limit'||kind==='rail');
      const p={x0,y0,z0,x1,y1,z1,kind,noClimb,noTop,walkableTop,localGroundY,maxClimbY:noTop?localGroundY+2.20:y1,
        wall:kind==='limit',structure:!walkableTop};
      return p;
    });
    L.boundary=[];
    if(id!=='house'&&id!=='gallery')for(const side of [0,1]){
      L.boundary.push({axis:'x',at:b['x'+side],a:b.z0,end:b.z1,y:0},
                      {axis:'z',at:b['z'+side],a:b.x0,end:b.x1,y:0});
    }
    L.ceiling=id==='gallery'?4.9:Math.max(14,...L.blocks.map(p=>p.y1+3));
    for(const x of [b.x0,b.x1])L.blocks.push(limit(x-.025,b.z0,x+.025,b.z1));
    for(const z of [b.z0,b.z1])L.blocks.push(limit(b.x0,z-.025,b.x1,z+.025));
    function limit(x0,z0,x1,z1){return {x0,x1,z0,z1,y0:-4,y1:L.ceiling,kind:'limit',noClimb:true,noTop:true,wall:true};}
    sealGaps(L.blocks,b);
    ok.fill(1,0,layer);
    // Feet meet each riser one body radius before the centre crosses it.
    // Keep a separate lower path under the balcony.
    for(const p of L.blocks)if(p.walkableTop){
      cells(p,.33,c=>{
        const [x,z]=point(c);
        if(p.kind==='stair'&&(x<p.x0+.14||x>p.x1-.14))return;
        if(p.kind==='deck'||p.y1>1.45)c+=layer;
        ok[c]=1;g[c]=Math.max(g[c],p.y1);
      });
    }
    for(const p of L.blocks)cells(p,p.walkableTop?.33:.41,c=>{
      for(;c<ok.length;c+=layer)if(p.y1>g[c]+.241&&p.y0<g[c]+1.48)ok[c]=0;
    });
    const nav=L.nav={step:.241,ok,g,nx,nz,layer,cs,x0:b.x0,z0:b.z0,point,links:new Map()};
    function nearest(x,z,y=0,clear=0,candidates=ok){
      let best=-1,d=Infinity;
      for(let c=0;c<candidates.length;c++)if(candidates[c]){
        const [a,b,h]=point(c),dd=(x-a)**2+(z-b)**2+(h-y)**2;
        if(dd>=d)continue;
        let free=true;
        for(let j=-clear;j<=clear&&free;j++)for(let i=-clear;i<=clear;i++)if(!ok[c+i+j*nx]||Math.abs(g[c+i+j*nx]-h)>.22){free=false;break;}
        if(free){best=c;d=dd;}
      }
      return best;
    }
    const origin=nearest(...L.seed,0,7);
    if(origin<0)throw Error('No safe prep area '+id);
    const [x,z,y]=L.pad=point(origin);
    const [x0,x1,z0,z1]={
      house:[-12.95,-4.05,-10.95,-.12], market:[-13.55,-6.40,-13.55,-8.25],
      street:[-3.45,3.45,-12.65,-6.40], gallery:[-2.45,4.75,5.35,10.65],
      garden:[-3.95,4.50,5.35,11.75]
    }[id];
    L.entry={x0,x1,z0,z1};
    L.gates=id==='house'?[limit(-4.08,-9.80,-4.02,-7.30),limit(-9.85,-.15,-7.45,-.09)]:
      [limit(x0,z0,x1,z0+.04),limit(x0,z1-.04,x1,z1),
       limit(x0,z0,x0+.04,z1),limit(x1-.04,z0,x1,z1)];
    const reachable=new Uint8Array(ok.length),q=[origin];
    reachable[origin]=1;
    for(let i=0;i<q.length;i++)api.neighbors(nav,q[i],c=>{if(!reachable[c]){reachable[c]=1;q.push(c);}});
    // Isolated voids behind furniture are not navigable from the entry.
    nav.reachable=reachable;
    ok.set(reachable);
    const upper=nearest(0,id==='house'?-8.55:id==='gallery'?-7:-3,2.24,0,reachable);
    if(g[upper]<2)throw Error('Unreachable balcony '+id);
    const tour=[origin,upper],dist=new Float32Array(ok.length).fill(Infinity);
    for(let i=0;i<24;i++){
      const [a,b,h]=point(tour.at(-1));
      let best=-1,far=0;
      for(const c of q){
        const [u,v,w]=point(c);
        const d=dist[c]=Math.min(dist[c],(u-a)**2+(v-b)**2+2*(w-h)**2);
        if(d>far&&[-1,1,-nx,nx].every(k=>ok[c+k])){far=d;best=c;}
      }
      if(far<4)break;
      tour.push(best);
    }
    L.tour=tour;
    L.route=tour.map(point);
    L.spots=L.route.slice(1).filter(([u,v])=>Math.hypot(u-x,v-z)>4);
    const target=L.target;
    L.start=point(nearest(...target,1,reachable));
    L.spots.unshift(L.start);
    L.spots=L.spots.filter(([u,v])=>!api.inEntry(u,v,id));
    L.hide=L.spots.slice(1).reverse();
    L.facing=Math.PI;
    L.dogYaw=Math.atan2(-x,-z);
    L.patrol=[];
    for(let i=0;i<tour.length;i++)L.patrol.push(...api.path(nav,tour[i],tour[(i+1)%tour.length]));
  }
  api.neighbors=function(N,c,visit){
    const {nx,layer,g,ok,links}=N;
    if(links.has(c))visit(links.get(c));
    for(const d of [-nx,nx,-1,1]){
      for(let n=c%layer+d;n>=0&&n<2*layer;n+=layer){
        if(ok[n]&&Math.abs(g[n]-g[c])<N.step)visit(n);
      }
    }
  };
  api.path=function(N,s,e){
    if(s<0||e<0)return null;
    const prev=N.prev??=new Int32Array(N.ok.length),q=N.q??=new Int32Array(N.ok.length);
    prev.fill(-1);prev[e]=e;q[0]=e;
    let c,h=0,t=1;
    function push(n){if(prev[n]<0){prev[n]=c;q[t++]=n;}}
    while(h<t&&prev[s]<0){c=q[h++];api.neighbors(N,c,push);}
    if(prev[s]<0)return null;
    const out=[];
    do{s=prev[s];out.push(N.point(s));}while(s!==e);
    return out;
  };
  api.inEntry=(x,z,id=api.room.map)=>{
    const e=api.layouts[id].entry;
    return x>e.x0&&x<e.x1&&z>e.z0&&z<e.z1;
  };
  for(const [id,plan] of Object.entries(api.layouts))prepare(id,plan);
  // Quarter-metre ground cells, clear of the entire lottery square, gates
  // and spawn sites. Keep these separate from the (shared) static nav mesh.
  const sites={
    garden:[[11.375,-10.625],[-11.375,-10.625],[12.625,9.375],[-12.625,1.875],[-0.625,-9.125],[12.125,-0.625],[-8.125,7.875],[-5.375,-1.625],[5.625,-2.875],[5.375,-9.875],[6.625,2.375],[-12.625,-3.375]],
    gallery:[[-10.625,-9.625],[8.375,-7.125],[-11.625,8.375],[10.625,3.875],[-11.125,-0.625],[-2.125,-7.125],[5.625,-0.875],[11.625,-2.125],[-5.375,0.625],[0.375,-2.375],[3.125,-7.375],[-5.375,8.125]],
    house:[[1.125,0.125],[7.125,-2.875],[9.625,-2.875],[-0.125,-5.375],[0.125,-2.875],[-9.125,2.875],[0.375,-9.625],[11.375,5.125],[-6.625,2.875],[-1.375,0.625],[1.625,-9.875],[5.625,-9.875]],
    market:[[11.125,-9.875],[-11.375,9.875],[10.125,-7.625],[-0.125,-4.375],[10.875,8.875],[3.625,-11.875],[-8.125,5.125],[8.125,3.625],[9.875,-12.125],[-3.125,-4.625],[2.375,-4.625],[7.875,-1.875]],
    street:[[-9.125,-4.375],[9.125,-4.375],[-11.875,9.125],[-6.875,-3.375],[6.375,-3.375],[-9.375,8.875],[9.375,8.875],[-9.125,3.375],[9.125,3.375],[-1.125,11.625],[12.625,0.625],[-6.375,-9.125]]
  };
  const themes={gallery:['urn','gift','balloon'],garden:['melon','cushion','stool'],house:['balloon','gift','cushion'],market:['urn','melon','pouf'],street:['gift','cone','balloon','stool']};
  const candy=[0xff528c,0xffdf39,0x36dba6,0x34bcff,0xff7045,0xa384ff];
  api.randomClusters=function(map,seed){
    if(!seed)return [];
    let state=seed>>>0;
    const random=()=>((state=(Math.imul(state,1664525)+1013904223)>>>0)/4294967296);
    const int=n=>Math.floor(random()*n),pool=sites[map].slice(),out=[];
    const count=7+int(3),types=themes[map],offset=int(types.length);
    for(let i=0;i<count;i++){
      const [cx,cz]=pool.splice(int(pool.length),1)[0],kind=types[(offset+i)%types.length];
      const first=int(4),num=2+int(3),tone=int(candy.length);
      for(let j=0;j<num;j++){
        const k=(first+j)%4,x=cx+(k===0||k===3?-.31:.31);
        // Slide the east pair south to clear the old patrol stop (2.375, -10.125).
        const folded=map==='house'&&cx===1.625&&cz===-9.875&&(k===1||k===2);
        const z=cz+(k<2?-.31:.31)+(folded?.81:0);
        const r=.235+.07*random();
        const h=(kind==='cushion'||kind==='melon') ? .45+.08*random() : .56+.33*random();
        const palette=kind==='melon'?[0xff9228,0xb1da49,0xffc031,0x69ba67]:candy;
        const color=palette[(tone+j)%palette.length];
        const rough=({balloon:.20,urn:.26,gift:.43,melon:.5,cone:.39})[kind]??.78;
        const block={x0:x-r,x1:x+r,y0:0,y1:h,z0:z-r,z1:z+r,kind,dynamicProp:true,noClimb:false,maxClimbY:h,localGroundY:0};
        out.push({cluster:i,cx,cz,kind,x,y:0,z,r,h,yaw:(random()-.5)*.18,rgb:[color>>16,color>>8&255,color&255],rough,block});
      }
    }
    return out;
  };
  // Work on a private lower-floor mask. The gallery above a prop stays open.
  api.roundNav=function(plan,props,radius){
    const {x0,z0,nx,cs}=plan.nav,ok=plan.nav.ok.slice();
    const lo=(x,a)=>Math.ceil((x-radius-a)/cs-.5);
    const hi=(x,a)=>Math.floor((x+radius-a)/cs-.5);
    for(const {block:b} of props){
      for(let i=lo(b.x0,x0);i<=hi(b.x1,x0);i++)
        for(let j=lo(b.z0,z0);j<=hi(b.z1,z0);j++){
          const x=x0+(i+.5)*cs,z=z0+(j+.5)*cs;
          const dx=Math.max(0,b.x0-x,x-b.x1),dz=Math.max(0,b.z0-z,z-b.z1);
          if(dx*dx+dz*dz<radius*radius-1e-9)ok[i+j*nx]=0;
        }
    }
    const nav={...plan.nav,ok,prev:null,q:null};
    const q=[plan.tour[0]],seen=new Uint8Array(ok.length);
    seen[q[0]]=1;
    for(let i=0;i<q.length;i++)api.neighbors(nav,q[i],c=>{
      if(!seen[c]){seen[c]=1;q.push(c);}
    });
    nav.reachable=seen;ok.set(seen);
    return nav;
  };
  // Called only for a manual whistle. Return a normal, single score event
  // separately so it cannot double itself or bypass the ten-second cooldown.
  api.taunt=function(st,id,pos,hunters,range){
    const p=st.players[id],now=st.seekElapsed;
    if(st.phase!=='seek'||!p||p.out||p.hunter)return;
    const near=hunters.find(d=>Math.hypot(d.x-pos.x,d.y-pos.y,d.z-pos.z)<=range);
    if(!near)return;
    p.tauntBoostUntil=now+8;
    if(now-(p.lastCourage??-10)<10)return;
    p.lastCourage=now;
    return {type:'overlook',cat:id,by:near.pid||near.id,area:.08,centre:.1,dist:2.5};
  };
  api.scoreSight=function(st,event,dispatch){
    const boosted=st.players[event.cat]?.tauntBoostUntil>st.seekElapsed;
    dispatch(event);
    if(boosted)dispatch(event);
  };
  // Pad candidates must fit both the body and the swept eye, even with
  // round-specific props. Snap only at spawn, never on a live reconnect.
  api.hunterSpawn=function(plan,blocks,x,z,y,yaw,r,eyeF=.65){
    const N=plan.nav,out=[],sin=Math.sin(yaw),cos=Math.cos(yaw);
    let best=null,dist=Infinity;
    for(let c=0;c<N.layer;c++)if(N.reachable[c]){
      const [a,b,h]=N.point(c),d=(a-x)**2+(b-z)**2+(h-y)**2;
      if(d>=dist)continue;
      api.pushOut(blocks,a,b,r+.01,h,h+1.48,out,null,null,0);
      const [u,v]=out;
      if(Math.hypot(u-a,v-b)>.1 || api.pushOut(blocks,u,v,r,h,h+1.48,out,null,null,0))continue;
      let clear=true;
      for(let i=0;i<=8;i++)if(api.pushOut(blocks,u+sin*i*eyeF/8,v+cos*i*eyeF/8,
          .16,h+.60,h+1.50,out,null,null,0)){clear=false;break;}
      if(clear){best={x:u,y:h,z:v};dist=d;}
    }
    if(!best)throw Error('No clear hunter spawn');
    return best;
  };
  api.dogPad=(i,id=api.room.map)=>{
    const [x,z,y]=api.layouts[id].pad;
    return [x+[-.95,0,.95][i%3],z+[-.92,0,.92][Math.floor(i/3)%3],y];
  };

  // One streak per hunter and hider. A hit cancels an unfinished streak.
  api.trackRound=function(st,events,rules){
    const now=st.seekElapsed, gap=rules.overlooked.streakGapSec;
    for(const p of Object.values(st.players)){
      const streak=p.streak||(p.streak={});
      for(const by in streak){
        const caught=st.mode==='double'?st.players[by]?.found.includes(p.id):p.out;
        if(now-streak[by]>gap || st.phase==='reveal'||caught){
          if(now-streak[by]>gap || !caught)p.overlooks=(p.overlooks||0)+1;
          delete streak[by];
        }
      }
    }
    for(const e of events)if(e.type==='score')st.players[e.cat].streak[e.by]=now;
    const b=st.battle;
    if(!b||st.phase==='lobby')return;
    const final=st.phase==='reveal';
    b.total={...b.bank}; b.points={...b.previous};
    for(const id of st.order){
      const p=st.players[id], team=b.sides[id];
      const value=p.team==='cat'?p.score+(final&&!p.out&&p.connected?300:0):500*p.hits;
      b.total[team]+=value;
      b.points[id]=(b.previous[id]||0)+value;
    }
    b.mvp=Object.keys(b.points).sort((a,c)=>b.points[c]-b.points[a])[0];
    b.winner=b.total.A===b.total.B?'':b.total.A>b.total.B?'A':'B';
  };
  api.battle=function(players,first){
    return {half:first?2:1,bank:first?.total||{A:0,B:0},previous:first?.points||{},
      sides:first?.sides||Object.fromEntries(players.map(p=>[p.id,p.team==='cat'?'A':'B']))};
  };
})(typeof module==='object'&&module.exports?module.exports:window.SG);
