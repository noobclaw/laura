#!/usr/bin/env node
// Run from web after node ../desktop/copy-web.js. Requires Playwright, Chrome and Electron.
'use strict';
const assert=require('node:assert/strict'), fs=require('node:fs'), path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium,_electron}=require('playwright');
const root=path.resolve(__dirname,'..'), desktop=path.resolve(root,'../desktop'), app=path.join(desktop,'app');
const dest=path.resolve(process.argv[2]||'/Users/taogege/.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/polish_feel');
const chrome=[process.env.CHROME_PATH,'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome','/usr/bin/chromium'].find(f=>f&&fs.existsSync(f));
const shots=['slim-tailless-cats','spacious-room-scale','flat-wall-camo','paint-space-opacity','paint-zoomout-check',
  'climb-ceiling-spacious','reveal-mvp-closeup','desktop-app-polish'];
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
    info[id]={height:c.measure().size[1],tail,joints:c.tailN,torso:ratio(.01,.22),head:ratio(s.hc-.09,s.hc+.07)};
    if(s.kind==='cat')for(const pose of poses){
      c.setPose(pose); c.settle(); c.root.updateMatrixWorld(true);
      const skin=c.skin; skin.skeleton.update();
      let low=Infinity,high=-Infinity;
      for(let i=0;i<skin.geometry.attributes.position.count;i++){
        skin.getVertexPosition(i,v).applyMatrix4(skin.matrixWorld);
        low=Math.min(low,v.y); high=Math.max(high,v.y);
      }
      if(!(high>.09 && Math.abs(low)<.0001))throw Error(JSON.stringify({id,pose,low,high}));
      gap=Math.max(gap,Math.abs(low));count++;
    }
    c.dispose();
  }
  return {info,count,gap,poses:poses.length};
}
function setup(){
  window.g=SG.game; g.paused=g.noRender=true;
  window.events=[];
  for(const name of ['picked','patrolVisit','answer','phase'])SG.bus.on(name,d=>events.push([name,d]));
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
    ['.top,.vote,.guide,.pp,.cbar,.keycol,.modecap,.rank,.sus,.wait,.ammo,.answerbar,.mvp,.result,.mapcard,.lot,.cnt,.ehint,.bp,.pw2 .seg,.pw2 .hub,.chat,.revealing .tag,.loupe',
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
  for(const el of document.querySelectorAll('.pp,.mm,.pane,.col,.result,.bp,.cb,.kc,.seg,.sl span,.stamps button')){
    if(!el.clientWidth||getComputedStyle(el).visibility==='hidden')continue;
    if(el.scrollWidth>el.clientWidth+1||el.scrollHeight>el.clientHeight+1)
      errors.push(['overflow',el.className,el.scrollWidth-el.clientWidth,el.scrollHeight-el.clientHeight]);
  }
  return {name,w:innerWidth,count,errors};
}
async function ready(p){
  p.setDefaultTimeout(90000);
  p.on('pageerror',e=>errors.push(String(e)));
  p.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  p.on('requestfailed',r=>errors.push([r.url(),r.failure()]));
  await p.waitForFunction(()=>window.__error||window.__ready&&SG.game.frames>1);
  assert.equal(await p.evaluate(()=>window.__error||null),null);
  await p.evaluate(setup);await p.evaluate(async()=>{await document.fonts.ready;});
}
async function shot(p,n){
  await p.evaluate(()=>{g.noRender=false;g.step(0);g.noRender=true;});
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
// In-engine turntable. Same scale and lighting for each pair, no image assets.
function lineup(){
  const scene=new THREE.Scene(), light=new THREE.DirectionalLight(0xfff4df,2.2);
  scene.environment=SG.scene.environment;scene.environmentIntensity=.55;
  light.position.set(-3,6,4);light.castShadow=true;light.shadow.mapSize.set(1024,1024);
  Object.assign(light.shadow.camera,{left:-1,right:1,top:2,bottom:-1});light.shadow.camera.updateProjectionMatrix();
  const plane=new THREE.Mesh(new THREE.PlaneGeometry(120,120),new THREE.MeshStandardMaterial());
  plane.rotation.x=-Math.PI/2;plane.receiveShadow=true;
  scene.add(plane,light,new THREE.HemisphereLight(0xfffbfc,0xc5c0d5,1.3));
  const grid=document.createElement('section');
  grid.style.cssText='position:fixed;inset:0;z-index:999;display:grid;grid-template-columns:repeat(4,1fr)';
  document.body.append(grid);
  const w=innerWidth/4,h=innerHeight/2;
  SG.post.setSize(w,h,1);
  const specs=Object.values(SG.CATS);
  for(let i=0;i<8;i++){
    const spec=specs[i%4],cat=new SG.Critter(spec,{atlas:512}),side=i>=4;
    cat.settle();scene.add(cat.root);
    cat.fill([[255,235,199],[255,204,171],[209,250,227],[255,224,238]][i%4],.3,0);
    // Use the same face stamps as the in-game brush on both views.
    cat.root.updateMatrixWorld(true);
    const radius=spec.Rh*cat.scale, eye=['eyes','shades','shock','eyes'][i%4];
    const print=(name,offset,size)=>{
      const pos=cat.anchor('muzzle').add(new THREE.Vector3(0,offset*cat.scale,radius*.45));
      const hit=cat.raycast(new THREE.Raycaster(pos,new THREE.Vector3(0,0,-1),0,radius));
      if(!hit||!g.fx.stamp(cat,hit.point,new THREE.Vector3(1,0,0),new THREE.Vector3(0,1,0),
          radius*size,name,{rough:.29,metal:0})) throw Error('Missing face stamp '+name);
    };
    print(eye,eye==='shock'?0:.038,.89);
    if(eye!=='shock')print('catmouth',-.093,.59);
    plane.material.color.setHex([0x5396ab,0xa66a80,0x557e78,0x7c75a2][i%4]);
    scene.background=plane.material.color;
    const cam=new THREE.PerspectiveCamera(15,w/h,.03,50);
    cam.position.set(side?5.35:0,.92,side?0:5.35);cam.lookAt(0,.414,0);
    SG.post.render(scene,cam,0);
    const cell=document.createElement('div'),cv=document.createElement('canvas'),name=document.createElement('span');
    cell.style.cssText='position:relative;height:'+h+'px;overflow:hidden';
    cv.width=w;cv.height=h;cv.getContext('2d').drawImage(SG.post.renderer.domElement,0,0);
    name.style.cssText='position:absolute;bottom:4%;left:50%;transform:translateX(-50%);background:#17273bcf;color:white;font:18px SushiTC;padding:5px 16px;border-radius:24px;white-space:nowrap';
    name.textContent=spec.name+' · '+(side?'側面':'正面');
    cell.append(cv,name);grid.append(cell);scene.remove(cat.root);cat.dispose();
  }
  plane.geometry.dispose();plane.material.dispose();light.shadow.dispose();
  SG.post.setSize(innerWidth,innerHeight,1);
}
async function desktopRun(){
  const modules=path.join(desktop,'node_modules');
  fs.mkdirSync(modules,{recursive:true});
  const temp=fs.mkdtempSync(path.join(modules,'polish-')),profile=path.join(temp,'profile');
  let a;
  try{
    let binary=process.env.ELECTRON_PATH;
    if(!binary&&fs.existsSync(path.join(modules,'electron')))binary=require(path.join(modules,'electron'));
    if(!binary&&process.platform==='darwin'){
      const cache=path.join(require('node:os').homedir(),'Library/Caches/electron');
      const zip=path.join(cache,'electron-v33.4.11-darwin-'+process.arch+'.zip');
      if(fs.existsSync(zip)){
        require('node:child_process').execFileSync('ditto',['-x','-k',zip,path.join(temp,'runtime')]);
        binary=path.join(temp,'runtime/Electron.app/Contents/MacOS/Electron');
      }
    }
    assert.ok(binary,'Install desktop Electron or set ELECTRON_PATH');
    a=await _electron.launch({executablePath:binary,args:['--user-data-dir='+profile,desktop]});
    const p=await a.firstWindow();await ready(p);
    assert.equal(p.url(),pathToFileURL(path.join(app,'index.html')).href);
    await p.click('[data-act=mm-play-cat]');
    const data=await p.evaluate(()=>{
      at(9,0,-5.1,Math.PI);g.cam.pitch=.22;g.step(.5);
      return {ua:navigator.userAgent,role:g.me.team,phase:g.state.phase,height:g.me.standH,fov:SG.camera.fov,
        electron:g.electron,max:SG.RULES.paint.brushMaxCm,frames:g.frames,error:window.__error||document.querySelector('#errnote')?.textContent};
    });
    check('electron',data,data.electron&&data.role==='cat'&&data.phase==='prep'&&data.max===32&&data.fov===68&&!data.error);
    await shot(p,8);
  } finally {
    if(a)await a.close();
    fs.rmSync(temp,{recursive:true,force:true});
  }
}
async function play(p){
  const ev=(fn,a)=>p.evaluate(fn,a), key=k=>p.keyboard.press(k), click=s=>p.click(s);
  const step=t=>ev(t=>g.step(t),t);
  const size=async width=>{
    await p.setViewportSize({width,height:width*9/16});
    await p.waitForFunction(()=>g.vw===innerWidth&&g.vh===innerHeight);
    await p.waitForTimeout(180);
  };
  const ui=async name=>{
    await p.waitForTimeout(200);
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
  await click('details.custom summary');await click('[data-k=ammoLimit] .nx');await ui('host.expanded');
  await click('[data-k=ammoLimit] .pv');await click('[data-k=paintAids] .nx');
  await click('[data-act=hs-start]');await ui('lobby');await key('b');await ui('body');await key('b');
  await key('f');await step(.6);await ui('paint.aids');await key('f');
  await ev(()=>{g.settings.paintAids=false;g.toTitle();});
  await click('[data-act=mm-play-cat]');await step(.6);
  const map=await ev(()=>{
    const r=SG.room,nav=g.navStats(.24),dog=g.ent('dog0');
    const start=[dog.x,dog.y,dog.z,dog.yaw];
    const walk=g.walkTest('route',{noNudge:true,ent:dog});
    g.place(dog.id,...start);
    const blocked=r.spots.filter(([x,z])=>r.blocked(x,z,0,.35,.001,1.03));
    const botSites=g.ents.filter(e=>e.bot&&e.team==='cat').map(e=>[e.spot,g.embedRatio(e)]);
    return {room:SG.ROOM,doors:r.doors.length,nav,walk,blocked,botSites,slots:r.knock.length,unique:new Set(r.route.map(String)).size,
      scale:SG.ROOM.H/g.me.standH,dist:g.cam.dist,pitch:g.cam.pitch};
  });
  check('map',map,map.scale>=2.95&&map.room.H===3.2&&map.room.W===13.5&&map.room.D===10&&map.room.corridor===3.8&&map.room.door===1.95&&map.room.lintel===2.45&&map.doors===10&&map.dist===2.85&&map.pitch===.3&&map.slots>=12&&!map.blocked.length&&map.botSites.every(([id,n])=>id&&n<.01));
  check('patrol',map.walk,map.unique>=26&&!map.nav.unreachable.length&&map.walk.goals===map.walk.reached&&!map.walk.stalls.length&&!map.walk.skipped.length&&!map.walk.nudges);
  await ui('cat');
  await p.keyboard.down('r');await ui('wheel1');
  await key('e');
  const wheel=await ev(()=>[g.me.c.earFlat,!!document.querySelector('[data-act=tail],.tailb')]);
  check('wheel.ears',wheel,wheel[0]&&!wheel[1]);
  await key('e');await p.mouse.click(15,300);await ui('wheel2');await p.keyboard.up('r');
  await ev(()=>g.setPose('stand'));
  for(const run of [false,true]){
    const r=await ev(gait,run);
    check(run?'run':'walk',r,r.frames===180&&r.travel>(run?14:6.8)&&r.yPP<.015&&r.lateralPP<.015&&
      r.ratio[0]>=.32&&r.ratio[1]<=.42&&r.fov[0]>=66&&Math.abs(r.fov[1]-(run?73:68))<.01&&
      r.roll.every(x=>Math.abs(x)<=.0351)&&r.scale.every(x=>Math.abs(x-1)<=.015));
  }
  await ev(()=>{at(0,0,-3.55,Math.PI);g.step(2);g.keys.w=true;g.step(.48);g.keys.w=false;});
  const framing=await ev(()=>[frameSize(),SG.camera.fov,g.me.speed]);
  check('walk.shot',framing,framing[0]>.32&&framing[0]<.42&&Math.abs(framing[1]-68)<.01&&framing[2]>2);
  await shot(p,2);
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
  await p.waitForTimeout(2300);await shot(p,4);
  await p.mouse.move(380,358);
  for(let i=0;i<6;i++)await p.mouse.wheel(0,240);
  await p.waitForFunction(()=>g.cam.dist>=4.49);await step(1);
  const zoom=await ev(()=>[g.cam.dist,SG.camera.position.distanceTo(g.me.c.center(new THREE.Vector3())),frameSize()]);
  check('paint.far',zoom,zoom[0]===4.5&&zoom[1]>=4&&zoom[2]<.3);await shot(p,5);
  await key('f');await step(1.5);
  const restored=await ev(()=>[g.cam.dist,SG.camera.fov,frameSize()]);
  check('paint.exit',restored,restored[0]===2.85&&Math.abs(restored[1]-68)<.01&&restored[2]>=.32&&restored[2]<=.42);
  await ev(()=>{g.setPose('akimbo');g.step(1);g.cam.free={p:new THREE.Vector3(.82,.99,-6.89),t:new THREE.Vector3(0,.78,-9.29),fov:37};g.step(.1);});
  const hiding=await ev(()=>[g.me.y,g.embedRatio(g.me),g.me.c.paintedRatio()]);
  check('statue',hiding,Math.abs(hiding[0]-.21)<.001&&hiding[1]===0&&hiding[2]>.95&&hiding[2]<coat[1]);
  await shot(p,3);
  await ev(()=>{g.setPose('stand');at(-13.01,0,5.95,-Math.PI/2);g.step(1);});
  await p.keyboard.down('Space');await step(.62);
  const wall=await ev(()=>[g.me.cling?.n,g.me.y,g.embedRatio(g.me)]);
  check('wall',wall,wall[0]?.[0]===1&&wall[1]>1&&!wall[2]);
  await step(.8);await p.keyboard.up('Space');
  await p.keyboard.down('s');await step(1.45);await p.keyboard.up('s');
  const ceiling=await ev(()=>{
    g.cam.pitch=-.39;g.cam.yaw=1.09;g.step(.7);
    return [g.me.cling?.n,g.me.y,g.embedRatio(g.me),g.me.x];
  });
  check('ceiling',ceiling,ceiling[0]?.[1]===-1&&Math.abs(ceiling[1]-3.2)<1e-5&&!ceiling[2]&&ceiling[3]>-12);
  await ui('climb');await shot(p,6);
  await key('Shift');
  await ev(()=>{at(10.2,0,-5.9,Math.PI);g.step(.5);g.skip();
    // Keep the patrol at its starting stop and isolate the scheduler from random sightings.
    Object.assign(g.ent('dog0').ai,{wait:40,scan:40});});
  await ui('seek');
  const schedule=await ev(()=>{
    const d=g.ent('dog0'),a=d.ai,visits=()=>events.filter(e=>e[0]==='patrolVisit');
    for(let i=0;i<1080&&g.quietTime<17.96;i++) g.step(1/60);
    const before=g.quietTime,n=visits().length;
    g.step(3/60);
    const event=visits().at(-1)?.[1],wp=g.botRoute?.[a.wp];
    const after={elapsed:g.state.seekElapsed,visits:visits().length,event,wp,mode:a.mode,sus:a.sus.you||0,target:!!a.target,path:a.path?.length};
    g.place(d.id,9,0,-5.95,0);g.step(.1);
    return {before,n,after,reset:g.quietTime};
  });
  check('solo.18s',schedule,schedule.n===0&&schedule.before<18&&schedule.after.visits===1&&schedule.after.wp?.join()==='9,-5.95'&&
    schedule.after.path>0&&!schedule.after.sus&&!schedule.after.target&&schedule.reset===0);
  await ev(()=>{g.start('dog','shiba',true);g.step(.25);});
  await ui('dog.wait');await key('Enter');await ui('dog.seek');
  const bob=await ev(()=>{
    at(-8.8,0,0,Math.PI/2);g.keys.w=true;
    const dy=[];
    for(let i=0;i<180;i++){
      g.step(1/60);
      dy.push(SG.camera.position.y-g.me.y-g.me.eyeH-(g.me.ryOff||0));
    }
    g.keys.w=false;
    return {frames:dy.length,travel:g.me.x+8.8,fp:g.me.fp,min:Math.min(...dy),max:Math.max(...dy)};
  });
  check('dog.bob',bob,bob.fp&&bob.travel>6&&bob.min>=-.003&&bob.max<=.003);
  const winner=await ev(()=>{
    const m=g.ents.find(e=>e.spot==='statue');
    for(let i=0;i<12;i++)g.dispatch({type:'overlook',cat:m.id,by:'you',dist:3,area:.02,centre:.02});
    g.dispatch({type:'tick',dt:g.state.left+.01});g.step(.85);
    return [m.id,g.state.players[m.id].score,g.fly.mvp?.id,document.querySelector('.mvp').textContent];
  });
  check('mvp',winner,winner[0]===winner[2]&&winner[1]>=540&&winner[3].includes('MVP'));
  await ui('mvp');await shot(p,7);
  const unlock=await ev(()=>{
    while(g.fly.mvp&&g.fly.mvp.t<2.18)g.step(1/60);
    const last=g.fly.mvp?.t;g.step(1/60);
    return [last,!!g.fly.mvp,!!g.fly];
  });
  check('release.2.2',unlock,unlock[0]>=2.18&&unlock[0]<2.2&&!unlock[1]&&unlock[2]);
  await ui('reveal.free');
  const doors=await ev(crossings);
  check('doors',doors,doors.length===15&&doors.every(d=>d.done===20));
  for(const method of ['keyboard','drag']){
    const zero=await ev(()=>{
      g.start('cat','mochi',true);g.skip();
      g.dispatch({type:'tick',dt:g.state.left+.05});g.step(.25);
      return [g.fly.mvp?.id,g.state.players.you.score];
    });
    assert.deepEqual(zero,['you',0]);
    const from=await ev(()=>[g.fly.p.x,g.fly.p.z,g.fly.yaw]);
    if(method==='keyboard'){await p.keyboard.down('w');await step(.15);await p.keyboard.up('w');}
    else {await p.mouse.move(400,350);await p.mouse.down();await p.mouse.move(460,360);await p.mouse.up();await step(.1);}
    const to=await ev(()=>[g.fly.p.x,g.fly.p.z,g.fly.yaw,!!g.fly.mvp]);
    check('takeover.'+method,{zero,from,to},!to[3]&&from.some((v,i)=>Math.abs(v-to[i])>.03));
  }
  await size(1600);await ev(lineup);await shot(p,1);
}
async function main(){
  fs.mkdirSync(dest,{recursive:true});verify();
  const browser=await chromium.launch({executablePath:chrome,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--allow-file-access-from-files']});
  try{
    const p=await browser.newPage({viewport:{width:1280,height:720}});
    await p.goto(pathToFileURL(path.join(root,'index.html')).href+'?seed=7&nolock=1');
    await ready(p);
    console.log('versions',process.version,browser.version(),await p.evaluate(()=>THREE.REVISION));
    const m=await p.evaluate(meshes);
    check('meshes',m,m.count===72&&m.poses===18&&m.gap<1e-4&&m.info.mochi.torso<=.62&&
      Object.entries(m.info).every(([id,s])=>s.tail===['shiba','corgi','husky'].includes(id)&&s.joints===(s.tail?4:0)&&Math.abs(s.height-(id==='azuki'?.72:1))<.02));
    await play(p);
    assert.equal(await p.evaluate(()=>window.__error||document.querySelector('#errnote')?.textContent||null),null);
  }finally{await browser.close();}
  await desktopRun();
  check('complete',{captures:captures.size,errors},captures.size===8&&!errors.length);
}
main().catch(e=>{console.error(e,errors);process.exitCode=1;});
