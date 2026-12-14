'use strict';
const assert=require('node:assert/strict');
const D=require('../src/render/maps');
const rules=require('../data/rules.json');
const radius=rules.dog.bodyRad;

// Recorded before sealing gaps (b04b833). Rebuilding the tour alone cannot
// prove that a previous patrol destination has not been cut off.
const original={
  house:[1257,10555,8836,6971,3220,6502,315,3768,392,3711,8808,6022,8775,653,6579,4104,3019,828,5000,5792,373,1679,1943,2641,8271,565],
  market:[1581,18087,11988,11640,555,1236,11030,6156,6611,395,8593,3947,3890,8320,12014,3355,1380,8009,3193,9303,8952,4036,1543,6008,5974,10831],
  street:[1509,16071,11092,10859,555,788,10135,5699,5944,400,7094,2607,7126,2771,10497,11006,3243,8171,3366,8518,2517,4776,4743,535,8263,8874]
};
function connected(nav,points){
  const {ok}=nav,seen=new Set([points[0]]);
  for(const c of seen)D.neighbors(nav,c,n=>seen.add(n));
  assert.equal(seen.size,ok.reduce((a,b)=>a+b));
  for(const c of points)assert.ok(seen.has(c),'unreachable patrol goal '+nav.point(c));
  return seen.size;
}
for(const id of D.maps){
  const L=D.layouts[id],N=L.nav,baseline=original[id]||[],points=L.tour.concat(baseline);
  const cells=connected(N,points);
  let extended=0;
  for(const [i,b] of L.blocks.entries()){
    if(b.walkableTop){assert.ok(!b.noTop);continue;}
    if(b.wall)continue;
    const source=L.boxes[i];
    if([b.x0,b.y0,b.z0,b.x1,b.y1,b.z1].some((v,k)=>v!==source[k]))extended++;
    for(const w of L.blocks){
      if(w===b||(!w.wall&&w.kind!=='building')||b.y0>=w.y1||b.y1<=w.y0)continue;
      const dx=Math.max(w.x0-b.x1,b.x0-w.x1),dz=Math.max(w.z0-b.z1,b.z0-w.z1);
      if(Math.min(dx,dz)>=0||Math.max(dx,dz)>=.52-1e-8)continue;
      assert.ok(Math.max(dx,dz)<=1e-8,'unsealed gap in '+id);
      assert.ok(b.noTop);
    }
  }
  for(let c=0;c<N.ok.length;c++)if(N.ok[c]){
    const [x,z,y]=N.point(c);
    assert.ok(!D.pushOut(L.blocks,x,z,radius,y+.24,y+1.48,[],null,null,.24),'blocked nav '+N.point(c));
  }
  // Occupy every possible slot simultaneously at the maximum random size.
  const slots=new Map();
  for(let seed=1;seed<=256;seed++){
    const props=D.randomClusters(id,seed*65537);
    connected(D.roundNav(L,props,radius+.035),points);
    for(const {x,z} of props)slots.set([x,z].join(),{block:{x0:x-.305,x1:x+.305,z0:z-.305,z1:z+.305,y0:0,y1:.9}});
  }
  assert.equal(slots.size,48);
  const worst=connected(D.roundNav(L,[...slots.values()],radius+.035),points);
  // Deliberately obstruct each pad and test the entire forward eye segment.
  for(let i=0;i<9;i++){
    const [x,z,y]=D.dogPad(i,id),yaw=L.dogYaw;
    const boxes=L.blocks.concat({x0:x-.3,x1:x+.3,z0:z-.3,z1:z+.3,y0:0,y1:1.8});
    const q=D.hunterSpawn(L,boxes,x,z,y,yaw,radius);
    for(let j=0;j<=65;j++){
      const a=q.x+Math.sin(yaw)*j/100,b=q.z+Math.cos(yaw)*j/100;
      assert.ok(!boxes.some(p=>p.y0<1.5&&p.y1>.6&&a>p.x0-.1&&a<p.x1+.1&&b>p.z0-.1&&b<p.z1+.1));
    }
  }
  console.log('PASS',id,{cells,extended,worst,rounds:256,originalGoals:baseline.length,goals:L.tour.length,obstructedPads:9});
}
for(const y of [.03,.53,.98]){
  const box={x0:0,x1:.02,z0:-1,z1:1,y0:y,y1:y+.01,noTop:true},out=[];
  assert.ok(D.pushOut([box],-.04,0,.32,.24,1,out,-.32,0,.24));
  assert.equal(out[0],-.32);
}
assert.ok(!D.bodyOverlap({y0:0,y1:.24,walkableTop:true},0,1,.24));
console.log('PASS low / middle / high thin slabs and step allowance');
