#!/usr/bin/env node
// Run after desktop/copy-web.js. Requires Playwright, Chrome and Electron 33.2.0.
'use strict';
const fs=require('node:fs'), path=require('node:path'), os=require('node:os');
const assert=require('node:assert/strict'), {pathToFileURL}=require('node:url');
const {chromium,_electron}=require('playwright');
const web=path.resolve(__dirname,'..'), desktop=path.resolve(web,'../desktop');
const out=path.resolve(process.argv[2]||'/Users/taogege/.gemini/antigravity/brain/95af60e7-1c06-42ad-8d35-1e93fb3b9442/scratch/evidence/camo_fix');
const shots=['01-living-wall-blend','02-nursery-pink-wall-no-leak','03-wood-floor-prone-camo',
  '04-backrooms-twotone-invisible','05-museum-matte-vs-gloss','06-electron-camo-verified'];
const errors=[];
function check(label,data,ok=true){
  console.log(ok?'PASS':'FAIL',label,JSON.stringify(data));
  assert.ok(ok,label);
}
function monitor(p){
  p.on('pageerror',e=>{errors.push(e.stack);console.error(e);});
  p.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.error(m.text());}});
}
function syncCheck(){
  const app=path.join(desktop,'app');
  const files=fs.readdirSync(web,{recursive:true}).filter(f=>/^(index\.html$|(src|css|data|vendor|fonts)\/)/.test(f)&&/\.(js|css|html|txt|otf|json)$/.test(f));
  for(const f of files)assert.ok(fs.readFileSync(path.join(web,f)).equals(fs.readFileSync(path.join(app,f))),f);
  check('desktop runtime byte equality',files.length);
}
async function shot(p,n,ui=false){
  const data=ui ? await p.screenshot({scale:'css'}) :
    Buffer.from(await p.evaluate(()=>SG.post.renderer.domElement.toDataURL().split(',')[1]),'base64');
  const w=data.readUInt32BE(16),h=data.readUInt32BE(20);
  check(shots[n-1],[w,h],w>=1280&&h>=720);
  fs.writeFileSync(path.join(out,shots[n-1]+'.png'),data);
}
// x,y,z, inward-facing yaw, real wall coordinate, material sample (world metres)
const cases={
  living:{at:[4.1,0,-3.67,-90],wall:4.4,pick:[4.4,.71,-4.23],tone:[246,195,139],limit:8},
  wood:{at:[0,0,-4.2,0],pick:[-.54,0,-4.22],tone:[214,154,99],limit:9},
  pink:{at:[4.9,0,-4.27,90],wall:4.6,pick:[4.6,.74,-4.55],tone:[255,184,201],limit:9},
  blue:{at:[-4.9,0,8,-90],wall:-4.6,pick:[-4.6,.74,7.45],tone:[162,207,231],limit:9},
  maze:{at:[-.55,0,4.38,0],wall:4.08,pick:[-.01,.78,4.08],tone:[255,228,160],limit:8,map:'backrooms'},
  museum:{at:[-1.49,.52,-1.45,0],pick:[-1.87,.52,-1.03],tone:[255,244,216],limit:8,map:'museum'}
};
function setup(){
  if(window.__error)throw Error(window.__error);
  const g=window.g=SG.game, cam=SG.camera;
  g.paused=g.noRender=true;
  const V=(...v)=>new THREE.Vector3(...v);
  const screen=window.screenAt=v=>{
    const q=V(...v).project(cam);
    return [Math.floor((1+q.x)*g.vw/2),Math.floor((1-q.y)*g.vh/2)];
  };
  window.draw=(t=0)=>{g.noRender=false;g.step(t);g.noRender=true;};
  window.view=(eye,target,fov=43)=>{
    cam.position.set(...eye);cam.lookAt(...target);cam.fov=fov;
    cam.updateProjectionMatrix();cam.updateMatrixWorld(true);draw();
  };
  window.loadCase=({name,config})=>{
    const {at,map}=config;
    const [x,y,z,d]=at,a=d*Math.PI/180;
    if(g.paint.on)g.setPaintMode(false);
    g.settings.map=map||'home';g.start('cat','mochi');
    g.place('you',x,y,z,a);
    Object.assign(g.cam,{yaw:a,pitch:.18,dist:2.85,boom:null,kk:null});
    if(name==='wood')g.setPose('prone');
    draw(.7);
    if(Math.hypot(g.me.x-x,g.me.y-y,g.me.z-z)>.03)throw Error('placement '+JSON.stringify(g.me.c.root.position));
    window.subject={name,x,y,z,a,wall:config.wall};
    if(!g.opts.shadows||!g.opts.post||g.paint.flat||!SG.room.sunLight.castShadow||
       SG.post.final.uAO.value<.28||SG.post.final.uBloom.value<=0)throw Error('lighting disabled');
    return [name,cam.position.toArray(),g.me.c.pose];
  };
  window.boomTest=()=>{
    const {x,y,z,a,wall}=subject, states=[];
    const plane=p=>((a===0?p.z:p.x)-wall)*(a===0?1:Math.sign(a));
    for(const angle of [180,150,115,85,45,0]){
      g.cam.yaw=a+angle*Math.PI/180;
      for(let i=0;i<12;i++){
        g.step(1/60);
        const p=cam.position;
        if(SG.room.segWalls(x,y+.54,z,p.x,p.y,p.z,false,.029)<1||plane(p)<.03)throw Error('wall crossing '+JSON.stringify(p));
      }
      states.push(+plane(cam.position).toFixed(3));
    }
    draw(1);
    return {gap:plane(g.me.c.root.position),cameraGaps:states};
  };
  const gl=SG.post.renderer.getContext();
  function pixels(){
    const w=gl.drawingBufferWidth,h=gl.drawingBufferHeight, bytes=new Uint8Array(4*w*h);
    if(gl.getParameter(gl.FRAMEBUFFER_BINDING)!==null)throw Error('not main framebuffer');
    gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,bytes);
    if(gl.getError()!==gl.NO_ERROR)throw Error('readPixels failed');
    return (x,y)=>{
      const offset=4*((h-1-y)*w+x);
      return Array.from(bytes.subarray(offset,offset+3));
    };
  }
  window.pixelAt=([x,y])=>pixels()(Math.floor(x*SG.post.width/g.vw),Math.floor(y*SG.post.height/g.vh));
  const delta=(a,b)=>a.reduce((v,c,i)=>v+Math.abs(c-b[i]),0)/3;
  const avg=s=>[0,1,2].map(i=>s.reduce((v,c)=>v+c[i],0)/s.length);
  const rounded=s=>s.map(v=>+v.toFixed(2));
  function rayAt(x,y){
    const r=new THREE.Raycaster();
    r.setFromCamera({x:(x+.5)*2/SG.post.width-1,y:1-(y+.5)*2/SG.post.height},cam);
    return r;
  }
  const project=v=>{
    const q=V(...v).project(cam);
    return [Math.floor((1+q.x)*SG.post.width/2),Math.floor((1-q.y)*SG.post.height/2)];
  };
  window.noiseTest=world=>{
    // Independent reference from an unmodified 11x11 neighbourhood.
    const [x,y]=screen(world), small=cam.clone(),px=new Uint8Array(11*11*4);
    small.setViewOffset(SG.post.width,SG.post.height,x-5,y-5,11,11);
    SG.post.renderAlbedo(SG.scene,small,11,11,px);
    const raw=Array.from(px.slice(240,243)),median=[];
    for(let ch=0;ch<3;ch++){
      const v=[];
      for(let j=3;j<=7;j++)for(let i=3;i<=7;i++)v.push(px[4*(11*j+i)+ch]);
      median.push(v.sort((a,b)=>a-b)[12]);
    }
    return {raw,median};
  };
  window.clipTest=()=>{
    const keep=cam.clone();
    try{
      // Look down through the real coffee table. Its top must be skipped
      // once the near plane is between the tabletop and the rug.
      view([-1.48,1.05,-8.2],[-1.48,0,-8.19],52);
      const at=()=>g.pickAt(g.vw/2,g.vh/2,true);
      const table=at();
      cam.near=.62;cam.updateProjectionMatrix();draw();
      const rug=at();
      const [x,y]=[SG.post.width/2,SG.post.height/2];
      const r=rayAt(x,y);r.near=.62;
      const h=r.intersectObject(SG.room.batched,true)[0];
      if(h.point.y>.03||!h.object.material.map)throw Error('clipped fixture missed rug');
      return {table,rug,depth:h.distance};
    }finally{cam.copy(keep);cam.updateMatrixWorld(true);draw();}
  };
  window.line=()=>{
    const {x,z}=subject, [cx,cy]=project([x,.51,z]), read=pixels(), strip=[];
    for(let i=-40;i<40;i++){
      if(!g.me.c.raycast(rayAt(cx,cy+i)))throw Error('strip missed body');
      strip.push(read(cx,cy+i));
    }
    const slopes=strip.slice(1).map((c,i)=>delta(c,strip[i]));
    // Largest sinusoidal amplitude after removing the mean, periods 2..40 px.
    let peak=0;
    for(const k of [0,1,2]){
      const mean=avg(strip)[k];
      for(let f=2;f<=40;f++){
        let u=0,v=0;
        strip.forEach((c,i)=>{const a=2*Math.PI*i*f/80;u+=(c[k]-mean)*Math.cos(a);v+=(c[k]-mean)*Math.sin(a);});
        peak=Math.max(peak,Math.hypot(u,v)/40);
      }
    }
    const wet=g.me.c._fx.wet, levels=new Set(), dates=new Set();
    for(let i=0;i<wet.length;i+=4)if(wet[i+2]){levels.add(wet[i+1]);dates.add(wet[i]);}
    return {n:strip.length,mean:rounded(avg(strip)),maxSlope:Math.max(...slopes),peak:+peak.toFixed(3),levels:[...levels],dates:[...dates],strip};
  };
  // Offscreen ID pass solely for visibility. Read the lit frame BEFORE this
  // pass. The mask never contributes any RGB samples to the measurement.
  function visibleMask(skin){
    const R=SG.post.renderer,w=SG.post.width,h=SG.post.height;
    const rt=new THREE.WebGLRenderTarget(w,h), saved=[],bg=SG.scene.background;
    const white=new THREE.MeshBasicMaterial(), black=new THREE.MeshBasicMaterial({color:0});
    const mask=new Uint8Array(w*h*4);
    try{
      SG.scene.background=new THREE.Color(0);
      SG.scene.traverseVisible(o=>{
        if(!o.isMesh)return;
        saved.push([o,o.material]);
        o.material=o===skin?white:black;
      });
      R.setRenderTarget(rt);R.render(SG.scene,cam);
      R.readRenderTargetPixels(rt,0,0,w,h,mask);
    }finally{
      R.setRenderTarget(null);SG.scene.background=bg;
      for(const [o,m] of saved)o.material=m;
      rt.dispose();white.dispose();black.dispose();
    }
    return (x,y)=>mask[((h-1-y)*w+x)*4]>250;
  }
  // Project the top of the rail back onto the posed skin from the
  // front. This is a fixed paint boundary, unchanged for all three views.
  window.railHeight=z=>1.16-(1.16-.56)*(6.68-z)/(6.68-4.08);
  window.measure=({angle,band})=>{
    const {name,x,y,z,a,wall}=subject, floor=name==='wood', stand=name==='museum';
    const theta=a+angle*Math.PI/180, distance=floor?1.48:name==='pink'?1.32:1.84;
    const eye=[x+distance*Math.sin(theta),SG.RULES.dog.eyeHeight.shiba,z+distance*Math.cos(theta)];
    const focus=[x,y+(floor?.07:stand?.34:.49),z];
    view(eye,focus,g.opts.fov);
    const read=pixels(),body=[],bg=[],c=g.me.c,visible=visibleMask(c.skin);
    // Grid on the visible skinned body. Exclude the split itself and the
    // skirting, then sample patches on the same physical plane on both sides.
    const [cx,cy]=project(focus);
    const stride=Math.max(2,Math.floor(SG.post.height/260));
    const radius=Math.floor(SG.post.height*.24);
    for(let j=cy-radius;j<=cy+radius;j+=stride)for(let i=cx-radius;i<=cx+radius;i+=stride){
      if(!visible(i,j)||!visible(i-2,j-2)||!visible(i+2,j+2))continue;
      const h=c.raycast(rayAt(i,j));
      if(!h || (band==='upper'&&h.point.y<railHeight(h.point.z)+.025) || (band==='lower'&&h.point.y>railHeight(h.point.z)-.025))continue;
      body.push(read(i,j));
    }
    for(const side of [-1,1]){
      const across=side*(stand?.39:.49);
      const heights=floor?[-.22,0,.22]:stand?[.17,.27,.36]:band==='lower'?[.2,.32,.43]:band==='upper'?[.66,.78,.88]:[.22,.44,.66,.84];
      for(const t of heights){
        const spot=floor?[x+across,0,z+t]:stand?[x+across,t,z+.54]:
          a===0?[x+across,t,wall]:[wall,t,z+across];
        const [i,j]=project(spot),r=rayAt(i,j),h=r.intersectObjects([SG.room.batched,SG.room.dyn,c.skin],true)[0];
        if(!h||h.object===c.skin||h.point.distanceTo(V(...spot))>.06)continue;
        for(let u=-4;u<=4;u++)for(let v=-4;v<=4;v++)bg.push(read(i+u,j+v));
      }
    }
    if(body.length<80||bg.length<162)throw Error('insufficient visible pixels '+[name,angle,band,body.length,bg.length]);
    const A=avg(body),B=avg(bg);
    return {angle,band,body:rounded(A),background:rounded(B),n:[body.length,bg.length],
      delta:delta(A,B),mae:body.reduce((s,c)=>s+delta(c,B),0)/body.length};
  };
}
async function pick(p,world,exact=false){
  const xy=await p.evaluate(v=>screenAt(v),world);
  await p.mouse.move(...xy);
  if(exact)await p.keyboard.down('Shift');
  await p.keyboard.down('Space');
  const sample=await p.evaluate(xy=>{
    draw(1/60);
    const l=document.querySelector('.loupe');
    if(!l.offsetWidth||g.mouse.x!==xy[0]||g.mouse.y!==xy[1])throw Error('loupe/cursor '+JSON.stringify([xy,g.mouse.x,g.mouse.y]));
    return {hex:l.lastChild.textContent,screen:pixelAt(xy)};
  },xy);
  await p.keyboard.up('Space');
  if(exact)await p.keyboard.up('Shift');
  const hit=await p.evaluate(()=>({rgb:g.paint.rgb,rough:g.paint.rough,metal:g.paint.metal}));
  assert.equal(sample.hex,'#'+Buffer.from(hit.rgb).toString('hex').toUpperCase());
  if(exact)assert.deepEqual(hit.rgb,sample.screen);
  check(exact?'Shift+Space final pixel':'Space + loupe',{xy,...sample,...hit});
  return hit;
}
async function runCase(p,name,electron=false){
  const config=cases[name], ev=(f,a)=>p.evaluate(f,a);
  check('location',await ev(load=>loadCase(load),{name,config}));
  const before=await ev(()=>SG.camera.position.toArray());
  await p.keyboard.press('f');
  const after=await ev(()=>{if(!g.paint.on)throw Error('F');draw(.05);return SG.camera.position.toArray();});
  assert.deepEqual(after,before);
  if(['pink','blue','maze'].includes(name)){
    const state=await ev(()=>boomTest());
    check(name+' partition',state,state.gap>0&&state.gap<.9&&state.cameraGaps[0]<state.gap);
  }
  if(name==='living'){
    const clipped=await ev(()=>clipTest());
    check('near plane skips coffee table',clipped,String(clipped.table)!==String(clipped.rug));
    await pick(p,config.pick,true);
  }
  if(name==='museum'){
    await ev(()=>view([-1.65,1.48,1.9],[-2.15,.95,-1.45],43));
    const gloss=await pick(p,[-2.98,.87,-1.15]);
    check('vinyl',gloss,gloss.rough<.3&&gloss.rgb[0]>180);
    await ev(()=>{
      const e=g.ents.find(e=>e.bot&&e.team==='cat');
      g.place(e.id,1.49,.52,-1.45,0);e.c.setPose('akimbo');e.c.settle();
      e.c.fill(g.paint.rgb,g.paint.rough,g.paint.metal);
      window.glossCat=e;
      draw(.05);
    });
  }
  const hit=await pick(p,config.pick);
  if(name==='wood'||name==='pink'){
    const ref=await ev(v=>noiseTest(v),config.pick);
    check(name+' 5x5 median',ref,String(hit.rgb)===String(ref.median));
  }
  check(name+' material family',hit,hit.rough>=.45&&hit.rgb.every((c,i)=>Math.abs(c-config.tone[i])<=24));
  if(name==='maze'){
    const lower=await pick(p,[-.01,.31,4.08]);
    check('brown wainscot',lower,lower.rgb[0]>lower.rgb[1]&&lower.rgb[1]>lower.rgb[2]&&lower.rgb[0]<160);
    await ev(()=>{window.lower=g.paint.rgb.slice();});
    await pick(p,config.pick);
  }
  await ev(()=>g.fillAll());
  if(name==='living'){
    await ev(()=>draw(.2));
    await shot(p,1);
    const wet=await ev(()=>{draw(.3);return line();});
    const dry=await ev(()=>{draw(2);return line();});
    const diff=wet.strip.reduce((s,c,i)=>s+c.reduce((v,x,k)=>v+Math.abs(x-dry.strip[i][k]),0),0)/240;
    delete wet.strip;delete dry.strip;
    check('80px wet .50s / dry 2.50s',{wet,dry,diff},diff<=4&&wet.levels.length===1&&wet.dates.length===1&&
      [wet,dry].every(m=>m.n===80&&m.maxSlope<=4&&m.peak<1.5));
    const self=await pick(p,[4.1,.52,-3.67]);
    check('re-pick painted skin',self,String(self.rgb)===String(hit.rgb)&&Math.abs(self.rough-hit.rough)<.005);
  }else await ev(()=>draw(2.5));
  if(name==='maze')await ev(()=>{
    if (!g.tryAttach(g.me,0,-1))throw Error('wall attachment');
    g.setPose('wallSplat');draw(1);
    subject.z=g.me.c.root.position.z;
    if(!g.me.cling)throw Error('wall released');
    // Apply the two actual swatches to the current pose with the game's
    // world-space texel painter, like matchBands, without modifying the wall.
    // Align the split to the .56 m rail as seen from the front at dog eye height.
    g.me.c.eachTexel((x,y,z)=>y<railHeight(z)?lower:null);
    draw();
  });
  if(name==='pink'&&!electron){
    await ev(()=>draw(.05));await p.waitForTimeout(2600);await shot(p,2,true);
  }
  if(await ev(()=>g.paint.on))await p.keyboard.press('f');
  await ev(()=>draw(.75));
  if(name==='wood'){
    await ev(()=>view([1.04,1.29,-3.05],[0,.08,-4.2],40));await shot(p,3);
  }
  if(name==='maze'){
    await ev(()=>view([-.42,1.16,6.68],[-.55,.59,4.35],39));await shot(p,4);
  }
  if(name==='museum'){
    await ev(()=>{
      g.place(glossCat.id,1.49,.52,-1.45,0);glossCat.c.root.visible=true;
      view([.03,1.28,2.61],[0,1.39,-1.45],49);
    });
    await shot(p,5);
  }
  if(electron){
    await ev(()=>view([-7.06,1.16,7.67],[-4.88,.53,8],46));
    await p.waitForTimeout(2600);await shot(p,6,true);
  }
  for(const band of name==='maze'?['upper','lower']:['full'])for(const angle of [-35,0,35]){
    const result=await ev(args=>measure(args),{angle,band});
    const limit=angle?9:config.limit;
    check(name+' ΔRGB <= '+limit,result,result.delta<=limit&&result.mae<=limit);
  }
  assert.equal(await ev(()=>g.errors||0),0);
}
async function ready(p){
  await p.waitForFunction(()=>window.__ready||window.__error);
  await p.evaluate(setup);
}
async function run(){
  fs.mkdirSync(out,{recursive:true});
  syncCheck();
  const browser=await chromium.launch(process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:'chrome'});
  try{
    const p=await browser.newPage({viewport:{width:1440,height:810}});
    monitor(p);
    await p.goto(pathToFileURL(path.join(web,'index.html')).href+'?seed=7&nolock=1');
    await ready(p);
    const build=await p.evaluate(()=>[THREE.REVISION,g.paint.rough,SG.post.final.uAO.value]);
    check('Chrome '+browser.version(),build,build[1]===.73&&build[2]>=.28&&build[2]<=.35);
    for(const name of Object.keys(cases))await runCase(p,name);
  }finally{await browser.close();}
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'cats-camo-'));
  const executablePath=process.env.ELECTRON_PATH||require(path.join(desktop,'node_modules/electron'));
  const app=await _electron.launch({executablePath,args:['--user-data-dir='+profile,desktop]});
  try{
    const p=await app.firstWindow();monitor(p);
    await app.evaluate(({BrowserWindow})=>BrowserWindow.getAllWindows()[0].setContentSize(1440,810));
    await ready(p);
    const version=await app.evaluate(()=>process.versions.electron);
    check('Electron',version,version==='33.2.0'&&await p.evaluate(()=>g.electron));
    await runCase(p,'blue',true);
  }finally{await app.close();fs.rmSync(profile,{recursive:true,force:true});}
  check('console.error / pageerror',errors,!errors.length);
  check('six live screenshots',shots.length,shots.every(n=>fs.existsSync(path.join(out,n+'.png'))));
}
run().catch(e=>{console.error(e);process.exitCode=1;});
