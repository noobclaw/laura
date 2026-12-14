#!/usr/bin/env node
// Node 24, Playwright, Chrome and Electron 33.2.0. Run desktop/copy-web.js first.
'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium,_electron}=require('playwright');
const web=path.resolve(__dirname,'..'),desktop=path.resolve(web,'../desktop');
const out=path.resolve(process.argv[2]||path.join(os.homedir(),'.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/cartoon_city'));
const names=['01-city-crossroads-overview','02-city-overpass-and-vehicles','03-city-cat-camo-by-car-or-wall',
  '04-city-dog-seek-fpv','05-city-night-streetlights','06-electron-map-preview-5maps'];
const viewport={width:1440,height:810},errors=[],requests=[],captured=new Set();
const label='卡通城市街區';
function check(name,value,ok=true){
  console.log(ok?'PASS':'FAIL',name,JSON.stringify(value));
  assert.ok(ok,name);
}
function watch(p,origin){
  p.setDefaultTimeout(90000);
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
async function shot(p,i,ui=false){
  const data=ui?await p.screenshot({scale:'css'}):Buffer.from(await p.evaluate(()=>SG.post.renderer.domElement.toDataURL().split(',')[1]),'base64');
  const w=data.readUInt32BE(16),h=data.readUInt32BE(20);
  check(names[i-1],[w,h],w>=1280&&h>=720);
  fs.writeFileSync(path.join(out,names[i-1]+'.png'),data);
  captured.add(i);
}
async function world(p){
  const info=await p.evaluate(()=>{
    g.paused=g.noRender=true;
    Object.assign(g.settings,{map:'city',mode:'basic'});
    g.start('dog','shiba');draw(.2);
    const r=SG.room,pack=Object.keys(SG.CITY_PACK);
    const gl=SG.post.renderer.getContext();
    return {maps:SG.maps,loaded:pack.length,unused:pack.filter(id=>!r.inventory[id]),stats:r.stats,
      gpu:gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL),
      assets:['taxi','van','sedan','building-a','tree_oak','plant_bushLarge','light-curved','bench','detail-light-traffic','billboard','trash'].every(k=>pack.includes(k))};
  });
  check('models / batches',info,info.assets&&!info.unused.length&&info.loaded>=18&&info.stats.tris>20000&&
    info.stats.tris<150000&&info.stats.batches<=16&&String(info.maps)==='home,museum,backrooms,barn,city');
  const checks=await p.evaluate(()=>{
    const r=SG.room,c=SG.city;
    const gates=()=>r.doors.map(({x,z,across})=>{
      const a=across?1:0,b=1-a;
      return r.segSolid(x-a,1,z-b,x+a,1,z+b)<1;
    });
    const prep=[g.state.phase,r.sealed,...gates(),!!g.navPath(-9,5.95,0,0)];
    g.skip();g.step(.2);
    const seek=[g.state.phase,r.sealed,...gates(),!!g.navPath(-9,5.95,0,0)];
    const cars=c.cars.filter(({x,z,h})=>r.blocked(x,z,0,.15,.24,.72)&&
      Math.abs(r.groundAt(x,z,h+.01,0)-h)<.001&&!r.blocked(x,z,h,.17,.01,.65));
    const limits=[[13.51,0],[-13.51,0],[0,10.01],[0,-10.01]].every(([x,z])=>r.blocked(x,z,0,.1,.24,1));
    const boundary=limits&&r.ceilingAt(0,0)===5.65&&r.segSolid(0,5,0,0,6,0)<1;
    const bridge=r.deck.length===1&&r.stairs.length===22&&r.groundAt(0,-4.55,2.3,0)===2.2&&
      !r.blocked(0,-4.55,0,.33,.24,1.48)&&r.segSolid(0,1,-4.55,0,3,-4.55)<1;
    const wall=r.segSolid(-6,1,1,-6,1,3)<1&&r.segSolid(8,1,8,8,1,9.8)<1;
    const layout=seed=>{r.resetProps(seed);return r.exhibits.map(e=>e.g.position.x);};
    const shuffled=String(layout(4))!==String(layout(777));
    return {prep,seek,cars:cars.length,boundary,bridge,wall,shuffled};
  });
  check('gates / limits / vehicle roofs / bridge / seeded displays',checks,
    String(checks.prep)==='prep,true,true,true,false'&&String(checks.seek)==='seek,false,false,false,true'&&
    checks.cars===8&&checks.boundary&&checks.bridge&&checks.wall&&checks.shuffled);
  const nav=await p.evaluate(()=>{
    const r=SG.room;
    const routes=[7,91,2026].map(seed=>{
      r.resetProps(seed);
      return r.route.filter(([x,z,y=0])=>!r.blocked(x,z,y,.365,.24,1.48)&&
        g.navPath(-9,5.95,x,z,0,y)&&g.navPath(x,z,-9,5.95,y,0)).length;
    });
    const forward=g.walkTest('route',{noNudge:true});
    r.route.reverse();
    try{return {routes,forward,back:g.walkTest('route',{noNudge:true})};}
    finally{r.route.reverse();}
  });
  check('three seeds / dog walk forward and reverse',nav,nav.routes.every(n=>n===37)&&
    [nav.forward,nav.back].every(v=>v.reached===37&&!v.nudges&&!v.stalls.length));
  await p.evaluate(()=>{
    g.start('cat','mochi');draw(.25);
    view([10.75,5.4,-3.18],[-1,1.25,1.36],76);
  });
  await shot(p,1);
  await p.evaluate(()=>view([1.16,3.68,-4.43],[6.5,1.54,4.1],74));
  await shot(p,2);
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
    const point=new THREE.Vector3(m.x+s*.56,road?0:v,road?m.z+v:1.82);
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
async function camo(p,road){
  await p.evaluate(road=>{
    g.start('cat','mochi');
    const x=road?1.62:-6.52,z=road?.95:1.48;
    g.place('you',x,0,z,road?0:Math.PI);
    if(road)g.setPose('prone');
    draw(.5);
    view([x,1.24,z+(road?1.56:-1.67)],[x,road?.1:.51,z],66);
  },road);
  await p.keyboard.press('f');
  const xy=await p.evaluate(road=>{
    if(!g.paint.on||g.paint.flat||!g.opts.post||!g.opts.shadows)throw Error('paint mode or lighting');
    const v=new THREE.Vector3(g.me.x+.56,road?0:.69,road?g.me.z:1.82).project(SG.camera);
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
  check(road?'Space asphalt':'Space garage facade',rgb,road?rgb[2]>rgb[0]&&rgb[0]<100:rgb[1]>135&&rgb[0]<100);
  await p.keyboard.press('f');await p.evaluate(()=>draw(.75));
  for(const angle of [-28,0,28]){
    const d=await p.evaluate(measure,{angle,road});
    check('lit DeltaRGB',d,d.delta<=8.5);
  }
  if(!road){
    await p.evaluate(()=>view([-8.4,1.02,-.29],[-6.57,.54,1.48],42));
    await shot(p,3);
  }
}
async function play(p){
  const modes=await p.evaluate(()=>{
    const results=[];
    for(const mode of ['infection','double','reverse','team','basic']){
      g.settings.mode=mode;g.start(mode==='double'?'cat':'dog');g.step(.12);
      if(g.state.phase!=='prep'||!SG.room.sealed||g.gameMode!==mode)throw Error(mode+' prep');
      g.skip();g.step(.22);
      if(g.state.phase!=='seek'||SG.room.sealed||SG.room.map!=='city')throw Error(mode+' seek');
      results.push(mode);
    }
    g.place('you',-9,0,2.8,Math.PI);
    draw(.15);
    return results;
  });
  check('solo prep to seek',modes);
  await p.keyboard.down('w');
  await p.evaluate(()=>g.step(.8));
  await p.keyboard.up('w');
  const dog=await p.evaluate(()=>{
    g.me.yaw=1.78;g.me.pitch=.031;
    draw(.23);
    const mini=document.querySelector('.minimap');
    return [g.me.z,g.me.fp,g.vm.visible,mini.innerText,mini.offsetWidth,mini.firstChild.naturalWidth];
  });
  check('walk through shutter / first person / minimap',dog,dog[0]<1.9&&dog[1]&&dog[2]&&dog[3]===label&&dog[4]>0&&dog[5]>0);
  await shot(p,4,true);
  await p.evaluate(()=>{
    g.settings.night=true;g.start('cat','mochi');draw(.25);
    view([7.88,3.67,2.04],[-2,1.49,-2.25],79);
  });
  await shot(p,5);
  const perf=await p.evaluate(async()=>{
    g.settings.night=false;g.start('cat','mochi');g.place('you',1.18,0,2.13,0);
    g.cam.yaw=.5;draw(.4);
    const frame=()=>new Promise(resolve=>requestAnimationFrame(resolve));
    for(let i=0;i<12;i++){await frame();draw(1/60);}
    const t=await frame(),frames=60;
    for(let i=0;i<frames;i++){g.cam.yaw+=.018;draw(1/60);await frame();}
    const ms=performance.now()-t;
    // Separately time a continuous batch of complete frames without display vsync.
    // Synchronous framebuffer readback drains the GPU queue at both ends.
    const gl=SG.post.renderer.getContext(),pixel=new Uint8Array(4);
    const sync=()=>gl.readPixels(0,0,1,1,gl.RGBA,gl.UNSIGNED_BYTE,pixel);
    sync();const start=performance.now();
    for(let i=0;i<frames;i++){g.cam.yaw-=.018;draw(1/60);}
    sync();
    return {frames,fps:+(1000*frames/ms).toFixed(2),uncappedFps:+(1000*frames/(performance.now()-start)).toFixed(2),
      calls:SG.post.sceneCalls,errors:g.errors||0};
  });
  check('rAF and uncapped throughput',perf,perf.errors===0&&perf.uncappedFps>=60);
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
    await a.click('[data-act=mm-create]');await a.click('[data-host="1"]');
    await a.fill('[aria-label=房間名稱]','街區巡邏');await a.click('[data-map=city]');
    await a.fill('[data-f=prep]','20');await a.click('[data-act=hs-start]');
    const code=await a.innerText('.room-card .code b');
    const room=(await (await fetch(url+'/api/rooms')).json()).find(r=>r.code===code);
    check('HTTP /api/rooms',room.map,room.map==='city');
    const opts={port,address:'127.0.0.1',interval:100};
    let found;
    const receiver=scan(list=>{found=list.find(r=>r.code===code);},opts);
    const beacon=broadcast(()=>({...service.summary(code),port}),opts);
    try{
      for(let i=0;i<100&&!found;i++)await new Promise(r=>setTimeout(r,60));
      check('UDP LAN loopback',found?.map,found?.map==='city'&&found.url===url+'/');
    }finally{beacon.close();receiver.close();}
    await b.click('[data-act=mm-find]');
    const row=b.locator('.room-row').filter({hasText:'街區巡邏'});
    await row.locator('.city-thumb').waitFor();
    assert.equal(await row.locator('.place').innerText(),label);
    await b.waitForFunction(()=>document.querySelector('.city-thumb')?.naturalWidth>0);
    await row.locator('button').click();
    await b.waitForFunction(()=>g.lobby&&!g.net.host&&document.querySelector('.mapcard img')?.naturalWidth);
    const guest=await b.evaluate(()=>[SG.room.map,document.querySelector('.room-card .place').innerText,
      document.querySelector('.mapcard b').textContent,document.querySelector('.mapcard img').src===g.mapImage()]);
    check('finder and guest lobby',guest,String(guest)==='city,'+label+','+label+',true');
    await a.click('.room-card .mp-buttons .cat');
    for(const p of [a,b])await p.waitForFunction(()=>g.state?.phase==='prep'&&SG.room.sealed&&SG.room.map==='city');
    for(const p of [a,b])await p.evaluate(()=>g.skip());
    for(const p of [a,b])await p.waitForFunction(()=>g.state?.phase==='seek'&&!SG.room.sealed&&SG.room.map==='city');
    check('two clients seek',await Promise.all([a,b].map(p=>p.evaluate(()=>g.me.team))));
    const rays=[
      [[-6,1,1],[-6,1,3]],[[8,1,8],[8,1,9.8]],[[0,1,-4.55],[0,3,-4.55]],
      [[6.15,.58,-1],[6.15,.58,2]],[[0,1,-4],[8,1,-4.55]],
      [[-9,1,1],[-9,1,3]],[[0,1,-6],[0,1,-3]],[[6.15,1.7,-1],[6.15,1.7,2]]];
    const visible=rays.map(([o,t])=>clear(o,t,'city'));
    check('server occlusion vs open sightlines',visible,String(visible)==='false,false,false,false,false,true,true,true');
    for(const p of [a,b])assert.equal(await p.evaluate(()=>g.errors||0),0);
  }finally{await a.close();await b.close();await service.close();}
}
async function desktopTest(){
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'cats-city-'));
  const executablePath=process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron'));
  const app=await _electron.launch({executablePath,args:['--user-data-dir='+profile,desktop],timeout:90000});
  try{
    const p=await app.firstWindow();watch(p);
    await app.evaluate(({BrowserWindow})=>BrowserWindow.getAllWindows()[0].setContentSize(1600,900));
    await ready(p);
    const version=await app.evaluate(()=>process.versions.electron);
    check('Electron file://',version,version==='33.2.0'&&p.url().startsWith('file:'));
    await p.click('.quickmap');
    await p.waitForFunction(()=>[...document.querySelectorAll('.maplist img')].every(i=>i.naturalWidth>0));
    const maps=await p.evaluate(()=>[...document.querySelectorAll('.maplist img')].map(i=>{
      const r=i.getBoundingClientRect();
      if(r.top<0||r.bottom>innerHeight||!r.width)throw Error('cropped thumbnail');
      return i.parentElement.innerText.trim();
    }));
    check('five previews',maps,maps.length===5&&maps.includes(label));
    await p.click('[data-map=city]');await p.click('.quickmap');
    await p.waitForFunction(()=>document.querySelector('.maplist .on img')?.naturalWidth>0);
    await p.mouse.move(3,3);await shot(p,6,true);
    await p.click('[data-map=city]');
    assert.ok((await p.innerText('.quickmap')).includes(label));
    await p.click('[data-act=mm-create]');
    assert.equal(await p.locator('.maplist .on').getAttribute('data-map'),'city');
    await p.click('[data-act=hs-start]');
    await p.waitForFunction(()=>g.lobby&&SG.room.map==='city');
    await p.evaluate(()=>g.skip());
    await p.waitForFunction(()=>g.state.phase==='prep'&&SG.room.map==='city'&&SG.room.sealed);
    check('offline city play',await p.evaluate(()=>[g.me.team,SG.room.stats.tris]));
    assert.equal(await p.evaluate(()=>g.errors||0),0);
  }finally{await app.close();fs.rmSync(profile,{recursive:true,force:true});}
}
async function run(){
  fs.mkdirSync(out,{recursive:true});
  const bytes=fs.statSync(path.join(web,'src/render/city_pack.js')).size;
  check('synchronous pack bytes',bytes,bytes<=1800000);
  for(const file of ['src/render/city_pack.js','src/render/maps.js','src/render/room.js','src/game.js','src/ui/ui2.js',
    'assets/cartoon_city/ATTRIBUTION.md','index.html','server/lan.js','server/room-server.js']){
    const src=file.startsWith('server/')?path.join(web,'..',file):path.join(web,file);
    assert.ok(fs.readFileSync(src).equals(fs.readFileSync(path.join(desktop,'app',file))),file);
  }
  const browser=await chromium.launch({...process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:'chrome'},timeout:90000});
  try{
    const p=await browser.newPage({viewport});watch(p);
    await p.goto(pathToFileURL(path.join(web,'index.html')).href+'?seed=7&nolock=1');await ready(p);
    await world(p);await camo(p,false);await camo(p,true);await play(p);await p.close();
    await online(browser);
  }finally{await browser.close();}
  await desktopTest();
  check('external requests',requests,!requests.length);
  check('console / page errors',errors,!errors.length);
  check('screenshots',captured.size,captured.size===6);
}
run().catch(e=>{console.error(e,errors,requests);process.exitCode=1;});
