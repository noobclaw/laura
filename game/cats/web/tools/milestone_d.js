#!/usr/bin/env node
// NODE_PATH must contain Playwright. ELECTRON_PATH may point to the local 33.2.0 binary.
'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {chromium,_electron}=require('playwright');
const {createRoomServer}=require('../../server/room-server.js');
const web=path.resolve(__dirname,'..'),desktop=path.resolve(web,'../desktop');
const dest=path.resolve(process.argv[2]||'evidence/milestone_d');
const names=['new-cat-builds-origami-muscle','hunter-warmup-paint-teammate','map-pop-art-museum',
  'map-yellow-backrooms','map-indoor-barn','midair-clone-and-symmetry','team-battle-scoreboard','electron-4maps-selector'];
const errors=[],images=new Set();
const pass=(label,data)=>console.log('PASS',label,JSON.stringify(data));
const check=(label,value,ok)=>{assert.ok(ok,label+' '+JSON.stringify(value));pass(label,value);};
function monitor(p){
  p.on('pageerror',e=>{errors.push(e.stack);console.error(e);});
  p.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.error(m.text());}});
}
async function ready(p){
  await p.waitForFunction(()=>window.__ready||window.__error);
  await p.evaluate(()=>{
    if(window.__error)throw Error(window.__error);
    window.g=SG.game;g.paused=g.noRender=true;
    window.tick=t=>g.step(t||.05);
    window.frame=t=>{g.noRender=false;tick(t);g.noRender=true;};
    window.cam=(p,t,fov)=>{g.cam.free={p:new THREE.Vector3(...p),t:new THREE.Vector3(...t),fov};};
    window.tags=()=>({on:g.tags,catsShown:document.querySelectorAll('.tag:not(.dogt)').length,dogs:document.querySelectorAll('.tag.dogt').length});
    window.diff=(c,b)=>{let n=0;for(let i=0;i<c.alb.length;i+=4)if(c.alb[i]!==b[i]||c.alb[i+1]!==b[i+1]||c.alb[i+2]!==b[i+2])n++;return n;};
  });
}
async function shot(p,n){
  const file='0'+n+'-'+names[n-1]+'.png';
  const capture=()=>p.screenshot({path:path.join(dest,file),scale:'css'});
  let buf=await capture();
  if(n>=3&&n<=7&&buf.length<200000){
    await p.evaluate(()=>frame(.034));await p.waitForTimeout(250);buf=await capture();
  }
  const w=buf.readUInt32BE(16),h=buf.readUInt32BE(20);
  check(file,{w,h,bytes:buf.length},w>=1280&&h>=720&&buf.length>200000);images.add(n);
}
function bodies(){
  const v=new THREE.Vector3(),out={};let gap=0,n=0;
  for(const [id,s] of Object.entries(SG.CATS)){
    const c=new SG.Critter(s,{atlas:512});c.settle();
    const tail=!!s.tail||!!c.tailN||c.bp.charts.some(q=>q.name.startsWith('tail'));
    const body=c.bp.charts.find(q=>q.name==='body');
    const box=new THREE.Box3();
    for(let i=body.v0;i<body.v1;i++)box.expandByPoint(v.fromArray(c.bp.pos,3*i));
    box.getSize(v);
    out[id]={tail,depthRatio:+(v.z/v.x).toFixed(3)};
    for(const pose of SG.POSE_PAGES.flat()){
      c.setPose(pose);c.settle();c.root.updateMatrixWorld(true);c.skin.skeleton.update();
      let low=Infinity;
      for(let i=0;i<c.skin.geometry.attributes.position.count;i++){
        c.skin.getVertexPosition(i,v).applyMatrix4(c.skin.matrixWorld);
        low=Math.min(low,v.y);
      }
      if(!(Math.abs(low)<1e-6))throw Error(JSON.stringify({id,pose,low}));
      gap=Math.max(gap,Math.abs(low));n++;
    }
    c.dispose();
  }
  return {out,gap,n,dogs:Object.keys(SG.DOGS).length};
}
function lineup(){
  // In-engine model inspection using the same rig, skin, stamps and post renderer.
  SG.bus.emit('mode',{mode:'view'});
  const scene=new THREE.Scene(),cam=new THREE.OrthographicCamera(-2.5,2.5,1.40625,-1.40625,.01,50);
  scene.environment=SG.scene.environment;scene.environmentIntensity=.47;
  cam.position.set(0,1.85,10);cam.lookAt(0,.75,0);
  const key=new THREE.DirectionalLight(0xffecd6,2.5);key.position.set(-4,6,5);key.castShadow=true;
  key.shadow.mapSize.set(2048,2048);
  scene.add(key,new THREE.HemisphereLight(0xfff9f2,0xb9c7ec,1.65));
  const block=(x,y,z,w,h,d,color)=>{
    const m=new THREE.Mesh(SG.geo.rbox(w,h,d,.04),new THREE.MeshStandardMaterial({color}));
    m.position.set(x,y,z);scene.add(m);m.receiveShadow=true;m.castShadow=true;
  };
  block(0,-.08,0,40,.14,40,0x133b57);
  for(const side of [-1,1]){
    const id=side<0?'origami':'muscle',spec=SG.CATS[id],x=1.19*side;
    block(x,.09,0,2.32,.18,1.42,side<0?0x178e9a:0x823842);
    for(let i=0;i<3;i++){
      const c=new SG.Critter(spec,{atlas:1024});
      c.setPose(i===2?(side<0?'bothUp':'akimbo'):'stand');c.settle();
      c.root.position.set(x+[-.7,-.06,.61][i],.18,0);c.root.rotation.y=[.12,Math.PI/2,-.32][i];
      scene.add(c.root);c.root.updateMatrixWorld(true);
      c.fill(side<0?[90,223,210]:[255,164,75],.36,0);
      const dir=new THREE.Vector3(0,0,1).applyQuaternion(c.root.quaternion);
      const right=new THREE.Vector3(1,0,0).applyQuaternion(c.root.quaternion);
      for(const [stamp,dy,k] of [[side<0?'eyes':'shades',.032,.92],['catmouth',-.095,.61]]){
        const pt=c.anchor('muzzle').addScaledVector(dir,.18);pt.y+=dy*c.scale;
        const hit=c.raycast(new THREE.Raycaster(pt,dir.clone().negate(),0,1));
        if(!hit)throw Error(stamp);
        g.fx.stamp(c,hit.point,right,new THREE.Vector3(0,1,0),c.scale*spec.Rh*k,stamp,{rough:.21,metal:0});
      }
    }
    const label=document.createElement('div');label.className='inspection';
    label.style.cssText='position:absolute;top:14%;font:32px SushiTC;color:#fff;text-align:center;width:46%;left:'+(side<0?3:51)+'%';
    label.textContent=spec.name;document.body.append(label);
  }
  SG.post.render(scene,cam,0);
}
function route(map){
  Object.assign(g.settings,{map,mode:'basic',dogs:1,unlimited:false,prep:60,seek:400});
  g.start('dog','shiba');const r=SG.room;
  if(!r.sealed||g.ents.some(e=>e.team==='cat'&&SG.inEntry(e.x,e.z)))throw Error('spawn '+map);
  g.skip();
  const sample=seed=>{r.resetProps(seed);return r.exhibits.map(e=>e.g.position.toArray());};
  const a=sample(1),b=sample(2),moved=a.filter((v,i)=>String(v)!==String(b[i])).length;
  let roof=0;
  for(let x=-13.4;x<13.5;x+=.4)for(let z=-9.9;z<10;z+=.4){
    const h=r.ceilingAt(x,z);
    if(!r.platforms.some(p=>p.wall&&x>=p.x0&&x<=p.x1&&z>=p.z0&&z<=p.z1&&p.y0<=h+.001&&p.y1>=h+.01))throw Error('roof '+[x,z,h]);
    roof++;
  }
  const nav=g.navStats(SG.RULES.move.stepUp),walk=g.walkTest('route',{noNudge:true});
  const e=g.me,stairs=[...new Set(r.stairs.map(p=>p.y1))].sort((a,b)=>a-b);
  const rise=Math.max(...stairs.map((y,i)=>y-(stairs[i-1]||0)));
  let crossed=0;
  g.ovT=999;
  for(const d of r.doors)for(const sign of [-1,1]){
    const x=d.across?sign:0,z=d.across?0:sign;
    g.place('you',d.x-x*.93,0,d.z-z*.93,Math.atan2(x,z));
    e.air=false;e.velx=e.velz=0;g.keys.w=g.keys.Shift=true;
    for(let i=0;i<32&&(e.x-d.x)*x+(e.z-d.z)*z<.65;i++)tick(1/60);g.keys.w=g.keys.Shift=false;
    if((e.x-d.x)*x+(e.z-d.z)*z<.62||e.y>.01||d.width<1.9||d.height<2.4)throw Error('door '+JSON.stringify({map,d,sign,x:e.x,y:e.y,z:e.z}));
    crossed++;
  }
  return {map,roof,moved,height:e.standH,crossed,rise,upper:r.route.filter(q=>q[2]>=2).length,unreachable:nav.unreachable,...walk};
}
function hud(){
  const r=document.querySelector('.rank').getBoundingClientRect(),overlap=[];
  for(const el of document.querySelectorAll('#hud > *, .corner > *')){
    if(el.closest('.rank')||el.matches('.corner,.tags,.vig,.lobbyhud,.poster,.wanted,.ehint:empty'))continue;
    const b=el.getBoundingClientRect();
    if(b.width&&b.height&&getComputedStyle(el).visibility==='visible'&&Math.min(b.right,r.right)>Math.max(b.left,r.left)&&Math.min(b.bottom,r.bottom)>Math.max(b.top,r.top))overlap.push(el.className);
  }
  return {width:innerWidth,top:r.top,left:r.left,h:r.height,overlap};
}
async function single(p){
  const ev=(f,a)=>p.evaluate(f,a),key=k=>p.keyboard.press(k);
  const models=await ev(bodies);
  check('6 flat cats × 18 grounded poses',models,models.n===108&&models.dogs===3&&models.gap<1e-6&&Object.values(models.out).every(x=>!x.tail&&x.depthRatio<.8));
  await ev(lineup);await shot(p,1);
  await ev(()=>{document.querySelectorAll('.inspection').forEach(el=>el.remove());g.toTitle();});
  for(const map of ['home','museum','backrooms','barn']){
    const w=await ev(route,map);
    check('roof, route, two-way doors, walk upstairs, props',w,w.moved&&w.height>=1.39&&w.rise<=.210001&&w.crossed>=2&&w.upper&&w.goals>=24&&w.goals===w.reached&&!w.stalls.length&&!w.unreachable.length&&!w.nudges);
  }
  const warm=await ev(()=>{
    Object.assign(g.settings,{map:'home',dogs:2,mode:'basic',unlimited:false});
    g.start('dog','shiba');tick(.25);
    const e=g.me,start=e.x,off=!g.tags;
    g.keys.w=true;tick(.25);const move=e.x-start;
    return {move,off,wait:!!document.querySelector('.wait:not(.hide)'),seal:SG.room.sealed};
  });
  check('warmup movement',warm,warm.move>.1&&warm.off&&warm.seal&&!warm.wait);
  await key('Space');await key('2');
  const gate=await ev(()=>{
    tick(.37);const y=g.me.y;tick(2);const x=g.me.x;
    g.place('you',-9,0,5.95,Math.PI);tick(2.6);const z=g.me.z;g.keys={};
    g.place('you',-9,0,5.95,Math.PI/2);g.me.velx=g.me.velz=0;tick(.25);
    window.friend=g.ents.find(e=>e.bot&&e.team==='dog');window.before=friend.c.alb.slice();
    return {x,y,z,...tags()};
  });
  check('jump, both doors sealed, dog labels only',gate,gate.y>.5&&gate.x< -4.5&&gate.z>1.9&&gate.catsShown===0&&gate.dogs===1);
  await p.mouse.click(640,360);
  const paint=await ev(()=>{
    const changed=diff(friend.c,before);
    g.tags=false;
    g.opts.fov=76;
    const yaw=Math.PI/2;
    for(const j of [-1,1])for(const pitch of [-.39,-.24,-.08,.025]){
      g.me.pitch=pitch;g.me.yaw=yaw+j*(pitch===-.39?.042:.094);tick(.42);g.hudMouse(0,true);
    }
    g.me.yaw=yaw;
    for(const pitch of [-.37,-.23,-.14,-.04,.013]){
      g.me.pitch=pitch;tick(.44);g.hudMouse(0,true);
    }
    frame(.055);return {changed,painted:diff(friend.c,before),ammo:g.state.players.you.ammo};
  });
  check('warmup actual skin pixels',paint,paint.changed>0&&paint.painted>paint.changed);
  await p.waitForTimeout(2100);await shot(p,2);
  await key('Enter');
  assert(await ev(()=>!g.tags&&!SG.room.sealed&&g.state.players.you.ammo===SG.RULES.dog.startAmmo));
  await key('2');
  const friendly=await ev(()=>{
    tick(.08);const before=friend.c.alb.slice(),m=g.me;
    const o=new THREE.Vector3(m.x,m.eyeH,m.z);
    g.fire(m,o,friend.c.center(new THREE.Vector3()).sub(o).normalize());
    return {...tags(),changed:diff(friend.c,before),ammo:g.state.players.you.ammo,full:SG.RULES.dog.startAmmo};
  });
  check('seek friendly paint free + no cat DOM',friendly,friendly.on&&!friendly.catsShown&&friendly.changed&&friendly.ammo===friendly.full);
  for(const mode of ['reverse','double','infection','team','basic']){
    await ev(mode=>{
      g.settings.mode=mode;g.start('dog');g.skip();
      if(g.posterTime)tick(g.posterTime+.1);
      tick(.45);
    },mode);
    await key('2');
    const labels=await ev(()=>{tick();return tags();});
    check('solo tags '+mode,labels,labels.on&&!labels.catsShown&&(mode!=='double'||!labels.dogs));
    for(const [width,height] of [[1280,720],[1600,900]]){
      await p.setViewportSize({width,height});await ev(()=>tick(.4));
      const r=await ev(hud);check('rank '+mode,r,r.left<=24&&r.top<=96&&r.h>0&&!r.overlap.length);
    }
  }
}
async function run(){
  fs.mkdirSync(dest,{recursive:true});
  const svc=createRoomServer(),{port}=await svc.listen(0,'127.0.0.1');
  const url='http://127.0.0.1:'+port+'/?seed=342&nolock=1';
  let browser;
  try{
    browser=await chromium.launch({channel:'chrome',args:['--disable-background-timer-throttling','--disable-renderer-backgrounding']});
    const page=async()=>{
      const p=await browser.newPage({viewport:{width:1280,height:720}});monitor(p);await p.goto(url);await ready(p);return p;
    };
    const a=await page();
    if(!process.env.D_ONLY)await single(a);
    if(!process.env.D_ONLY||process.env.D_ONLY==='details')await detailsPhase(a);
    if(!process.env.D_ONLY||process.env.D_ONLY==='net')await network(a,await page());
    if(!process.env.D_ONLY||process.env.D_ONLY==='app')await electron();
    assert.deepEqual(errors,[]);pass('console.error / pageerror',errors);
    if(!process.env.D_ONLY)check('8 live PNG',images.size,images.size===8);
  }finally{await browser?.close();await svc.close();}
}
run().catch(e=>{console.error(e);process.exitCode=1;});
async function detailsPhase(p){
  const ev=(f,a)=>p.evaluate(f,a),key=k=>p.keyboard.press(k);
  await p.setViewportSize({width:1600,height:900});
  for(const [i,map] of ['museum','backrooms','barn'].entries()){
    await ev(({i,map})=>{
      Object.assign(g.settings,{map,mode:'basic',dogs:1,board:true});
      g.start('dog','shiba');g.opts.fov=85;g.skip();
      const [eye,focus,fov]=[
        [[2.1,1.55,3.6],[0,1.89,-2.3],66],
        [[-2.57,1.56,1.82],[-5.08,1.41,-1.44],79],
        [[-.97,1.72,4.5],[0,1.91,-2.4],68]
      ][i];
      g.third=true;g.vm.visible=false;cam(eye,focus,fov);tick(.8);frame(.15);
    },{i,map});
    await p.waitForTimeout(2300);
    await shot(p,3+i);
    if(map==='backrooms'){
      const band=await ev(()=>g.ents.find(e=>e.spot==='dado'&&Math.abs(e.x+5.7)<.05)?.split);
      check('wallpaper and dado two-tone camouflage',band,band?.height>.5&&band.height<.58);
      const pick=await ev(()=>{
        cam([-5,.32,1.2],[-5,.32,0],61);tick(.1);
        return g.pickAt(innerWidth/2,innerHeight/2,true);
      });
      check('3D eyedropper albedo on dado',pick,String(pick)===String(band.lower));
    }
  }
  const pan=await ev(async()=>{
    SG.audio.unlock();const c=SG.audio.ctx;await c.resume();
    const pans=[],panner=c.createStereoPanner;
    c.createStereoPanner=function(){const p=panner.call(c);pans.push(p);return p;};
    const m=g.me;m.yaw=Math.PI/2;
    for(const dz of [-2,2,SG.RULES.cat.meowRange+1])g.whistle({x:m.x,y:m.y,z:m.z+dz});
    delete c.createStereoPanner;
    return {pan:pans.map(p=>p.pan.value),arrow:!!document.querySelector('.heard:not(.hide)')};
  });
  check('stereo left/right, range cutoff, no arrow',pan,!pan.arrow&&pan.pan.length===2&&pan.pan[0]<-.9&&pan.pan[1]>.9);
  await ev(()=>{g.settings.map='home';g.enterLobby();tick(.3);});
  const calls=await ev(()=>{
    let count=0;SG.bus.on('meow',d=>{if(d.me)count++;});
    g.meow();tick(.94);g.meow();tick(.08);g.meow();return count;
  });
  check('whistle cooldown at 0, 0.94, 1.02 seconds',calls,calls===2);
  await key('f');assert(await ev(()=>g.paint.on));
  await ev(()=>{g.fillAll();g.fx.finishFill(g.me.c);});
  check('lobby F paint',await ev(()=>g.me.c.paintedRatio()),await ev(()=>g.me.c.paintedRatio()>0));
  await p.keyboard.down('r');
  assert(await ev(()=>!g.paint.on&&!document.querySelector('.pw2').classList.contains('hide')));
  await p.keyboard.up('r');pass('R paint to wheel',true);
  for(const id of await ev(()=>Object.keys(SG.CATS))){
    await ev(id=>{
      g.start('cat',id);g.cam.yaw=0;g.place('you',0,.21,-9.29,0);tick(.9);
      g.paint.tool='brush';g.paint.mirror=false;window.zoom=g.cam.dist;
    },id);
    await key('f');await key('m');
    const xy=await ev(()=>{
      tick(.6);if(g.cam.dist!==zoom||!g.paint.mirror)throw Error('paint zoom or mirror');
      const c=g.me.c,v=c.anchor('muzzle');v.x-=.065;v.y+=.018;v.project(SG.camera);
      window.base=c.snapshot();g.paint.size=.038;g.paint.rgb=[254,34,82];
      return [(1+v.x)*innerWidth/2,(1-v.y)*innerHeight/2];
    });
    await p.mouse.click(...xy);
    const mirror=await ev(()=>{
      const c=g.me.c,sides=[0,0];tick(.2);
      for(const part of c.parts){
        const tp=c._tp(part);
        for(let k=0;k<tp.length/3;k++){
          const i=4*((part.ry+Math.floor(k/part.tw))*c.A+part.rx+k%part.tw);
          if(Math.abs(tp[3*k])>.03&&c.alb[i+1]!==base.a[i+1])sides[+(tp[3*k]>0)]++;
        }
      }
      const undo=g.undo();return {sides,undo,delta:diff(c,base.a),orm:c.orm.some((v,i)=>v!==base.o[i])};
    });
    check('mirror + undo '+id,mirror,mirror.sides.every(n=>n>0)&&mirror.undo&&!mirror.delta&&!mirror.orm);
    if(['origami','muscle'].includes(id)){
      const counts=await ev(()=>{
        const c=g.me.c,head=c.anchor('muzzle');
        return ['eyes','shock','catmouth','shades','blush','question'].map(id=>
          g.fx.stamp(c,head,new THREE.Vector3(1,0,0),new THREE.Vector3(0,1,0),.157,id,{rough:.2,metal:0}));
      });
      check('six expression stamps '+id,counts,counts.every(x=>x>0));
    }
  }
  await ev(()=>{
    g.settings.map='museum';g.start('cat','muscle');g.cam.yaw=0;g.place('you',-1.03,0,.48,0);
    const c=g.me.c;c.fill([255,177,47],.22,.1);g.setPose('bothUp');tick(1);
    for(const [id,dy,r] of [['shades',.03,.173],['catmouth',-.086,.11]]){
      const pt=c.anchor('muzzle');pt.y+=dy;
      g.fx.stamp(c,pt,new THREE.Vector3(1,0,0),new THREE.Vector3(0,1,0),r,id,{rough:.2,metal:0});
    }
  });
  await key('Space');await ev(()=>tick(.31));await key('q');
  const duo=await ev(()=>{
    const c=g.decoys[0],y=c?.y,ratio=g.embedRatio(g.me);
    tick(1);return {y,after:c?.y,ratio};
  });
  check('Q frozen in air + overlap',duo,duo.y>.4&&duo.y===duo.after&&duo.ratio===0);
  await key('5');await key('x');assert(await ev(()=>g.fly&&g.decoys.length===1));
  pass('free camera X ignored',true);
  await ev(()=>{
    g.place('you',1.03,g.decoys[0].y,.48,0);
    if(!g.decoy())throw Error('second statue');
    g.place('you',0,0,.48,0);g.setPose('akimbo');
    cam([0,1.39,3.77],[0,1.23,.35],53);frame(.36);
  });
  await p.waitForTimeout(2400);await shot(p,6);
  await ev(()=>{
    g.start('cat','origami');g.skip();g.place('you',0,0,1,0);
    const c=g.ents.find(e=>e.bot&&e.team==='cat');
    window.other=c.id;g.place(other,.62,0,.3);g.cam.yaw=0;tick(.21);
  });
  await key('2');const sight=await ev(()=>{
    tick();const seen=()=>!!SG.ui.liveTags?.[other],visible=seen();
    g.place(other,0,0,-8);tick();const wall=seen();
    g.place(other,0,2.4,-3.7);tick();const slab=seen();
    return {visible,wall,slab,dogs:tags().dogs};
  });
  check('cat labels line of sight',sight,sight.visible&&!sight.wall&&!sight.slab&&!sight.dogs);
  await ev(()=>{
    g.settings.mode='team';g.start('cat');g.skip();
    window.score=(id,by)=>g.dispatch({type:'overlook',cat:id,by,area:.1,centre:0,dist:2});
    window.advance=dt=>g.dispatch({type:'tick',dt});
    score('you','B1');advance(.5);score('you','B1');advance(1.3);
    score('A1','B1');g.dispatch({type:'shoot',dog:'B1',hit:'A1',now:3});
    advance(1000);tick(.12);
  });
  const half=await ev(()=>({b:g.state.battle,eyes:g.state.players.you.overlooks,caught:g.state.players.A1.overlooks||0}));
  check('half 1 streak, cancelled hit, 2 survivors and catch',half,half.b.total.A===735&&half.b.total.B===500&&half.eyes===1&&!half.caught);
  await ev(()=>{advance(100);tick(.05);});
  assert(await ev(()=>g.state.phase==='prep'&&g.me.team==='dog'&&g.state.battle.half===2));
  await key('Enter');
  const final=await ev(()=>{
    score('B1','you');advance(1.4);score('B1','you');advance(1.5);
    advance(1000);frame(.2);
    return {b:g.state.battle,on:g.tags,eye:document.querySelector('.tags').textContent.includes('👁 2'),
      table:document.querySelector('.result').innerText.includes('👁 2')};
  });
  check('half 2 swap, final totals, MVP + count',final,final.b.total.B===1490&&final.b.total.A===735&&final.b.winner==='B'&&final.b.mvp==='B1'&&final.on&&final.eye&&final.table);
  await key('2');assert(await ev(()=>getComputedStyle(document.querySelector('.tags')).visibility==='hidden'));
  await key('2');await ev(()=>{cam([1,1.9,3.4],[0,1.34,-1.6],62);frame(.2);});
  assert(await ev(()=>getComputedStyle(document.querySelector('.tags')).visibility==='visible'));
  pass('reveal 2 off / on',true);
  await shot(p,7);
  await ev(()=>{advance(100);if(g.mode!=='title')throw Error(g.mode);});
}
async function network(a,b){
  const both=fn=>Promise.all([a,b].map(fn));
  const phase=name=>both(p=>p.waitForFunction(name=>g.state?.phase===name,name,{timeout:22000}));
  const vote=()=>both(p=>p.keyboard.press('y'));
  for(const map of ['home','backrooms','barn','museum']){
    const team=map==='museum';
    const code=await a.evaluate(map=>SG.net.create({map,mode:map==='museum'?'team':map==='barn'?'double':'basic',
      dogs:2,maxPlayers:4,bots:true,prep:60,seek:10,reveal:15,board:true,ammo:5,unlimited:false}),map);
    if(map==='home'){
      await b.click('[data-act=mm-find]');
      await b.waitForSelector('.room-row:not(.head)');
      const filter=b.locator('.mp-tabs input');
      assert(await filter.isChecked());
      assert.match(await b.locator('.room-row:not(.head)').first().innerText(),/· \d+:\d{2}/);
      await b.keyboard.press('Escape');pass('finder waits by default + visible elapsed time',true);
    }
    await b.evaluate(code=>SG.net.join(code),code);
    await phase('lobby');
    for(let i=0;i<11;i++)await both(p=>p.evaluate(()=>{
      const m=g.me;
      g.place('you',m.x+Math.min(.3,-7.8-m.x),0,m.z+Math.min(.16,5.95-m.z),Math.PI/2);
      SG.net.move();tick();
    }));
    await a.waitForFunction(()=>document.querySelectorAll('.roster small').length===2&&[...document.querySelectorAll('.roster small')].every(x=>x.innerText.includes('報名')));
    await a.waitForFunction(()=>g.ents.length===2);
    await a.waitForTimeout(220);
    await a.evaluate(()=>SG.net.send({type:'start'}));
    await phase('prep');
    const view=await both(p=>p.evaluate(()=>{
      tick(.2);
      return {map:SG.room.map,seed:g.roomSeed,props:SG.room.exhibits.map(e=>e.g.position.toArray()),side:g.me.team,seal:SG.room.sealed};
    }));
    assert.deepEqual(view[0],view[1]);
    check('two clients map + props '+map,{seed:view[0].seed,side:view[0].side},view[0].map===map&&view[0].seed&&view[0].seal&&view[0].side===(map==='barn'?'cat':'dog'));
    if(map==='home'){
      const row=await a.evaluate(async code=>(await SG.net.list()).find(r=>r.code===code),code);
      check('room age / phase',{age:row.age,phase:row.phase},Number.isFinite(row.age)&&row.age>=0&&row.phase==='prep');
    }
    if(team){
      const snap=()=>both(p=>p.evaluate(()=>{
        window.f=g.ents.find(e=>e.team==='dog'&&e.pid==='p2')||g.me;
        window.baseline=f.c.alb.slice();f.aligned=false;
      }));
      const spray=async pitch=>{
        await snap();
        await a.evaluate(pitch=>{
          const m=g.me,d=g.ent('p2');m.yaw=Math.atan2(d.x-m.x,d.z-m.z);m.pitch=pitch;
          tick(.1);g.hudMouse(0,true);
        },pitch);
        await both(p=>p.waitForFunction(()=>diff(f.c,baseline)>0,null,{timeout:5000}));
        await a.waitForFunction(()=>f.aligned,null,{timeout:5000});
        const pixels=await both(p=>p.evaluate(async()=>{
          const digest=await crypto.subtle.digest('SHA-256',f.c.alb);
          return {changed:diff(f.c,baseline),sha256:Array.from(new Uint8Array(digest),v=>v.toString(16).padStart(2,'0')).join('')};
        }));
        assert.deepEqual(pixels[0],pixels[1]);pass('two clients dog paint '+(await a.evaluate(()=>g.state.phase)),pixels);
      };
      await spray(-.11);
      await vote();await phase('seek');await spray(-.26);
      await a.waitForFunction(()=>g.state.players.you.lastShot>=0);
      assert.equal(await a.evaluate(()=>g.state.players.you.ammo),5);
      pass('multiplayer friendly ammo',5);
    }else{await vote();await phase('seek');}
    await both(p=>p.keyboard.press('2'));
    const tags=await both(p=>p.evaluate(()=>{tick(.1);return window.tags();}));
    check('online tags '+map,tags,tags.every(v=>v.on&&!v.catsShown&&(map!=='barn'||!v.dogs)));
    if(team){
      await phase('reveal');
      const score=await a.evaluate(()=>g.state.battle.total);
      await vote();await phase('prep');
      const swap=await both(p=>p.evaluate(()=>({side:g.me.team,half:g.state.battle.half,bank:g.state.battle.bank})));
      assert.deepEqual(swap[0],swap[1]);assert.deepEqual(swap[0],{side:'cat',half:2,bank:score});
      await vote();await phase('seek');await phase('reveal');
      const totals=await both(p=>p.evaluate(()=>({total:g.state.battle.total,winner:g.state.battle.winner,mvp:g.state.battle.mvp==='you'?g.net.id:g.state.battle.mvp})));
      assert.deepEqual(totals[0],totals[1]);
      check('online halves, swapped roles, scores and MVP',{swap:swap[0],final:totals[0]},totals[0].mvp&&totals[0].total.A>=score.A&&totals[0].total.B>=score.B);
      await vote();await phase('lobby');
    }
    await both(p=>p.evaluate(()=>g.toTitle()));
  }
}
async function electron(){
  const exe=process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron'));
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'cats-d-'));
  const appdir=path.join(desktop,'app');
  let count=0;
  for(const name of fs.readdirSync(appdir,{recursive:true})){
    if(!fs.statSync(path.join(appdir,name)).isFile()||name==='server/package.json')continue;
    const src=path.resolve(web,name.startsWith('server/')?'..':'.',name);
    assert(fs.readFileSync(src).equals(fs.readFileSync(path.join(appdir,name))),name);count++;
  }
  const app=await _electron.launch({executablePath:exe,args:['--user-data-dir='+profile,desktop]});
  try{
    const p=await app.firstWindow();monitor(p);
    await app.evaluate(({BrowserWindow})=>BrowserWindow.getAllWindows()[0].setContentSize(1440,810));
    await p.waitForFunction(()=>window.__ready);
    const version=await app.evaluate(()=>process.versions.electron);
    assert.equal(version,'33.2.0');
    await p.click('[data-act=mm-create]');
    await p.click('[data-mode=team]');await p.click('[data-map=barn]');
    const info=await p.evaluate(async()=>{
      const images=[...document.querySelectorAll('.mapimg')];await Promise.all(images.map(i=>i.decode()));
      return {maps:images.map(i=>i.src.length),modes:document.querySelectorAll('[data-mode]').length,
        map:SG.game.settings.map,preset:SG.net.preset,mode:SG.game.settings.mode};
    });
    check('desktop byte sync / selector',{count,version,...info},info.maps.length===4&&info.maps.every(n=>n>20000)&&info.modes===5&&info.map==='barn'&&info.mode==='team'&&info.preset==='wss://256btc.com/ws');
    await shot(p,8);
    await p.click('[data-host="2"]');await p.click('[data-act=hs-start]');
    await p.waitForFunction(()=>SG.game.net?.lan&&SG.room.map==='barn'&&SG.game.state?.phase==='lobby');
    pass('Electron built-in LAN host',true);
    await p.evaluate(()=>SG.game.toTitle());
  }finally{await app.close();fs.rmSync(profile,{recursive:true,force:true});}
}
