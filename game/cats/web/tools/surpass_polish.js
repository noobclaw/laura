#!/usr/bin/env node
// Node 24, Playwright + Chrome, Electron 33.2.0. Run desktop/copy-web.js first.
'use strict';
const assert=require('node:assert/strict');
const path=require('node:path'),fs=require('node:fs'),os=require('node:os');
const {chromium,_electron}=require('playwright');
const {setTimeout:wait}=require('node:timers/promises');
const web=path.resolve(__dirname,'..'),desktop=path.resolve(web,'../desktop');
const out=path.resolve(process.argv[2]||path.join(os.homedir(),'.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/surpass_polish'));
const files=['01-octopus-cat-front-side-poses','02-paint-front-side-back-buttons','03-find-room-rule-badges',
 '04-lobby-guest-sees-rules-and-map','05-unlimited-3miss-overheat-cooldown','06-electron-7cats-picker'];
const errors=[],captured=new Set();
const big={width:1600,height:900},small={width:1280,height:720};
function check(label,data,ok=true){
  console.log(ok?'PASS':'FAIL',label,JSON.stringify(data));
  assert.ok(ok,label);
}
function watch(p){
  p.on('pageerror',e=>errors.push(e.stack));
  p.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  p.on('crash',()=>errors.push('renderer crash'));
  p.setDefaultTimeout(20000);
}
async function ready(p){
  await p.waitForFunction(()=>window.__ready||window.__error);
  await p.evaluate(async()=>{
    if(window.__error)throw Error(window.__error);
    await document.fonts.ready;
    window.g=SG.game;
    window.draw=(t=.05)=>{g.noRender=false;g.step(t);g.noRender=true;};
  });
}
async function shot(p,i){
  const data=await p.screenshot({scale:'css',path:path.join(out,files[i-1]+'.png')});
  const w=data.readUInt32BE(16),h=data.readUInt32BE(20);
  check(files[i-1],{w,h,bytes:data.length},w>=1280&&h>=720&&data.length>100000);
  captured.add(i);
}
function models(){
  const v=new THREE.Vector3(),ratios={},paint={};
  let count=0,gap=0;
  for(const [id,spec] of Object.entries(SG.CATS)){
    const c=new SG.Critter(spec,{atlas:512});c.settle();
    if(spec.tail!==false||c.tailN||c.bp.charts.some(p=>p.name.startsWith('tail')))throw Error('tail '+id);
    const body=c.bp.charts.find(p=>p.name==='body'),box=new THREE.Box3();
    for(let i=body.v0;i<body.v1;i++)box.expandByPoint(v.fromArray(c.bp.pos,i*3));
    box.getSize(v);ratios[id]=v.z/v.x;
    c.root.updateMatrixWorld(true);c.skin.skeleton.update();
    if(id==='octopus'){
      const initial=c.snapshot();
      for(const part of c.parts.filter(p=>p.name.startsWith('tentacle'))){
        const b=part.bp;
        c.beginStroke(false);
        for(const t of [.18,.5,.82,.97]){
          c.skin.getVertexPosition(Math.floor(b.v0+(b.v1-b.v0)*t),v).applyMatrix4(c.skin.matrixWorld);
          if(!c.paint(v,.045,[42,117,204],.73,0,.8))throw Error(part.name+' brush '+t);
        }
        const stroke=c.endStroke();
        let painted=0;
        for(let y=0;y<part.th;y++)for(let x=0;x<part.tw;x++){
          if(c.alb[((part.ry+y)*c.A+part.rx+x)*4]!==255)painted++;
        }
        if(!painted||!stroke.parts[c.parts.indexOf(part)])throw Error('empty '+part.name);
        paint[part.name]=painted;
        c.undoStroke(stroke);
        if(c.paintedRatio()!==0||c.alb.some((x,i)=>x!==initial.a[i])||c.orm.some((x,i)=>x!==initial.o[i]))throw Error('undo '+part.name);
      }
    }
    for(const pose of SG.POSE_PAGES.flat()){
      c.setPose(pose);c.settle();c.root.updateMatrixWorld(true);c.skin.skeleton.update();
      let low=Infinity;
      for(let i=0;i<c.skin.geometry.attributes.position.count;i++){
        c.skin.getVertexPosition(i,v).applyMatrix4(c.skin.matrixWorld);
        low=Math.min(low,v.y);
      }
      if(!(Math.abs(low)<1e-6))throw Error(JSON.stringify({id,pose,low}));
      gap=Math.max(gap,Math.abs(low));count++;
    }
    c.dispose();
  }
  return {ratios,count,gap,paint};
}
// In-engine inspection scene. Actual skinned meshes, atlas colours, game postprocessing.
function showcase(){
  const sc=new THREE.Scene(),cam=new THREE.OrthographicCamera(-2.16,2.16,1.215,-1.215,.01,30);
  sc.environment=SG.scene.environment;sc.environmentIntensity=.54;
  cam.position.set(0,2.55,10);cam.lookAt(0,.62,0);
  const light=new THREE.DirectionalLight(0xffe5ce,2.25);
  light.position.set(-3,6,4);light.castShadow=true;light.shadow.normalBias=.004;
  light.shadow.mapSize.set(2048,2048);
  const rim=new THREE.DirectionalLight(0x8edcff,2);rim.position.set(2,3,-4);
  const floor=new THREE.Mesh(new THREE.PlaneGeometry(200,200),new THREE.MeshStandardMaterial({color:0x537994}));
  floor.rotation.x=-Math.PI/2;floor.receiveShadow=true;
  sc.add(floor,light,rim,new THREE.HemisphereLight(0xfff6dd,0xe4c4fc,1.2));
  const line=['stand','stand','handstand','pawsup'];
  line.forEach((pose,i)=>{
    const c=new SG.Critter(SG.CATS.octopus);
    c.setPose(pose);c.settle();
    const palette=[[255,146,124],[255,146,124],[150,185,255],[255,203,105]];
    c.eachTexel((x,y,z,n,u,v)=>{
      if(n.startsWith('tentacle')&&v>c.parts.find(p=>p.name===n).th*.75)return [255,233,206];
      if(n.startsWith('ear'))return [247,116,122];
      if(i===2&&Math.floor(y*13)%2)return [253,237,194];
      if(i===3&&Math.sin(x*37+Math.sin(y*25))>.48)return [193,110,57];
      return palette[i];
    });
    if(i<2){
      const pt=new THREE.Vector3(0,c.measure().size[1]*.78,.14);
      g.fx.attach(c);c.beginStroke(false);
      g.fx.stamp(c,pt,new THREE.Vector3(1,0,0),new THREE.Vector3(0,1,0),.175,'eyes',{rough:.73,metal:0});
      c.endStroke();g.fx.flush(c);
    }
    c.root.position.x=(i-1.5)*1.03;
    c.root.rotation.y=[0,Math.PI/2,.22,-.34][i];sc.add(c.root);
  });
  SG.bus.emit('mode',{mode:'view'});
  SG.post.render(sc,cam,0);
  const top=document.createElement('div');
  top.style.cssText='position:fixed;inset:9% 0 auto;text-align:center;font:36px SushiTC;color:white;text-shadow:0 3px 4px #163550';
  top.textContent=SG.CATS.octopus.name;document.body.append(top);
  const labels=document.createElement('div');
  labels.style.cssText='position:fixed;inset:auto 2.3% 11%;display:flex;justify-content:space-around';
  for(const text of ['正面','側面',...line.slice(2).map(p=>SG.POSE_INFO[p].label)]){
    const el=document.createElement('div');el.textContent=text;
    el.style.cssText='font:22px SushiTC;color:white;text-align:center;background:#13263bdd;border-radius:20px;padding:7px;width:180px';
    labels.append(el);
  }
  document.body.append(labels);
}
async function layout(p,selectors){
  const r=await p.evaluate(selectors=>{
    const boxes=selectors.flatMap(s=>Array.from(document.querySelectorAll(s)));
    const faults=[];
    for(const [i,el] of boxes.entries()){
      const a=el.getBoundingClientRect();
      if(!a.width||a.x<0||a.y<0||a.right>innerWidth+.1||a.bottom>innerHeight+.1||
        el.scrollWidth>el.clientWidth+1||el.scrollHeight>el.clientHeight+1)faults.push([el.className,el.dataset.body,a.toJSON(),el.scrollHeight,el.clientHeight]);
      for(const other of boxes.slice(i+1)){
        const b=other.getBoundingClientRect();
        if(!el.contains(other)&&!other.contains(el)&&a.right>b.x+.1&&b.right>a.x+.1&&a.bottom>b.y+.1&&b.bottom>a.y+.1)
          faults.push([el.className,other.className,'overlap']);
      }
    }
    return {size:[innerWidth,innerHeight],elements:boxes.length,faults};
  },selectors);
  check('layout '+selectors[0],r,r.elements>=selectors.length&&!r.faults.length);
}
async function picker(p,key){
  await p.keyboard.press(key);await p.waitForSelector('.bp:not(.hide)');
  assert.equal(await p.locator('[data-body]').count(),21);
  await p.click('[data-body="octopus:1"]');
  await p.waitForFunction(()=>g.pick.cat.breed==='octopus');
  await layout(p,['.bp','.bp .grid','.breed','.bp button']);
}
async function painting(p){
  await p.evaluate(()=>{g.paused=g.noRender=true;g.start('cat','mochi');draw(.4);});
  for(const size of [small,big]){
    await p.setViewportSize(size);
    await picker(p,'b');await p.keyboard.press('Escape');
    const before=await p.evaluate(()=>{
      g.place('you',4.1,0,-3.67,-Math.PI/2);
      Object.assign(g.cam,{yaw:g.me.yaw,pitch:.18,dist:2.85,boom:null,kk:null});
      draw(.7);return SG.camera.position.toArray();
    });
    await p.keyboard.press('f');await p.waitForSelector('[data-view=side]');
    assert.deepEqual(await p.evaluate(()=>{draw();return SG.camera.position.toArray();}),before);
    await layout(p,['.pp','.cbar','.ctx button','.views']);
    const points=[];
    for(const [button,index] of [['front',0],['side',1],['side',3],['back',2],['c',3],['c',0],['c',1],['c',2]]){
      if(button==='c')await p.keyboard.press('c');else await p.click('[data-view='+button+']');
      const point=await p.evaluate(index=>{
        for(let i=0;i<12;i++){
          g.step(1/60);
          const {x,y,z}=SG.camera.position,m=g.me;
          if(x>=4.4||SG.room.segWalls(m.x,m.y+.54,m.z,x,y,z,false,.029)<1)throw Error('wall '+[x,y,z]);
          if(Math.abs(g.cam.yaw-m.yaw-index*Math.PI/2)>1e-9||SG.camera.fov!==68||g.cam.dist!==2.85)throw Error('orbit '+index);
        }
        return [index,+SG.camera.position.x.toFixed(3)];
      },index);
      points.push(point);
    }
    check('F unchanged, yaw quarters / wall X < 4.4, 68°',points);
    await p.mouse.move(510,320);await p.mouse.down({button:'middle'});await p.mouse.move(580,325);await p.mouse.up({button:'middle'});
    assert.ok(await p.evaluate(()=>Math.abs(g.cam.yaw-g.me.yaw-Math.PI)>.1));
    if(size===big){
      await p.evaluate(()=>{
        g.place('you',0,0,-4.2,0);
        Object.assign(g.cam,{yaw:0,kk:null});
        draw(.65);
      });
      await p.click('[data-view=front]');await p.evaluate(()=>draw(.2));
      await pointerPaint(p);
      await p.click('[data-view=side]');await p.mouse.move(100,660);
      await p.evaluate(()=>draw(.95));await p.waitForTimeout(2350);await shot(p,2);
      const remap=await p.evaluate(()=>{
        g.setBody('mochi',1);
        const regular=g.me.c.paintedRatio();
        g.setBody('octopus',1);
        return [regular,g.me.c.paintedRatio(),g.paint.undo.length];
      });
      check('painted body swap and back',remap,remap[0]>0&&remap[1]>0&&remap[2]===0);
    }
    await p.keyboard.press('f');
    await p.keyboard.down('c');assert.equal(await p.evaluate(()=>{g.step(.1);return g.me.c.pose;}),'crouch');
    await p.keyboard.up('c');await p.evaluate(()=>g.step(.1));
  }
}
async function pointerPaint(p){
  const xy=await p.evaluate(()=>{
    const c=g.me.c,ray=new THREE.Raycaster();
    for(let y=innerHeight*.62;y<innerHeight*.74;y+=3)for(let x=innerWidth*.52;x<innerWidth*.6;x+=3){
      ray.setFromCamera({x:x/innerWidth*2-1,y:1-y/innerHeight*2},SG.camera);
      if(c.raycast(ray)?.part.name.startsWith('tentacle'))return [x,y];
    }
    throw Error('no visible tentacle');
  });
  await p.keyboard.press('m');
  for(const stamp of [false,true]){
    if(stamp)await p.click('[data-stamp=eyes]');
    await p.mouse.click(...xy);
    const parts=await p.evaluate(()=>Object.keys(g.paint.undo.at(-1).parts).map(i=>g.me.c.parts[i].name));
    check(stamp?'mirror stamp':'mirror brush',parts,['L','R'].every(side=>parts.some(n=>n.startsWith('tentacle')&&n.endsWith(side))));
    await p.keyboard.press('z');
    assert.equal(await p.evaluate(()=>g.me.c.paintedRatio()),0);
  }
  await p.keyboard.press('m');await p.click('[data-tool=brush]');
  await p.evaluate(()=>{SG.ui.P.setRGB([245,120,95]);g.paint.size=.16;});
  await p.mouse.move(800,336);await p.mouse.down();await p.mouse.move(800,547,{steps:14});await p.mouse.up();
  await p.evaluate(()=>draw(.15));
  assert.ok(await p.evaluate(()=>g.me.c.paintedRatio()>0));
}
async function shooting(p){
  const initial=await p.evaluate(()=>{
    g.paused=g.noRender=true;
    window.startDogs=unlimited=>{
      Object.assign(g.settings,{map:'home',dogs:2,mode:'basic',unlimited,ammo:7});
      g.start('dog','shiba');g.step(.2);
      window.friend=g.ents.find(e=>e.bot&&e.team==='dog');
      window.you=()=>g.state.players.you;
      window.fireAt=(dog,target)=>{
        const v=new THREE.Vector3(dog.x,dog.y+dog.eyeH,dog.z);
        return g.fire(dog,v,target?target.c.center(new THREE.Vector3()).sub(v).normalize():new THREE.Vector3(0,0,1));
      };
    };
    startDogs(true);
    const warm=[];
    for(let i=0;i<4;i++){warm.push(fireAt(g.me));g.step(.45);}
    const cats=g.ents.filter(e=>e.team==='cat');
    const octopus=cats.some(e=>e.c.spec?.octopus||e.c.bp.charts.some(a=>a.name==='tentacle0L'));
    g.skip();g.step(.1);
    friend.ai.wait=100;
    window.free=0;window.dry=0;
    SG.bus.on('miss',m=>{if(m.dog==='you'&&m.free)free++;});
    SG.bus.on('dryfire',()=>dry++);
    const friendly=[];
    for(let i=0;i<3;i++){
      friendly.push(fireAt(g.me,friend));g.step(1.55);
    }
    return {warm,octopus,friendly,free,heat:you().overheatUntil,miss:you().missStreak};
  });
  check('warm-up / bot pool / teammate x3',initial,initial.octopus&&initial.warm.every(Boolean)&&initial.friendly.every(Boolean)&&initial.free===3&&!initial.heat&&!initial.miss);
  const streak=await p.evaluate(()=>{
    g.me.yaw=0;g.me.pitch=-.06;draw(.1);
    const steps=[];
    for(let i=0;i<3;i++){
      if(i)g.step(1.55);
      g.hudMouse(0,true);g.hudMouse(0,false);steps.push(you().missStreak);
    }
    draw(.05);
    return {steps,duration:you().overheatUntil-you().lastShot,dry,toast:document.querySelector('.toast.on')?.textContent,
      reticle:document.querySelector('.cross.hot:not(.hide)')?.dataset.heat};
  });
  check('unlimited 3 misses',streak,String(streak.steps)==='1,2,0'&&Math.abs(streak.duration-2.5)<1e-8&&streak.dry===1&&streak.reticle&&streak.toast==='連續打空 3 槍！彩彈槍冷卻 2.5 秒');
  await shot(p,5);
  const result=await p.evaluate(()=>{
    const last=you().lastShot;
    g.step(1.65);
    const blocked=!fireAt(g.me)&&last===you().lastShot;
    g.step(.95);
    const resumed=fireAt(g.me)&&you().lastShot>last;
    const effects=[you().missStreak];
    const prey=g.ents.filter(e=>e.team==='cat'&&!e.out);
    for(const action of [{fleeing:true},{hit:prey[0].id},{},{hit:prey[1].id,decoy:true}]){
      g.step(1.6);
      g.dispatch({type:'shoot',dog:'you',now:g.simT,...action});
      effects.push(you().missStreak);
    }
    if(String(effects)!=='1,1,0,1,0')throw Error('running, hit, decoy '+effects);
    const bot=[];
    for(let i=0;i<3;i++){bot.push(fireAt(friend));g.step(i===2?1.7:1.55);}
    const botBlocked=!fireAt(friend)&&g.state.players[friend.id].overheatUntil>g.simT;
    startDogs(false);g.skip();g.step(.2);friend.ai.wait=100;
    const ammo=[];
    for(let i=0;i<4;i++){
      if(i>1)g.step(1.55);
      if(!fireAt(g.me))throw Error('limited shot '+i);
      ammo.push(you().ammo);
      if(!i){g.step(1.4);if(fireAt(g.me))throw Error('early limited');g.step(.15);}
    }
    return {blocked,resumed,effects,bot,botBlocked,ammo,interval:SG.RULES.dog.shotIntervalSec,heat:you().overheatUntil};
  });
  check('blocked +1.70 / restored +2.65 / bot / limited',result,result.blocked&&result.resumed&&result.bot.every(Boolean)&&result.botBlocked&&String(result.ammo)==='6,5,4,3'&&result.interval===1.5&&!result.heat);
}
async function until(fn){
  const end=Date.now()+10000;
  while(!fn()){if(Date.now()>end)throw Error('timeout '+fn);await wait(15);}
}
async function udp(service,code,port){
  const lan=await import('../../server/lan.js');
  const opts={port,address:'127.0.0.1',interval:100};
  let row;
  const listener=lan.scan(list=>{row=list.find(r=>r.code===code);},opts);
  const beacon=lan.broadcast(()=>({...service.summary(code),port}),opts);
  try{await until(()=>row);return row;}
  finally{beacon.close();listener.close();}
}
async function rooms(browser,service,url,port){
  const A=await browser.newPage({viewport:small}),B=await browser.newPage({viewport:big});
  for(const p of [A,B]){
    watch(p);await p.goto(url+'/?seed=7&nolock=1');await ready(p);
  }
  await A.click('[data-act=mm-create]');await A.click('[data-host="1"]');
  await A.fill('[aria-label=房間名稱]','牧場躲貓貓');
  await A.click('[data-map=barn]');await A.fill('[data-f=prep]','45');
  await A.click('[data-k=ammoLimit] .nx');await A.fill('[data-f=ammo]','7');
  await A.click('[data-k=fHorror] .nx');await A.click('[data-act=hs-start]');
  const code=await A.innerText('.room-card .code b');
  const api=async()=> (await (await fetch(url+'/api/rooms')).json()).find(r=>r.code===code);
  for(const [label,r] of [['HTTP',await api()],['UDP loopback',await udp(service,code,port)]]){
    check(label,r,r.map==='barn'&&r.prepSec===45&&r.seekSec===300&&r.ammoText==='限彈 7 發'&&String(r.filters)==='恐怖');
  }
  const expected=['室內牧場穀倉','躲 45s / 找 300s','限彈 7 發','恐怖濾鏡'];
  for(const [name,map,mode,prep,unlimited,fMono,fMosaic] of [
    ['午後捉迷藏','home','basic',60,true,false,0],
    ['畫框裡的秘密','museum','double',90,false,true,0],
    ['黃色迷宮探險隊','backrooms','team',75,true,false,1]
  ])service.createRoom({name,map,mode,prep,unlimited,fMono,fMosaic},false);
  await B.click('[data-act=mm-find]');await B.waitForSelector('.room-row .btn');
  const row=B.locator('.room-row').filter({hasText:'牧場躲貓貓'});
  const text=await row.innerText();
  check('B public row',text,expected.every(t=>text.includes(t)));
  await layout(B,['.find-box','.room-row','.rule-badges b']);
  await shot(B,3);await row.locator('button').click();
  await B.waitForFunction(()=>g.lobby&&!g.net.host&&document.querySelector('.mapcard img').naturalWidth);
  const lobby=async(p)=>p.evaluate(()=>{
    const img=document.querySelector('.mapcard img');
    return {map:SG.room.map,thumbnail:img.src===g.mapImage()&&img.naturalWidth>0,name:document.querySelector('.mapcard b').textContent,
      badges:document.querySelector('.room-card .rule-badges').innerText,host:g.net.host,mode:SG.ui2.t(g.settings.mode)};
  });
  const guest=await lobby(B);
  check('B guest lobby',guest,!guest.host&&guest.thumbnail&&guest.name===expected[0]&&[...expected,guest.mode].every(t=>guest.badges.includes(t)));
  await layout(B,['.mapcard','.cnt','.bodyb','.lot','.room-card','.room-card .rule-badges b']);
  await shot(B,4);
  await picker(B,'j');await B.keyboard.press('Escape');
  await A.waitForFunction(()=>g.ents.some(e=>e.id!=='you'&&e.c.bp.charts.some(c=>c.name==='tentacle0L')));
  await B.evaluate(()=>SG.net.send({type:'settings',settings:{prep:9,map:'home'}}));
  await wait(250);assert.equal((await api()).prepSec,45);
  await A.click('.edit-rules');await A.click('[data-map=museum]');
  await A.fill('[data-f=prep]','85');await A.click('[data-k=ammoLimit] .nx');
  await A.click('[data-k=fMono] .nx');await A.click('[data-mode=basic]');
  await A.click('[data-act=hs-start]');
  for(const p of [A,B]){
    await p.waitForFunction(()=>SG.room.map==='museum'&&document.querySelector('.mapcard b').textContent==='波普美術館'&&document.querySelector('.mapcard img').naturalWidth);
    const updated=await lobby(p);
    check('live host edit / guest edit ignored / J octopus replicated',updated,updated.thumbnail&&['基本','波普美術館','85s','無限彈','單色','恐怖'].every(t=>updated.badges.includes(t)));
  }
  await layout(A,['.mapcard','.cnt','.bodyb','.lot','.room-card','.room-card .rule-badges b']);
  assert.equal((await api()).map,'museum');
  for(const p of [A,B]){assert.equal(await p.evaluate(()=>g.errors||0),0);await p.close();}
}
// Bypass the client-side shot guard and observe accepted blasts on the other socket.
async function authority(url){
  const sockets=[];
  async function peer(request){
    const ws=new WebSocket(url.replace('http:','ws:')+'/ws');
    sockets.push(ws);
    const p={send:m=>ws.send(JSON.stringify(m)),blasts:0,dry:0};
    ws.onopen=()=>p.send(request);
    ws.onmessage=e=>{
      const m=JSON.parse(e.data);
      if(m.type==='joined'){p.id=m.id;p.code=m.code;}
      if(m.type==='seal')p.send({type:'sealed'});
      if(m.type==='state'){p.st=m.st;p.actors=m.actors;}
      if(m.type==='blast')p.blasts++;
      if(m.type==='dry')p.dry++;
    };
    await until(()=>p.st);return p;
  }
  try{
    const dog=await peer({type:'create',settings:{public:false,mode:'basic',unlimited:true,prep:60}});
    const cat=await peer({type:'join',code:dog.code});
    dog.send({type:'move',phase:'lobby',v:{x:-7.8,y:0,z:5.95,yaw:0}});
    await until(()=>dog.actors.find(a=>a.id===dog.id).mat);
    dog.send({type:'start'});await until(()=>cat.st.phase==='prep');
    for(const p of [dog,cat])p.send({type:'vote',phase:'prep'});
    await until(()=>dog.st.phase==='seek');
    const shot=()=>dog.send({type:'shoot',dir:[1,0,0]});
    const info=()=>dog.st.players[dog.id];
    const times=[];
    for(let i=1;i<=3;i++){
      if(i>1)await until(()=>dog.st.seekElapsed-times.at(-1)>=1.55);
      shot();await until(()=>info().misses===i&&cat.blasts===i);times.push(info().lastShot);
    }
    const last=times[2],duration=info().overheatUntil-last;
    await until(()=>dog.st.seekElapsed-last>=1.7);
    const attempt=dog.st.seekElapsed-last;
    shot();await until(()=>dog.dry===1);
    assert.equal(info().lastShot,last);assert.equal(cat.blasts,3);
    await until(()=>dog.st.seekElapsed-last>2.6);
    shot();await until(()=>cat.blasts===4&&info().misses===4);
    check('server rejects fourth packet, then recovers',{times,duration,attempt,dry:dog.dry,resumed:info().lastShot-last,blasts:cat.blasts},
      Math.abs(duration-2.5)<1e-6&&attempt<2.5&&info().missStreak===1);
  }finally{for(const ws of sockets)ws.close();}
}
async function desktopCheck(){
  const appRoot=path.join(desktop,'app');
  for(const name of ['index.html','css/ui.css','src/game.js','src/ui/ui.js','src/ui/ui2.js','src/render/critter.js','src/net/net.js','server/lan.js','server/room-server.js']){
    const src=path.resolve(web,name.startsWith('server/')?'..':'.',name);
    assert.ok(fs.readFileSync(src).equals(fs.readFileSync(path.join(appRoot,name))),name);
  }
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'cats-polish-profile-'));
  const executablePath=process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron'));
  const app=await _electron.launch({executablePath,args:['--user-data-dir='+profile,desktop]});
  try{
    const p=await app.firstWindow();watch(p);
    await app.evaluate(({BrowserWindow})=>BrowserWindow.getAllWindows()[0].setContentSize(1600,900));
    await ready(p);
    const version=await app.evaluate(()=>process.versions.electron);
    check('Electron file launch + runtime and server sync',version,version==='33.2.0'&&p.url().startsWith('file:')&&await p.evaluate(()=>g.electron));
    await p.click('[data-act=mm-play-cat]');
    await p.waitForFunction(()=>g.state?.phase==='prep');
    await picker(p,'b');await p.mouse.move(90,590);
    await p.waitForTimeout(500);await shot(p,6);
    assert.equal(await p.evaluate(()=>g.errors||0),0);
  }finally{await app.close();fs.rmSync(profile,{recursive:true,force:true});}
}
async function run(){
  fs.mkdirSync(out,{recursive:true});
  const service=(await import('../../server/room-server.js')).createRoomServer();
  const {port}=await service.listen(0,'127.0.0.1');
  const url='http://127.0.0.1:'+port;
  try{
    const browser=await chromium.launch(process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:'chrome'});
    try{
      const p=await browser.newPage({viewport:big});watch(p);
      await p.goto(url+'/?seed=7&nolock=1');await ready(p);
      check('Chrome '+browser.version(),await p.evaluate(()=>THREE.REVISION));
      await p.evaluate(()=>{g.paused=g.noRender=true;});
      const model=await p.evaluate(models);
      check('7 tailless cats x 18 poses / 8 UV tentacles + exact undo',model,
        Object.keys(model.ratios).length===7&&model.count===126&&model.gap<1e-6&&model.ratios.octopus<=.65&&Object.keys(model.paint).length===8);
      await painting(p);await shooting(p);
      await p.evaluate(showcase);await shot(p,1);
      assert.equal(await p.evaluate(()=>g.errors||0),0);await p.close();
      await rooms(browser,service,url,port);
      await authority(url);
    }finally{await browser.close();}
  }finally{await service.close();}
  await desktopCheck();
  check('console.error / pageerror / crash',errors,errors.length===0);
  check('live PNGs',captured.size,captured.size===6);
}
run().catch(e=>{console.error(e,errors);process.exitCode=1;});
