#!/usr/bin/env node
// Node 24, Playwright, Chrome and Electron 33.2.0. Run desktop/copy-web.js first.
'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium,_electron}=require('playwright');
const web=path.resolve(__dirname,'..'),desktop=path.resolve(web,'../desktop');
const out=path.resolve(process.argv[2]||path.join(os.homedir(),'.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/overhaul_4maps_fps_ui'));
const names=['01-title-clean-4buttons-atrio-bg','02-map-atrio-courtyard','03-map-platformer-park',
  '04-map-toony-tiny-town','05-map-cartoon-city','06-clean-hud-and-smooth-fps',
  '07-ingame-esc-pause-menu-singleplayer','08-electron-create-room-4maps'];
const labels={city:'卡通城市街區',platformer:'多邊形跑酷浮島',tinycity:'微縮卡通小鎮',atrio:'綠植拱廊貓庭院'};
const ids=Object.keys(labels),viewport={width:1440,height:810},errors=[],requests=[],captured=new Set();
function check(name,value,ok=true){
  console.log(ok?'PASS':'FAIL',name,JSON.stringify(value));
  assert.ok(ok,name);
}
function watch(p,origin){
  p.setDefaultTimeout(18000);
  p.on('pageerror',e=>errors.push(String(e)));
  p.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  function record(url){
    if(/^(https?|wss?):/.test(url)&&(!origin||new URL(url).host!==new URL(origin).host))requests.push(url);
  }
  p.on('request',r=>record(r.url()));
  p.on('websocket',s=>record(s.url()));
}
async function ready(p){
  await p.waitForFunction(()=>window.__ready||window.__error);
  await p.evaluate(()=>{
    if(window.__error)throw Error(window.__error);
    window.g=SG.game;
    window.draw=(t=0)=>{g.noRender=false;g.step(t);g.noRender=true;};
    window.view=(eye,look,fov)=>{
      const c=SG.camera;
      c.position.set(...eye);c.lookAt(...look);c.fov=fov;c.updateProjectionMatrix();c.updateMatrixWorld(true);
      draw();
    };
  });
}
async function shot(p,i,ui=true){
  const data=ui?await p.screenshot({scale:'css'}):Buffer.from(await p.evaluate(()=>{draw();return SG.post.renderer.domElement.toDataURL().split(',')[1]}),'base64');
  const w=data.readUInt32BE(16),h=data.readUInt32BE(20);
  check(names[i-1],[w,h],w>=1280&&h>=720);
  fs.writeFileSync(path.join(out,names[i-1]+'.png'),data);
  captured.add(i);
}
// Read the normal lit framebuffer. A separate flat ID pass locates only visible skin.
// Background samples are projected from the same wall or asphalt, clear of the silhouette.
function measure({angle,road}){
  const c=SG.camera,m=g.me,R=SG.post.renderer,gl=R.getContext(),w=gl.drawingBufferWidth,h=gl.drawingBufferHeight;
  const a=angle*Math.PI/180,dir=road?1:-1;
  view([m.x+1.52*Math.sin(a),1.16,m.z+dir*1.52*Math.cos(a)],[m.x,road?.09:.5,m.z],85);
  const px=new Uint8Array(w*h*4),mask=new Uint8Array(px.length);
  gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,px);
  const rt=new THREE.WebGLRenderTarget(w,h),black=new THREE.MeshBasicMaterial({color:0}),white=new THREE.MeshBasicMaterial();
  const saved=[];
  try{
    SG.scene.traverseVisible(o=>{
      if(o.isMesh){saved.push([o,o.material]);o.material=o===m.c.skin?white:black;}
    });
    R.setRenderTarget(rt);R.render(SG.scene,c);R.readRenderTargetPixels(rt,0,0,w,h,mask);
  }finally{
    R.setRenderTarget(null);rt.dispose();black.dispose();white.dispose();
    for(const [o,mat] of saved)o.material=mat;
  }
  const skin=[0,0,0],back=[0,0,0];
  let n=0,k=0;
  for(let j=6;j<h-6;j+=3)for(let i=6;i<w-6;i+=3){
    const idx=(j*w+i)*4;
    if(mask[idx]<250||mask[idx+12]<250||mask[idx-12]<250||mask[idx+w*12]<250||mask[idx-w*12]<250)continue;
    for(let ch=0;ch<3;ch++)skin[ch]+=px[idx+ch];n++;
  }
  for(const s of [-1,1])for(const v of road?[-.22,0,.22]:[.25,.48,.74]){
    const point=new THREE.Vector3(m.x+s*.56,road?0:v,road?m.z+v:SG.room.map==='city'?1.82:1.7155);
    const q=point.clone().project(c),ray=new THREE.Raycaster();
    ray.setFromCamera(q,c);
    const hit=ray.intersectObjects([SG.room.batched,SG.room.dyn,m.c.skin],true)[0];
    if(!hit||hit.object===m.c.skin||hit.point.distanceTo(point)>.045)continue;
    for(let dx=-4;dx<=4;dx++)for(let dy=-4;dy<=4;dy++){
      const i=Math.floor((1+q.x)*w/2)+dx,j=Math.floor((1+q.y)*h/2)+dy,offset=(j*w+i)*4;
      if(i<0||j<0||i>=w||j>=h||mask[offset])continue;
      for(let ch=0;ch<3;ch++)back[ch]+=px[offset+ch];k++;
    }
  }
  if(n<80||k<162)throw Error('sample coverage '+[angle,n,k]);
  const avg=(a,d)=>a.map(x=>+(x/d).toFixed(2)),body=avg(skin,n),bg=avg(back,k);
  return {angle,n,k,body,bg,delta:+(body.reduce((t,x,i)=>t+Math.abs(x-bg[i]),0)/3).toFixed(3)};
}
async function camo(p,id,road=false){
  await p.evaluate(({road,id})=>{
    g.paused=g.noRender=true;g.settings.map=id;g.settings.mode='basic';
    g.start('cat','mochi');
    const x=road?1.62:id==="city"?-6.52:-11.95,z=road?.95:1.48;
    g.place('you',x,0,z,road?0:Math.PI);
    if(road)g.setPose('prone');
    draw(.5);
    view([x,1.24,z+(road?1.56:-1.67)],[x,road?.1:.51,z],66);
  },{road,id});
  await p.keyboard.press('f');
  const xy=await p.evaluate(road=>{
    if(!g.paint.on||g.paint.flat||!g.opts.post||!g.opts.shadows)throw Error('paint mode or lighting');
    const v=new THREE.Vector3(g.me.x+.56,road?0:.69,road?g.me.z:SG.room.map==="city"?1.82:1.7155).project(SG.camera);
    return [Math.floor((1+v.x)*g.vw/2),Math.floor((1-v.y)*g.vh/2)];
  },road);
  await p.mouse.move(...xy);
  await p.keyboard.down('Space');
  const hex=await p.evaluate(()=>{
    draw(1/60);const l=document.querySelector('.loupe');
    if(!l.offsetWidth)throw Error('missing eyedropper');return l.lastChild.textContent;
  });
  await p.keyboard.up('Space');
  const rgb=await p.evaluate(()=>{g.fillAll();draw(2.5);return g.paint.rgb;});
  assert.equal(hex,'#'+Buffer.from(rgb).toString('hex').toUpperCase());
  check(id+' Space '+(road?'road':'wall'),{xy,rgb,hex},rgb.some(v=>v>40)&&rgb.some(v=>v<220));
  await p.keyboard.down('Shift');await p.keyboard.down('Space');
  const lit=await p.evaluate(([x,y])=>{
    draw();const gl=SG.post.renderer.getContext(),ref=new Uint8Array(4);
    gl.readPixels(x,SG.post.height-1-y,1,1,gl.RGBA,gl.UNSIGNED_BYTE,ref);
    return {ref:Array.from(ref.slice(0,3)),loupe:document.querySelector('.loupe b').textContent};
  },xy);
  await p.keyboard.up('Space');await p.keyboard.up('Shift');
  const value=await p.evaluate(()=>g.paint.rgb);
  check(id+' Shift+Space',{...lit,value},lit.ref.every((n,i)=>Math.abs(n-value[i])<=2)&&
    lit.loupe==='#'+Buffer.from(value).toString('hex').toUpperCase());
  await p.keyboard.press('f');await p.evaluate(()=>draw(.75));
  for(const angle of [-28,0,28]){
    const d=await p.evaluate(measure,{angle,road});
    check(id+' lit DeltaRGB',d,d.delta<=8.5);
  }
}
async function perf(p){
  const metrics=await p.evaluate(async()=>{
    const gl=SG.post.renderer.getContext(),gpu=gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL);
    const raf=()=>new Promise(requestAnimationFrame);
    // Same default quality and renderer. Adjust only the test roster to 1+6+1.
    const original=SG.RULES.solo.botCatsWhenCat;
    SG.RULES.solo.botCatsWhenCat=6;
    try{g.settings.map='city';g.start('cat','mochi');}finally{SG.RULES.solo.botCatsWhenCat=original;}
    g.place('you',.03,0,3.8,Math.PI);g.cam.yaw=.15;g.cam.pitch=.34;
    g.setPose('sit');g.me.c.settle();
    await new Promise(r=>setTimeout(r,1100));
    const pos=g.me.c.skin.geometry.attributes.position;let version;
    const old=gl.readPixels;
    let reads=0;
    gl.readPixels=function(...args){reads++;return old.apply(this,args);};
    const work=[],interval=[];
    let duration,scans,wall;
    try{
      g.skip();
      const dog=g.ents.find(e=>e.team==='dog');
      const warm=performance.now();
      while(!g.me.c._still||(dog.ai.scans||0)<2){
        await raf();
        if(performance.now()-warm>5000)throw Error('did not settle');
      }
      version=pos.version;
      const baseline=dog.ai.scans,t0=g.state.seekElapsed;
      const start=performance.now();let last=start;
      do{
        await raf();const now=performance.now();interval.push(now-last);last=now;
        work.push(g.frameWork);
        if(g.state.phase!=='seek'||g.ents.length!==8||g.subSteps!==1)throw Error('seek interrupted');
        duration=now-start;if(duration>8000)throw Error('seek scan timeout');
        scans=dog.ai.scans-baseline;wall=g.state.seekElapsed-t0;
      }while(duration<4000||scans<8||wall<4);
    }finally{gl.readPixels=old;}
    const mean=a=>a.reduce((s,x)=>s+x,0)/a.length;
    const p95=a=>a.slice().sort((a,b)=>a-b)[Math.floor(.95*a.length)];
    const begin=performance.now();
    for(let i=0;i<1000;i++)g.visibleAreas(SG.camera);
    const visibilityMs=(performance.now()-begin)/1000;
    return {gpu,preserve:gl.getContextAttributes().preserveDrawingBuffer,actors:g.ents.length,scans,reads,
      duration,simSec:wall,frames:work.length,fps:1000/mean(interval),intervalMs:mean(interval),intervalP95:p95(interval),
      frameWorkMs:mean(work),workP95:p95(work),visibilityMs,uploads:pos.version-version,calls:SG.post.sceneCalls};
  });
  check('default Chrome / 8 actors / real time',metrics,!metrics.preserve&&metrics.reads===0&&metrics.scans>=8&&
    !/swiftshader|llvmpipe|software/i.test(metrics.gpu)&&metrics.duration>=4000&&metrics.frameWorkMs<9&&
    metrics.visibilityMs<.1&&metrics.uploads===0&&metrics.calls<=35);
  await p.keyboard.press('F3');await p.waitForSelector('.fps:visible');
  await shot(p,6);await p.keyboard.press('F3');
  const paint=await p.evaluate(()=>{
    const gl=SG.post.renderer.getContext(),old=gl.readPixels;
    let reads=0;
    gl.readPixels=function(...args){reads++;return old.apply(this,args);};
    try{
      const me=g.me;
      g.setPaintMode(true);
      g.step(.6);
      g.setPaintMode(false);
      return {reads,white:g.whiteLeft,phase:g.state.phase,team:me.team};
    }finally{gl.readPixels=old;}
  });
  check('seek paint panel / automatic coverage',paint,paint.reads===0&&paint.phase==='seek'&&paint.team==='cat'&&paint.white===100);
  const batch=await p.evaluate(async()=>{
    // Drain a batch of complete update + render frames, independent of display vsync.
    const gl=SG.post.renderer.getContext(),read=gl.readPixels;
    let reads=0;
    gl.readPixels=function(...args){reads++;return read.apply(this,args);};
    const drain=async()=>{
      const f=gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE,0);
      gl.flush();
      try{
        for(let i=0;i<1000;i++){
          await new Promise(r=>setTimeout(r,1));
          const status=gl.clientWaitSync(f,0,0);
          if(status===gl.WAIT_FAILED)throw Error('fence failed');
          if(status!==gl.TIMEOUT_EXPIRED)return;
        }
        throw Error('GPU timeout');
      }finally{gl.deleteSync(f);}
    };
    g.paused=g.noRender=true;
    try{
      await drain();
      const start=performance.now(),frames=240,initial=g.state.seekElapsed;
      g.noRender=false;
      for(let i=0;i<frames;i++)g.step(1/120,120);
      g.noRender=true;
      await drain();
      const ms=(performance.now()-start)/frames;
      return {frames,ms,fps:1000/ms,reads,sim:g.state.seekElapsed-initial};
    }finally{gl.readPixels=read;g.paused=g.noRender=false;}
  });
  check('GPU fence / full frame throughput apart from display refresh',batch,batch.ms<9&&batch.reads===0&&batch.sim>1.99);
}
const mapShot={atrio:2,platformer:3,tinycity:4,city:5};
async function world(p,id){
  const info=await p.evaluate(id=>{
    g.paused=g.noRender=true;
    Object.assign(g.settings,{map:id,mode:'basic',night:false});
    g.start('cat','mochi');g.step(.2);
    const r=SG.room,deck=SG.layouts[id].deck;
    const gates=()=>r.doors.map(({x,z,across})=>{
      const a=across?1:0,b=1-a;
      return r.segSolid(x-a,1,z-b,x+a,1,z+b)<1;
    });
    const prep=[g.state.phase,r.sealed,...gates(),!!g.navPath(-9,5.95,0,0)];
    const limits=[[13.51,0],[-13.51,0],[0,10.01],[0,-10.01]].every(([x,z])=>r.blocked(x,z,0,.1,.24,1));
    const boundary=limits&&r.ceilingAt(0,0)===5.65&&r.segSolid(0,5,0,0,6,0)<1;
    const bridge=r.deck.length===1&&r.stairs.length===22&&r.groundAt(0,deck.z,2.3,0)===2.2&&
      !r.blocked(0,deck.z,0,.33,.24,1.48)&&r.segSolid(0,1,deck.z,0,3,deck.z)<1;
    view(...SG.mapViews[id]);const calls=SG.post.sceneCalls;
    const sun=r.sun.intensity;
    r.setNight(true);draw();const night=r.sun.intensity;
    r.setNight(false);draw();
    return {id,loaded:r.map,models:Object.keys(r.inventory).filter(x=>SG.CITY_PACK[x]||SG.WORLD_PACK[x]).length,
      calls,batches:r.stats.batches,triangles:r.stats.tris,prep,boundary,bridge,light:[sun,night,r.sun.intensity]};
  },id);
  check(id+' imports / scene draws / gates / air limits / deck / night',info,
    info.loaded===id&&info.models>=18&&info.calls<=35&&info.batches<=35&&info.boundary&&info.bridge&&
    String(info.prep)==='prep,true,true,true,false'&&info.light[1]<info.light[0]&&info.light[0]===info.light[2]);
  await shot(p,mapShot[id],false);
  const nav=await p.evaluate(()=>{
    const r=SG.room;
    g.skip();draw(.24);
    const gates=r.doors.map(({x,z,across})=>{
      const a=across?1:0,b=1-a;
      return r.segSolid(x-a,1,z-b,x+a,1,z+b)===1;
    });
    const calls=SG.post.sceneCalls;
    const routes=[7,91,2026].map(seed=>{
      r.resetProps(seed);
      return r.route.filter(([x,z,y=0])=>!r.blocked(x,z,y,.365,.24,1.48)&&
        g.navPath(-9,5.95,x,z,0,y)&&g.navPath(x,z,-9,5.95,y,0)).length;
    });
    const forward=g.walkTest('route',{noNudge:true});
    r.route.reverse();
    try{return {phase:g.state.phase,sealed:r.sealed,gates,calls,routes,forward,back:g.walkTest('route',{noNudge:true})};}
    finally{r.route.reverse();}
  });
  check(id+' seek / 3 seeds / walk both ways',nav,nav.phase==='seek'&&!nav.sealed&&nav.calls<=35&&
    String(nav.gates)==='true,true'&&nav.routes.every(n=>n===37)&&
    [nav.forward,nav.back].every(v=>v.reached===37&&!v.nudges&&!v.stalls.length));
  const cover=await p.evaluate(()=>{
    const z=SG.layouts[SG.room.map].deck.z,m=g.me;
    g.place('you',0,1.15,z,0);m.air=true;m.vy=1;
    const attached=g.tryAttach(m,0,0,[[1,1]]);
    const probes=[];
    for(const pitch of [1.25,0,-.65]){
      g.cam.pitch=pitch;g.cam.yaw=1.57;draw(.55);
      probes.push([SG.camera.position.y,m.y,m.fade]);
    }
    return {attached,normal:m.cling?.n,probes};
  });
  check(id+' ceiling attach / camera / no ghost',cover,cover.attached&&cover.normal?.[1]===-1&&
    cover.probes.every(([cam,y,fade])=>cam<=y-.18&&fade===0));
}
const act=(p,name)=>p.click('[data-act="'+name+'"]:visible');
async function hud(p){
  const info=await p.evaluate(()=>{
    const u=SG.ui.els,r=u.menu.getBoundingClientRect(),v=u.vote.getBoundingClientRect();
    return {phase:g.state.phase,old:['poses','acts','hints'].filter(k=>u[k]?.offsetWidth),
      menu:u.menu.innerText,clickable:u.menu.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2)),
      separate:!v.width||v.right<=r.left||v.bottom<=r.top};
  });
  check('clean HUD',info,!info.old.length&&info.menu.includes('選單')&&info.clickable&&info.separate);
}
async function pause(p,online=false){
  const esc=()=>p.keyboard.press('Escape');
  const unlocked=await p.evaluate(()=>{
    try{
      for(const value of [SG.post.renderer.domElement,null]){
        Object.defineProperty(document,'pointerLockElement',{value,configurable:true});
        document.dispatchEvent(new Event('pointerlockchange'));
      }
      return g.menuOpen;
    }finally{delete document.pointerLockElement;}
  });
  assert.equal(unlocked,true);
  await esc();assert.ok(await p.evaluate(()=>!g.menuOpen));
  await act(p,'pause');assert.ok(await p.evaluate(()=>g.menuOpen));
  await act(p,'resume');await esc();
  const menu=await p.evaluate(()=>{
    const el=document.querySelector('.pause-panel');
    return {text:el?.innerText,open:g.menuOpen,paused:!!g.paused,left:g.state.left,
      sliders:el?.querySelectorAll('input[type=range]').length,checks:el?.querySelectorAll('input[type=checkbox]').length};
  });
  check('unlock / button / first Esc '+(online?'online':'solo'),menu,menu.open&&menu.paused===!online&&
    menu.sliders===5&&menu.checks===4&&['繼續遊戲','返回房間大廳','快速設定','操作說明','離開房間 · 返回主選單'].every(s=>menu.text.includes(s)));
  if(!online){
    await p.waitForTimeout(400);
    assert.equal(await p.evaluate(()=>g.state.left),menu.left);
    await p.mouse.move(5,5);await shot(p,7);
    await p.locator('.pause-panel [data-s=sens]').fill('123');
    await p.click('.pause-panel [data-k=invertY]');
    check('frozen timer and live settings',await p.evaluate(()=>[g.state.left,g.opts.sens,g.opts.invertY]),
      await p.evaluate(()=>g.opts.sens===1.23&&g.opts.invertY));
    await act(p,'help');assert.ok(await p.evaluate(()=>SG.ui.els.modal.offsetWidth>0));
    await esc();assert.ok(await p.evaluate(()=>g.menuOpen&&!SG.ui.els.modal.offsetWidth));
  }
}
async function leave(p){
  await act(p,'leave');
  await p.waitForFunction(()=>g.mode==='title'&&!g.net&&!g.menuOpen);
  assert.equal(await p.evaluate(()=>g.errors||0),0);
}
async function solo(p){
  const title=await p.evaluate(()=>[SG.maps,SG.room.map,[...document.querySelectorAll('.mm button')].map(b=>b.innerText.trim())]);
  check('exact maps / Atrio / four entries',title,String(title)===ids+',atrio,建立房間,尋找房間,設定,結束遊戲');
  await p.waitForTimeout(400);await shot(p,1);
  await act(p,'mm-create');assert.equal(await p.locator('[data-host]').count(),3);
  assert.equal(await p.locator('.modegrid [data-mode]').count(),5);
  await act(p,'hs-start');await p.waitForFunction(()=>g.lobby);
  await hud(p);
  await p.keyboard.press('b');assert.equal(await p.locator('.bp:visible .breed').count(),7);
  await p.keyboard.press('Escape');
  await p.keyboard.press('e');await p.click('.hs [data-map=atrio]');await act(p,'hs-start');
  await p.waitForFunction(()=>g.lobby&&SG.room.map==='atrio');
  await p.keyboard.press('Enter');await p.waitForFunction(()=>g.state.phase==='prep');
  await hud(p);
  await p.keyboard.press('h');
  assert.equal(await p.locator('.keycol button').count(),1);
  await p.keyboard.press('h');
  assert.ok(await p.locator('.keycol button').count()>1);
  await p.mouse.click(710,410);
  await p.waitForFunction(()=>document.pointerLockElement===SG.post.renderer.domElement);
  await p.mouse.click(710,410,{button:'right'});
  assert.ok(await p.evaluate(()=>g.viewLock));
  await p.keyboard.press('f');
  await p.waitForFunction(()=>!g.pointerLocked&&!document.pointerLockElement&&g.paint.on&&!g.menuOpen);
  const yaw=await p.evaluate(()=>g.cam.yaw);
  await p.keyboard.down('Alt');await p.mouse.move(650,400);await p.mouse.down();
  await p.mouse.move(830,423,{steps:6});await p.mouse.up();await p.keyboard.up('Alt');
  const delta=await p.evaluate(v=>Math.abs(g.cam.yaw-v),yaw);
  check('real canvas lock / right click / intentional unlock / Alt drag',delta,delta>.1);
  await p.keyboard.press('f');await p.mouse.click(710,410);
  await p.waitForFunction(()=>g.pointerLocked&&!!document.pointerLockElement);
  await p.evaluate(()=>document.exitPointerLock());
  await p.waitForFunction(()=>g.menuOpen);
  await p.keyboard.press('Escape');
  await p.waitForFunction(()=>!SG.ui.els.modecap.offsetWidth);
  await pause(p);
  await act(p,'lobby');await p.waitForFunction(()=>g.lobby);
  await act(p,'vote');await p.waitForFunction(()=>g.state.phase==='prep');
  await p.keyboard.press('Enter');await p.waitForFunction(()=>g.state.phase==='seek');
  await hud(p);await p.keyboard.press('Escape');await leave(p);
}
async function extraModes(p){
  for(const mode of ['reverse','double','team']){
    const info=await p.evaluate(mode=>{
      g.paused=g.noRender=true;
      g.settings.mode=mode;g.settings.map='atrio';g.enterLobby();g.skip();
      const gl=SG.post.renderer.getContext(),read=gl.readPixels;
      let reads=0;
      gl.readPixels=function(...args){reads++;return read.apply(this,args);};
      try{
        g.skip();draw(.35);
        return {mode,phase:g.state.phase,reads,portraits:g.wanted.length};
      }finally{gl.readPixels=read;}
    },mode);
    check('additional mode / no transition readback',info,info.reads===0&&info.phase==='seek'&&
      (mode!=='reverse'||info.portraits===3));
    await hud(p);
    if(mode==='double'){
      await p.evaluate(()=>{g.state.left=.02;draw(.5);});
      assert.equal(await p.evaluate(()=>g.state.phase),'reveal');
      await hud(p);
    }
    await p.keyboard.press('Escape');await leave(p);
  }
}
async function online(browser){
  const {createRoomServer,clear}=await import('../../server/room-server.js');
  const {scan,broadcast}=await import('../../server/lan.js');
  const service=createRoomServer();
  const {port}=await service.listen(0,'127.0.0.1'),url='http://127.0.0.1:'+port;
  const a=await browser.newPage({viewport}),b=await browser.newPage({viewport});
  try{
    for(const p of [a,b]){
      watch(p,url);await p.goto(url+'/?seed=7&nolock=1');await ready(p);
    }
    for(const id of ids){
      const label=labels[id];
      await a.click('[data-act=mm-create]');await a.click('[data-host="1"]');
      await a.fill('[aria-label=房間名稱]',label+'巡邏');await a.click('[data-map='+id+']');
      await a.fill('[data-f=prep]','20');await a.click('[data-act=hs-start]');
      await a.waitForFunction(id=>g.lobby&&g.net?.host&&SG.room.map===id,id);
      const code=await a.innerText('.room-card:visible .code b');
      const room=(await (await fetch(url+'/api/rooms')).json()).find(r=>r.code===code);
      check('HTTP /api/rooms',room?.map,room?.map===id&&code.length===5&&!!room.ammoText&&room.prepSec===20);
      const opts={port,address:'127.0.0.1',interval:100};
      let found;
      const receiver=scan(list=>{found=list.find(r=>r.code===code);},opts);
      const beacon=broadcast(()=>({...service.summary(code),port}),opts);
      try{
        for(let i=0;i<100&&!found;i++)await new Promise(r=>setTimeout(r,60));
        check('UDP LAN loopback',found?.map,found?.map===id&&found.url===url+'/');
      }finally{beacon.close();receiver.close();}
      await b.click('[data-act=mm-find]');
      const row=b.locator('.room-row').filter({hasText:label+'巡邏'});
      await row.locator('.city-thumb').waitFor();
      assert.equal(await row.locator('.place').innerText(),label);
      assert.ok(await row.locator('.rule-badges .supply').innerText());
      await b.waitForFunction(()=>document.querySelector('.city-thumb')?.naturalWidth>0);
      await row.locator('button').click();
      await b.waitForFunction(()=>g.lobby&&!g.net.host&&document.querySelector('.mapcard img')?.naturalWidth);
      const guest=await b.evaluate(()=>[SG.room.map,document.querySelector('.room-card .place').innerText,
        document.querySelector('.mapcard b').textContent,document.querySelector('.mapcard img').src===g.mapImage()]);
      check('finder and guest lobby',guest,String(guest)===id+','+label+','+label+',true');
      await a.click('.room-card .mp-buttons .cat');
      for(const p of [a,b])await p.waitForFunction(id=>g.state?.phase==='prep'&&SG.room.sealed&&SG.room.map===id,id);
      await hud(a);await hud(b);
      for(const p of [a,b])await p.evaluate(()=>g.skip());
      for(const p of [a,b])await p.waitForFunction(id=>g.state?.phase==='seek'&&!SG.room.sealed&&SG.room.map===id,id);
      check('two clients seek',await Promise.all([a,b].map(p=>p.evaluate(()=>g.me.team))));
      const {D}=await import('../../server/room-server.js'),z=D.layouts[id].deck.z;
      const rays=[
        [[-6,1,1],[-6,1,3]],[[-9,1,1],[-9,1,3]],[[0,1,z],[0,3,z]],[[0,1,z-1],[0,1,z+1]]];
      const visible=rays.map(([o,t])=>clear(o,t,id));
      check(id+' server wall / doorway / deck / underpass',visible,String(visible)==='false,true,false,true');
      await hud(a);await hud(b);
      await pause(a,true);await pause(b,true);
      await act(b,'resume');await act(a,'lobby');
      for(const p of [a,b]){
        await p.waitForFunction(()=>g.lobby&&g.state.phase==='lobby');
        await hud(p);
      }
      for(const p of [b,a]){await act(p,'pause');await leave(p);}
      check(id+' host return all and both exit',true);
    }
  }finally{await a.close();await b.close();await service.close();}
}
async function desktopTest(){
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'cats-four-'));
  const executablePath=process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron'));
  const app=await _electron.launch({executablePath,args:['--user-data-dir='+profile,desktop],timeout:90000});
  try{
    const p=await app.firstWindow();watch(p);
    await app.evaluate(({BrowserWindow})=>BrowserWindow.getAllWindows()[0].setContentSize(1600,900));
    await ready(p);
    const version=await app.evaluate(()=>process.versions.electron);
    check('Electron file://',version,version==='33.2.0'&&p.url().startsWith('file:'));
    for(const id of ids){
      await act(p,'mm-create');
      await p.waitForFunction(()=>document.querySelectorAll('.maplist img').length===4&&
        [...document.querySelectorAll('.maplist img')].every(i=>i.naturalWidth>0));
      const maps=await p.evaluate(()=>[...document.querySelectorAll('.maplist img')].map(i=>{
        const r=i.getBoundingClientRect();
        if(r.top<0||r.bottom>innerHeight||!r.width)throw Error('cropped thumbnail');
        return i.parentElement.innerText.trim();
      }));
      assert.deepEqual(maps,Object.values(labels));
      if(id==='city'){await p.mouse.move(3,3);await shot(p,8);}
      await p.click('.hs [data-map='+id+']');await act(p,'hs-start');
      await p.waitForFunction(id=>g.lobby&&SG.room.map===id,id);
      await act(p,'vote');
      await p.waitForFunction(id=>g.state.phase==='prep'&&SG.room.map===id&&SG.room.sealed,id);
      await p.keyboard.press('Enter');
      await p.waitForFunction(()=>g.state.phase==='seek'&&!SG.room.sealed);
      check('offline Electron play',await p.evaluate(()=>[SG.room.map,g.me.team,SG.room.stats.tris]));
      await p.keyboard.press('Escape');await leave(p);
    }
  }finally{await app.close();fs.rmSync(profile,{recursive:true,force:true});}
}
async function run(){
  fs.mkdirSync(out,{recursive:true});
  const bytes=['city_pack','world_packs'].reduce((n,f)=>n+fs.statSync(path.join(web,'src/render/'+f+'.js')).size,0);
  check('synchronous pack bytes',bytes,bytes<=1800000);
  for(const file of ['css/ui.css','assets/ATTRIBUTION.md','src/ui/ui.js','src/render/critter.js','src/render/paintfx.js','src/render/post.js','src/render/world_packs.js','src/render/city_pack.js','src/render/maps.js','src/render/room.js','src/game.js','src/ui/ui2.js',
    'assets/cartoon_city/ATTRIBUTION.md','index.html','server/lan.js','server/room-server.js']){
    const src=file.startsWith('server/')?path.join(web,'..',file):path.join(web,file);
    assert.ok(fs.readFileSync(src).equals(fs.readFileSync(path.join(desktop,'app',file))),file);
  }
  const browser=await chromium.launch({...process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:'chrome'},timeout:90000});
  try{
    const p=await browser.newPage({viewport});watch(p);
    await p.goto(pathToFileURL(path.join(web,'index.html')).href);await ready(p);
    await solo(p);
    await p.reload();await ready(p);await perf(p);
    for(const id of ids)await world(p,id);
    for(const id of ids)await camo(p,id);
    await camo(p,'city',true);
    await extraModes(p);
    assert.equal(await p.evaluate(()=>g.errors||0),0);await p.close();
    await online(browser);
  }finally{await browser.close();}
  await desktopTest();
  check('external requests',requests,!requests.length);
  check('console / page errors',errors,!errors.length);
  check('screenshots',captured.size,captured.size===8);
}
run().catch(e=>{console.error(e,errors,requests);process.exitCode=1;});
