#!/usr/bin/env node
// Node 24, Playwright, Chrome and Electron 33.2.0. Run desktop/copy-web.js first.
'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium,_electron}=require('playwright');
const web=path.resolve(__dirname,'..'),desktop=path.resolve(web,'../desktop');
const out=path.resolve(process.argv[2]||path.join(os.homedir(),'.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/unity_1to1_scenes'));
const names=['01-demo-cartoon-city-street','02-demo-poly-platformer','03-demo-toony-tiny-city','04-demo-atrio-courtyard','05-wall-cling-space-jump-off','06-dog-fpv-hunting-in-demo-map','07-create-room-4-authentic-maps','08-electron-authentic-scenes'];
const labels={city:'卡通城市街區',platformer:'多邊形跑酷樂園',tinycity:'微縮卡通小鎮',atrio:'綠植拱廊貓庭院'};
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
async function leave(p){
  await act(p,'leave');
  await p.waitForFunction(()=>g.mode==='title'&&!g.net&&!g.menuOpen);
  assert.equal(await p.evaluate(()=>g.errors||0),0);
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

      const {D}=await import('../../server/room-server.js');
      const box=D.layouts[id].blocks.find(p=>!p.wall&&p.y1-p.y0>.1);
      const {x0,x1,y0,y1,z0,z1}=box;
      assert.equal(clear([x0-.1,(y0+y1)/2,(z0+z1)/2],[x1+.1,(y0+y1)/2,(z0+z1)/2],id),false);
      for(const p of [b,a]){await act(p,'pause');await leave(p);}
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
      
      await p.click('.hs [data-map='+id+']');await act(p,'hs-start');
      await p.waitForFunction(id=>g.lobby&&SG.room.map===id,id);
      await act(p,'vote');
      await p.waitForFunction(id=>g.state.phase==='prep'&&SG.room.map===id&&SG.room.sealed,id);
      await p.keyboard.press('Enter');
      await p.waitForFunction(()=>g.state.phase==='seek'&&!SG.room.sealed);
      check('offline Electron play',await p.evaluate(()=>[SG.room.map,g.me.team,SG.room.stats.tris]));
      if(id==='tinycity'){await p.waitForTimeout(850);await shot(p,8);}
      await p.keyboard.press('Escape');await leave(p);
    }
  }finally{await app.close();fs.rmSync(profile,{recursive:true,force:true});}
}
async function perf(p,id){
  const metrics=await p.evaluate(async id=>{
    const gl=SG.post.renderer.getContext(),gpu=gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL);
    const raf=()=>new Promise(requestAnimationFrame);
    // Same default quality and renderer. Adjust only the test roster to 1+6+1.
    const original=SG.RULES.solo.botCatsWhenCat;
    SG.RULES.solo.botCatsWhenCat=6;
    try{g.settings.map=id;g.start('cat','mochi');}finally{SG.RULES.solo.botCatsWhenCat=original;}
    g.paused=g.noRender=false;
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
  },id);
  check(id+' default Chrome / 8 actors / real time',metrics,!metrics.preserve&&metrics.reads===0&&metrics.scans>=8&&
    !/swiftshader|llvmpipe|software/i.test(metrics.gpu)&&metrics.actors===8&&metrics.duration>=4000&&metrics.frameWorkMs<9&&
    metrics.fps>=58&&metrics.uploads===0&&metrics.calls<=35);
}
// Read the normal lit framebuffer. A separate flat ID pass locates only visible skin.
// Background samples are projected from the same wall or asphalt, clear of the silhouette.
function measure({angle,road}){
  const c=SG.camera,m=g.me,R=SG.post.renderer,gl=R.getContext(),w=gl.drawingBufferWidth,h=gl.drawingBufferHeight;
  const a=angle*Math.PI/180,dir=road?1:-1;
  view([m.x+1.52*Math.sin(a),m.y+1.16,m.z+dir*1.52*Math.cos(a)],[m.x,m.y+.09,m.z],85);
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
    const point=new THREE.Vector3(m.x+s*.56,m.y,road?m.z+v:SG.room.map==='city'?1.82:1.7155);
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
async function camo(p,id,road=true){
  await p.evaluate(({road,id})=>{
    g.paused=g.noRender=true;g.settings.map=id;g.settings.mode='basic';
    g.start('cat','mochi');
    const [x,z,y]={city:[2,-7,0],tinycity:[0,2,0],platformer:[-21,8,2],atrio:[0,-8,0]}[id];
    g.place('you',x,y,z,road?0:Math.PI);
    if(road)g.setPose('prone');
    draw(.5);
    view([x,y+1.24,z+(road?1.56:-1.67)],[x,y+.1,z],66);
  },{road,id});
  await p.keyboard.press('f');
  const xy=await p.evaluate(road=>{
    if(!g.paint.on||g.paint.flat||!g.opts.post||!g.opts.shadows)throw Error('paint mode or lighting');
    const v=new THREE.Vector3(g.me.x+.56,g.me.y,road?g.me.z:SG.room.map==="city"?1.82:1.7155).project(SG.camera);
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
const crypto=require('node:crypto');
async function world(p,id){
  const info=await p.evaluate(id=>{
    g.paused=g.noRender=true;g.settings.map=id;g.start('cat','mochi');g.step(.25);
    const r=SG.room,L=r.plan;
    if(L.fbx.some(f=>/TT_Citizens|^Cat_/i.test(f))||!L.textures.every(f=>/\.(png|psd|tga|jpg)$/i.test(f)))
      throw Error('Unexpected NPC or invalid texture');
    for(const p of r.platforms){
      if(['slender','limit','canopy'].includes(p.kind)&&!p.noClimb)throw Error('Climbable boundary');
      if(!p.wall&&!p.walkableTop&&p.y1-p.localGroundY>2.25&&(!p.noTop||p.maxClimbY>p.localGroundY+2.20))
        throw Error('Missing roof cap');
    }
    const gate=r.sealed&&L.gates.every(q=>r.platforms.includes(q)&&q.noClimb);
    g.skip();g.step(.5);
    const nav=(a,b)=>!!g.navPath(a[0],a[1],b[0],b[1],a[2],b[2]);
    const paths=L.route.map((w,i)=>[nav(w,L.route[(i+1)%L.route.length]),nav(L.route[(i+1)%L.route.length],w)]);
    const {x0,x1,z0,z1}=r.bounds,d=document.querySelector('.minimap i').style;
    const dot=Math.max(Math.abs(parseFloat(d.left)-100*(g.me.x-x0)/(x1-x0)),Math.abs(parseFloat(d.top)-100*(g.me.z-z0)/(z1-z0)));
    view(...SG.mapViews[id]);
    return {id:r.map,source:L.source,sceneHash:L.sceneHash,binary:L.binary,meshes:L.meshes,prefabs:L.prefabs,fbx:L.fbx.length,
      textures:L.textures.length,image:r.batched.children.some(m=>m.material?.map?.image?.complete),
      triangles:L.triangles,bounds:r.bounds,boxes:L.boxes,route:L.route,gate,seek:!r.sealed&&g.state.phase==='seek',
      paths:paths.flat().filter(Boolean).length,dot,calls:SG.post.sceneCalls};
  },id);
  const hash=a=>crypto.createHash('sha256').update(JSON.stringify(a)).digest('hex').slice(0,12);
  const {boxes,route,...data}=info;
  check('scene + bidirectional NAV + minimap',{...data,boxes:boxes.length,distribution:hash(boxes),route:hash(route)},
    info.id===id&&info.source.endsWith('.unity')&&info.meshes>50&&info.binary>0&&info.sceneHash.length===64&&info.fbx>0&&info.textures>0&&info.image&&
    info.gate&&info.seek&&info.calls<=35&&info.dot<.001&&info.paths===2*route.length&&route.length>10&&
    (id!=='atrio'||info.triangles<=140000&&route.some(q=>q[2]>=4))&&
    (id!=='platformer'||Math.max(...route.map(q=>q[0]))>25&&Math.min(...route.map(q=>q[0]))< -25));
  await shot(p,ids.indexOf(id)+1,false);
  const walks=await p.evaluate(()=>{
    const ent=g.ents.find(e=>e.team==='dog');
    return [false,true].map(reverse=>g.walkTest('route',{ent,noNudge:true,reverse}));
  });
  check(id+' dog collision traversal forward/back',walks,walks.every(w=>w.goals===route.length&&
    w.reached===w.goals&&!w.skipped.length&&!w.stalls.length&&!w.nudges));
  return [hash(info.bounds),hash(boxes),hash(route)];
}
async function physics(p){
  await p.evaluate(()=>{
    g.paused=g.noRender=true;g.settings.map='tinycity';g.start('cat','mochi');g.step(.2);
    window.atWall=(x,z,y,yaw)=>{
      const m=g.me;g.place('you',x,y,z,yaw);m.noClingUntil=m.kickUntil=0;m.air=false;m.velx=m.velz=0;
      g.cam.yaw=yaw+Math.PI;g.cam.pitch=.18;g.cam.dist=2.8;g.step(.25);
      return [m.x,m.y,m.z,m.rad,m.yaw];
    };
    window.state=()=>{let m=g.me;return [m.x,m.y,m.z,m.cling?.n,m.vy,m.velx,m.velz,m.noClingUntil-g.simT];};
    atWall(9.62,-3.1,.2,Math.PI/2);
  });
  const step=sec=>p.evaluate(t=>{g.step(t);return state()},sec);
  const hold=async(k,t)=>{await p.keyboard.down(k);const v=await step(t);await p.keyboard.up(k);return v;};
  await p.keyboard.press('Space');
  const a=await step(.05),up=await hold('w',.47),down=await hold('s',.18);
  check('W/S wall',[a,up,down],!!a[3]&&up[1]>a[1]&&down[1]<up[1]);
  const top=await hold('w',4);
  check('4s high wall cap',top,!!top[3]&&top[1]<=2.2&&top[1]>2);
  await hold('s',.42);await p.evaluate(()=>draw(.2));await p.waitForTimeout(180);
  const bar=await p.innerText('.cbar');
  check('climb keycaps',bar,bar.includes('跳開')&&bar.includes('爬牆'));
  await shot(p,5);
  await p.keyboard.press('Space');const kick=await step(0),after=await step(.1);
  check('Space kick and cooldown',[kick,after],!kick[3]&&kick[4]>0&&kick[5]<-2&&kick[7]>.21&&!after[3]&&after[0]<kick[0]-.18);
  await p.evaluate(()=>atWall(-15.61,16,0,-Math.PI/2));
  await p.keyboard.press('Space');const edge=await hold('w',.36);
  check('limit',edge,!edge[3]&&edge[1]>.1&&edge[0]<-15.6&&edge[0]>-16);
  await p.evaluate(()=>atWall(.46,6.7,0,Math.PI/2));
  await p.keyboard.press('Space');const low=await step(.05),end=await hold('w',2.5);
  check('2.5s car',[low,end],!!low[3]&&end[1]<1.4);
  const fall=await p.evaluate(()=>{g.place('you',10.1,9,-3.1,0);g.step(2);return state()});
  check('roof fallback',fall,fall[1]<1&&fall[0]<10&&fall[0]>8);
  await p.evaluate(()=>atWall(9.62,-3.1,.2,Math.PI/2));
  await p.keyboard.press('Space');await hold('w',.46);
  const before=await step(0);await p.keyboard.press('Shift');const drop=await step(.1);
  check('Shift release',[before,drop],!!before[3]&&!drop[3]&&drop[4]<0&&drop[1]<before[1]);
  await p.evaluate(()=>{g.start('dog','shiba');g.skip();g.step(.3);atWall(9.38,-3.1,.2,Math.PI/2);});
  await p.keyboard.press('Space');
  const dog=await hold('w',.28);
  await p.keyboard.press('Space');const off=await step(.1);
  check('dog jump, cling, Space kick',[dog,off],!!dog[3]&&!off[3]&&off[4]>0&&off[5]<-2&&off[7]>.1);
  const tower=await p.evaluate(()=>{
    g.settings.map='city';g.start('cat','mochi');g.step(.2);
    const roof=SG.room.platforms.filter(p=>p.kind==='building').sort((a,b)=>b.y1-a.y1)[0];
    const contained=g.contained||0;
    g.place('you',(roof.x0+roof.x1)/2,roof.y1,(roof.z0+roof.z1)/2,0);
    g.step(.2);const first=g.me.y;g.step(6);
    return {start:roof.y1,first,end:g.me.y,rollbacks:(g.contained||0)-contained};
  });
  check('tallest tower slide and descent',tower,tower.start>15&&tower.first>15&&tower.end<1&&tower.rollbacks===0);
  await p.evaluate(()=>{g.settings.map='platformer';g.start('cat','mochi');g.skip();g.step(.2);
    const [[x,z,y],[u,v,h]]=SG.room.plan.springs[0];atWall(x,z,y,Math.atan2(u-x,v-z));});
  const flying=await hold('w',.35),landed=await step(1.2);
  const island=await p.evaluate(()=>{const m=g.me,[x,z,y]=SG.room.plan.springs[0][1];
    const distance=()=>Math.hypot(x-m.x,z-m.z,y-m.y),arrival=distance();
    g.place('you',12,0,0,0);g.step(.1);return [arrival,distance(),m.air];});
  check('spring landing and abyss recovery',[flying,landed,island],flying[1]>2.5&&island[0]<.3&&island[1]<.3&&!island[2]);
}
async function run(){
  fs.mkdirSync(out,{recursive:true});
  const browser=await chromium.launch({channel:'chrome',timeout:90000});
  try{
    const p=await browser.newPage({viewport});watch(p);
    await p.goto(pathToFileURL(path.join(web,'index.html')).href+'?seed=7&nolock=1');await ready(p);
    await act(p,'mm-create');
    await p.waitForFunction(()=>[...document.querySelectorAll('.maplist img')].filter(i=>i.naturalWidth).length===4);
    await p.mouse.move(3,3);await shot(p,7);await p.reload();await ready(p);
    const topo=[];
    for(const id of ids)topo.push(await world(p,id));
    for(let i=0;i<3;i++)assert.equal(new Set(topo.map(row=>row[i])).size,4);
    await physics(p);
    for(const id of ids)await camo(p,id);
    for(const id of ids)await perf(p,id);
    await p.evaluate(()=>{g.paused=g.noRender=false;g.settings.map='tinycity';g.start('dog','shiba');g.skip();g.cam.pitch=.05;});
    await p.keyboard.press('F3');await p.waitForSelector('.fps:visible');await p.waitForTimeout(2400);
    await p.waitForSelector('.minimap:visible');
    // Wait for the live F3 counter after switching maps and creating the dog view.
    // The independent seek benchmark above includes every frame in its sample.
    await p.waitForFunction(()=>{
      const counter=document.querySelector('.fps').innerText;
      if(!counter.startsWith('60 fps')){window.stableSince=0;return false;}
      window.stableSince||=performance.now();
      return performance.now()-window.stableSince>=500;
    });
    const hudInfo=await p.evaluate(()=>[g.me.fp,SG.post.sceneCalls,document.querySelector('.fps').innerText]);
    check('first person HUD',hudInfo,hudInfo[0]&&hudInfo[1]<=35&&hudInfo[2].startsWith('60 fps'));
    await shot(p,6);await p.keyboard.press('Escape');
    const t=await p.evaluate(()=>g.state.left);await p.waitForTimeout(500);
    check('first Esc freezes time',t,await p.evaluate(t=>g.menuOpen&&g.paused&&g.state.left===t,t));
    await leave(p);await p.close();await online(browser);
  }finally{await browser.close();}
  await desktopTest();
  check('errors / nonlocal requests / screenshots',{errors,requests,count:captured.size},!errors.length&&!requests.length&&captured.size===8);
}
run().catch(e=>{console.error(e,errors,requests);process.exitCode=1});
