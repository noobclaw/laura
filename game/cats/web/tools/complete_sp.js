#!/usr/bin/env node
// Run from web after node ../desktop/copy-web.js. Requires Playwright, Chrome and Electron.
'use strict';
const assert=require('node:assert/strict'), fs=require('node:fs'), path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium,_electron}=require('playwright');
const root=path.resolve(__dirname,'..'), desktop=path.resolve(root,'../desktop'), app=path.join(desktop,'app');
const dest=path.resolve(process.argv[2]||'/Users/taogege/.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/complete_sp');
const chrome=[process.env.CHROME_PATH,'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome','/usr/bin/chromium'].find(f=>f&&fs.existsSync(f));
const shots=['dog-vs-cat-scale','dog-fp-eyelevel','paint-symmetry-gloss','loft-mezzanine-overview',
  'loft-hiding-lookdown','reverse-wanted-poster','reverse-hunt-hud','desktop-app-complete'];
const errors=[], captures=new Set();
function check(label,data,ok){ console.log(ok?'PASS':'FAIL',label,JSON.stringify(data)); assert.ok(ok,label); }
function files(dir){return fs.readdirSync(dir,{recursive:true}).filter(f=>fs.statSync(path.join(dir,f)).isFile()).sort();}
function verify(){
  const expected=files(root).filter(f=>/^(index\.html$|(css|src|data|fonts|vendor)\/)/.test(f)&&/\.(html|js|css|otf|txt)$/i.test(f));
  assert.deepEqual(files(app),expected);
  for(const f of expected) assert.ok(fs.readFileSync(path.join(root,f)).equals(fs.readFileSync(path.join(app,f))),f);
  check('desktop.copy',{files:expected.length,extra:[]},!expected.includes('progress.md'));
}
function meshes(){
  const info={},v=new THREE.Vector3(),poses=SG.POSE_PAGES.flat();
  let gap=0,count=0;
  for(const [id,s] of Object.entries({...SG.CATS,...SG.DOGS})){
    const c=new SG.Critter(s,{atlas:512}); c.settle();
    const b=c.bp,body=b.charts.find(p=>p.name==='body');
    function ratio(lo,hi){
      const box=new THREE.Box3();
      for(let i=body.v0;i<body.v1;i++){
        v.fromArray(b.pos,i*3);
        if(v.y>=lo && v.y<=hi)box.expandByPoint(v);
      }
      const size=box.getSize(v);
      return +(size.z/size.x).toFixed(5);
    }
    const tail=b.charts.some(p=>p.name.startsWith('tail'));
    info[id]={coat:[c.mat.clearcoat,c.mat.clearcoatRoughness],height:c.measure().size[1],tail,joints:c.tailN,torso:ratio(.01,.22),head:ratio(s.hc-.09,s.hc+.07)};
    if(s.kind==='cat')for(const pose of poses){
      c.setPose(pose); c.settle(); c.root.updateMatrixWorld(true);
      const skin=c.skin; skin.skeleton.update();
      let low=Infinity,high=-Infinity;
      for(let i=0;i<skin.geometry.attributes.position.count;i++){
        skin.getVertexPosition(i,v).applyMatrix4(skin.matrixWorld);
        low=Math.min(low,v.y); high=Math.max(high,v.y);
      }
      if(!(high>.09 && Math.abs(low)<1e-6))throw Error(JSON.stringify({id,pose,low,high}));
      gap=Math.max(gap,Math.abs(low));count++;
    }
    c.dispose();
  }
  return {info,count,gap,poses:poses.length};
}
function setup(){
  window.g=SG.game; g.paused=g.noRender=true;
  window.events=[];
  for(const name of ['picked','patrolVisit','answer','phase','catStep','dogStep','jump','unstuck','trick'])SG.bus.on(name,d=>events.push([name,d]));
  window.frameSize=()=>{
    const c=g.me.c, m=c.skin, v=new THREE.Vector3();
    c.root.updateMatrixWorld(true);m.skeleton.update();
    let low=Infinity,high=-Infinity;
    for(let i=0;i<m.geometry.attributes.position.count;i++){
      m.getVertexPosition(i,v).applyMatrix4(m.matrixWorld).project(SG.camera);
      low=Math.min(low,v.y);high=Math.max(high,v.y);
    }
    return (high-low)/2;
  };
  window.at=(x,y,z,yaw=0)=>{
    g.place('you',x,y,z,yaw);g.me.velx=g.me.velz=0; g.cam.free=null;
    g.cam.yaw=yaw-Math.PI; g.cam.pitch=.3;
  };
  window.layers=()=>[g.me.c.alb,g.me.c.orm,g.me.c._fx.wet];
  window.snapshot=()=>{window.before=layers().map(a=>a.slice());};
  window.diff=()=>layers().map((a,j)=>a.reduce((n,v,i)=>n+(v!==before[j][i]),0));
}
function gait(run){
  at(-9.6,0,0,Math.PI/2);g.step(1);
  const y=[],z=[],ratio=[],fov=[],roll=[],scale=[],height=[];
  g.keys.w=true;g.keys.Shift=run;
  for(let i=0;i<180;i++){
    g.step(1/60);const cam=SG.camera,c=g.me.c;
    y.push(cam.position.y);z.push(cam.position.z-g.me.z);
    ratio.push(frameSize());fov.push(cam.fov);height.push(c.measure().size[1]);
    roll.push(c.pivot.rotation.z);scale.push(c.pivot.scale.y);
  }
  g.keys.w=g.keys.Shift=false;
  const range=a=>[Math.min(...a),Math.max(...a)],pp=a=>Math.max(...a)-Math.min(...a);
  return {frames:y.length,travel:g.me.x+9.6,yPP:pp(y),lateralPP:pp(z),ratio:range(ratio),fov:range(fov),
    roll:range(roll),scale:range(scale),height:range(height),boom:g.cam.boom};
}
function layout(name){
  const groups=name==='title'?['.logo,.sub,.mm,.langs','.mm button','.langs button']:
    document.querySelector('.ov2')?['.ov2 > *','.op .side button','.pane > *','.maplist button',...Array.from(document.querySelectorAll('.hs .col'),(_,i)=>'.hs .col:nth-child('+(i+1)+') > *')]:
    ['.bounty > *','.portraits > *','.clues > *','.top,.clues,.vote,.guide,.pp,.cbar,.keycol,.modecap,.rank,.sus,.wait,.ammo,.answerbar,.mvp,.result,.mapcard,.lot,.cnt,.ehint,.bp,.pw2 .seg,.pw2 .hub,.chat,.revealing .tag,.loupe',
    '.top > *','.keycol > *','.pp > *','.pp .sl','.tools button','.stamps > *','.wheelrow > *','.cbar .cb','.swatches i','.sug > *','.bp .grid button','.result button','.result tr','.hub button'];
  const errors=[];let count=0;
  for(const selector of groups){
    const list=[];
    for(const el of document.querySelectorAll(selector)){
      let r=el.getBoundingClientRect();
      if(!r.width||!r.height||getComputedStyle(el).visibility==='hidden')continue;
      const label=el.dataset.act||el.dataset.pose||el.className||el.tagName;
      const rect=[r.left,r.top,r.right,r.bottom].map(Math.round);
      if(r.left<-.5||r.top<-.5||r.right>innerWidth+.5||r.bottom>innerHeight+.5)errors.push(['outside',label,rect]);
      for(const [id,q] of list) if(Math.min(r.right,q.right)-Math.max(r.left,q.left)>.5&&
        Math.min(r.bottom,q.bottom)-Math.max(r.top,q.top)>.5)errors.push(['overlap',label,id,rect]);
      list.push([label,r]);count++;
    }
  }
  for(const el of document.querySelectorAll('.bounty,.portraits,.clues,.tools button,.pp,.mm,.pane,.col,.result,.bp,.cb,.kc,.seg,.sl span,.stamps button')){
    if(!el.clientWidth||getComputedStyle(el).visibility==='hidden')continue;
    if(el.scrollWidth>el.clientWidth+1||el.scrollHeight>el.clientHeight+1)
      errors.push(['overflow',el.className,el.scrollWidth-el.clientWidth,el.scrollHeight-el.clientHeight]);
  }
  return {name,w:innerWidth,count,errors};
}
async function ready(p){
  p.setDefaultTimeout(90000);
  p.on('crash',()=>errors.push('renderer crash'));
  p.on('pageerror',e=>errors.push(String(e)));
  p.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  p.on('requestfailed',r=>errors.push([r.url(),r.failure()]));
}
async function boot(p){
  await p.waitForFunction(()=>window.__error||window.__ready&&SG.game.frames>1);
  assert.equal(await p.evaluate(()=>window.__error||null),null);
  await p.evaluate(setup);await p.evaluate(async()=>{await document.fonts.ready;});
}
async function shot(p,n){
  if(n===1||n===4) await p.evaluate(n===1?lineup:overview);
  else await p.evaluate(()=>{g.noRender=false;g.step(0);g.noRender=true;});
  const filename='0'+n+'-'+shots[n-1]+'.png';
  const buf=await p.screenshot({path:path.join(dest,filename),timeout:90000});
  const w=buf.readUInt32BE(16),h=buf.readUInt32BE(20);
  check(filename,[w,h,buf.length],w>=1280&&h>=720&&buf.length>100000);captures.add(n);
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
function stairs(){
 const out=[];
 for(const role of ['cat','dog']){
   g.start(role,role==='cat'?'mochi':'shiba',true);if(role==='dog')g.skip();
   const m=g.me;
   for(const s of [-1,1]){
     at(8.58*s,0,-1.1,-s*Math.PI/2);
     g.keys.w=true;
     const heights=[];
     for(let i=0;i<160&&Math.abs(m.x)>3.75;i++){
       g.step(1/60);if(m.y!==heights.at(-1))heights.push(m.y);
     }
     const top=m.y,stop=m.x;
     g.keys.w=false;g.keys.s=true;
     for(let i=0;i<180&&Math.abs(m.x)<8.5;i++)g.step(1/60);
     g.keys.s=false;g.step(.35);
     out.push({role,s,top,stop,end:[m.x,m.y],steps:heights.length,highest:Math.max(...heights),cling:!!m.cling});
   }
 }
 return out;
}

function layouts(){
  const room=SG.room;
  g.start('dog','shiba',true);g.skip();
  function inspect(seed) {
    room.resetProps(seed);
    const collision=[],props=[];
    for(const e of room.exhibits){
      const b=new THREE.Box3().setFromObject(e.g,true);
      props.push([...e.g.position.toArray(),e.g.rotation.y,e.paint.color.getHex()]);
      for(const p of room.platforms){
        if(p!==e.solid && ['x','y','z'].every(k=>b.max[k]>p[k+'0']+.0001&&b.min[k]<p[k+'1']-.0001))
          collision.push([e.type,p]);
      }
      if(Math.abs(room.groundAt(e.g.position.x,e.g.position.z,e.g.position.y,0)-e.g.position.y)>.001)collision.push(e.type);
    }
    for(const [x,z] of room.spots)if(room.blocked(x,z,0,.35,.001,1.3))collision.push(['hide',x,z]);
    return {seed,collision,props};
  }
  const failed=[];
  for(let i=0;i<128;i++){
    const {collision}=inspect(i);
    if(collision.length)failed.push({seed:i,collision});
  }
  const sets=[107,827].map(seed=>{
    const set=inspect(seed);
    at(-9,0,5.95,Math.PI);
    set.nav=g.navStats(.24);set.walk=g.walkTest('route',{noNudge:true});
    return set;
  });
  return {sets,sweep:{seeds:128,spots:room.spots.length,balls:room.knock.length,failed}};
}
function loft(){
  const r=SG.room,tops=r.stairs.slice(0,11).map(p=>p.y1);
  const rise=Math.max(...tops.map((h,i)=>h-(tops[i-1]||0)));
  const clearance=Math.min(...r.deck.map(p=>p.y0)),top=Math.max(...r.deck.map(p=>p.y1));
  const roof=(x,z)=>r.platforms.find(p=>p.wall&&p.y0>3&&p.x0<x&&x<p.x1&&p.z0<z&&z<p.z1)?.y0;
  const ceilings=[-9,0,9].flatMap(x=>[-6,6].map(z=>roof(x,z)));
  const high=roof(0,0);
  at(-4.5,0,0,Math.PI/2);g.step(.3);g.keys.w=true;
  let maxY=0,highest=0;
  for(let i=0;i<225;i++){g.step(1/60);maxY=Math.max(maxY,g.me.y);highest=Math.max(highest,g.me.c.measure().max[1]);}
  g.keys.w=false;
  return {rise,stairs:r.stairs.length,high,clearance,top,upper:high-top,ceilings,maxY,highest,end:g.me.x,
    doors:r.doors.every(d=>d.width===1.95&&d.height===2.45)&&r.doors.length};
}
function eyes(){
  const heights=[],bob=[];
  for(const breed of Object.keys(SG.DOGS)){
    g.settings.breedEyes=false;g.start('dog',breed,true);g.skip();g.step(.3);
    const cam=SG.camera,read=()=>+(cam.position.y-g.me.y).toFixed(6);
    const a=[breed,read(),g.me.rad];
    g.keys.Control=true;g.step(1.4);a.push(read());g.keys.Control=false;
    g.keys.e=true;g.step(1.5);a.push(read());g.keys.e=false;
    g.settings.breedEyes=true;g.start('dog',breed,true);g.skip();g.step(.4);a.push(read());heights.push(a);
  }
  g.settings.breedEyes=false;
  g.start('dog','shiba',true);g.skip();
  for(const run of [false,true]){
    at(-9.45,0,0,Math.PI/2);g.step(.4);g.keys.w=true;g.keys.Shift=run;
    const y=[];
    for(let i=0;i<180;i++){g.step(1/60);y.push(SG.camera.position.y);}
    g.keys.w=g.keys.Shift=false;
    bob.push([run,g.me.x+9.45,Math.max(...y)-Math.min(...y)]);
  }
  return {heights,bob};
}
// A common ground plane and one orthographic camera, no per-model rescaling.
function lineup(){
  g.toTitle(); SG.bus.emit('mode',{mode:'view'});
  const scene=new THREE.Scene(),light=new THREE.DirectionalLight(0xfff3df,2.5);
  scene.environment=SG.scene.environment;scene.environmentIntensity=.56;
  light.position.set(-3,6,4);light.castShadow=true;light.shadow.mapSize.set(2048,2048);
  Object.assign(light.shadow.camera,{left:-3,right:3,top:3,bottom:-3});light.shadow.camera.updateProjectionMatrix();
  scene.add(light,new THREE.HemisphereLight(0xfffbfc,0xc5c0d5,1.54));
  const plane=new THREE.Mesh(new THREE.PlaneGeometry(120,120),new THREE.MeshStandardMaterial({color:0x66b8bb}));
  plane.rotation.x=-Math.PI/2;plane.receiveShadow=true;scene.add(plane);
  const cam=new THREE.OrthographicCamera(-2,2,1.125,-1.125,.03,50);
  cam.position.set(0,1.54,9);cam.lookAt(0,.66,0);
  const actors=[];
  for(const [i,id] of ['husky','mochi','shiba','azuki','corgi'].entries()){
    const spec=SG.DOGS[id]||SG.CATS[id],c=new SG.Critter(spec,{atlas:1024});
    c.settle();scene.add(c.root);actors.push(c);
    c.root.position.x=(i-2)*.764;c.root.rotation.y=[.39,.3,-.23,-.72,-.42][i];
    c.root.updateMatrixWorld(true);
    if(SG.CATS[id]){
      c.fill(i===1?[255,201,73]:[255,137,170],.22,0);
      const dir=new THREE.Vector3(0,0,1).applyQuaternion(c.root.quaternion);
      const right=new THREE.Vector3(1,0,0).applyQuaternion(c.root.quaternion);
      for(const [name,dy,k] of [['eyes',.032,.89],['catmouth',-.098,.58]]){
        const o=c.anchor('muzzle').addScaledVector(dir,.16);o.y+=dy*c.scale;
        const hit=c.raycast(new THREE.Raycaster(o,dir.clone().negate(),0,1));
        if(hit)g.fx.stamp(c,hit.point,right,new THREE.Vector3(0,1,0),c.scale*spec.Rh*k,name,{rough:.22,metal:0});
      }
    }
  }
  SG.post.render(scene,cam,0);
  actors.forEach(c=>c.dispose());plane.geometry.dispose();plane.material.dispose();light.shadow.dispose();
}
function overview(){
  // Cut past the south wall with the near plane to show both flights.
  const cam=new THREE.PerspectiveCamera(104,16/9,1.6,50);
  cam.layers.enable(1);cam.setViewOffset(1280,720,0,65,1280,720);
  cam.position.set(0,3.15,2.75);cam.lookAt(0,3.15,-1);
  SG.bus.emit('mode',{mode:'view'});SG.post.render(SG.scene,cam,g.time);
}
async function desktopRun(){
  const profile=fs.mkdtempSync(path.join(require('os').tmpdir(),'cats-profile-'));
  let a;
  try{
    const binary=process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron'));
    a=await _electron.launch({executablePath:binary,args:['--user-data-dir='+profile,desktop]});
    a.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
    const p=await a.firstWindow();await ready(p);await boot(p);
    assert.equal(p.url(),pathToFileURL(path.join(app,'index.html')).href);
    const version=await a.evaluate(()=>process.versions.electron);
    const data=await p.evaluate(()=>({ua:navigator.userAgent,mode:g.mode,frames:g.frames,
      entry:document.querySelector('[data-act=mm-play-reverse]').innerText,err:window.__error||document.querySelector('#errnote')?.textContent}));
    check('electron',{version,...data},version==='33.2.0'&&data.ua.includes('Electron/33.2.0')&&data.entry.includes('逆算找貓')&&!data.err);
    await shot(p,8);
    await p.click('[data-act=mm-play-reverse]');
    assert.equal(await p.locator('.wanted canvas').count(),3);
  } finally {
    if(a)await a.close();
    fs.rmSync(profile,{recursive:true,force:true});
  }
}
async function play(p){
  const ev=(fn,a)=>p.evaluate(fn,a), key=k=>p.keyboard.press(k), click=s=>p.click(s);
  const step=t=>ev(t=>g.step(t),t);
  const size=async width=>{
    await p.setViewportSize({width,height:width*9/16});
    await p.waitForFunction(()=>g.vw===innerWidth&&g.vh===innerHeight);
    await p.waitForTimeout(100);
  };
  const ui=async name=>{
    await p.waitForTimeout(160);
    const result=[];
    for(const w of [1600,1280]){
      await size(w);
      await ev(()=>g.step(1/60));
      result.push(await ev(layout,name));
    }
    check('layout.'+name,result,result.every(r=>!r.errors.length&&r.count>0));
  };
  for(const lang of ['en','ja','zh']){
    await click('[data-lang='+lang+']');await ui('title');
  }
  await click('[data-act=mm-options]');
  for(const t of ['users','friends','audio','video','general','faq']){
    await click('[data-tab='+t+']');await ui(t);
  }
  await click('[data-act=op-back]');await click('[data-act=mm-create]');await ui('host');
  for(let i=0;i<4&&!(await ev(()=>g.settings.mode==='reverse'));i++)await click('[data-k=mode] .nx');
  assert.equal(await ev(()=>g.settings.mode),'reverse');
  assert.ok(await ev(()=>document.querySelector('[data-f=seek]:disabled')?.value==='90'));await ui('host.reverse');
  await click('details.custom summary');await click('[data-k=ammoLimit] .nx');await ui('host.expanded');
  await click('[data-k=ammoLimit] .pv');await click('[data-k=paintAids] .nx');
  await click('[data-act=hs-start]');await ui('lobby');await key('b');await ui('body');await key('b');
  await key('f');await step(.6);await ui('paint.aids');await key('f');
  await ev(()=>{g.settings.mode='basic';g.settings.paintAids=false;g.toTitle();});
  await click('[data-act=mm-play-cat]');await step(.6);
  await ui('cat');
  await p.keyboard.down('r');await ui('wheel1');
  await key('e');
  const wheel=await ev(()=>[g.me.c.earFlat,!!document.querySelector('[data-act=tail],.tailb')]);
  check('wheel.ears',wheel,wheel[0]&&!wheel[1]);
  await key('e');await p.mouse.click(15,300);await ui('wheel2');await p.keyboard.up('r');
  await ev(()=>g.setPose('stand'));
  for(const run of [false,true]){
    const r=await ev(gait,run);
    check(run?'run':'walk',r,r.frames===180&&r.travel>(run?14:6.8)&&r.yPP===0&&r.lateralPP<.015&&
      r.ratio[0]>=.32&&r.ratio[1]<=.42&&r.fov[0]>=66&&Math.abs(r.fov[1]-(run?73:68))<.01&&
      r.roll.every(x=>Math.abs(x)<=.0351)&&r.scale.every(x=>Math.abs(x-1)<=.015));
  }
  await ev(()=>{at(0,0,-3.55,Math.PI);g.step(2);g.keys.w=true;g.step(.48);g.keys.w=false;});
  const framing=await ev(()=>[frameSize(),SG.camera.fov,g.me.speed]);
  check('walk.shot',framing,framing[0]>.32&&framing[0]<.42&&Math.abs(framing[1]-68)<.01&&framing[2]>2);

  await ev(()=>{at(0,.21,-9.29,0);g.cam.yaw=0;g.step(.7);});
  await key('f');await step(1);
  const paint=await ev(()=>[frameSize(),SG.camera.fov,g.paint.opacity,g.paint.on]);
  check('paint.close',paint,paint[0]>=.52&&paint[0]<=.60&&paint[2]===1&&paint[3]);
  await ui('paint');
  const surface=await ev(()=>{
    const v=new THREE.Vector3(-1.03,1.2,-9.84).project(SG.camera);
    return [Math.round((1+v.x)*640),Math.round((1-v.y)*360)];
  });
  await p.keyboard.down('Space');await p.mouse.move(...surface);await step(1/60);
  const sample=await ev(()=>{
    const l=document.querySelector('.loupe');
    return {visible:l.offsetWidth>0,px:l.firstChild.width/12,hex:l.lastChild.textContent,old:g.paint.rgb};
  });
  await ui('paint.loupe');
  await p.keyboard.up('Space');
  const picked=await ev(()=>events.filter(e=>e[0]==='picked').at(-1)?.[1]);
  check('pick.release',{surface,sample,picked},sample.visible&&sample.px===11&&picked?.unlit&&
    sample.hex==='#'+Buffer.from(picked.rgb).toString('hex').toUpperCase()&&
    picked.rgb.some((x,i)=>x!==sample.old[i])&&Math.abs(picked.rough-.73)<.001&&picked.metal===0);
  await p.keyboard.down('Space');await p.mouse.click(...surface);await p.keyboard.up('Space');
  const picks=await ev(()=>events.filter(e=>e[0]==='picked').length);
  check('pick.click',picks,picks===2);
  async function dragSlider(name,percent){
    const r=await p.locator('.pp [data-s='+name+'] .tr').boundingBox();
    await p.mouse.move(r.x+r.width*.5,r.y+r.height/2);await p.mouse.down();
    await p.mouse.move(r.x+r.width*percent+(percent===1?4:0),r.y+r.height/2);await p.mouse.up();
  }
  await dragSlider('opacity',1/3);
  await ev(()=>{snapshot();SG.ui.P.setRGB([30,80,155]);});
  const undo=async name=>{
    await key('Control+z');const delta=await ev(()=>diff());
    check(name+'.undo',delta,delta.every(x=>x===0));
  };
  await p.mouse.click(640,360);
  const mix=await ev(()=>{
    const a=g.me.c.alb; let count=0, min=255;
    for(let i=0;i<a.length;i+=4)if(before[0][i]===255&&a[i]!==255){
      min=Math.min(a[i],min);if(a[i]===165&&a[i+1]===185&&a[i+2]===215)count++;
    }
    return {opacity:g.paint.opacity,count,min,delta:diff()};
  });
  check('dab.mix',mix,mix.opacity===.4&&mix.count>100&&mix.min===165);await undo('dab');
  await click('[data-tool=fill]');await step(.6);
  const fill=await ev(()=>{const a=g.me.c.alb;let min=255,n=0;
    for(let i=0;i<a.length;i+=4)if(a[i]!==before[0][i]){min=Math.min(min,a[i]);n++;}
    return {min,n};});
  check('fill.mix',fill,fill.min===165&&fill.n>10000);await undo('fill');
  const face=await ev(()=>{g.step(.6);const v=g.me.c.anchor('muzzle').project(SG.camera);return [Math.round((1+v.x)*640),Math.round((1-v.y)*360)];});
  await click('[data-stamp=shock]');await p.mouse.click(...face);
  const stamp=await ev(()=>({changed:diff(),min:g.me.c.alb.reduce((a,b)=>Math.min(a,b),255)}));
  check('stamp.mix',stamp,stamp.changed[0]>500&&stamp.min>=153&&stamp.min<220);await undo('stamp');
  await dragSlider('opacity',1);
  await ev(()=>{SG.ui.P.setRGB([255,180,29]);g.paint.rough=.205;SG.ui.P.rough.set(.205);});
  await click('[data-tool=fill]');await step(1);
  const coat=await ev(()=>[g.paint.opacity,g.me.c.paintedRatio()]);
  check('statue.fullFill',coat,coat[0]===1&&coat[1]>.999);
  await key('[');await p.mouse.click(...face);await step(2);await click('[data-stamp=shock]');
  await dragSlider('opacity',1/3);
  await p.mouse.move(80,355);await p.mouse.down({button:'right'});await p.mouse.move(520,355);await step(.05);
  const ring=await ev(()=>{
    const r=document.querySelector('.ring'),cam=SG.camera;
    const d=-g.me.c.center(new THREE.Vector3()).applyMatrix4(cam.matrixWorldInverse).z;
    return {size:g.paint.size,off:!g.cur3d,width:r.getBoundingClientRect().width,
      expected:innerHeight*.32/(Math.tan(cam.fov*Math.PI/360)*d),opacity:getComputedStyle(r).opacity};
  });
  await p.mouse.up({button:'right'});
  check('ring.drag',ring,ring.size===.32&&ring.off&&Math.abs(ring.width-ring.expected)<.1&&ring.opacity==='1');
  await key('[');await step(.05);assert.equal(await ev(()=>g.paint.size),.31);
  await key(']');await p.mouse.move(640,446);await step(.1);
  const onBody=await ev(()=>[g.paint.size,g.cur3d,document.querySelector('.ring').getBoundingClientRect().width]);
  check('ring.keys',onBody,onBody[0]===.32&&onBody[1]&&onBody[2]>ring.width);

  await p.mouse.move(380,358);
  for(let i=0;i<6;i++)await p.mouse.wheel(0,240);
  await p.waitForFunction(()=>g.cam.dist>=4.49);await step(1);
  const zoom=await ev(()=>[g.cam.dist,SG.camera.position.distanceTo(g.me.c.center(new THREE.Vector3())),frameSize()]);
  check('paint.far',zoom,zoom[0]===4.5&&zoom[1]>=4&&zoom[2]<.3);
  await key('f');await step(1.5);
  const restored=await ev(()=>[g.cam.dist,SG.camera.fov,frameSize()]);
  check('paint.exit',restored,restored[0]===2.85&&Math.abs(restored[1]-68)<.01&&restored[2]>=.32&&restored[2]<=.42);
  await ev(()=>{g.start('cat','mochi',true);at(0,.21,-9.29,0);g.cam.yaw=0;g.step(1);});
  await key('f');await step(1);await key('m');await ui('mirror');
  const mirror=await ev(()=>[g.paint.mirror,document.querySelector('[data-tool=mirror]').getAttribute('aria-pressed')]);
  check('mirror.M',mirror,mirror[0]&&mirror[1]==='true');
  await ev(()=>{
    const c=g.me.c;
    window.brush=(cm,rgb)=>{
      SG.ui.P.size.set(cm);g.paint.size=cm/100;SG.ui.P.setRGB(rgb);g.paint.rough=.135;
      SG.ui.P.rough.set(.135);g.paint.opacity=1;
    };
    window.point=(x,y)=>{
      const v=c.anchor('muzzle');v.x+=x;v.y+=y;v.project(SG.camera);
      return [Math.round((1+v.x)*innerWidth/2),Math.round((1-v.y)*innerHeight/2)];
    };
    window.sides=()=>{
      const n=[0,0];
      for(const part of c.parts){
        const tp=c._tp(part);
        for(let k=0;k<tp.length/3;k++){
          const o=4*((part.ry+Math.floor(k/part.tw))*c.A+part.rx+k%part.tw);
          if(Math.abs(tp[3*k])>.055&&(c.alb[o]!==before[0][o]||c.alb[o+1]!==before[0][o+1]||c.alb[o+2]!==before[0][o+2]))n[+(tp[3*k]>0)]++;
        }
      }
      return {pixels:n,delta:diff(),undo:g.paint.undo.length};
    };
    snapshot();brush(4,[255,44,88]);
  });
  const xy=(x,y)=>ev(([x,y])=>point(x,y),[x,y]);
  const dot=async(x,y)=>p.mouse.click(...await xy(x,y));
  const drag=async(x,y,u,v)=>{
    await p.mouse.move(...await xy(x,y));await p.mouse.down();
    await p.mouse.move(...await xy(u,v),{steps:9});await p.mouse.up();
  };
  for(const type of ['drag','stamp']){
    if(type==='drag'){await drag(-.082,.02,-.111,-.042);await step(.42);}
    else {await click('[data-stamp=eyes]');await dot(-.094,.017);}
    const data=await ev(()=>sides());
    check('mirror.'+type,data,data.undo===1&&data.pixels.every(x=>x>30)&&data.delta.every(x=>x>0));
    await undo('mirror.'+type);
  }
  await ev(()=>{brush(6,[255,44,88]);g.step(.5);});
  await dot(0,.015);
  const centered=await ev(()=>layers().map(a=>a.slice()).map((a,i)=>{(window.centered??=[])[i]=a;return a.length;}));
  await undo('center'); await key('m');await dot(0,.015);
  const centerDiff=await ev(()=>layers().map((a,i)=>a.reduce((n,v,k)=>n+(v!==centered[i][k]),0)));
  check('mirror.center',{centered,centerDiff},centerDiff.every(x=>x===0));await undo('plain');
  await click('[data-stamp=eyes]');await click('[data-tool=mirror]');
  await ev(()=>{brush(5,[255,192,56]);g.fillAll();g.step(2.2);});
  await ev(()=>brush(4,[244,62,85]));await drag(-.11,-.055,-.126,-.04);
  await ev(()=>brush(2,[36,169,177]));await drag(-.063,-.245,-.088,-.365);
  await ev(()=>brush(6,[35,45,82]));await click('[data-stamp=shades]');await dot(0,.024);
  await ev(()=>brush(4,[35,45,82]));await click('[data-stamp=catmouth]');await dot(0,-.06);
  await click('[data-stamp=catmouth]');await ev(()=>brush(2,[255,73,85]));
  await drag(-.075,.112,-.111,.156);await p.mouse.move(600,446);await step(.18);await p.waitForTimeout(2200);await shot(p,3);
  await key('f');await ev(()=>g.toTitle());
  await click('[data-act=mm-play-reverse]');
  const reverse=await ev(()=>{
    const bots=g.ents.filter(e=>e.bot&&e.team==='cat'), names=bots.map(e=>e.name);
    const photos=[...document.querySelectorAll('.wanted canvas')].map(c=>{
      const px=c.getContext('2d').getImageData(0,0,c.width,c.height).data;
      let n=0,sum=0,sq=0;
      for(let i=0;i<px.length;i+=4)if(px[i+3]>240){
        const k=(px[i]+px[i+1]+px[i+2])/3;n++;sum+=k;sq+=k*k;
      }
      return [n,sq/n-(sum/n)**2];
    });
    return {names,unique:new Set(names).size,mode:g.info().gameMode,core:g.state.mode,seconds:g.state.left,
      phase:g.state.phase,poster:g.posterTime,visible:!!document.querySelector('.wanted').offsetWidth,
      loft:bots.filter(b=>b.y>=2.1&&b.spot==='loft').map(b=>b.id),
      bands:bots.find(b=>b.spot==='dado')?.split,stamps:bots.map(e=>e.stamp).filter(Boolean),photos};
  });
  check('bots',reverse,reverse.loft.length>0&&Math.abs(reverse.bands?.height-2.52)<.00001&&
    String(reverse.bands.lower)!==String(reverse.bands.upper)&&reverse.unique===reverse.names.length&&reverse.stamps.length>=2&&reverse.stamps.length<=4);
  check('reverse.poster',reverse.photos,reverse.visible&&reverse.mode==='reverse'&&reverse.core==='basic'&&reverse.phase==='seek'&&
    reverse.seconds===90&&reverse.poster===3.5&&reverse.photos.length===3&&reverse.photos.every(([n,v])=>n>1500&&n<130000&&v>0));
  await ui('poster');await shot(p,6);await key('Space');await step(.1);await ui('clues');
  const visible=()=>p.locator('.clues canvas').first().isVisible();
  assert.ok(await visible());await key('Tab');assert.ok(!await visible());await key('Tab');assert.ok(await visible());
  await step(4.3);
  const trick=await ev(()=>g.decoys.map(d=>[d.decoyOf,d.x,d.y,d.z,g.embedRatio(d)]));
  check('bot.decoy',trick,trick.some(d=>d[0]===reverse.loft[0]&&d[4]<.001));
  const id=await ev(()=>{
    const e=g.ent(g.wanted[1].id),t=e.c.center(new THREE.Vector3());
    at(0,0,-7.28,Math.PI);g.me.pitch=Math.atan2(t.y-g.me.eyeH,t.z*-1-7.28-g.me.eyeF);g.step(.1);
    return e.id;
  });
  await p.mouse.click(640,360);
  const mark=await ev(id=>[g.ent(id).out,document.querySelector('.clues .caught')?.dataset.cat,
    document.querySelector('.clues .caught strong')?.innerText,g.vmBlobs,g.me.coatCount],id);
  check('reverse.click.tab.capture',mark,mark[0]&&mark[1]===id&&mark[2]==='已抓獲'&&mark[3]>7&&mark[4]>0);
  await ev(()=>{at(-.21,2.1,-.39,1.99);g.me.pitch=-.24;g.step(1.35);});
  await ui('clues.caught');await shot(p,7);
  await ev(()=>{g.dispatch({type:'tick',dt:g.state.left+.05});g.step(1);});
  await ui('results');
  assert.ok(await p.locator('.result table').isVisible());
  await ev(()=>{g.toTitle();g.start('dog','shiba','reverse');g.skip();g.step(209/60);});
  const timing=await ev(()=>{
    const t=[g.posterTime,g.state.left];g.step(1/60);t.push(g.posterTime,g.state.left);g.step(.1);t.push(g.state.left);return t;
  });
  check('poster.210frames',timing,timing[0]>.016&&timing[1]===90&&timing[2]===0&&timing[3]===90&&timing[4]<90);
  await ev(()=>g.toTitle());
}
async function world(p){
  const ev=f=>p.evaluate(f);
  const data=await ev(eyes);
  check('camera.eyes',data,data.heights.every(([b,y,r,c,h,o])=>y===1.16&&r===.33&&c===.76&&h===1.34&&o===({shiba:1.16,corgi:1.04,husky:1.18})[b])
    &&data.bob.every(([run,d,pp])=>d>6&&pp<=.004));
  const {sets,sweep}=await ev(layouts);
  check('props.clearance',sweep,!sweep.failed.length&&sweep.spots>=12&&sweep.balls>=12);
  for(const {seed,collision,nav,walk} of sets)check('props.nav.'+seed,{collision,nav,walk},collision.length===0&&nav.radius>=.35&&nav.height>=1.48&&
    !nav.unreachable.length&&walk.goals===nav.routeGoals&&walk.goals>=35&&walk.reached===walk.goals&&!walk.stalls.length&&!walk.skipped.length&&!walk.nudges);
  const moved=sets[0].props.filter((p,i)=>p.slice(0,3).join()!==sets[1].props[i].slice(0,3).join()).length;
  const changed=sets[0].props.filter((p,i)=>p.join()!==sets[1].props[i].join()).length;
  check('props.random',{moved,changed},changed>=6&&moved>=6);
  const level=await ev(loft);
  check('loft',level,level.rise<=.21&&level.stairs===22&&level.high===4.85&&level.clearance>=1.92&&level.upper>=2.7&&level.top===2.1&&level.ceilings.every(y=>y===3.2)&&
    level.doors===10&&level.maxY===0&&level.highest<level.clearance&&level.end>4);
  const stairsData=await ev(stairs);
  check('stairs',stairsData,stairsData.every(d=>d.top===2.1&&d.steps===12&&d.highest===2.1&&!d.cling&&d.end[1]===0&&Math.abs(d.end[0])>=8.5));
  const counts=await ev(()=>Object.fromEntries(['dogStep','catStep','jump','unstuck'].map(k=>[k,events.filter(e=>e[0]===k).length])));
  check('steps.events',counts,counts.catStep>0&&counts.dogStep>0&&!counts.jump&&!counts.unstuck);
  const doors=await ev(crossings);
  check('doors.300',doors,doors.length===15&&doors.every(d=>d.done===20));
  await p.setViewportSize({width:1600,height:900});await p.waitForTimeout(230);
  await ev(()=>{g.start('dog','shiba',true);g.skip();at(-.74,0,-6.29,Math.PI-.2);g.me.pitch=-.19;g.step(.5);});
  await ev(()=>{g.me.yaw=1.6;g.step(.1);});
  const splashes=()=>ev(()=>[g.vmBlobs,g.me.coatCount||0]);
  const coats=[await splashes()];
  await p.mouse.click(800,560);await ev(()=>g.step(1.7));coats.push(await splashes());
  await p.mouse.click(800,560);await ev(()=>{g.step(1.5);g.me.yaw=Math.PI-.24;g.me.pitch=-.21;g.step(.2);});
  coats.push(await splashes());
  check('paint.accumulation',coats,coats.slice(1).every((a,i)=>a.every((v,j)=>v>coats[i][j])));
  await p.waitForTimeout(2100);
  await shot(p,2);
  await ev(()=>{g.start('cat','mochi',true);g.skip();g.step(.1);});
  await shot(p,4);
  await ev(()=>{
    g.start('cat','mochi',true);g.skip();
    at(-.68,2.81,.45,.1);g.cam.yaw=Math.PI-.12;g.cam.pitch=.91;g.me.c.fill([252,171,49],.24,0);
    const d=g.ent('dog0');g.place(d.id,.46,0,3.28,Math.PI);d.ai.wp=14;d.ai.stareCd=2;
    g.step(.3);
  });
  for(const w of [1280,1600]){
    await p.setViewportSize({width:w,height:w*9/16});await p.waitForTimeout(220);
    await ev(()=>g.step(.08));
    const l=await p.evaluate(layout,'loft');check('layout.loft',l,!l.errors.length&&l.count>0);
  }
  const patrol=await ev(()=>[g.me.y,g.ent('dog0').y,g.ent('dog0').speed,g.ent('dog0').ai.mode]);
  check('loft.patrol',patrol,Math.abs(patrol[0]-2.81)<1e-6&&patrol[1]===0&&patrol[2]>0&&patrol[3]==='patrol');
  await p.waitForTimeout(2000);await shot(p,5);await shot(p,1);

  // Start a reproducible round with no changes to the dog's position or AI.
  await p.reload();await boot(p);
  await ev(()=>{g.start('cat','mochi',true);at(.1,0,-.4,Math.PI/2);g.step(.3);});
  await p.keyboard.press('Space');
  const cling=await ev(()=>{g.step(.85);return [g.me.y,g.me.cling?.n,g.embedRatio(g.me)];});
  check('loft.underside',cling,cling[0]===1.94&&cling[1]?.[1]===-1&&cling[2]===0);
  const bot=await ev(()=>{
    g.start('cat','mochi',true);g.skip();
    const d=g.ent('dog0');
    for(let i=1;i<=125;i++){
      g.step(.2);
      if(d.y===2.1&&Math.abs(d.x)<3.8)return {time:i/5,mode:d.ai.mode,position:[d.x,d.y,d.z]};
    }
  });
  check('loft.autonomous',bot,bot?.mode==='patrol');

}
async function main(){
  fs.mkdirSync(dest,{recursive:true});verify();
  const browser=await chromium.launch({executablePath:chrome,args:['--allow-file-access-from-files']});
  try{
    const p=await browser.newPage({viewport:{width:1280,height:720}});
    await ready(p);
    await p.goto(pathToFileURL(path.join(root,'index.html')).href+'?seed=7&nolock=1');
    await boot(p);
    console.log('versions',process.version,browser.version(),await p.evaluate(()=>THREE.REVISION));
    const m=await p.evaluate(meshes);
    check('meshes',m,m.count===72&&m.poses===18&&m.gap<1e-6&&Object.entries(m.info).every(([id,s])=>{
      const dog=['shiba','corgi','husky'].includes(id),[lo,hi]=dog?id==='corgi'?[1.22,1.28]:[1.38,1.44]:id==='azuki'?[.70,.74]:[.98,1.02];
      return s.height>=lo&&s.height<=hi&&s.tail===dog&&s.joints===(dog?4:0)&&s.coat.join()==='0.72,0.12'&&(dog||s.torso<=(id==='daifuku'?.68:.62));
    }));
    const audio=await p.evaluate(()=>SG.audio.selfTest());
    check('audio',audio.map(a=>[a.name,a.peak,a.clipped,a.silent]),audio.every(a=>!a.silent&&a.clipped===0)&&
      ['dogStep','catStep','mirror','rainbow','squelch','meow'].every(n=>audio.some(a=>a.name===n)));
    await play(p);await world(p);
    assert.equal(await p.evaluate(()=>window.__error||document.querySelector('#errnote')?.textContent||null),null);
  }finally{await browser.close();}
  await desktopRun();
  check('complete',{captures:captures.size,errors},captures.size===8&&!errors.length);
}
main().catch(e=>{console.error(e,errors);process.exitCode=1;});
