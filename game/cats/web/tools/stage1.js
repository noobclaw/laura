#!/usr/bin/env node
// Usage: node tools/stage1.js <evidence directory>. Requires Playwright and desktop Chrome.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const {execFileSync} = require('node:child_process');
const assert = require('node:assert/strict');
const {chromium} = require('playwright');
const root = path.resolve(__dirname, '..');
const dest = path.resolve(process.argv[2] || 'evidence/stage1');
const exe = [process.env.CHROME_PATH,'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome','/usr/bin/chromium'].find(p=>p && fs.existsSync(p));
function log(key,data) { console.log(key,JSON.stringify(data)); }

async function run() {
  console.log('$ node tests/core.test.js');
  execFileSync(process.execPath,['tests/core.test.js'],{cwd:root,stdio:'inherit'});
  assert(exe,'Set CHROME_PATH to an installed Chrome');
  fs.mkdirSync(dest,{recursive:true});
  const browser = await chromium.launch({executablePath:exe,headless:true,args:[
    '--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--allow-file-access-from-files'
  ]});
  const page = await browser.newPage({viewport:{width:1280,height:720}});
  page.setDefaultTimeout(150000);
  const errors=[], consoleErrors=[], failed=[], captures=[];
  page.on('pageerror',e=>errors.push(e.stack||String(e)));
  page.on('console',m=>{if(m.type()==='error') consoleErrors.push(m.text());});
  page.on('requestfailed',r=>failed.push(r.url()));
  const ev = (fn,data)=>page.evaluate(fn,data);
  async function capture(name) {
    const file=path.join(dest,name+'.png');
    if(name==='07-map-topdown') {
      const url=await ev(()=>SG.game.mapImage());
      assert(url.startsWith('data:image/png;base64,'));
      fs.writeFileSync(file,Buffer.from(url.split(',')[1],'base64'));
    } else {
      await ev(()=>{const g=SG.game; g.noRender=false; g.step(0); g.noRender=true;});
      await page.screenshot({path:file});
    }
    const bytes=fs.readFileSync(file);
    assert(bytes.length>20000 && bytes.toString('ascii',1,4)==='PNG');
    captures.push(name);
    log(name,{width:bytes.readUInt32BE(16),height:bytes.readUInt32BE(20),bytes:bytes.length,
      camera:name==='07-map-topdown'?'orthographic':await ev(()=>SG.camera.position.toArray().map(v=>+v.toFixed(3)))});
  }
  try {
    const url=pathToFileURL(path.join(root,'index.html')).href+'?seed=7&nolock=1';
    log('browser',{node:process.version,chrome:browser.version(),exe,url});
    await page.goto(url);
    await page.waitForFunction(()=>window.__error || (window.__ready && SG.game.frames>=1));
    assert.equal(await ev(()=>window.__error||null),null);
    const initial=await ev(()=>{
      const G=SG.game, r=SG.room;
      G.paused=true; G.noRender=true; G.step(0.25);
      const api='group batched dyn fx platforms bounds knock inventory stats sun vac groundAt blocked stepProps addBall kick resetProps segWalls segSolid stepTriggers triggers route lights base spots setNight sunLight update raw WS'.split(' ');
      const gl=SG.post.renderer.getContext(), ext=gl.getExtension('WEBGL_debug_renderer_info');
      return {renderer:gl.getParameter(ext?ext.UNMASKED_RENDERER_WEBGL:gl.RENDERER),three:THREE.REVISION,
        mode:G.mode,title:G.ents.map(e=>e.spec.name),defaults:[G.pick.cat.breed,G.pick.dog.breed],
        missing:api.filter(k=>r[k]==null),metrics:SG.ROOM,stats:r.stats,rooms:Object.keys(r.inventoryByRoom)};
    });
    log('boot',initial);
    assert.deepEqual(initial.missing,[]); assert.equal(initial.mode,'title');
    assert.deepEqual(initial.title,['糰子','大福','小豆','豆腐','小柴','阿雪']);
    assert.deepEqual(initial.defaults,['mochi','shiba']);
    await capture('01-title');
    for(const [mode,file] of [['cats','02-cats-lineup'],['dogs','03-dogs-lineup']]) {
      const result=await ev(mode=>{
        const G=SG.game; G.SHOTS[mode](); G.step(0.1);
        return G.ents.map(e=>({id:e.id,name:e.spec.name,h:+e.h.toFixed(4),rad:+e.rad.toFixed(4),
          jelly:!!e.spec.jelly,white:e.team==='cat'?e.c.alb.every(v=>v===255):undefined,
          eye:e.team==='dog'?+e.c.anchor('eye',new THREE.Vector3()).y.toFixed(4):undefined}));
      },mode);
      log(mode,result);
      assert.deepEqual(result.map(e=>e.id),mode==='cats'?['mochi','daifuku','azuki','tofu']:['shiba','corgi','husky']);
      assert(result.every(e=>e.jelly && e.h>0.7 && e.h<0.96 && (mode==='cats'?e.white:e.eye>0.6&&e.eye<0.8)));
      await page.waitForFunction(()=>Array.from(document.querySelectorAll('.cap > div')).every(e=>e.style.left));
      await capture(file);
      if(mode==='cats') log('paint',await ev(checkPaint));
    }
    await ev(()=>SG.game.SHOTS.room());
    for(const [file,pos,target,fov] of [
      ['04-room-living',[-0.63,1.28,-2.18],[0,1,-6.72],55],
      ['05-room-nursery',[7.6,1.34,-2.13],[7,1,-6.65],56],
      ['06-room-laundry-garage',[3.5,1.3,4.01],[3.5,1.07,7.16],93]
    ]) {
      await ev(({pos,target,fov})=>{
        const G=SG.game; G.cam.free={p:new THREE.Vector3(...pos),t:new THREE.Vector3(...target),fov}; G.step(0.1);
      },{pos,target,fov});
      await capture(file);
    }
    await capture('07-map-topdown');
    log('structure',await ev(checkStructure));
    await ev(()=>{SG.game.toTitle(); SG.game.step(0.1);});
    await page.locator('[data-act=mm-create]').click();
    await page.locator('[data-act=hs-start]').click();
    await ev(()=>{SG.game.step(0.1);});
    await page.keyboard.press('b');
    assert.equal(await page.locator('[data-body]').count(),12);
    await page.locator('[data-body="tofu:1.7"]').click();
    log('lobby',await ev(checkLobby));
    await ev(installChecks);
    log('doorTraversal',await ev(checkSizes));
    await ev(()=>{const G=SG.game; G.setBody('mochi',1); G.skip(); G.step(0.1);});
    assert.equal(await ev(()=>SG.game.me.team),'cat');
    await page.keyboard.down('r');
    const wheel='.pw2:not(.hide) .seg:not(.cancel)';
    assert.equal(await page.locator(wheel).count(),8);
    assert.equal(await page.locator(wheel+' img').count(),8);
    await page.locator('.pw2 [data-act=ears]').click();
    assert(await ev(()=>SG.game.me.c.earFlat));
    await page.mouse.click(50,50);
    assert.equal(await page.locator(wheel).count(),8);
    assert.equal(await page.locator(wheel+' img').count(),8);
    await page.locator('.pw2 [data-pose=pawsup]').click();
    await page.keyboard.up('r');
    assert.equal(await ev(()=>SG.game.me.c.pose),'pawsup');
    log('poses',await ev(checkPoses));
    await ev(()=>{
      const G=SG.game;
      G.place('you',-9.84,0,0,-Math.PI/2); G.cam.yaw=Math.PI/2; G.cam.pitch=0.24; G.step(0.4);
    });
    await page.keyboard.down('w'); await page.keyboard.down('Space');
    log('climb',await ev(checkClimb));
    await page.keyboard.up('Space'); await page.keyboard.up('w');
    await ev(()=>{const G=SG.game; G.cam.yaw=Math.PI/2+0.41; G.cam.pitch=-0.49; G.cam.dist=2.12; G.step(0.42); window.checkFrame('ceiling');});
    await capture('08-climb-ceiling');
    await ev(()=>{const G=SG.game; G.setEars(true); G.step(0.2);});
    await page.keyboard.press('q');
    assert.equal(await ev(()=>SG.game.decoys.length),1);
    const clone=await ev(()=>{
      const G=SG.game,d=G.decoys[0]; G.step(0.1); window.checkFrame('clone');
      return {earFlat:d.c.earFlat,normal:d.cling?.n,embed:G.embedRatio(d)};
    });
    log('clone',clone); assert.deepEqual(clone,{earFlat:true,normal:[0,-1,0],embed:0});
    await ev(()=>{SG.game.setEars(false);});
    await page.keyboard.press('x'); await page.keyboard.press('Shift');
    log('release',await ev(()=>{const G=SG.game; G.step(1.1); return [G.me.y,!!G.me.cling,G.decoys.length];}).then(a=>{assert.deepEqual(a,[0,false,0]);return a;}));
    log('motion',await ev(checkMotion));
    await ev(()=>{ const G=SG.game; G.start('dog'); G.skip(); G.step(0.1); });
    const nav=await ev(()=>{
      const G=SG.game, r=SG.room, nav=G.navStats(SG.RULES.move.stepUp);
      const bad=r.route.filter(([x,z])=>r.blocked(x,z,0,nav.radius,0,nav.height));
      const walk=G.walkTest('route');
      G.place('you',G.dogSpawn[0],0,G.dogSpawn[1],Math.PI/2);
      return {spawn:G.dogSpawn,nav,bad,walk,unassisted:G.walkTest('route',{noNudge:true})};
    });
    log('patrol',nav);
    assert.deepEqual(nav.nav.unreachable,[]); assert.deepEqual(nav.bad,[]);
    for(const w of [nav.walk,nav.unassisted]){
      assert(w.goals>0 && w.goals===w.reached && w.dist>0);
      assert.deepEqual(w.stalls,[]); assert.deepEqual(w.skipped,[]); assert.equal(w.nudges,0);
    }
    await page.mouse.click(640,360,{button:'right'});
    assert(await ev(()=>SG.game.third));
    await ev(checkThird);
    await page.mouse.click(640,360,{button:'right'});
    const fp=await ev(()=>{
      const G=SG.game;
      G.place('you',-1.76,0,-3.35,2.51); G.me.pitch=0.04; G.step(0.3); window.checkFrame('dogFP');
      return {phase:G.state.phase,fp:G.me.fp,eye:G.me.eyeH,model:G.me.spec.name,viewModel:G.vm.visible,checks:window.samples};
    });
    log('view',fp); assert(fp.phase==='seek' && fp.fp && fp.viewModel && Math.abs(fp.eye-0.707)<0.001);
    await capture('09-dog-fp');
    assert.equal(captures.length,9);
    const stress=await ev('(\n'+fs.readFileSync(path.join(__dirname,'containcheck.js'),'utf8')+'\n)(60,window.checkFrame)');
    stress.checkedFrames=await ev(()=>window.samples.stress);
    log('containment',stress);
    assert.equal(stress.checkedFrames,stress.steps);
    assert.deepEqual(stress.bad,{});
    assert(stress.trials===60 && stress.maxY===stress.H && stress.clung>0 && stress.touchedCeiling>0 && stress.travel>0);
  } finally {
    const status=await ev(()=>({ready:window.__ready,windowError:window.__error||null,
      frameErrors:window.SG?.game?.errors||0,lastError:window.SG?.game?.lastError||null}));
    log('errors',{...status,pageerror:errors,consoleErrors,failed});
    await browser.close();
    assert(status.ready && !status.windowError && !status.frameErrors && !errors.length && !consoleErrors.length && !failed.length);
  }
  console.log('PASS Stage 1 / '+captures.length+' PNGs / '+dest);
}

// Browser-side assertions use the public game API and inspect the rendered scene.
function checkPaint() {
  return SG.game.ents.map(({id,c})=>{
    c.beginStroke();
    let hits=0;
    for(let i=0;i<21;i++){
      const p=c.root.localToWorld(new THREE.Vector3(0,0.20+i*0.025,1));
      const d=new THREE.Vector3(0,0,-1).applyQuaternion(c.root.quaternion);
      const h=c.raycast(new THREE.Raycaster(p,d));
      if(h && c.paint(h.point,0.045,[41,105,210],0.4,0,1)) hits++;
    }
    let changed=0;
    for(let i=0;i<c.alb.length;i+=4) if(c.alb[i]!==255) changed++;
    c.undoStroke(c.endStroke());
    if(hits!==21 || !changed || !c.alb.every(v=>v===255)) throw Error('paint/undo '+[id,hits,changed]);
    return {id,hits,changed,undo:true};
  });
}
function checkStructure() {
  const r=SG.room, b=r.bounds, H=SG.ROOM.H;
  const test=(v,msg)=>{if(!v) throw Error(msg);};
  test(r.WS===1 && H>=2.45 && H<=2.65 && r.overhead.visible,'ceiling');
  let batches=0;
  r.batched.traverse(m=>{
    if(!m.isMesh) return;
    m.geometry.computeBoundingBox(); const {min,max}=m.geometry.boundingBox;
    test(min.x>=b.x0-0.2 && max.x<=b.x1+0.2 && min.z>=b.z0-0.2 && max.z<=b.z1+0.2 &&
      min.y>=-0.2 && max.y<=H+0.2,'mesh overflow '+[min.toArray(),max.toArray()]);
    batches++;
  });
  const walls=r.platforms.filter(p=>p.wall);
  let samples=0;
  for(let x=b.x0+0.05;x<b.x1;x+=0.1) for(let z=b.z0+0.05;z<b.z1;z+=0.1) {
    const col=walls.filter(p=>x>=p.x0 && x<=p.x1 && z>=p.z0 && z<=p.z1);
    test(col.some(p=>p.y0===H) && col.some(p=>p.y1===0),'floor/roof gap'); samples++;
  }
  let sides=0;
  for(let y=0.01;y<H;y+=0.1) for(const side of [-1,1]) {
    for(let x=-10.5;x<=10.5;x+=0.1) {
      test(r.segWalls(x,y,side*7.6,x,y,side*7.9)<1,'z gap'); sides++;
    }
    for(let z=-7.7;z<=7.7;z+=0.1) {
      test(r.segWalls(side*10.4,y,z,side*10.7,y,z)<1,'x gap'); sides++;
    }
  }
  test(r.doors.length===10,'doors');
  for(const {x,z,across,width,height} of r.doors) {
    test(width>=1.35 && width<=1.6 && height===2.05,'door dimensions');
    for(const t of [-0.74,0,0.74]) test(!r.blocked(x+(across?0:t),z+(across?t:0),0,0,0,2.049),'door blocked');
    test(r.blocked(x,z,0,0,0,2.06),'header missing');
  }
  function layout(seed) {
    r.resetProps(seed);
    return r.knock.map(k=>k.g.position.toArray());
  }
  const a=JSON.stringify(layout(17));
  test(a===JSON.stringify(layout(17)) && a!==JSON.stringify(layout(18)),'seed');
  let minClear=Infinity;
  for(let seed=0;seed<64;seed++) for(const [x,,z] of layout(seed)){
    for(const d of r.doors) minClear=Math.min(minClear,Math.hypot(x-d.x,z-d.z));
    for(const [u,v] of r.route) test(Math.hypot(x-u,z-v)>0.55,'patrol slot');
  }
  test(minClear>0.9,'door slot'); r.resetProps(7);
  for(const [x,z] of r.spots) test(!r.blocked(x,z,0,0.33,0,0.95),'invalid hiding spot '+[x,z]);
  return {batches,spots:r.spots.length,platforms:r.platforms.length,floorRoof:samples,sideChecks:sides,doors:r.doors.length,
    seeds:64,slots:r.knock.length,minDoorCenterDistance:+minClear.toFixed(3)};
}
function checkLobby() {
  const G=SG.game,m=G.me;
  if(m.spec.name!=='豆腐'||m.size!==1.7) throw Error('body picker');
  G.place('you',G.lobby.x,0,G.lobby.z,0); G.step(0.1);
  if(!G.lobby.on) throw Error('lottery mat');
  G.place('you',-7,0,4.6,0); G.step(0.1);
  if(G.lobby.on) throw Error('lottery exit');
  return {size:m.size,body:m.spec.name,lottery:[G.lobby.x,G.lobby.z],players:G.lobby.n};
}
function checkSizes() {
  const G=SG.game, through=[], start=G.lobby.t;
  G.lobby.t=60;
  for(const breed of Object.keys(SG.CATS)) for(const size of SG.RULES.cat.sizes){
    G.setBody(breed,size);
    G.place('you',0,0,-0.5,Math.PI);
    G.cam.yaw=0; G.keys.w=G.keys.Shift=true;
    for(let i=0;i<33;i++){
      G.step(1/60); window.checkFrame('door');
    }
    G.keys.w=G.keys.Shift=false;
    const e=G.me;
    if(e.z>-2.25 || e.y!==0) throw Error('door '+[breed,size,e.x,e.y,e.z]);
    through.push([breed,size,+e.z.toFixed(2)]);
  }
  G.lobby.t=start;
  return through;
}
function checkPoses() {
  const G=SG.game,c=G.me.c;
  const pages=SG.POSE_PAGES, poses=pages.flat();
  if(pages.length!==2||new Set(poses).size!==16) throw Error('pose count');
  G.setPose('stand'); c.settle(); const flat=c.measure().size[1];
  G.setEars(false); c.settle(); const up=c.measure().size[1];
  if(!(up>flat+0.02))throw Error('ears '+[flat,up]);
  const aliases=['hind','hang','kneel','lieBack','bend','raiseArm','akimbo','bothUp','prone','tuck',
    'leanBack','leanSide','armLean','squat','crossLeg','oneLeg','tpose','splits','fold'];
  for(const p of poses.concat(aliases)){
    G.setPose(p); c.settle();
    if(c.pose!==p || !c.measure().size.every(v=>Number.isFinite(v)&&v>0.01)) throw Error('pose '+p);
  }
  G.setPose('stand'); c.settle();
  return {pages,earHeight:[flat,up].map(v=>+v.toFixed(3)),aliases:aliases.length};
}
function installChecks(){
  const G=SG.game, cam=SG.camera, r=SG.room, H=SG.ROOM.H;
  const inside=(x,y,z)=>r.platforms.some(p=>x>p.x0 && x<p.x1 && y>p.y0 && y<p.y1 && z>p.z0 && z<p.z1);
  const b=r.bounds, samples=window.samples={};
  window.checkFrame=label=>{
    const m=G.me;
    const fail=msg=>{throw Error(label+' '+msg+' '+JSON.stringify({body:G.info().me,cam:cam.position.toArray()}));};
    if(!(m.x>=b.x0 && m.x<=b.x1 && m.y>=0 && m.y<=H && m.z>=b.z0 && m.z<=b.z1)) fail('outside');
    if(!m.cling && (m.y+m.h>H+1e-4 || inside(m.x,m.y+m.h/2,m.z))) fail('solid');
    for(const {c} of [m,...G.decoys]){
      c.root.updateMatrixWorld(true);
      const v=new THREE.Vector3();
      for(let i=0;i<c.PV.length;i+=3){
        v.fromArray(c.PV,i).add(c.pivot.position).applyMatrix4(c.root.matrixWorld);
        if(!(v.x>=b.x0-1e-5 && v.x<=b.x1+1e-5 && v.y>=-1e-5 && v.y<=H+1e-5 &&
             v.z>=b.z0-1e-5 && v.z<=b.z1+1e-5)) fail('skin outside '+v.toArray());
      }
    }
    const points=[cam.position];
    for(const x of [-1,1]) for(const y of [-1,1]) points.push(new THREE.Vector3(x,y,-1).unproject(cam));
    for(const {x,y,z} of points) {
      if(!(x>b.x0&&x<b.x1&&y>0&&y<H&&z>b.z0&&z<b.z1) || inside(x,y,z)) fail('camera clips');
    }
    if(!G.fly) {
      const a=m.c.center(),p=cam.position;
      if(r.segWalls(a.x,a.y,a.z,p.x,p.y,p.z)<1) fail('wall across boom');
    }
    samples[label]=(samples[label]||0)+1;
  };
}
function checkClimb() {
  const G=SG.game,m=G.me; let wall=0,top=0,first=null,last=null;
  for(let i=0;i<118;i++){
    G.step(1/60);
    if(m.cling?.n[0]===1){wall++;first??=m.y;last=m.y;window.checkFrame('wall');}
    else if(m.cling?.n[1]===-1){top++;window.checkFrame('ceiling');}
    else window.checkFrame('jump');
  }
  if(!wall||!top||last-first<0.35||m.y!==SG.ROOM.H||m.cling?.n[1]!==-1) throw Error('climb failed '+JSON.stringify({wall,top,first,last,pos:G.info().me}));
  return {wall,top,first,last,position:[m.x,m.y,m.z],normal:m.cling.n};
}
function checkMotion(){
  const G=SG.game,m=G.me;
  for (const hz of [30,144]) {
    for (const [x,z,yaw] of [[-9.6,0,Math.PI/2],[9.6,0,-Math.PI/2],[1.7,-2.66,Math.PI],[7.13,5.15,Math.PI]]) {
      G.place('you',x,0,z,0); G.cam.yaw=yaw; G.keys.w=true; G.keys.Shift=true;
      for(let i=0;i<hz;i++){
        G.step(1/hz,hz); window.checkFrame('run'+hz);
        if(x===1.7 && m.z>-1.58) throw Error('crossed partition');
      }
      G.keys.w=G.keys.Shift=false;
      G.step(0.3);
    }
  }
  G.place('you',-10.1,0,0,0); G.setPose('bolster'); G.step(0.65);
  window.checkFrame('pose');
  if(G.embedRatio(m)>0.01) throw Error('pose penetration '+G.embedRatio(m));
  window.samples.poseEmbed=G.embedRatio(m);
  G.setPose('stand'); G.step(0.4);
  G.fly={p:SG.camera.position.clone(),yaw:-Math.PI/2,pitch:0.75};
  G.keys.w=true; G.keys.Shift=true;
  for(let i=0;i<90;i++){G.step(1/60);window.checkFrame('spectator');}
  G.fly=null; G.keys.w=G.keys.Shift=false;
  return window.samples;
}
function checkThird(){
  const G=SG.game;
  for(const [x,z] of [[-10.14,0],[9.94,0],[1.8,-2.03],[0,4.6]]) {
    G.place('you',x,0,z,0);
    for(let i=0;i<90;i++){
      G.me.yaw=i*0.24; G.me.pitch=Math.sin(i*0.18)*1.17;
      G.step(1/60); window.checkFrame('dogThird');
    }
  }
}
run().catch(e=>{console.error(e);process.exitCode=1;});
