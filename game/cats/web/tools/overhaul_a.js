#!/usr/bin/env node
// Run from web with node tools/overhaul_a.js [evidence directory].
'use strict';
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict');
const {pathToFileURL}=require('node:url');
const {execFileSync}=require('node:child_process');
const {chromium}=require('playwright');
const root=path.resolve(__dirname,'..'), out=path.resolve(process.argv[2]||'evidence/overhaul_a');
const chrome=[process.env.CHROME_PATH,'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome','/usr/bin/chromium'].find(p=>p&&fs.existsSync(p));
const log=(name,value)=>console.log(name,JSON.stringify(value));
const names=['01-new-cats-lineup','02-new-dogs-lineup','03-hilarious-poses-1','04-hilarious-poses-2',
  '05-room-living-statues','06-room-nursery-plush','07-room-gallery-garage','08-camo-blend-demo'];
const width=1920,height=1080;

// Live contact sheets. Every tile goes through the game's own WebGL renderer and post chain.
function sheet(which){
  const dogs=which===1, poses=which>1, specs=Object.values(dogs?SG.DOGS:SG.CATS);
  const list=poses?SG.POSE_PAGES[which-2]:specs.concat(specs);
  const cols=list.length/2, w=innerWidth/cols, h=innerHeight/2;
  const grid=document.createElement('section');
  grid.id='sheet';grid.style.cssText='position:fixed;inset:0;z-index:9999;display:grid;grid-template-columns:repeat('+cols+',1fr);background:#294159';
  document.body.append(grid);
  const sc=new THREE.Scene();
  sc.environment=SG.scene.environment;sc.environmentIntensity=.62;
  const sun=new THREE.DirectionalLight(0xfff1da,2.15);
  sun.position.set(-3,6,3);sun.castShadow=true;
  Object.assign(sun.shadow.camera,{left:-1,right:1,top:2,bottom:-1,near:.5,far:15});
  sun.shadow.camera.updateProjectionMatrix();sun.shadow.mapSize.set(1024,1024);
  sun.shadow.normalBias=.004;
  const rim=new THREE.DirectionalLight(0xb1e1ff,1.6);rim.position.set(3,2,-4);
  const plane=new THREE.Mesh(new THREE.PlaneGeometry(200,200),new THREE.MeshStandardMaterial());
  plane.rotation.x=-Math.PI/2;plane.receiveShadow=true;
  sc.add(sun,rim,new THREE.HemisphereLight(0xf5fcff,0xf4cdde,1.15),plane);
  SG.post.setSize(w,h,1);
  const palette=[0x6397af,0xda956e,0x689f95,0x9087b6,0xb77588];
  list.forEach((entry,i)=>{
    const spec=poses?SG.CATS.mochi:entry, pose=poses?entry:'stand';
    const c=new SG.Critter(spec,{atlas:512});c.setPose(pose);c.settle();sc.add(c.root);
    const side=i>=cols, info=SG.POSE_INFO[pose];
    const yaw=poses?({point:1.02,facepalm:.58,bend:1.18,leanBack:1.25,prone:.38,starfish:.35,
      splits:.09,kneel:1,squat:.74,flamingo:.16,wallSplat:2.89}[pose]??.25):side?(dogs?1.32:1.48):dogs?.32:.12;
    const pitch=poses?(['starfish','prone'].includes(pose)?1.04:.24):.175;
    const v=poses?({tpose:2.12,splits:1.97,starfish:1.98,prone:2.08,bend:1.96,
      wallSplat:2.05,flamingo:2.39,handstand:1.8,tuck:1.32}[pose]||1.91):1.82;
    const target=new THREE.Vector3(0,c.measure().size[1]*.5-.054*v,0);
    if(pose==='bend'||pose==='leanBack')target.z=pose==='bend'?.42:-.29;
    if(pose==='prone')target.z=.2;
    if(!poses&&!dogs&&side)target.z=-.13;
    const cam=new THREE.PerspectiveCamera(15,w/h,.03,50);
    cam.position.set(Math.sin(yaw)*Math.cos(pitch),Math.sin(pitch),Math.cos(yaw)*Math.cos(pitch))
      .multiplyScalar(v/(2*Math.tan(Math.PI/24))).add(target);cam.lookAt(target);
    plane.material.color.setHex(palette[i%cols]); sc.background=plane.material.color;
    SG.post.render(sc,cam,0);
    const cell=document.createElement('div'),frame=document.createElement('canvas'),label=document.createElement('div');
    frame.width=w;frame.height=h;frame.getContext('2d').drawImage(SG.post.renderer.domElement,0,0);
    cell.style.cssText='position:relative;overflow:hidden;height:'+h+'px';
    label.style.cssText='position:absolute;left:50%;bottom:18px;transform:translateX(-50%);padding:6px 20px;border-radius:22px;background:#13263bd9;color:white;font:600 21px SushiTC;white-space:nowrap;letter-spacing:1px';
    label.textContent=poses?('0'+(i+1+(which===3?8:0))).slice(-2)+'　'+info.label+(info.walkable?' ★':''):spec.name+' · '+(side?'側面':spec.tag);
    cell.append(frame,label);grid.append(cell);sc.remove(c.root);c.dispose();
  });
  plane.geometry.dispose();plane.material.dispose();sun.shadow.dispose();
}
async function run(){
  fs.mkdirSync(out,{recursive:true});
  const core=execFileSync(process.execPath,['tests/core.test.js'],{cwd:root,encoding:'utf8'});
  console.log(core.trim());assert.match(core,/24 tests passed/);
  const browser=await chromium.launch({executablePath:chrome,headless:true,args:['--use-gl=angle','--use-angle=swiftshader',
    '--enable-unsafe-swiftshader','--allow-file-access-from-files']});
  try{
    const page=await browser.newPage({viewport:{width,height}});
    page.setDefaultTimeout(120000);
    const errors=[],ev=(f,d)=>page.evaluate(f,d);
    page.on('pageerror',e=>{errors.push(e.message);console.error(e);});
    page.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.error(m.text());}});
    page.on('requestfailed',r=>errors.push(r.url()));
    await page.goto(pathToFileURL(path.join(root,'index.html')).href+'?seed=7&nolock=1');
    await page.waitForFunction(()=>window.__error||window.__ready&&SG.game.frames>=1);
    async function check(){assert.equal(await ev(()=>window.__error||null),null);assert.deepEqual(errors,[]);}
    await check();
    log('runtime',[process.version,browser.version(),await ev(()=>{
      window.g=SG.game; g.paused=true; g.noRender=true;
      return THREE.REVISION;
    })]);
    async function capture(i){
      await ev(()=>document.fonts.ready.then(()=>true));await check();
      const b=await page.screenshot({path:path.join(out,names[i]+'.png')});
      assert(b.readUInt32BE(16)>=1280&&b.readUInt32BE(20)>=720&&b.length>20000);
      log(names[i],[b.readUInt32BE(16),b.readUInt32BE(20),b.length]);
    }
    const mesh=await ev(validateMeshes);log('meshes',mesh);assert.equal(mesh.count,72);
    const map=await ev(checkMap);log('map',map);assert.equal(map.doors,10);
    await check();
    const tour=await ev(()=>{
      g.start('dog','shiba');
      const nav=g.navStats(SG.RULES.move.stepUp);
      const walk=g.walkTest('route');
      g.place('you',-7,0,4.6,Math.PI/2);
      return {nav,walk,unassisted:g.walkTest('route',{noNudge:true})};
    });
    log('tour',tour);assert.deepEqual(tour.nav.unreachable,[]);
    for(const t of [tour.walk,tour.unassisted]){
      assert(t.goals>=26&&t.reached===t.goals&&!t.skipped.length&&!t.stalls.length);
    }
    await controls(page,ev);
    await interactions(page,ev);
    const doors=await ev(crossings);log('crossings',doors);assert(doors.length===15&&doors.every(t=>t.done===20));
    await check();
    for(let i=0;i<4;i++){
      await ev(sheet,i);await capture(i);await ev(()=>document.getElementById('sheet').remove());
    }
    await ev(()=>SG.post.setSize(innerWidth,innerHeight,1));
    await ev(()=>{
      g.start('cat','mochi');g.step(.3);g.me.c.root.visible=false;
      document.getElementById('ui').style.visibility='hidden';
      window.view=(pos,target,fov,w=innerWidth,h=innerHeight)=>{
        const camera=SG.camera;
        camera.aspect=w/h; camera.fov=fov;camera.position.fromArray(pos);camera.lookAt(...target);
        camera.updateProjectionMatrix();camera.updateMatrixWorld(true);
        SG.post.setSize(w,h,1);SG.post.render(SG.scene,camera,g.time);
      };
    });
    await ev(()=>view([.34,1.51,-2.02],[0,1.01,-6.29],47));await capture(4);
    await ev(()=>view([7,1.38,-2.53],[7,1.16,-6.59],47));await capture(5);
    await ev(()=>{
      const panel=document.createElement('div');panel.id='split';
      panel.style.cssText='position:fixed;inset:0;z-index:9999;display:flex';
      document.body.append(panel);
      for(const [from,to,fov] of [
        [[-.82,1.23,1.11],[3.21,1.19,-1.28],72],
        [[7.31,1.68,1.97],[6.99,1.27,6.86],71]
      ]){
        const v=document.createElement('canvas');v.width=innerWidth/2;v.height=innerHeight;
        view(from,to,fov,v.width,v.height);
        v.getContext('2d').drawImage(SG.post.renderer.domElement,0,0);
        panel.append(v);
      }
    });await capture(6);
    const blend=await ev(()=>{
      document.getElementById('split').remove();
      const e=g.me,c=e.c;e.c.root.visible=true;
      g.place('you',0,.21,-6.99,0);g.setPose('pawsup');g.step(1.4);
      g.setPaintMode(true);Object.assign(g.paint,{rgb:[255,180,29],rough:.205,metal:0});
      g.fillAll();g.step(2.9);g.setPaintMode(false);g.step(.4);
      view([.32,1.04,-3.46],[0,.99,-6.98],48);
      return {pose:c.pose,paint:c.paintedRatio(),pos:c.root.position.toArray(),embed:g.embedRatio(e)};
    });
    log('blend',blend);
    assert(blend.paint>.999 && blend.embed===0 && blend.pose==='pawsup' && Math.abs(blend.pos[1]-.21)<.001);
    await capture(7);
    await ev(()=>{document.getElementById('ui').style.visibility='';});
    await check(); log('errors',errors);
  }finally{await browser.close();}
}
run().catch(e=>{console.error(e);process.exitCode=1;});

// Use Three's skinning path, independently of Critter.measure and the CPU contact solver.
function validateMeshes(){
  const v=new THREE.Vector3(), sizes={}, poses=SG.POSE_PAGES.flat();
  let count=0,maxGap=0;
  if(poses.join(' ')!=='tuck splits handstand starfish prone tpose squat kneel facepalm point bothUp pawsup akimbo flamingo leanBack bend crossLeg wallSplat')throw Error('pose order');
  for(const [breed,spec] of Object.entries(SG.CATS)){
    const c=new SG.Critter(spec,{atlas:512});
    sizes[breed]=+c.measure().size[1].toFixed(4);
    if(c.alb.some(b=>b!==255))throw Error('non-white canvas');
    for(const pose of poses){
      c.setPose(pose);c.settle();c.root.updateMatrixWorld(true);
      const m=c.skin; m.skeleton.update();
      let low=Infinity,high=-Infinity;
      for(let i=0;i<m.geometry.attributes.position.count;i++){
        m.getVertexPosition(i,v).applyMatrix4(m.matrixWorld);
        low=Math.min(low,v.y);high=Math.max(high,v.y);
      }
      if(!(Math.abs(low)<.0001 && high>.18)) throw Error(JSON.stringify({breed,pose,low,high}));
      count++;maxGap=Math.max(maxGap,Math.abs(low));
    }
    for(const name of ['ball','loaf','pancake','bolster','arch','lsit','tall','drape','sit','side','sphinx','stretch','belly','curl','box','pawsup']){
      c.setPose(name);c.settle();if(c.pose!==name||!Number.isFinite(c.measure().size[1]))throw Error(name);
    }
    c.dispose();
  }
  return {sizes,count,maxGap};
}
function checkMap(){
  const r=SG.room, places=r.inventoryByRoom;
  for(const d of r.doors){
    if(d.width<1.45||d.height<2.1)throw Error('door size');
    for(const t of [-.725,0,.725])if(r.blocked(d.x+(d.across?0:t),d.z+(d.across?t:0),0,0,0,2.1))throw Error('blocked door '+JSON.stringify(d));
  }
  function reset(n){r.resetProps(n);return JSON.stringify(r.knock.map(k=>[k.x,k.y,k.z]));}
  if(reset(7)===reset(8)||reset(7)!==reset(7))throw Error('seed reset');
  const spaces=[[0,.21,-6.99,.35,1.36],[7.051,0,7.073,.35,1.32],[7,0,-6.935,.35,1.35],
    [-1.44,0,-5.84,.32,.61],[-9.235,0,-2.36,.32,.61],[4.936,.346,-2.31,.315,1.31],
    [4.248,1.078,6.53,.33,.64]];
  for(const [x,y,z,rad,h] of spaces)if(r.blocked(x,z,y,rad,.001,h))throw Error('hide space '+[x,y,z]);
  for(const [x,z] of r.spots) if(r.blocked(x,z,0,.35,.001,1.3)) throw Error('bot spot '+[x,z]);
  return {spots:r.spots.length,doors:r.doors.length,platforms:r.platforms.length,seeded:r.knock.length,spaces:spaces.length,places};
}
function crossings(){
  const out=[],r=SG.room;
  function traverse(breed,size){
    const e=g.me;
    let done=0;
    for(const d of r.doors)for(const sign of [-1,1]){
      const dx=d.across?sign:0,dz=d.across?0:sign,yaw=Math.atan2(dx,dz);
      g.place('you',d.x-dx*.93,0,d.z-dz*.93,yaw);
      e.air=false;e.velx=e.velz=0;
      g.cam.yaw=yaw-Math.PI;
      g.keys.w=g.keys.Shift=true;
      for(let t=0;t<29;t++)g.step(1/60);
      g.keys.w=g.keys.Shift=false;
      const advance=(e.x-d.x)*dx+(e.z-d.z)*dz;
      if(!(advance>.62 && Math.abs(e.y)<.001 && Math.abs((e.x-d.x)*dz-(e.z-d.z)*dx)<.24))
        throw Error('crossing '+JSON.stringify({breed,size,d,sign,advance,x:e.x,y:e.y,z:e.z,phase:g.state.phase}));
      done++;
    }
    out.push({breed,size,done});
  }
  g.enterLobby();g.lobby.t=600;
  for(const breed of Object.keys(SG.CATS))for(const size of SG.RULES.cat.sizes){g.setBody(breed,size);traverse(breed,size);}
  g.pick.cat.size=1;
  for(const breed of Object.keys(SG.DOGS)){
    g.start('dog',breed);g.skip();g.step(.15);traverse(breed,1);
  }
  return out;
}
async function controls(page,ev){
  await ev(()=>{g.start('cat','mochi');g.place('you',0,0,0,0);g.step(.4);});
  const key=page.keyboard, mouse=page.mouse, seg='.pw2:not(.hide) .seg:not(.cancel)';
  await key.down('r');
  for(const mode of ['straight','curl','tuck']){
    await page.locator('.pw2 [data-act=tail]').click({timeout:5000});
    assert.equal(await ev(()=>g.me.c.tailMode),mode);
  }
  await key.press('e');assert(await ev(()=>g.me.c.earFlat));await key.press('e');
  await key.press('t');assert.equal(await ev(()=>g.me.c.tailMode),'straight');
  await key.press('t');await key.press('t');
  await page.locator('.pw2 [data-act=ears]').click();assert(await ev(()=>g.me.c.earFlat));
  await page.locator('.pw2 [data-act=ears]').click();
  for(const n of [8,10]){
    assert.equal(await page.locator(seg+' img').count(),n);
    const bad=await ev(()=>{
      const rects=Array.from(document.querySelectorAll('.pw2 .seg,.pw2 .hub'),b=>b.getBoundingClientRect());
      return rects.some((a,i)=>rects.slice(i+1).some(b=>a.right>b.left&&a.left<b.right&&a.top<b.bottom&&a.bottom>b.top));
    });
    assert(!bad,'wheel overlap '+n);
    if(n===8){
      await page.locator('.pw2 [data-pose=splits]').hover();await mouse.wheel(0,-110);
      await page.locator('.pw2 [data-pose=splits]').click();await key.up('r');
      assert(await ev(()=>g.me.c.pose==='splits'&&g.me.c.poseAmount>0));
      await key.down('r');await mouse.click(50,50);
    }
  }
  await page.locator('.pw2 [data-pose=facepalm]').click();await key.up('r');
  assert.equal(await ev(()=>g.me.c.pose),'facepalm');
  const moved=await ev(()=>{
    const result=[];
    for(const pose of ['facepalm','point','bothUp','pawsup','akimbo']){
      g.setPose(pose);g.place('you',0,0,0,Math.PI/2);g.cam.yaw=-Math.PI/2;
      g.keys.w=true;g.step(.44);g.keys.w=false;
      if(g.me.c.pose!==pose||g.me.x<.7)throw Error('gesture '+pose);
      result.push(pose);
    }
    return result;
  });
  log('wheel+walk',moved);
  await ev(()=>{
    g.setPose('stand');g.place('you',-10.095,0,0,-Math.PI/2);
    g.me.velx=g.me.velz=0;g.cam.yaw=Math.PI/2;g.cam.pitch=.24;g.step(1);
  });
  await key.down('w');await key.down('Space');
  const result=await ev(()=>{
    const r=SG.room,m=g.me;
    let wall=0,top=0,min=Infinity,max=-Infinity,firstX,lastX;
    for(let i=0;i<118;i++){
      g.step(1/60);
      const cam=SG.camera.position, p=m.c.center(new THREE.Vector3());
      if(r.blocked(cam.x,cam.z,cam.y-.026,.026,0,.052)||r.segWalls(p.x,p.y,p.z,cam.x,cam.y,cam.z)<1)
        throw Error('camera '+JSON.stringify([i,cam,p,m.cling]));
      if(m.cling?.n[0]===1){wall++;min=Math.min(min,m.y);max=Math.max(max,m.y);}
      if(m.cling?.n[1]===-1){top++;firstX??=m.x;lastX=m.x;}
    }
    return {wall,top,rise:max-min,travel:lastX-firstX,pos:[m.x,m.y,m.z],normal:m.cling?.n};
  });
  log('climb',result);assert(result.wall>0 && result.top>0 && result.rise>.35 && result.travel>.3);
  assert.deepEqual(result.normal,[0,-1,0]);
  await key.up('Space');await key.up('w');await key.press('Shift');
  assert(await ev(()=>{g.step(1.35);return !g.me.cling&&g.me.y===0;}));
}

async function interactions(page,ev){
  const table=await ev(()=>{
    const e=g.me;
    g.place('you',-1.44,0,-4.7,Math.PI);g.cam.yaw=0;e.velx=e.velz=0;
    g.setPose('tuck');g.step(1.2);
    g.keys.w=true;g.step(1.47);g.keys.w=false;g.step(.25);
    g.setPose('stand');
    const inside={z:e.z,h:e.h,pose:e.c.pose,embed:g.embedRatio(e)};
    g.keys.s=true;g.step(1.6);g.keys.s=false;g.step(.5);
    g.setPose('stand');g.step(1);
    return {inside,exit:e.z,pose:e.c.pose};
  });
  log('table',table);
  assert(Math.abs(table.inside.z+5.84)<.2 && table.inside.pose==='tuck' && !table.inside.embed && table.exit>-5 && table.pose==='stand');
  await ev(()=>{g.place('you',0,0,0,0);g.step(.7);});
  await page.keyboard.press('Space');
  const jump=await ev(()=>{
    let apex=0,squash=0;
    for(let i=0;i<85;i++){
      g.step(1/60);apex=Math.max(apex,g.me.y);squash=Math.max(squash,g.me.c.squash||0);
    }
    return {apex,squash,land:g.me.y,settled:g.me.c.squash};
  });
  log('jump',jump);assert(jump.apex>.5 && jump.squash>.5 && !jump.land && !jump.settled);
  const matte=await ev(()=>{
    g.setPaintMode(true);
    SG.camera.position.set(-9,1,0);SG.camera.lookAt(-10.5,1,0);SG.camera.updateMatrixWorld(true);
    const rgb=g.pickAt(g.vw/2,g.vh/2,true);
    g.fillAll();g.step(2.8);g.setPaintMode(false);
    const c=g.me.c,p=c.parts[0],o=(p.ry*c.A+p.rx)*4;
    return {rgb,rough:g.paint.rough,metal:g.paint.metal,paint:c.paintedRatio(),texel:c.orm[o+1]};
  });
  log('matte',matte);assert.deepEqual(matte.rgb,[113,156,164]);
  assert(matte.rough>.7 && matte.metal===0 && matte.paint>.999 && Math.abs(matte.texel-matte.rough*255)<1);
}
