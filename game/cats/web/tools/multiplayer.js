#!/usr/bin/env node
'use strict';
const assert=require('node:assert/strict'),path=require('node:path'),fs=require('node:fs'),os=require('node:os');
const {chromium,_electron}=require('playwright');
const {createRoomServer}=require('../../server/room-server.js');
const lan=require('../../server/lan.js');
const dest=path.resolve(process.argv[2]||'/Users/taogege/.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/multiplayer');
const desktop=path.resolve(__dirname,'../../desktop');
const errors=[],shots=[],wait=ms=>new Promise(r=>setTimeout(r,ms));
fs.mkdirSync(dest,{recursive:true});
function check(label,ok,detail=''){
  assert.ok(ok,label+' '+JSON.stringify(detail));
  console.log('PASS',label,JSON.stringify(detail));
}
function monitor(p){
  p.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.error(m.text());}});
  p.on('pageerror',e=>{errors.push(e.stack);console.error(e);});
}
async function shot(p,name){
  const buf=await p.screenshot({path:path.join(dest,name+'.png')});
  const w=buf.readUInt32BE(16),h=buf.readUInt32BE(20);
  check(name,w>=1280&&h>=720,[w,h]);shots.push(name);
}
async function layout(p,label,selector){
  for(const [width,height] of [[1280,720],[1600,900]]){
    await p.setViewportSize({width,height});await p.waitForTimeout(180);
    const issues=await p.evaluate(selector=>{
      const list=[...document.querySelectorAll(selector)].filter(el=>el.checkVisibility({checkOpacity:true,checkVisibilityCSS:true}));
      const issues=[];
      for(const [i,e] of list.entries()){
        const r=e.getBoundingClientRect(),key=e.className+' '+e.innerText?.slice(0,12);
        if(r.left<-.5||r.top<-.5||r.right>innerWidth+.5||r.bottom>innerHeight+.5||
          e.scrollWidth>e.clientWidth+2||e.scrollHeight>e.clientHeight+2)issues.push([key,'overflow',r.toJSON(),e.scrollWidth,e.scrollHeight]);
        for(const f of list.slice(i+1)){
          const b=f.getBoundingClientRect();
          if(!e.contains(f)&&!f.contains(e)&&Math.min(r.right,b.right)-Math.max(r.left,b.left)>1&&Math.min(r.bottom,b.bottom)-Math.max(r.top,b.top)>1)
            issues.push([key,'overlap',f.className,f.innerText?.slice(0,12)]);
        }
      }
      return list.length?issues:['empty'];
    },selector);
    check(label+' '+width+'x'+height,issues.length===0,issues);
  }
}
const phase=(p,name)=>p.waitForFunction(name=>SG.game.state?.phase===name,name);
async function udp(){
  const port=30000+Math.floor(Math.random()*9000);
  const info={code:'CAT42',name:'彩虹',host:'玩家1',port:18769,url:'http://'+lan.lanIP()+':18769/',mode:'infection',players:2,maxPlayers:6,phase:'lobby'};
  let rows=[],elapsed;
  const start=Date.now(),scanner=lan.scan(r=>rows=r,{port,ttl:650}),sender=lan.broadcast(()=>info,{port,interval:180});
  try{
    while(!rows.length&&(elapsed=Date.now()-start)<3000)await wait(30);
    check('UDP discovery',rows.some(r=>['host','code','port','url'].every(k=>r[k]===info[k]))&&Date.now()-start<=3000,{ms:Date.now()-start,rows});
    sender.close();await wait(1100);check('UDP expiry',rows.length===0);
  }finally{sender.close();scanner.close();}
}
async function electron(browser){
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'cats-mp-profile-'));
  let app;
  try{
    for(const file of ['room-server.js','lan.js','server.js'])assert.deepEqual(fs.readFileSync(path.join(desktop,'app/server',file)),fs.readFileSync(path.join(desktop,'../server',file)));
    check('desktop server byte copies',true);
    const executablePath=process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron'));
    const standalone=path.join(profile,'standalone');
    fs.mkdirSync(standalone);
    for(const file of ['main.js','preload.js','package.json','app'])
      fs.cpSync(path.join(desktop,file),path.join(standalone,file),{recursive:true});
    app=await _electron.launch({executablePath,args:['--user-data-dir='+profile,standalone]});
    const p=await app.firstWindow();monitor(p);
    await p.waitForFunction(()=>window.__ready);
    const version=await app.evaluate(()=>process.versions.electron);
    const preset=await p.evaluate(()=>window.CATS_DESKTOP?.defaultServerUrl);
    check('Electron detached app + isolated bridge',version==='33.2.0'&&preset==='wss://256btc.com/ws'&&await p.evaluate(()=>!window.require&&location.protocol==='file:'),{version,preset});
    await p.click('[data-act=mm-create]');await p.click('[data-host="2"]');await p.click('[data-act=hs-start]');
    await phase(p,'lobby');
    const info=await p.evaluate(()=>{const {url,wsUrl,port,code}=SG.game.net.lan;return {url,wsUrl,port,code};});
    check('Electron LAN invitation',/^http:\/\/(?!127\.)[\d.]+:\d+\/$/.test(info.url)&&/^[A-HJ-NP-Z2-9]{5}$/.test(info.code)&&info.port>18769,info);
    await p.evaluate(async()=>{
      window.lanRows=[];CATS_DESKTOP.onLanRooms(rows=>window.lanRows=rows);
      window.lanRows=await CATS_DESKTOP.scanLanRooms();
    });
    await p.waitForFunction(code=>window.lanRows.some(r=>r.code===code),info.code,{timeout:3000});
    check('Electron UDP scan',true);
    await shot(p,'06-electron-lan-host');
    const guest=await browser.newPage();monitor(guest);
    await guest.goto(info.url+'?q=low&nolock=1');await guest.click('[data-act=mm-find]');
    await guest.fill('.join-code input',info.code);await guest.click('.join-code button');
    await p.waitForFunction(()=>SG.game.lobby.n===2);
    check('LAN web guest joined without public relay',await guest.evaluate(()=>SG.net.address())===info.wsUrl);
    await guest.keyboard.press('v');
    await guest.waitForFunction(()=>document.querySelector('.toast').textContent.includes('HTTPS'));
    check('insecure LAN voice fallback',true);
    await guest.close();
    await p.click('.room-card .mp-buttons button:last-child');
    await p.evaluate(()=>CATS_DESKTOP.stopLanHost());
    check('LAN shutdown',await fetch(info.url+'healthz',{signal:AbortSignal.timeout(1800)}).then(()=>false,()=>true));
  }finally{await app?.close();fs.rmSync(profile,{recursive:true,force:true});}
}
async function volunteer(A,B){
    await B.keyboard.down('w');
    await B.waitForFunction(()=>SG.game.me.x>-8.35);
    await B.keyboard.up('w');
    await B.keyboard.down('d');
    await B.waitForFunction(()=>SG.game.me.z>5.7);
    await B.keyboard.up('d');
    await A.waitForFunction(()=>document.querySelector('.roster').innerText.includes('報名'));
}
async function extraRound(A,B){
  // Second match. Leave a bot unfound to exercise both actual outline colours.
  await A.click('[data-act=mm-create]');await A.click('[data-host="1"]');
  await A.click('.hs [data-k=mode] .pv');
  await A.fill('[aria-label="人數上限"]','3');
  await A.check('.room-options input[type=checkbox] >> nth=1');
  await A.click('[data-k=ammoLimit] .nx');await A.fill('[data-f=ammo]','1');
  await A.click('[data-act=hs-start]');await phase(A,'lobby');
  const code=await A.innerText('.room-card .code b');
  await B.click('[data-act=mm-find]');await B.fill('.join-code input',code);await B.click('.join-code button');
  await phase(B,'lobby');
  await volunteer(A,B);
  await A.keyboard.press('Enter');await B.keyboard.press('Enter');
  await Promise.all([phase(A,'prep'),phase(B,'prep')]);
  check('all ready / basic + bot',await A.evaluate(()=>SG.game.state.mode==='basic'&&SG.game.state.players.p3.bot&&!SG.RULES.dog.unlimited));
  await A.evaluate(()=>{const g=SG.game;g.me.yaw=Math.PI;g.setPose('tpose');g.setPaintMode(true);g.paint.rgb=[255,32,144];g.fillAll();});
  await A.waitForTimeout(650);await A.keyboard.press('f');
  await A.keyboard.press('y');await B.keyboard.press('y');await phase(B,'seek');
  await B.waitForFunction(()=>SG.game.ent('p1')?.aligned);
  await B.evaluate(()=>{const g=SG.game,d=g.me;d.yaw=Math.PI/2;d.pitch=-.32;});
  await B.waitForTimeout(300);await B.mouse.click(800,450);
  await B.waitForFunction(()=>SG.game.state.players.you.hits===1);
  await B.evaluate(()=>{SG.game.me.pitch=1;});
  await B.mouse.click(800,450);
  await B.waitForTimeout(220);
  check('cooldown protects hit refund',await B.evaluate(()=>SG.game.state.players.you.ammo===2));
  for(let i=0;i<2;i++){
    await B.waitForFunction(()=>SG.game.state.seekElapsed-SG.game.state.players.you.lastShot>1.55);
    await B.mouse.click(800,450);
    await B.waitForFunction(i=>SG.game.state.players.you.misses===i+1,i);
  }
  await phase(B,'reveal');
  check('no ammo settlement / both hull colours',await B.evaluate(()=>{
    const g=SG.game;return g.state.reason==='no-ammo'&&g.state.winner==='cats'&&
      g.ent('p1').hull.material.color.getHex()===0x2f8cff&&g.ent('p3').hull.material.color.getHex()===0xff3a22;
  }));
  await B.click('[data-like=p1]');await A.waitForFunction(()=>SG.game.likes.you===1);
  await B.waitForFunction(()=>!SG.game.fly.mvp);
  await B.evaluate(()=>{
    const g=SG.game;g.fly.p.set(-5.8,1.25,3.05);g.fly.yaw=-.16;g.fly.pitch=-.21;
  });
  await B.waitForTimeout(750);
  await shot(B,'05-mp-reveal-synced-likes');
  await B.click('.result .row button:last-child');await A.click('.result .row button:last-child');
}
// Exercise the transport with explicit masks, continuation frames, 64-bit
// length and a control frame interleaved with a binary JSON message.
async function frames(port){
  const crypto=require('node:crypto'),net=require('node:net');
  const conn=net.connect(port,'127.0.0.1');
  const key=crypto.randomBytes(16).toString('base64');
  function frame(op,str){
    const b=Buffer.from(str),n=b.length,h=Buffer.alloc(n>65535?10:2);
    h[0]=op;h[1]=128|(n>65535?127:n);if(n>65535)h.writeBigUInt64BE(BigInt(n),2);
    const mask=crypto.randomBytes(4);
    for(let i=0;i<n;i++)b[i]^=mask[i&3];
    return Buffer.concat([h,mask,b]);
  }
  try{
    const received=await new Promise((resolve,reject)=>{
      let buf=Buffer.alloc(0);
      conn.setTimeout(3000,()=>reject(Error('fragment timeout')));
      conn.on('error',reject).on('data',chunk=>{
        buf=Buffer.concat([buf,chunk]);
        if(buf.includes('"rooms"'))resolve(buf);
      });
      conn.write('GET /ws HTTP/1.1\r\nHost: localhost\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: '+key+'\r\n\r\n');
      conn.write(frame(2,'{"padding":"'+'x'.repeat(72000)));
      conn.write(frame(137,'pong-me'));
      conn.write(frame(128,'","type":"list"}'));
    });
    check('RFC6455 large fragmented binary + ping/pong',received.includes('101 Switching')&&received.includes(Buffer.concat([Buffer.from([138,7]),Buffer.from('pong-me')])));
  }finally{conn.destroy();}
}
async function protocol(url){
  const sockets=[];
  async function until(fn){
    const start=Date.now();
    while(!fn()){if(Date.now()-start>4000)throw Error('timeout '+fn);await wait(20);}
  }
  async function peer(request){
    const socket=new WebSocket(url.replace('http:','ws:')+'/ws');
    const p={send:data=>socket.send(JSON.stringify(data)),socket,events:[],types:[]};
    sockets.push(socket);
    socket.onopen=()=>p.send(request);
    socket.onmessage=e=>{
      const m=JSON.parse(e.data);p.types.push(m.type);
      if(m.type==='seal')p.send({type:'sealed'});
      if(m.type==='joined')Object.assign(p,{id:m.id,token:m.token,code:m.code});
      if(m.type==='state'){p.state=m.st;p.actors=m.actors;p.events.push(...m.events);}
    };
    await until(()=>p.state);return p;
  }
  try{
    const a=await peer({type:'create',settings:{public:false}}),join={type:'join',code:a.code};
    const b=await peer(join),c=await peer(join);
    check('private room hidden',!(await (await fetch(url+'/api/rooms')).json()).some(r=>r.code===a.code));
    b.send({type:'start'});await wait(140);assert.equal(b.state.phase,'lobby');
    a.send({type:'kick',id:c.id});await until(()=>c.types.includes('kicked'));
    a.send({type:'leave'});await until(()=>b.state.order.length===1);
    const d=await peer(join);b.send({type:'start'});await until(()=>d.state.phase==='prep');
    check('host-only start / kick / transfer',true);
    for(const mode of ['infection','double','reverse']){
      const x=await peer({type:'create',settings:{mode,maxPlayers:3,bots:mode==='infection'}}),y=await peer({type:'join',code:x.code});
      y.send({type:'move',phase:'lobby',v:{x:-7.8,y:0,z:5.95,yaw:0}});
      await until(()=>x.actors.find(a=>a.id===y.id)?.mat);
      x.send({type:'start'});await until(()=>y.state.phase==='prep');
      if(mode==='double')assert.equal(y.actors.length,1);
      for(const q of [x,y])q.send({type:'vote',phase:'prep'});
      await until(()=>y.state.phase==='seek');
      const dx=2.2,dy=-.66,n=Math.hypot(dx,dy);
      y.send({type:'shoot',dir:[dx/n,dy/n,0]});
      if(mode==='infection'){
        await until(()=>x.events.some(e=>e.type==='infected'));
        check('infection converts cat into hunter',x.state.players[x.id].hunter&&x.actors.some(a=>a.id===x.id&&a.hunter));
      }else{
        await until(()=>x.state.phase==='reveal');
        check(mode+' settlement',mode==='double'?x.state.winner===y.id:x.state.winner==='dogs',x.state.reason);
      }
    }
  }finally{for(const s of sockets)s.close();}
}
async function run(){
  await udp();
  const service=createRoomServer();
  const {port}=await service.listen(18769,'0.0.0.0'),url='http://127.0.0.1:'+port;
  let browser,A,B;
  try{
    const health=await fetch(url+'/healthz'),data=await health.json();
    check('HTTP health',health.status===200&&data.ok,data);
    check('HTTP rooms',Array.isArray(await (await fetch(url+'/api/rooms')).json()));
    await frames(port);
    const isolated=createRoomServer(),addr=await isolated.listen(0,'127.0.0.1');
    try{await protocol('http://127.0.0.1:'+addr.port);}finally{await isolated.close();}
    let latest;
    service.server.on('upgrade',(_,socket)=>{latest=socket;});
    browser=await chromium.launch({channel:process.env.CHROME_PATH?undefined:'chrome',executablePath:process.env.CHROME_PATH,
      args:['--use-fake-device-for-media-stream','--disable-background-timer-throttling','--disable-renderer-backgrounding']});
    A=await browser.newPage();B=await browser.newPage();
    const wire=[],ops=new Set();
    B.on('websocket',socket=>socket.on('framereceived',({payload})=>{
      const m=JSON.parse(payload);
      if(m.type==='state')wire.push({type:m.type,phase:m.st.phase,actors:m.actors.map(a=>a.id),keys:Object.keys(m.st.players.p1||{})});
      else wire.push({type:m.type,id:m.id});
    }));
    A.on('websocket',s=>s.on('framesent',({payload})=>{
      const m=JSON.parse(payload);if(m.type==='paint')for(const op of m.ops)ops.add(op.kind);
    }));
    for(const p of [A,B]){
      monitor(p);p.setDefaultTimeout(15000);
      await p.goto(url+'/?q=low&nolock=1');await p.waitForFunction(()=>window.__ready);
    }
    await layout(A,'menu','.mm button,.logo,.langs');
    await A.click('[data-act=mm-create]');await A.click('[data-host="1"]');
    await A.check('.room-options input[type=checkbox] >> nth=0');
    await A.uncheck('.room-options input[type=checkbox] >> nth=1');
    await layout(A,'create','.hs .col,.hs .btn,.hs .numf,.hs .cyc,.hs h3,.room-options>div,.modecap2');
    await A.click('[data-act=hs-start]');await phase(A,'lobby');
    const code=await A.innerText('.room-card .code b');
    check('online host 5-character code',/^[A-HJ-NP-Z2-9]{5}$/.test(code),code);
    await B.click('[data-act=mm-find]');
    await B.click('.mp-tabs button:nth-child(2)');
    await layout(B,'LAN tab','.find-box,.find-box button,.find-box input,.find-box [role=status]');
    await B.click('.mp-tabs button:first-child');
    await B.waitForSelector('.room-row .btn');
    check('public room listed + preset',(await B.innerText('.room-list')).includes('彩虹貓咪同樂會')&&(await B.innerText('.address')).includes('256btc.com'));
    await layout(B,'find','.find-box,.find-box button,.find-box input,.room-row,.find-box [role=status]');
    await shot(B,'01-find-room-modal');
    await B.fill('.join-code input',code);await B.click('.join-code button');
    for(const p of [A,B])await p.waitForFunction(()=>SG.game.lobby?.n===2&&SG.game.ents.length===2&&SG.game.ents.every(e=>!e.bot&&e.c.root.visible));
    check('two independent contexts / two human bodies',A.context()!==B.context());
    await B.context().grantPermissions([],{origin:url});
    await B.keyboard.press('v');
    await B.waitForFunction(()=>document.querySelector('.toast').textContent.includes('麥克風'));
    check('microphone permission denied gracefully',await B.evaluate(()=>document.querySelector('.toast').textContent.includes('無法')));
    await B.keyboard.press('b');await B.keyboard.press('b');
    await layout(A,'lobby','.mapcard,.lot,.bodyb,.cnt,.room-card,.room-card button');
    await shot(A,'02-mp-lobby-two-players');
    await A.context().grantPermissions(['microphone'],{origin:url});
    await A.keyboard.press('v');
    await B.waitForFunction(()=>SG.net.audioPeers().some(x=>x.state==='connected'&&x.live&&x.volume>0));
    await B.keyboard.press('b');await B.waitForFunction(()=>SG.net.audioPeers()[0].volume===0);
    await B.keyboard.press('b');await A.keyboard.press('v');
    check('WebRTC fake audio track + headset mute',wire.some(m=>m.type==='rtc'));
    await volunteer(A,B);
    await A.click('.room-card .btn.cat');
    await Promise.all([phase(A,'prep'),phase(B,'prep')]);
    const state=p=>p.evaluate(()=>({team:SG.game.me.team,seed:SG.game.roomSeed,props:SG.room.knock.map(k=>[k.x,k.y,k.z]),ex:SG.room.exhibits.map(e=>e.g.position.toArray())}));
    const a=await state(A),b=await state(B);
    check('mat lottery + shared roomSeed',a.team==='cat'&&b.team==='dog'&&a.seed>0&&a.seed===b.seed,[a.team,b.team,a.seed]);
    assert.deepEqual(a.props,b.props);assert.deepEqual(a.ex,b.ex);
    check('identical props',a.ex.length>0,[a.props.length,a.ex.length]);
    const hud='.top,.vote,.wait,.keycol,.modecap,.cbar,.rank,.answerbar,.result,.ammo,.mp-message';
    await layout(A,'cat prep',hud);await layout(B,'dog prep',hud);
    await A.keyboard.down('w');await A.waitForTimeout(190);await A.keyboard.up('w');await A.waitForTimeout(400);
    await A.evaluate(()=>{const g=SG.game;g.me.yaw=-Math.PI/2;g.cam.yaw=-Math.PI/2;g.setPose('pawsup');g.setPoseAmount(.95);});
    await A.keyboard.press('f');await A.waitForTimeout(500);
    await A.evaluate(()=>{Object.assign(SG.game.paint,{rgb:[255,32,144],rough:.34,metal:.15,opacity:1,size:.065});});
    await A.click('[data-tool=fill]');await A.waitForTimeout(700);
    await A.evaluate(()=>{SG.game.paint.rgb=[255,232,58];SG.game.paint.size=.038;});
    await A.keyboard.press('m');
    const targets=await A.evaluate(()=>{
      const c=SG.game.me.c;
      function project(pos){const v=pos.project(SG.camera);return [(1+v.x)*innerWidth/2,(1-v.y)*innerHeight/2];}
      return [project(c.center(new THREE.Vector3())),project(c.anchor('muzzle'))];
    });
    const [[x,y],[fx,fy]]=targets;
    check('paint targets on canvas',targets.flat().every(Number.isFinite));
    async function stroke(){await A.mouse.move(x-5,y+35);await A.mouse.down();await A.mouse.move(x-30,y+65,{steps:6});await A.mouse.up();}
    await stroke();await A.keyboard.press('Control+z');await stroke();
    await A.keyboard.press('m');await A.click('[data-stamp=shock]');
    await A.evaluate(()=>{SG.game.paint.size=.082;});await A.mouse.click(fx,fy);
    await A.mouse.move(200,350);await A.waitForTimeout(500);
    await shot(A,'03-client-a-painted-cat');
    await A.keyboard.press('f');await A.waitForTimeout(400);
    check('live paint ops',['dab','fill','stamp','undo'].every(k=>ops.has(k)),[...ops]);
    const prep=wire.slice(wire.findIndex(m=>m.phase==='prep'));
    check('prep wire isolation',prep.length>4&&prep.every(m=>!m.actors?.includes('p1')&&!m.keys?.some(k=>['x','y','z','skin','v','clones'].includes(k))&&!['skin','paint'].includes(m.type))&&await B.evaluate(()=>!SG.game.ent('p1')),prep.length);
    await A.keyboard.press('y');await B.waitForFunction(()=>document.querySelector('.vote').textContent.includes('1/2'));
    await B.keyboard.press('y');await Promise.all([phase(A,'seek'),phase(B,'seek')]);
    await B.waitForFunction(()=>SG.game.ent('p1')?.aligned);
    const pixels=(p,id)=>p.evaluate(id=>{
      const e=SG.game.ent(id),c=e.c;
      function hash(bytes){let h=0;for(const n of bytes)h=(Math.imul(h,31)+n)|0;return h;}
      let count=0;
      for(let i=0;i<c.alb.length;i+=4)if(c.alb[i]===255&&c.alb[i+1]===32&&c.alb[i+2]===144)count++;
      return {a:hash(c.alb),o:hash(c.orm),count,pose:c.pose,amount:c.poseAmount,visible:c.root.visible};
    },id);
    const skinA=await pixels(A,'you'),skinB=await pixels(B,'p1');
    assert.deepEqual(skinA,skinB);
    check('seek identical alb + orm / magenta / pose',skinB.count>100000&&skinB.visible&&skinB.pose==='pawsup',skinB);
    await B.evaluate(()=>SG.bus.on('mode',()=>window.rejoined=true));
    const previous=latest;
    previous.destroy();
    await B.waitForFunction(()=>SG.game.ent('p1')?.aligned&&SG.game.state.phase==='seek'&&window.rejoined,{},{timeout:9000});
    assert.deepEqual(await pixels(B,'p1'),skinA);
    check('socket interruption / cached dual atlas restore',previous!==latest);
    await layout(B,'seek',hud);
    await B.evaluate(()=>{
      const g=SG.game,d=g.me,c=g.ent('p1').c.center(new THREE.Vector3());
      d.yaw=Math.atan2(c.x-d.x,c.z-d.z);
      d.pitch=Math.atan2(c.y-d.eyeH-d.y,Math.hypot(c.x-d.x,c.z-d.z)-d.eyeF);
      g.opts.fov=65;
    });
    await A.keyboard.press('q');
    await B.waitForFunction(()=>SG.game.decoys.length===1&&SG.game.decoys[0].aligned);
    await A.keyboard.press('x');await B.waitForFunction(()=>SG.game.decoys.length===0);
    check('Q/X clone skin + recall',true);
    await A.keyboard.press('t');await A.fill('.chat','抓不到我');await A.keyboard.press('Enter');
    await B.waitForSelector('.bub');check('chat bubble',(await B.innerText('.bub'))==='抓不到我');
    await layout(B,"chat HUD",hud);
    await shot(B,'04-client-b-sees-sync-paint');
    // Verify seek-time command replay separately from the final PNG restore.
    await A.keyboard.press('f');
    await A.evaluate(()=>{const g=SG.game;g.paint.rgb=[50,240,80];g.fillAll();});
    await B.waitForFunction(()=>{
      const e=SG.game.ent('p1');
      return e.undo && e.c._fx && !e.aligned && e.c.alb.some((v,i,a)=>v===50&&a[i+1]===240&&a[i+2]===80);
    });
    await B.waitForFunction(()=>SG.game.ent('p1').aligned);
    await A.keyboard.press('Control+z');await A.keyboard.press('f');
    await B.waitForFunction(()=>{const e=SG.game.ent('p1');return e.aligned&&!e.undo;});
    assert.deepEqual(await pixels(B,'p1'),skinA);
    check('seek fill replay / undo / lossless restore',wire.some(m=>m.type==='paint'&&m.id==='p1'));
    await B.evaluate(()=>SG.bus.on('whistle',m=>window.whistle=m.id));await A.keyboard.press('1');
    await B.waitForFunction(()=>window.whistle==='p1');check('remote whistle',true);
    await B.mouse.click(800,450);
    await Promise.all([phase(A,'reveal'),phase(B,'reveal')]);
    const result=p=>p.evaluate(()=>[SG.game.state.winner,SG.game.state.reason]);
    assert.deepEqual(await result(A),await result(B));
    check('authoritative shot / reveal',(await result(A))[0]==='dogs'&&await B.evaluate(()=>SG.game.state.players.you.hits===1),await result(B));
    await B.keyboard.press('g');
    await Promise.all([A.waitForFunction(()=>SG.game.likes.you===1),B.waitForFunction(()=>SG.game.likes.p1===1)]);
    await B.waitForFunction(()=>!SG.game.fly.mvp);
    check('shared like + answer hull',await B.evaluate(()=>SG.game.ent('p1').hull.visible&&document.querySelector('[data-like=p1]').textContent.includes('1')));
    await layout(B,'reveal',hud);
    check('G like rendered on both clients',await A.innerText('[data-like=you]')==='👍 1');
    await A.keyboard.press('y');await B.keyboard.press('y');await phase(A,'lobby');
    await A.click('.room-card .mp-buttons button:last-child');await B.click('.room-card .mp-buttons button:last-child');
    await extraRound(A,B);
    const reverseCode=await A.evaluate(()=>SG.net.create({mode:'reverse',bots:false},false));
    await phase(A,'lobby');await B.evaluate(code=>SG.net.join(code),reverseCode);await phase(B,'lobby');
    await volunteer(A,B);await A.click('.room-card .btn.cat');
    await Promise.all([phase(A,'prep'),phase(B,'prep')]);
    await A.keyboard.press('f');
    await A.evaluate(()=>{const g=SG.game;g.paint.rgb=[255,32,144];g.fillAll();});
    await A.keyboard.press('y');await B.keyboard.press('y');
    await B.waitForFunction(()=>SG.game.wanted.length>0);
    const portrait=await B.evaluate(()=>{
      const g=SG.game,{id,photo}=g.wanted[0];
      const rgba=photo.getContext('2d').getImageData(0,0,photo.width,photo.height).data;
      let pink=0;
      for(let i=0;i<rgba.length;i+=4)if(rgba[i]>160&&rgba[i+1]<125&&rgba[i+2]>65&&rgba[i+3]>200)pink++;
      return [id,g.ent(id).aligned,g.state.left,pink];
    });
    check('online reverse portrait after final paint',portrait[0]==='p1'&&portrait[1]&&portrait[2]<=90&&portrait[3]>100,portrait);
    for(const p of [A,B])await p.evaluate(()=>SG.game.toTitle());
    await A.click('[data-act=mm-play-cat]');await phase(A,'prep');
    check('solo cat',await A.evaluate(()=>!SG.game.net&&SG.game.me.team==='cat'&&SG.game.ents.length>2));
    const loft=await A.evaluate(()=>[SG.room.stairs.length,Math.max(...SG.room.deck.map(p=>p.y1))]);
    check('solo loft stairs / platform',loft[0]===22&&loft[1]===2.1,loft);
    check('solo no tail',await A.evaluate(()=>!SG.game.me.c.bp.charts.some(p=>p.name.startsWith('tail'))));
    await A.evaluate(()=>SG.game.toTitle());await A.click('[data-act=mm-play-dog]');await phase(A,'prep');
    await A.keyboard.press('y');await phase(A,'seek');
    const dog=await A.evaluate(()=>{
      const g=SG.game;
      g.place('you',-9.45,0,0,Math.PI/2);g.step(.4);g.keys.w=true;
      const y=[];
      for(let i=0;i<60;i++){g.step(1/60);y.push(SG.camera.position.y);}
      g.keys.w=false;
      return [g.me.standH,g.me.eyeH,Math.max(...y)-Math.min(...y),g.me.x+9.45];
    });
    check('solo dog height / eyes / walking bob',Math.abs(dog[0]-1.4)<.01&&dog[1]===1.16&&dog[2]<.000001&&dog[3]>0,dog);
    await A.evaluate(()=>SG.game.toTitle());await A.click('[data-act=mm-play-reverse]');await phase(A,'seek');
    check('solo reverse',await A.evaluate(()=>SG.game.reverse&&SG.game.wanted.length>0&&SG.game.state.left<=90));
    const audio=await A.evaluate(()=>SG.audio.selfTest());
    check('solo audio waveforms',audio.length===44&&audio.every(a=>!a.silent&&!a.clipped),audio.length);
    await A.close();await B.close();
    await electron(browser);
    check('console.error / pageerror',!errors.length,errors);check('six live screenshots',shots.length===6,shots.length);
  }catch(e){
    for(const p of [A,B])if(p&&!p.isClosed()){
      console.error(await p.evaluate(()=>[window.__error,window.render_game_to_text?.(),document.body.innerText.slice(0,380)]));
      await p.screenshot({path:path.join(os.tmpdir(),p===A?'cats-fail-a.png':'cats-fail-b.png')});
    }
    throw e;
  }finally{await browser?.close();await service.close();}
}
run().catch(e=>{console.error(e);process.exitCode=1;});
