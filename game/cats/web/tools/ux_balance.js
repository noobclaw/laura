#!/usr/bin/env node
// Node 24 + Playwright. ELECTRON_PATH selects the standalone 33.2.0 binary.
'use strict';
const assert=require('node:assert/strict'), fs=require('node:fs'), path=require('node:path'), os=require('node:os');
const {chromium,_electron}=require('playwright');
const {createRoomServer}=require('../../server/room-server.js');
const root=path.resolve(__dirname,'..'), desktop=path.resolve(root,'../desktop');
const dest=path.resolve(process.argv[2]||'/Users/taogege/.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/ux_balance');
const shots=['cat-hud-wide-jump','paint-no-zoom-context','dog-hud-jump-onto-table','pose-drag-align-wall','bot-dog-ceiling-scan','electron-clean-hud'];
const sizes=[{width:1280,height:720},{width:1600,height:900}], errors=[];
const space='.cbar [data-bind=Space]';
const wait=ms=>new Promise(r=>setTimeout(r,ms));
function check(title,ok,data='') {
  assert.ok(ok,title+' '+JSON.stringify(data));
  console.log('PASS',title,JSON.stringify(data));
}
function monitor(p) {
  p.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.error(m.text());}});
  p.on('pageerror',e=>{errors.push(e.message);console.error(e);});
  p.setDefaultTimeout(20000);
}
async function ready(p) {
  await p.waitForFunction(()=>window.__error || window.__ready && SG.game.frames>1);
  assert.equal(await p.evaluate(()=>window.__error||SG.game.lastError),undefined);
}
async function shot(p,n) {
  await p.evaluate(()=>{const g=SG.game;g.noRender=false;g.step(0);g.noRender=true;});
  const name='0'+n+'-'+shots[n-1]+'.png';
  const buf=await p.screenshot({path:path.join(dest,name),timeout:60000});
  const size=[buf.readUInt32BE(16),buf.readUInt32BE(20)];
  check(name,size[0]>=1280&&size[1]>=720,size);
}
function verifyCopy() {
  const app=path.join(desktop,'app');
  const files=dir=>fs.readdirSync(dir,{recursive:true}).filter(f=>fs.statSync(path.join(dir,f)).isFile());
  const runtime=files(root).filter(f=>/^(index\.html$|(css|src|data|fonts|vendor)\/)/.test(f)&&!f.endsWith('.DS_Store'));
  const server=['room-server.js','lan.js','server.js'].map(f=>'server/'+f);
  assert.deepEqual(files(app).sort(),[...runtime,...server,'server/package.json'].sort());
  for (const f of [...runtime,...server]) assert.deepEqual(fs.readFileSync(path.join(app,f)),fs.readFileSync(path.resolve(root,f.startsWith('server/')?'..':'.',f)),f);
  check('desktop byte copies',true,{runtime:runtime.length,server:server.length});
}
async function layout(p,state) {
  const info=await p.evaluate(()=>{
    const issues=[];
    const groups=['.top,.vote,.guide,.pp,.cbar,.keycol,.modecap,.rank,.ovl,.sus,.ammo,.clues,.nightb,.room-card,.lot,.mapcard,.cnt,.bodyb,.wait,.answerbar',
      '.top>*','.ctx>*,.slots,.slots>button,.slots>i,.slots>small','.kc','.pp>*','.tools button','.stamps>*','.pw2 .seg,.pw2 .hub','.mm button,.logo,.langs'];
    let count=0;
    for (const group of groups) {
      const list=[...document.querySelectorAll(group)].filter(el=>el.checkVisibility({checkOpacity:true,checkVisibilityCSS:true}));
      for(const [i,el] of list.entries()) {
        const r=el.getBoundingClientRect(), id=el.dataset.bind||el.className;
        count++;
        if(r.x<-.5||r.y<-.5||r.right>innerWidth+.5||r.bottom>innerHeight+.5||
          (el.clientWidth && (el.scrollWidth>el.clientWidth+2||el.scrollHeight>el.clientHeight+2)))
          issues.push(['overflow',id,r.toJSON(),el.scrollWidth,el.scrollHeight]);
        for(const other of list.slice(i+1)) {
          if(el.contains(other)||other.contains(el))continue;
          const b=other.getBoundingClientRect();
          if(Math.min(r.right,b.right)-Math.max(r.left,b.left)>.5 && Math.min(r.bottom,b.bottom)-Math.max(r.top,b.top)>.5)
            issues.push(['overlap',id,other.dataset.bind||other.className]);
        }
      }
    }
    return {width:innerWidth,height:innerHeight,count,issues};
  });
  check('layout '+state,info.count>0&&!info.issues.length,info);
}
async function sweep(p,state) {
  for(const size of sizes){
    await p.setViewportSize(size);await wait(100);
    await layout(p,state);
    if(/^online (cat|dog)$/.test(state)){
      const rect=await p.locator(space).boundingBox();
      check(state+' desktop Space '+size.width,rect.width>=124&&rect.height>=38,rect);
    }
  }
}
function setup() {
  window.g=SG.game;g.paused=g.noRender=true;
  window.events=[];
  for(const k of ['shot','blast','hit','miss','score','picked','strokeEnd','jump','alert','escaped'])
    SG.bus.on(k,e=>events.push([k,e]));
  window.at=(x,y,z,yaw)=>{
    g.place('you',x,y,z,yaw);g.me.velx=g.me.velz=0;
    g.cam.free=null;g.cam.yaw=yaw-Math.PI;g.cam.pitch=.24;
  };
  window.view=()=>{
    const cam=SG.camera,c=g.me.c,m=c.skin,v=new THREE.Vector3();
    c.root.updateMatrixWorld(true);m.skeleton.update();
    let lo=Infinity,hi=-Infinity;
    for(let i=0;i<m.geometry.attributes.position.count;i++){
      m.getVertexPosition(i,v).applyMatrix4(m.matrixWorld).project(cam);
      lo=Math.min(lo,v.y);hi=Math.max(hi,v.y);
    }
    return {dist:g.cam.dist,fov:cam.fov,xyz:cam.position.toArray(),yaw:g.cam.yaw,pitch:g.cam.pitch,camRatio:(hi-lo)/2};
  };
}
async function jumping(p,team) {
  for(const size of sizes) {
    await p.setViewportSize(size);await wait(100);await layout(p,team);
    const key=p.locator(space), rect=await key.boundingBox();
    check(team+' Space '+size.width,rect.width>=124&&rect.height>=38,rect);
    await p.keyboard.down('Space');
    assert(await key.evaluate(b=>b.classList.contains('pressed')));
    await p.keyboard.up('Space');
    assert(!await key.evaluate(b=>b.classList.contains('pressed')));
    const peak=await p.evaluate(()=>{
      let peak=0;const y=g.me.y;
      for(let i=0;i<110;i++){g.step(1/90,90);peak=Math.max(peak,g.me.y-y);}
      return peak;
    });
    check(team+' apex + keyboard feedback',team==='cat'?peak>=1.12&&peak<=1.25:peak>=.85&&peak<=.96,peak);
    const before=await p.evaluate(()=>{events.length=0;return g.state.players.you.ammo;});
    await key.click();
    const after=await p.evaluate(()=>{g.step(.05);return {vy:g.me.vy,y:g.me.y,ammo:g.state.players.you.ammo,events:events.map(e=>e[0])};});
    check(team+' click jumps only',after.vy>0&&after.ammo===before&&after.events.includes('jump')&&!after.events.some(e=>['shot','blast','hit','miss','strokeEnd'].includes(e)),after);
    await p.evaluate(()=>g.step(1.15));
  }
}
async function climb(p,team) {
  for(const [z,roof] of [[5.95,3.2],[0,4.85]]) {
    await p.evaluate(z=>{at(-12.25,0,z,-Math.PI/2);g.step(.3);},z);
    await p.keyboard.down('w');await p.keyboard.down('Space');
    const stats=await p.evaluate(()=>{
      const m=g.me,v=new THREE.Vector3(), mesh=m.c.skin;
      let wall=0, ceiling=0,low=Infinity,high=-Infinity,overshoot=-Infinity;
      for(let i=0;i<165;i++){
        g.step(1/60);
        if(m.cling?.n[0]===1){wall++;low=Math.min(low,m.y);high=Math.max(high,m.y);}
        if(m.cling?.n[1]===-1)ceiling++;
        const top=SG.room.ceilingAt(m.x,m.z);
        m.c.root.updateMatrixWorld(true);mesh.skeleton.update();
        for(let j=0;j<mesh.geometry.attributes.position.count;j+=13){
          mesh.getVertexPosition(j,v).applyMatrix4(mesh.matrixWorld);
          overshoot=Math.max(overshoot,v.y-top,m.y-top);
        }
      }
      return {wall,ceiling,rise:high-low,overshoot,y:m.y};
    });
    await p.keyboard.up('Space');await p.keyboard.up('w');await wait(80);
    check(team+' climb '+roof,stats.wall>0&&stats.ceiling>0&&stats.rise>.25&&stats.overshoot<.001&&Math.abs(stats.y-roof)<1e-5,stats);
    if(roof===3.2)await sweep(p,team+' cling');
    await p.locator('.cbar [data-bind=Shift]').click();
    await p.evaluate(()=>g.step(1.2));assert(await p.evaluate(()=>!g.me.cling));
  }
}
async function paint(p) {
  const ev=fn=>p.evaluate(fn);
  await ev(()=>{at(0,0,-5.44,Math.PI);g.cam.pitch=.24;g.step(2);});
  await p.mouse.move(800,435);
  const before=await ev(()=>view());
  await p.keyboard.press('f');
  const frames=await ev(()=>Array.from({length:30},()=>{g.step(1/60);return view();}));
  function same(v){
    return Math.abs(v.fov-68)<.01&&Math.abs(v.dist-before.dist)<1e-4&&v.xyz.every((n,i)=>Math.abs(n-before.xyz[i])<1e-4)&&v.yaw===before.yaw&&v.pitch===before.pitch;
  }
  check('F enter 30 frames',frames.every(same)&&Math.abs(before.fov-68)<.01,{before,after:frames.at(-1)});
  await sweep(p,'paint');
  await p.mouse.move(800,425);await ev(()=>g.step(.05));
  const ring=await ev(()=>{
    const cam=SG.camera,d=-SG.game.fx.cur.pos.clone().applyMatrix4(cam.matrixWorldInverse).z;
    return {hit:g.cur3d,px:document.querySelector('.ring').getBoundingClientRect().width,expected:innerHeight*g.paint.size/(Math.tan(cam.fov*Math.PI/360)*d)};
  });
  check('brush at hit depth',ring.hit&&Math.abs(ring.px-ring.expected)<2,ring);
  await p.locator('.toast.on').waitFor({state:'hidden'});
  await shot(p,2);
  await p.locator(space).click();
  check('eyedropper click without stroke',await ev(()=>events.some(e=>e[0]==='picked')&&!g.stroking&&!g.paint.undo.length));
  await p.keyboard.press('f');await ev(()=>g.step(.5));
  const exit=await ev(()=>view());
  check('F exit without zoom',same(exit),exit);
  await p.locator('.keycol [data-bind=F]').click();
  assert(await ev(()=>g.paint.on));
  await p.keyboard.press('m');await p.mouse.click(800,425);
  check('mirror brush stroke',await ev(()=>g.paint.mirror&&g.paint.undo.length===1&&g.me.c.paintedRatio()>0));
  await p.keyboard.press('z');await p.keyboard.press('m');
  assert(await ev(()=>!g.paint.mirror&&g.paint.undo.length===0));
  await p.mouse.move(330,385);
  const zoom=async dir=>{
    for(let i=0;i<9;i++)await p.mouse.wheel(0,dir*300);
    await wait(100);
    return ev(()=>{g.step(1);return [g.cam.dist,g.cam.boom];});
  };
  const near=await zoom(-1),far=await zoom(1);
  check('wheel metres',Math.abs(near[1]-.85)<.001&&Math.abs(far[1]-5)<.001,{near,far});
  await p.keyboard.down('Alt');await p.mouse.down({button:'right'});await p.mouse.move(330,330,{steps:4});
  await p.mouse.up({button:'right'});await p.keyboard.up('Alt');
  const drag=await ev(()=>{g.step(.7);return g.cam.dist;});
  check('Alt + RMB zoom',drag<5&&drag>.85,drag);
  const pos=await ev(()=>SG.camera.position.toArray());await p.keyboard.press('f');
  const restore=await p.evaluate(pos=>{
    const dist=()=>SG.camera.position.distanceTo(new THREE.Vector3(...pos));
    const immediate=dist();g.step(1/90,90);const first=dist();g.step(2);
    return {immediate,first,cam:view()};
  },pos);
  check('smooth return',restore.immediate<1e-4&&restore.first<.3&&same(restore.cam),restore);
}
async function play(p) {
  const ev=fn=>p.evaluate(fn);
  await sweep(p,'menu');
  await p.click('[data-act=mm-play-cat]');await ev(setup);
  await ev(()=>{at(0,0,-5.44,Math.PI);g.step(.8);});
  await jumping(p,'cat');
  const guide=p.locator('.guide');
  assert(await guide.isVisible());
  await guide.waitFor({state:'hidden',timeout:8000});
  check('guide fades at 6s',await guide.evaluate(el=>getComputedStyle(el).opacity==='0'));
  await shot(p,1);
  await p.keyboard.press('h');assert.equal(await p.locator('.kc').count(),1);
  await p.locator('.kc').click();assert(await p.locator('.kc').count()>5);
  await p.locator(space).tap();assert(await ev(()=>g.me.vy>0));await ev(()=>g.step(1.2));
  for(const [k,id] of [['Control','Control'],['q','Q'],['x','X'],['2','2']]) {
    const key=p.locator('[data-bind="'+id+'"]');
    await p.keyboard.down(k);await wait(30);
    assert(await key.evaluate(el=>el.classList.contains('pressed')),id);
    await p.keyboard.up(k);assert(!await key.evaluate(el=>el.classList.contains('pressed')));
  }
  await p.keyboard.press('2');
  check('touch jump, H toggle, Ctrl Q X 2 highlights',true);
  await paint(p);
  await guide.locator('button').click();await guide.waitFor({state:'hidden'});
  await climb(p,'cat');
  await pose(p);
  await ev(()=>{g.settings.unlimited=false;g.start('dog','shiba',true);g.step(.3);});
  await sweep(p,'dog prep');
  await ev(()=>{g.skip();at(0,0,-5.44,Math.PI);g.step(.3);});
  await jumping(p,'dog');
  const bob=await ev(()=>{
    at(-8.8,0,0,Math.PI/2);g.keys.w=true;
    let max=0,peak=0;
    for(let i=0;i<150;i++){
      g.keys.Shift=i>=90;g.step(1/60);
      if(i>=90)peak=Math.max(peak,g.me.speed);
      max=Math.max(max,Math.abs(SG.camera.position.y-g.me.y-g.me.eyeH-(g.me.ryOff||0)));
    }
    g.keys.w=g.keys.Shift=false;
    return {travel:g.me.x+8.8,fp:g.me.fp,max,peak};
  });
  check('dog Shift keeps walking pace and steady camera',Math.abs(bob.peak-3.38)<.01&&bob.fp&&bob.travel>6&&bob.max<.003,bob);
  await ev(()=>{at(-1.44,0,-6.4,Math.PI);g.step(.2);});
  await p.keyboard.down('w');await p.locator(space).click();
  await ev(()=>g.step(38/60));
  await p.keyboard.up('w');
  const dog=await ev(()=>{g.step(.5);const m=g.me;return {y:m.y,z:m.z,height:m.standH,eye:m.eyeH,air:m.air};});
  check('land on coffee table',Math.abs(dog.y-.724)<.001&&!dog.air&&Math.abs(dog.height-1.4)<.01&&dog.eye===1.16,dog);
  await p.locator('.kc[data-bind=Right]').click();
  await ev(()=>{g.me.yaw=.36;g.me.pitch=-.26;g.step(.8);});
  assert(await ev(()=>g.third));await wait(2400);await shot(p,3);
  await climb(p,'dog');
  await ev(()=>{g.start('dog','shiba','reverse');g.skip();});
  await p.keyboard.press('Space');await ev(()=>g.step(.3));
  check('reverse seek with three clues',await ev(()=>g.reverse&&g.state.phase==='seek'&&g.wanted.length===3&&!g.posterTime));
  await sweep(p,'reverse');
  await ceiling(p);
}
async function pose(p) {
  await p.evaluate(()=>{
    g.start('cat','mochi',true); at(0,.8,-9.798,Math.PI);
    g.me.cling={n:[0,0,1],f:[0,1,0]};
    g.cam.yaw=-.57;g.cam.pitch=-.09;g.cam.dist=4.55;
    g.me.c.eachTexel(()=>[42,185,204]);g.step(.7);
  });
  await p.keyboard.down('r');await sweep(p,'pose');
  await p.keyboard.down('a');await p.evaluate(()=>g.step(.14));await p.keyboard.up('a');
  await p.locator('.pw2 .seg[data-pose=prone]').hover();
  await p.mouse.wheel(0,90);await wait(90);await p.keyboard.up('r');
  const before=await p.evaluate(()=>{
    g.step(.75);const m=g.me;
    window.skin=m.c.alb.slice();
    return {pose:m.c.pose,yaw:m.yaw,amt:m.c.poseAmount,x:m.x,z:m.z};
  });
  check('R + A + wheel',before.pose==='prone'&&before.yaw>Math.PI+.15&&Math.abs(before.amt-.86)<.001,before);
  await p.mouse.move(745,455);await p.mouse.down();const track=[];
  for(let i=1;i<=8;i++){
    await p.mouse.move(745+i*5,455);
    track.push(await p.evaluate(()=>{g.step(1/60);return g.me.yaw;}));
  }
  await p.mouse.up();
  const after=await p.evaluate(()=>{
    g.step(.4);const m=g.me;
    return {x:m.x,z:m.z,yaw:m.yaw,unchanged:m.c.alb.every((v,i)=>v===skin[i]),
      f:m.cling?.f,fade:m.fade,edge:m.edge?.visible,ghost:m.ghost?.visible,cam:SG.camera.position.toArray()};
  });
  check('drag in place',track.every((v,i)=>i===0||v<track[i-1]&&track[i-1]-v<.04)&&
    Math.abs(after.yaw-before.yaw)>.15&&Math.hypot(after.x-before.x,after.z-before.z)<1e-4&&after.unchanged&&after.f[1]>.99,{track,after});
  check('occlusion fade and contour',after.fade>.5&&after.ghost&&after.edge,after);
  await p.locator('.toast.on').waitFor({state:'hidden'});
  await shot(p,4);
  await p.keyboard.press('3');
  assert(await p.evaluate(()=>{g.step(.3);return !g.me.ghost.visible&&!g.me.edge.visible;}));
  await p.keyboard.press('3');
  const fade=await p.evaluate(()=>{g.step(1/60);const a=g.me.fade;g.step(1);const b=g.me.fade;g.cam.yaw=0;g.cam.pitch=.16;g.step(1);return [a,b,g.me.fade];});
  check('3 toggle and fade recovery',fade[0]<fade[1]&&fade[2]===0,fade);
}
async function ceiling(p) {
  for(const painted of [false,true]) {
    const data=await p.evaluate(painted=>{
      // Isolate one hider. Use real patrol spawn and the ordinary search clock.
      const n=SG.RULES.solo.botCatsWhenCat;
      SG.RULES.solo.botCatsWhenCat=0;g.start('cat','mochi',true);SG.RULES.solo.botCatsWhenCat=n;
      at(-9,3.2,4.45,Math.PI);
      const m=g.me;m.cling={n:[0,-1,0],f:[0,0,-1]};g.setPose('prone');g.step(.65);
      // Sample the underside material from the room, not from the bot sensor.
      const ray=new THREE.Raycaster(new THREE.Vector3(-9,2.6,4.45),new THREE.Vector3(0,1,0));
      const roof=ray.intersectObject(SG.room.batched,true)[0];
      const rgb=roof.object.material.color.clone().multiply(new THREE.Color().fromBufferAttribute(roof.object.geometry.attributes.color,roof.face.a)).convertLinearToSRGB().toArray().map(n=>Math.round(n*255));
      if(painted)m.c.eachTexel(()=>rgb);
      events.length=0;g.skip();
      window.dog=g.ents.find(e=>e.team==='dog');
      g.cam.free={p:new THREE.Vector3(-7.18,1.12,5.32),t:new THREE.Vector3(-9,1.78,5.15),fov:78};
      g.step(.42);
      return {rgb,coat:m.c.paintedRatio(),pitch:dog.pitch,scan:dog.c.scanPitch,team:dog.team};
    },painted);
    check('patrol looks up',data.pitch>.8&&data.scan>.6&&data.coat===(painted?1:0),data);
    if(!painted) { await wait(2400);await shot(p,5); }
    const stats=await p.evaluate(()=>{
      let area=0,mis=0;const modes=new Set();
      for(let i=0;i<60;i++){
        g.step(.1);area=Math.max(area,dog.ai.areas?.you||0);mis=Math.max(mis,g.ent('you').lastMis||0);
        modes.add(dog.ai.mode);
        if(events.some(([k])=>k==='hit'))break;
      }
      const counts=k=>events.filter(([name])=>name===k).length;
      return {area,mis,modes:[...modes],shots:counts('shot'),hits:counts('hit'),score:g.state.players.you.score,
        overlooked:counts('score'),out:g.state.players.you.out};
    });
    check(painted?'same ceiling colour survives':'white ceiling cat hit',stats.area>0&&stats.modes.includes('stare')&&
      (painted?stats.score>0&&stats.overlooked>0&&!stats.shots&&!stats.out:stats.hits===1&&stats.shots>=1&&stats.out),stats);
  }
}
async function bootCheck(browser,url) {
  const p=await browser.newPage();monitor(p);
  try {
    await p.route('**/src/net/net.js?*',r=>r.fulfill({contentType:'application/javascript',body:'SG.net={init(){throw Error("init probe")}};'}),{times:1});
    await p.goto(url);
    await p.waitForSelector('#boot [role=alert]');
    const message=await p.innerText('#boot [role=alert]');
    check('caught asynchronous boot error at 70%',message.includes('init probe')&&await p.locator('#boot i').evaluate(el=>el.style.width==='70%'),message);
    await p.click('#boot button');await ready(p);
    check('recovery reload',/reload=\d+/.test(p.url()));
    await p.route('**/src/net/net.js?*',r=>r.fulfill({contentType:'application/javascript',body:''}),{times:1});
    await p.goto(url);await ready(p);
    check('optional network module absent',await p.evaluate(()=>!SG.net&&SG.game.mode==='title'));
  } finally { await p.close(); }
}
async function multi(browser,url) {
  const A=await browser.newPage(),B=await browser.newPage(), pair=[A,B];
  const phase=name=>Promise.all(pair.map(p=>p.waitForFunction(n=>SG.game.state?.phase===n,name)));
  try {
    for(const p of pair){
      monitor(p);
      await p.addInitScript(()=>{
        window.iceConfigs=[];
        const Peer=window.RTCPeerConnection;
        window.RTCPeerConnection=class extends Peer {
          constructor(cfg){super(cfg);window.iceConfigs.push(cfg.iceServers.flatMap(s=>s.urls));}
        };
      });
      await p.goto(url+'?q=low&nolock=1');await ready(p);
    }
    const code=await A.evaluate(()=>SG.net.create({mode:'basic',bots:false},false));
    await B.evaluate(code=>SG.net.join(code),code);await phase('lobby');
    await A.waitForFunction(()=>SG.game.lobby?.n===2);
    await sweep(A,'online lobby');
    await A.context().grantPermissions(['microphone'],{origin:url});
    await A.keyboard.press('v');await B.waitForFunction(()=>SG.net.audioPeers().some(l=>l.state==='connected'&&l.live));
    const config=await A.evaluate(()=>iceConfigs[0]);
    check('WebRTC live with fake audio input, public ICE',[
      'stun:stun.l.google.com:19302','stun:stun1.l.google.com:19302','stun:stun.cloudflare.com:3478'
    ].every(x=>config.includes(x)),config);
    await A.keyboard.press('v');
    await A.click('.room-card .btn.cat');await phase('prep');
    await sweep(A,'online prep');
    for(const p of pair)await p.keyboard.press('y');
    await phase('seek');
    const roles=await Promise.all(pair.map(p=>p.evaluate(()=>SG.game.me.team)));
    check('two browser contexts lobby → prep → seek',A.context()!==B.context()&&roles.includes('dog')&&roles.includes('cat'),roles);
    for(const [i,p] of pair.entries())await sweep(p,'online '+roles[i]);
  } finally {await Promise.all(pair.map(p=>p.close()));}
}
async function electron(browser) {
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'cats-ux-')),standalone=path.join(profile,'standalone');
  let app;
  try{
    fs.mkdirSync(standalone);
    for(const name of ['app','main.js','preload.js','package.json'])fs.cpSync(path.join(desktop,name),path.join(standalone,name),{recursive:true});
    app=await _electron.launch({
      executablePath:process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron')),
      args:['--user-data-dir='+profile,standalone]
    });
    const p=await app.firstWindow();monitor(p);await ready(p);
    const version=await app.evaluate(()=>process.versions.electron);
    check('detached Electron file client',version==='33.2.0'&&await p.evaluate(()=>!!window.CATS_DESKTOP&&!window.require&&location.protocol==='file:'),version);
    await p.click('[data-act=mm-play-cat]');await p.waitForSelector(space);
    await p.evaluate(()=>{const g=SG.game;g.paused=g.noRender=true;g.cam.yaw=-.32;g.cam.pitch=.28;g.step(.5);});
    await p.click('.guide button');await p.locator('.guide').waitFor({state:'hidden'});
    await layout(p,'Electron');await shot(p,6);
    await p.evaluate(()=>{SG.game.paused=SG.game.noRender=false;SG.game.toTitle();});
    await p.click('[data-act=mm-create]');await p.click('[data-host="2"]');await p.click('[data-act=hs-start]');
    await p.waitForFunction(()=>SG.game.lobby&&SG.game.net?.lan);
    const info=await p.evaluate(()=>({code:SG.game.net.lan.code,url:SG.game.net.lan.url}));
    const guest=await browser.newPage();monitor(guest);
    try{
      await guest.goto(info.url+'?q=low&nolock=1');await ready(guest);
      await guest.evaluate(code=>SG.net.join(code),info.code);
      await p.waitForFunction(()=>SG.game.lobby?.n===2);
      check('LAN Electron host + browser guest',await guest.evaluate(()=>SG.game.lobby?.n===2));
    }finally{await guest.close();}
    assert(!await p.evaluate(()=>window.__error||SG.game.lastError));
  }finally{
    if(app)await app.close();
    fs.rmSync(profile,{recursive:true,force:true});
  }
}
async function main(){
  fs.mkdirSync(dest,{recursive:true});verifyCopy();
  const service=createRoomServer();
  let browser;
  try{
    const {port}=await service.listen(0,'127.0.0.1'),url='http://127.0.0.1:'+port+'/';
    const html=await fetch(url);
    const refs=[...(await html.text()).matchAll(/<(?:link|script) [^>]*?(?:src|href)="([^"]+)"/g)].map(m=>m[1]);
    check('versioned local assets',refs.length>=19&&refs.every(r=>r.endsWith('?v=20261213c')),refs.length);
    for(const r of ['',...refs]){
      const res=await fetch(url+r,{method:'HEAD'});
      assert.equal(res.status,200);assert.equal(res.headers.get('cache-control'),'no-cache, no-store, must-revalidate');
    }
    check('cache headers',true,refs.length+1);
    browser=await chromium.launch({channel:process.env.CHROME_PATH?undefined:'chrome',executablePath:process.env.CHROME_PATH,
      args:['--use-fake-device-for-media-stream','--disable-background-timer-throttling','--disable-renderer-backgrounding']});
    console.log('Node',process.version,'Chrome',browser.version());
    await bootCheck(browser,url);
    const p=await browser.newPage({hasTouch:true});monitor(p);
    await p.goto(url+'?nolock=1&seed=7');await ready(p);
    await play(p);
    assert(!await p.evaluate(()=>window.__error||SG.game.lastError));await p.close();
    await multi(browser,url);await electron(browser);
    check('console.error + pageerror',errors.length===0,errors);
    console.log('All UX balance assertions passed.');
  }finally{await browser?.close();await service.close();}
}
main().catch(e=>{console.error(e);process.exitCode=1;});
