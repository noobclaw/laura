// Run with node tests/round-props.test.js. No renderer or live server required.
const assert = require('node:assert/strict');
const D = require('../src/render/maps');
const Core = require('../src/core/rules');
const rules = require('../data/rules.json');
const radius = rules.dog.bodyRad + .035;

for (const map of D.maps) {
  const plan = D.layouts[map], n = plan.nav, sites = new Set();
  const staticCount = plan.blocks.length;
  assert.deepEqual(D.randomClusters(map, 0), []);
  let min = Infinity, total = 0;
  for (let seed = 1; seed <= 256; seed++) {
    const props = D.randomClusters(map, seed * 65537);
    assert.deepEqual(props, D.randomClusters(map, seed * 65537));
    const groups = Object.groupBy(props, p => p.cluster);
    assert.ok(Object.keys(groups).length >= 7 && Object.keys(groups).length <= 9);
    for (const group of Object.values(groups)) {
      assert.ok(group.length >= 2 && group.length <= 4);
      const {cx,cz} = group[0];
      assert.ok([cx,cz].every(v=>Number.isInteger((v-.125)*4)));
      for(const prop of group){
        assert.ok(prop.cx===cx && prop.cz===cz && !D.inEntry(prop.x,prop.z,map));
        const dx=+(prop.x-cx).toFixed(2),dz=+(prop.z-cz).toFixed(2);
        const folded=map==='house' && cx===1.625 && cz===-9.875 && dx===.31;
        assert.ok(Math.abs(dx)===.31 && (folded ? dz===.5||dz===1.12 : Math.abs(dz)===.31));
      }
      sites.add([cx.toFixed(3),cz.toFixed(3)].join());
    }
    for (const {x,z,h,block:b} of props) {
      total++;
      const c = Math.floor((x-n.x0)/n.cs) + n.nx*Math.floor((z-n.z0)/n.cs);
      assert.ok(n.reachable[c] && !n.g[c]);
      assert.ok(b.dynamicProp && !b.noClimb && b.y1 === h && h >= .45 && h <= .90);
      for (const [u,v] of [plan.start,plan.pad]) {
        min = Math.min(min,Math.hypot(Math.max(b.x0-u,0,u-b.x1),Math.max(b.z0-v,0,v-b.z1)));
      }
      for (const g of plan.gates) {
        min = Math.min(min,Math.hypot(Math.max(b.x0-g.x1,0,g.x0-b.x1),Math.max(b.z0-g.z1,0,g.z0-b.z1)));
      }
      assert.ok(!plan.blocks.some(g => g.y0 < h && g.y1 > 0 &&
        b.x0 < g.x1 && b.x1 > g.x0 && b.z0 < g.z1 && b.z1 > g.z0));
    }
    const nav = D.roundNav(plan,props,radius);
    const queue = [plan.tour[0]], seen = new Uint8Array(nav.ok.length);
    seen[queue[0]]=1;
    for (let i=0; i<queue.length; i++) D.neighbors(nav,queue[i],c=>{
      if (!seen[c] && nav.ok[c]) {seen[c]=1;queue.push(c);}
    });
    assert.ok(plan.tour.every(c=>seen[c]),map+' disconnected at seed '+seed);
    assert.equal(plan.blocks.length,staticCount);
  }
  assert.equal(sites.size,12);
  if(map==='house')assert.ok(sites.has('1.625,-9.875') && sites.has('5.625,-9.875'));
  assert.ok(min>2.2);
  console.log(map,{total,sites:sites.size,min});
}
let st = Core.createState([{id:'c',team:'cat'},{id:'d',team:'dog'}],rules,Math.random,'basic');
const dispatch = action => {st=Core.apply(st,action,rules).state;};
const whistle = x => D.taunt(st,'c',{x:0,y:0,z:0},[{x,y:0,z:0,id:'d'}],rules.cat.meowRange);
dispatch({type:'start'});
assert.equal(whistle(1),undefined);
dispatch({type:'skip'});
assert.equal(whistle(18.01),undefined);
assert.equal(st.players.c.tauntBoostUntil,undefined);
const event = whistle(18);
dispatch(event);
assert.equal(st.players.c.score,45);
assert.equal(st.players.c.tauntBoostUntil,8);
D.scoreSight(st,event,dispatch);
assert.equal(st.players.c.score,135);
dispatch({type:'tick',dt:8});
D.scoreSight(st,event,dispatch);
assert.equal(st.players.c.score,180);
assert.equal(whistle(2),undefined);
assert.equal(st.players.c.tauntBoostUntil,16);
dispatch({type:'tick',dt:2});
dispatch(whistle(2));
assert.equal(st.players.c.score,225);
console.log('PASS manual whistle: range, boost, expiry, cooldown');
