#!/usr/bin/env node
// Real Chrome, private loopback room. No images written to the checkout.
'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {chromium}=require('playwright');
const out=path.resolve(process.argv[2]||'/Users/taogege/.gemini/antigravity/brain/d1de9266-4676-4146-a015-3ccaee292c5a/scratch/p1_evidence');
fs.mkdirSync(out,{recursive:true});
const results={checks:[],screenshots:[],errors:[]};
function check(name,data,ok){
  results.checks.push({name,data,passed:!!ok});
  console.log(ok?'PASS':'FAIL',name,JSON.stringify(data));assert.ok(ok,name);
}
async function verify(){
  const {createRoomServer}=await import('../../server/room-server.js');
  const service=createRoomServer(),{port}=await service.listen(0,'127.0.0.1');
  let browser;
  try{
    const times=[{}, {forcedMeow:false},{forcedMeow:0},{meowEvery:0},{meowEvery:3},{meowEvery:888}]
      .map(opts=>service.summary(service.createRoom(opts).code).meowEvery);
    check('room server intervals',times,times.join()==='30,0,0,0,5,600');
    browser=await chromium.launch({channel:'chrome',headless:true,args:['--enable-unsafe-swiftshader']});
    results.chrome=browser.version();
    const p=await browser.newPage({viewport:{width:1440,height:900}});
    p.on('pageerror',e=>results.errors.push(e.message));
    p.on('console',m=>{if(m.type()==='error')results.errors.push(m.text());});
    await p.goto('http://127.0.0.1:'+port+'/?preserve=1&nolock=1&seed=73');
    await p.waitForFunction(()=>window.__ready);
    results.three=await p.evaluate(()=>{
      window.G=SG.game;G.paused=G.noRender=true;
      window.draw=(sec=.05)=>{G.noRender=false;try{G.step(sec);}finally{G.noRender=true;}};
      return THREE.REVISION;
    });
    async function shot(name){
      const file=path.join(out,name+'.png');
      await p.evaluate(()=>document.fonts.ready.then(()=>true));
      await p.waitForTimeout(380);
      const png=await p.screenshot({path:file,animations:'disabled'});
      results.screenshots.push(file);return png;
    }
    await p.click('[data-act=mm-create]');
    const host=await p.evaluate(()=>({
      modes:[...document.querySelectorAll('.host select[data-f=mode] option')].map(o=>o.value),
      inputs:[...document.querySelectorAll('.host [data-f=meowEvery]')].map(o=>[o.min,o.value,o.max]),
      summary:document.querySelector('.summary').textContent
    }));
    check('host',host,host.modes.length===5&&host.inputs.length===1&&host.inputs[0].join()==='0,30,600'&&host.summary.includes('挑釁 30s'));
    await shot('01_host_ui');
    const interval=p.locator('#taunt-seconds');
    for(const t of [0,2,601,30]){
      await interval.fill(String(t));await interval.blur();
      const v=await p.evaluate(()=>[G.settings.forcedMeow,G.settings.meowEvery]);
      check('input '+t,v,v[0]===(t>0)&&v[1]===(t?Math.max(5,Math.min(600,t)):0));
    }
    await p.selectOption('.host select[data-f=mode]','reverse');
    assert.equal(await p.locator('[data-f=seek]').inputValue(),'90');
    await p.selectOption('.host select[data-f=mode]','infection');
    await p.click('[data-act=hs-start]');
    await p.evaluate(()=>{G.step(.1);SG.ui2.openHost();});
    assert.equal(await interval.inputValue(),'30');
    await p.click('[data-act=hs-back]');
    const hit=await p.evaluate(()=>{
      G.start('cat');G.skip();G.step(.05);
      const cat=G.me,dir=new THREE.Vector3(0,0,-1);
      G.place('dog0',cat.x,0,cat.z+1.4,Math.PI);
      G.setPaintMode(true);G.paint.flat=true;
      SG.bus.emit('wheel',{open:true});SG.bus.emit('danger',{v:1,aim:true});
      const fired=G.fire(G.ent('dog0'),cat.c.center(new THREE.Vector3()).addScaledVector(dir,-1.4),dir);
      const flight=!!cat.flight;draw(.95);
      return {fired,flight,team:G.me.team,mode:G.state.mode,phase:G.state.phase,oldOut:cat.out};
    });
    check('infection after hit and flight',hit,hit.flight&&hit.team==='dog'&&hit.oldOut&&hit.mode==='infection'&&hit.phase==='seek');
    const dogView=()=>p.evaluate(()=>{
      const {room,post,camera}=SG,vig=document.querySelector('.vig'),v=camera.position;
      return {team:G.me.team,fp:G.me.fp,fly:!!G.fly,flat:G.paint.flat,paint:G.paint.on,
        wheel:!!document.querySelector('.pw2:not(.hide)'),fade:G.ent('you').fade,ghost:!!G.ent('you').ghost,
        vignette:+getComputedStyle(vig).opacity,aim:vig.classList.contains('aim'),
        horror:post.final.uHorror.value,exposure:post.final.uExposure.value,uFade:post.final.uFade.value,
        lights:room.lights.map(l=>l.intensity),camera:v.toArray(),blocked:!!room.blocked(v.x,v.z,v.y-.09,.09,0,.18)};
    });
    const clear=d=>d.team==='dog'&&d.fp&&!d.fly&&!d.flat&&!d.paint&&!d.wheel&&!d.fade&&!d.ghost&&
      !d.vignette&&!d.aim&&!d.horror&&d.uFade===1&&d.exposure>.9&&d.lights[0]>=1&&d.lights[1]>=1&&!d.blocked;
    const image=await shot('02_infected_dog_view');
    const dog=await dogView();check('hunter view',dog,clear(dog));
    const luminance=await p.evaluate(async src=>{
      const img=new Image();img.src=src;await img.decode();
      const c=document.createElement('canvas');c.width=img.width;c.height=img.height;
      const ctx=c.getContext('2d');ctx.drawImage(img,0,0);
      const px=ctx.getImageData(0,0,c.width,c.height).data;
      let sum=0;for(let i=0;i<px.length;i+=4)sum+=.2126*px[i]+.7152*px[i+1]+.0722*px[i+2];
      return sum*4/px.length;
    },'data:image/png;base64,'+image.toString('base64'));
    check('screenshot mean luminance > 55/255',luminance,luminance>55);
    await p.evaluate(()=>{G.start('cat');draw(.25);});
    await p.keyboard.press('f');
    const chips=await p.evaluate(()=>{draw();return [...document.querySelectorAll('.sug button:not(.hide)')].map(c=>c.rgb);});
    check('default nearby colours',chips,await p.isVisible('.sug-title')&&chips.length>=4&&chips.length<=6&&
      chips.every((c,i)=>chips.slice(0,i).every(b=>Math.hypot(...c.map((v,j)=>v-b[j]))>=24))&&await p.evaluate(()=>!G.settings.paintAids));
    await p.locator('.sug button').first().click();
    assert.deepEqual(await p.evaluate(()=>G.paint.rgb),chips[0]);
    assert.equal(await p.locator('.swatches .pop').first().getAttribute('data-rgb'),chips[0].join());
    await p.mouse.move(961,398);await p.keyboard.down('Space');await p.evaluate(()=>draw());
    await p.mouse.click(961,398);await p.evaluate(()=>draw());
    await shot('03_paint_nearby_and_loupe');
    const loupe=await p.evaluate(()=>{
      const cv=document.querySelector('.loupe canvas'),rgb=Array.from(cv.getContext('2d').getImageData(66,66,1,1).data).slice(0,3);
      const {post,camera,scene}=SG,px=post.renderAlbedo(scene,camera,post.width,post.height);
      const i=4*((post.height-1-G.mouse.y)*post.width+G.mouse.x);
      return {rgb,fullFrame:Array.from(px.slice(i,i+3)),hex:cv.nextSibling.textContent};
    });
    await p.keyboard.up('Space');
    loupe.paint=await p.evaluate(()=>G.paint.rgb);
    check('full-frame / loupe / HEX / picked',loupe,loupe.rgb.join()===loupe.paint.join()&&
      loupe.fullFrame.join()===loupe.rgb.join()&&loupe.hex==='#'+Buffer.from(loupe.rgb).toString('hex').toUpperCase());
    const pigment=await p.evaluate(()=>{
      const c=G.me.c;
      G.fillAll();G.fx.finishFill(c);draw(.15);
      const v=c.center(new THREE.Vector3()).project(SG.camera);
      const x=Math.floor((v.x+1)*G.vw/2),y=Math.floor((1-v.y)*G.vh/2);
      return Array.from(G.loupeAt(x,y).slice(240,243));
    });
    check('painted cat albedo',pigment,pigment.join()===loupe.paint.join());
    await p.keyboard.press('f');
    await exercise(p,shot,dogView,clear);
    check('browser errors',results.errors,!results.errors.length&&await p.evaluate(()=>!G.errors));
  }finally{await browser?.close();await service.close();}
}
verify().then(()=>results.passed=true).catch(e=>{
  results.passed=false;results.failure=e.stack;console.error(e,results.errors);process.exitCode=1;
}).finally(()=>fs.writeFileSync(path.join(out,'results.json'),JSON.stringify(results,null,2)+'\n'));

async function exercise(p,shot,dogView,clear){
  // Known sRGB sources on a plane in front of the camera. Shift and scale
  // the CSS box independently of the framebuffer, then restore it.
  const pigments=await p.evaluate(()=>{
    const {post,camera,room}=SG,canvas=post.renderer.domElement,style=canvas.style.cssText;
    Object.assign(canvas.style,{left:'132px',top:'72px',width:'900px',height:'645px'});
    const rect=canvas.getBoundingClientRect(),x=rect.left+rect.width/2,y=rect.top+rect.height/2;
    const geo=new THREE.PlaneGeometry(.06,.06),m=new THREE.Mesh(geo);
    m.position.set(0,0,-.14).applyMatrix4(camera.matrixWorld);m.quaternion.copy(camera.quaternion);
    room.dyn.add(m);m.updateMatrixWorld(true);
    const read=()=>{
      const v=G.pickAt(x,y);
      m.material.dispose();return v;
    };
    m.material=SG.matteMaterial({color:0x07129e});const plain=read();
    const tex=new THREE.DataTexture(new Uint8Array([34,67,128,255]),1,1);
    tex.colorSpace=THREE.SRGBColorSpace;tex.needsUpdate=true;
    m.material=SG.matteMaterial({map:tex});const texture=read();
    const tint=new THREE.Color(0xdf4067).toArray();
    geo.setAttribute('color',new THREE.Float32BufferAttribute(Array(4).fill(tint).flat(),3));
    m.material=SG.matteMaterial({vertexColors:true});const vertex=read();
    m.removeFromParent();geo.dispose();tex.dispose();canvas.style.cssText=style;
    return {plain,texture,vertex,offset:[rect.left,rect.top],size:[rect.width,rect.height]};
  });
  check('offset canvas and material sRGB',pigments,pigments.plain.join()==='7,18,158'&&
    pigments.texture.join()==='34,67,128'&&pigments.vertex.join()==='223,64,103'&&pigments.offset[0]>0);
  const reset=()=>p.evaluate(()=>{
    G.stopInput();G.place(G.me.id,-.125,0,5.875,0);G.cam.yaw=Math.PI;
    Object.assign(G.me,{velx:0,velz:0,speed:0,stamina:1,exhausted:false,air:false});
  });
  const tick=()=>p.evaluate(()=>{G.step(.25);const m=G.info().me;return [m.sprint,m.speed,m.stamina];});
  const run=async key=>{await p.keyboard.press(key);await p.keyboard.down(key);return tick();};
  for(const role of ['cat','dog']){
    if(role==='dog')await p.evaluate(()=>{G.start('dog');G.skip();G.step(.1);});
    await reset();await p.keyboard.down('Shift');await p.keyboard.down('w');
    const walk=await tick();await p.keyboard.up('w');await p.keyboard.up('Shift');
    await reset();const fast=await run('w');
    await p.keyboard.up('w');const released=await p.evaluate(()=>G.info().me.sprint);
    await reset();const arrow=await run('ArrowUp');
    await p.keyboard.down('c');const crouch=await tick();await p.keyboard.up('c');await p.keyboard.up('ArrowUp');
    const speeds=role==='cat'?[2.4,5]:[2.6,5.4];
    check(role+' Shift+W, double W, release, double Up, crouch',{walk,fast,released,arrow,crouch},
      !walk[0]&&Math.abs(walk[1]-speeds[0])<.12&&fast[0]&&Math.abs(fast[1]-speeds[1])<.12&&
      !released&&arrow[0]&&!crouch[0]&&(role!=='cat'||fast[2]<1));
    if(role==='cat'){
      await reset();await run('w');
      const exhausted=await p.evaluate(()=>{G.me.stamina=.01;G.step(.12);return G.me.exhausted&&!G.info().me.sprint;});
      await p.keyboard.up('w');await reset();await run('w');await p.keyboard.press('f');
      const paint=await p.evaluate(()=>G.paint.on&&!G.info().me.sprint);
      await p.keyboard.up('w');await p.keyboard.press('f');
      await reset();await run('w');
      const blur=await p.evaluate(()=>{window.dispatchEvent(new Event('blur'));return !G.info().me.sprint;});
      await p.keyboard.up('w');await reset();await p.keyboard.press('w');await p.waitForTimeout(350);
      await p.keyboard.down('w');const late=await tick();await p.keyboard.up('w');
      check('sprint cancellation',{exhausted,paint,blur,late},exhausted&&paint&&blur&&!late[0]);
    }
    const pressure=await p.evaluate(role=>{
      G.stopInput();const e=G.me;
      G.place(e.id,3.15,0,-2.13,Math.PI/2);
      Object.assign(e,{velx:0,velz:0,speed:0,air:false});G.keys.w=true;
      let gap=Infinity,blocked=0;
      for(let i=0;i<90;i++){
        const yaw=Math.PI/2+.52*Math.sin(i*.41);
        if(role==='dog')e.yaw=yaw;else G.cam.yaw=yaw-Math.PI;
        G.step(1/30,30);
        const v=SG.camera.position;
        if(role==='dog'&&SG.room.blocked(v.x,v.z,v.y-.09,.09,0,.18))blocked++;
        gap=Math.min(gap,3.9-e.x);
      }
      G.stopInput();
      return {role,gap,radius:e.rad,blocked,z:e.z};
    },role);
    check(role+' diagonal wall pressure over 90 ticks',pressure,
      Math.abs(pressure.gap-pressure.radius)<.001&&pressure.blocked===0);
  }
  const wall=await p.evaluate(()=>{
    G.start('cat');const e=G.me;
    const box=SG.room.platforms.find(b=>b.kind==='prop'&&b.z1===3.525);
    G.place('you',1,1.85,3,Math.PI);
    let stood=false,slid=false;
    for(let i=0;i<90;i++){
      G.step(1/60);slid||=!!e.slide;
      if(!e.air&&Math.abs(e.y-box.y1)<.03)stood=true;
    }
    const floor=e.y;
    G.place('you',1,0,4,Math.PI);G.step(.05);
    const attached=G.tryAttach(e,0,-1,[[2,-1]]);
    G.keys.w=true;G.step(1);
    const climbY=e.y,cling=!!e.cling;
    G.release(e);G.stopInput();G.step(.7);
    G.place('you',1,0,5.1,Math.PI);G.cam.yaw=0;G.keys.w=true;G.step(.85);
    const gaps=[],radii=[],embeds=[];
    for(const pose of ['stand','prone','tuck','stand']){
      G.setPose(pose);G.step(.48);gaps.push(e.z-box.z1);radii.push(e.rad);embeds.push(G.embedRatio(e));
    }
    G.cam.yaw=-.63;G.cam.pitch=.34;G.cam.boom=null;G.stopInput();draw(.4);
    return {floor,stood,slid,attached,climbY,cling,top:box.y1,noTop:box.noTop,
      sealedGap:box.z0-2.1,gaps,radii,embeds};
  });
  check('wall / low poses / slide / climb',wall,wall.floor===0&&!wall.stood&&wall.slid&&wall.attached&&wall.cling&&
    wall.climbY<wall.top&&wall.noTop&&wall.sealedGap===0&&Math.min(...wall.gaps)>=.319&&
    Math.min(...wall.radii)>=.32&&Math.max(...wall.embeds)<.04);
  await shot('04_wall_collision_check');
  const maps=await p.evaluate(()=>{
    const list=[];
    for(const id of SG.maps){
      G.settings.map=id;G.start('cat');G.step(.1);
      const L=SG.room.plan,nav=SG.roundNav(L,SG.room.props,SG.RULES.dog.bodyRad+.035);
      const colors=L.route.map(([x,z,y])=>{G.place('you',x,y,z);return G.suggest().length;});
      const walls=L.blocks.filter(b=>b.byWall&&!b.walkableTop);
      const stair=SG.room.stairs[9];
      G.place('you',(stair.x0+stair.x1)/2,0,stair.z1+.6,Math.PI);
      G.cam.yaw=0;G.keys.w=true;G.step(2.2,30);
      const up=G.me.y;G.keys={s:true};G.step(2.7,30);G.stopInput();
      list.push({id,up,down:G.me.y,byWall:walls.length,forbidden:walls.filter(b=>b.noTop).length,
        minColors:Math.min(...colors),maxColors:Math.max(...colors),
        paths:L.tour.filter((c,i)=>SG.path(nav,c,L.tour[(i+1)%L.tour.length])).length,total:L.tour.length});
    }
    return list;
  });
  check('three-map patrol / noTop / colours',maps,maps.every(m=>m.up>=2.19&&m.down===0&&m.byWall&&m.byWall===m.forbidden&&m.paths===m.total&&m.minColors>=4&&m.maxColors<=6));
  const coverage=await p.evaluate(()=>{
    const rows=[];
    for(const id of SG.maps){
      G.settings.map=id;G.start('cat');G.step(.1);
      const n=SG.roundNav(SG.room.plan,SG.room.props,SG.RULES.dog.bodyRad+.035);
      const counts={};
      for(let c=0;c<n.ok.length;c++)if(n.ok[c]){
        const [x,z,y]=n.point(c);
        G.place('you',x,y,z,c%37);
        const k=G.suggest().length;
        counts[k]=(counts[k]||0)+1;
      }
      rows.push({id,counts});
    }
    return rows;
  });
  check('nearby colours across round navigation cells',coverage,coverage.every(r=>
    Object.keys(r.counts).length&&Object.keys(r.counts).every(k=>k>=4&&k<=6)));
  await p.evaluate(()=>{G.settings.mode='double';G.start('cat');G.skip();draw(.2);});
  let view=await dogView();check('solo double',view,clear(view));
  await p.evaluate(async()=>{G.toTitle();await SG.net.create({mode:'double',map:'market',bots:true,maxPlayers:3});});
  await p.waitForFunction(()=>G.net?.initialized&&G.state.phase==='lobby');
  await p.evaluate(()=>SG.net.send({type:'start'}));
  await p.waitForFunction(()=>G.state.phase==='prep');
  await p.evaluate(()=>{G.paint.flat=true;SG.bus.emit('wheel',{open:true});G.skip();});
  await p.waitForFunction(()=>G.me?.id==='you#h'&&G.state.phase==='seek');
  await p.evaluate(()=>draw(.15));
  view=await dogView();check('loopback room double',view,clear(view));
  await networkInfection(p);
  view=await dogView();check('loopback room infection',view,clear(view));
}

// A second client volunteers at the pad and walks the live round's path.
// The server decides the hit and assigns the new body to the Chrome player.
async function networkInfection(p){
  await p.evaluate(async()=>{
    G.toTitle();await SG.net.create({mode:'infection',map:'house',bots:true,maxPlayers:3});
  });
  await p.waitForFunction(()=>G.net?.initialized&&G.state.phase==='lobby');
  await p.evaluate(async()=>{
    const ws=window.peer=new WebSocket(SG.net.origin);
    window.sendPeer=m=>ws.send(JSON.stringify(m));window.rejections=0;
    ws.onopen=()=>sendPeer({type:'join',code:G.net.code});
    ws.onmessage=e=>{
      const m=JSON.parse(e.data);
      if(m.type==='state')window.snapshot=m;
      if(m.type==='correct')rejections++;
      if(m.type==='seal')sendPeer({type:'sealed'});
    };
  });
  await p.waitForFunction(()=>window.snapshot?.st.phase==='lobby');
  await p.evaluate(()=>{
    const [x,z,y]=SG.room.plan.pad;
    sendPeer({type:'move',phase:'lobby',v:{x,y,z,yaw:0}});
  });
  await p.waitForFunction(()=>snapshot.actors.some(a=>a.id===snapshot.me&&a.mat));
  await p.evaluate(()=>SG.net.send({type:'start'}));
  await p.waitForFunction(()=>snapshot.st.phase==='prep'&&G.state.phase==='prep');
  await p.evaluate(()=>{G.skip();sendPeer({type:'vote',phase:'prep'});});
  await p.waitForFunction(()=>snapshot.st.phase==='seek'&&G.state.phase==='seek');
  const route=await p.evaluate(()=>{
    const L=SG.room.plan,N=SG.roundNav(L,SG.room.props,SG.RULES.dog.bodyRad+.035);
    const goal=Math.floor((G.me.x-N.x0)/N.cs)+Math.floor((G.me.z-N.z0)/N.cs)*N.nx;
    const path=SG.path(N,L.tour[0],goal);
    const dog=snapshot.actors.find(a=>a.id===snapshot.me).v;
    window.movePeer=(x,z,y,yaw=0,pitch=0)=>sendPeer({type:'move',phase:'seek',v:{x,z,y,yaw,pitch,eye:1.16,height:1}});
    movePeer(-10.625,-3.875,0); // crosses a thin interior partition
    return {length:path.length,start:[dog.x,dog.z],cat:G.me.team};
  });
  await p.waitForFunction(()=>rejections===1,null,{timeout:3000});
  check('room rejects thin wall crossing',route,route.length>5&&route.cat==='cat');
  await p.evaluate(()=>{
    const L=SG.room.plan,N=SG.roundNav(L,SG.room.props,SG.RULES.dog.bodyRad+.035);
    const goal=Math.floor((G.me.x-N.x0)/N.cs)+Math.floor((G.me.z-N.z0)/N.cs)*N.nx;
    const path=SG.path(N,L.tour[0],goal);
    movePeer(...L.pad);
    for(const q of path.slice(0,-4))movePeer(...q);
    const [x,z,y]=path.at(-5);
    const v=new THREE.Vector3(G.me.x-x,G.me.y+G.me.h*.5-y-1.16,G.me.z-z).normalize();
    G.setPaintMode(true);G.paint.flat=true;
    movePeer(x,z,y,Math.atan2(v.x,v.z),Math.asin(v.y));
    sendPeer({type:'shoot',dir:v.toArray()});
  });
  await p.waitForFunction(()=>G.me?.id==='you#h'||rejections>1,null,{timeout:5000});
  check('server validated path',await p.evaluate(()=>rejections),await p.evaluate(()=>rejections===1));
  await p.evaluate(()=>draw(.2));
}
