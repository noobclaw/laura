#!/usr/bin/env node
// node tools/stage3.js [evidence directory] after node ../desktop/copy-web.js
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {pathToFileURL, fileURLToPath} = require('node:url');
const {createHash} = require('node:crypto');
const {chromium} = require('playwright');
const root = path.resolve(__dirname, '..');
const app = path.resolve(root, '../desktop/app');
const out = path.resolve(process.argv[2] || 'evidence/stage3');
const chrome = [process.env.CHROME_PATH, '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome', '/usr/bin/chromium'].find(p => p && fs.existsSync(p));
const log = (name, value) => console.log(name, JSON.stringify(value));
const sha = b => createHash('sha256').update(b).digest('hex');
const title = '貓躲狗找 — Cats Hide Dogs Seek';
const hud = '#hud > :not(.tags,.vig,.lobbyhud,.pw2), .tags .tag, .lobbyhud > *, .pw2 .seg, .pw2 .hub, .pp, .toast, .fps, .loupe, .praise';
const sizes = [1280,1600];

function checkCopy() {
  const files = fs.readdirSync(app, {recursive:true}).filter(f => fs.statSync(path.join(app,f)).isFile()).sort();
  const hash = createHash('sha256');
  for (const f of files) {
    assert(!/(^|[/\\])(tools|tests|node_modules|\.DS_Store|progress\.md|package(-lock)?\.json)([/\\]|$)/i.test(f), f);
    const data = fs.readFileSync(path.join(app,f));
    assert.equal(sha(data), sha(fs.readFileSync(path.join(root,f))), f);
    hash.update(f).update(sha(data));
  }
  for (const f of ['fonts/OFL.txt','vendor/THREE-LICENSE.txt']) assert(files.includes(f));
  log('copy', {files,identical:files.length,manifestSHA256:hash.digest('hex')});
  return files.filter(f => !f.endsWith('.txt'));
}

// Measure independent surfaces, then their children separately (never a parent against its own contents).
function geometry(selector) {
  const boxes = [], overlaps = [], outside = [], clipped = [];
  let minGap = Infinity, margin = Infinity;
  for (const el of document.querySelectorAll(selector)) {
    const r = el.getBoundingClientRect();
    if (!r.width || !r.height || !el.checkVisibility({opacityProperty:true,visibilityProperty:true})) continue;
    const name = el.dataset.pose || el.dataset.act || el.classList[0] || el.tagName;
    const edge = Math.min(r.left, r.top, innerWidth-r.right, innerHeight-r.bottom);
    if (edge < 0) outside.push([name,edge]);
    margin = Math.min(margin,edge);
    const style = getComputedStyle(el);
    if ((style.overflowX !== 'visible' && el.scrollWidth > el.clientWidth+1) ||
        (style.overflowY !== 'visible' && el.scrollHeight > el.clientHeight+1))
      clipped.push([name,el.scrollWidth-el.clientWidth,el.scrollHeight-el.clientHeight]);
    for (const [other,x,y,right,bottom] of boxes) {
      const dx = Math.min(right,r.right) - Math.max(x,r.left);
      const dy = Math.min(bottom,r.bottom) - Math.max(y,r.top);
      if (dx>0 && dy>0) overlaps.push([other,name,dx*dy]);
      minGap = Math.min(minGap,Math.hypot(Math.max(0,-dx),Math.max(0,-dy)));
    }
    boxes.push([name,r.left,r.top,r.right,r.bottom]);
  }
  return {width:innerWidth,height:innerHeight,boxes,pairs:boxes.length*(boxes.length-1)/2,minGap,margin,overlaps,outside,clipped};
}

async function main() {
  assert(chrome, 'Set CHROME_PATH');
  const assets = checkCopy();
  fs.mkdirSync(out,{recursive:true});
  const browser = await chromium.launch({headless:true,executablePath:chrome,args:[
    '--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'
  ]});
  const errors = [], shots = [], totals = {checks:0,boxes:0,pairs:0,overlaps:0,outside:0};
  try {
    async function launch(dir) {
      const p = await browser.newPage({viewport:{width:1280,height:720}, deviceScaleFactor:1});
      const loaded = new Set(), statuses = {};
      p.setDefaultTimeout(120000);
      p.on('pageerror',e=>errors.push(e.stack));
      p.on('console',m=>{if(m.type()==='error') errors.push(m.text());});
      p.on('requestfailed',r=>errors.push([r.url(),r.failure()]));
      p.on('response',r=>{
        if(r.url().startsWith('data:')) return;
        if(!r.ok() || !r.url().startsWith('file:')) errors.push([r.status(),r.url()]);
        else {
          loaded.add(path.relative(dir,fileURLToPath(r.url())));
          statuses[r.status()] = (statuses[r.status()]||0)+1;
        }
      });
      const url = pathToFileURL(path.join(dir,'index.html')).href + (dir===app ? '' : '?seed=7&nolock=1');
      await p.goto(url);
      await p.waitForFunction(()=>window.__error || (window.__ready && SG.game.frames>=2));
      const state = await p.evaluate(async ()=>{
        await document.fonts.ready;
        const g=window.g=SG.game, gl=SG.post.renderer.getContext(), ext=gl.getExtension('WEBGL_debug_renderer_info');
        const data={three:THREE.REVISION,renderer:gl.getParameter(ext?ext.UNMASKED_RENDERER_WEBGL:gl.RENDERER),
          title:document.title,ready:window.__ready,loadMs:window.__loadMs,frames:g.frames,draws:SG.post.sceneCalls,
          font:document.fonts.check('40px SushiTC','貓躲狗找'),lost:gl.isContextLost(),error:window.__error||null};
        g.paused=true; g.noRender=true;
        return data;
      });
      log(dir===app?'desktop':'web',{url,node:process.version,chrome:browser.version(),...state,loaded:[...loaded].sort(),statuses,errors});
      assert.equal(state.title,title);
      assert(state.ready && state.font && !state.error && !state.lost && state.draws>0);
      assert.deepEqual(errors,[]);
      assert.deepEqual([...loaded].sort(),assets);
      return p;
    }
    let page = await launch(root);
    const ev = (f,arg)=>page.evaluate(f,arg), loc = s=>page.locator(s), click = s=>loc(s).click();
    const step = async t=>{await ev(t=>g.step(t),t); await ev(()=>new Promise(done=>requestAnimationFrame(()=>done())));};
    async function resize(w) {
      await page.setViewportSize({width:w,height:w*9/16});
      await page.waitForFunction(w=>g.vw===w,w);
      await step(.05);
    }
    async function check(label,selector=hud,min=2,verbose=true) {
      const x = await ev(geometry,selector);
      if(verbose || x.overlaps.length || x.outside.length || x.clipped.length) log(label,x);
      assert(x.boxes.length>=min,label);
      assert.deepEqual(x.overlaps,[],label);
      assert.deepEqual(x.outside,[],label);
      assert.deepEqual(x.clipped,[],label);
      totals.checks++; totals.boxes+=x.boxes.length; totals.pairs+=x.pairs;
      return x;
    }
    async function shot(name) {
      const frame=await ev(()=>{
        g.noRender=false; g.step(0); g.noRender=true;
        return {draws:SG.post.sceneCalls,triangles:SG.post.sceneTris,mode:g.mode,phase:g.state?.phase,frameErrors:g.errors||0,error:window.__error||null};
      });
      const file=path.join(out,name+'.png'), b=await page.screenshot({path:file});
      const width=b.readUInt32BE(16),height=b.readUInt32BE(20);
      assert.deepEqual({width,height},page.viewportSize());
      assert(b.length>100000 && frame.draws>0 && !frame.error && !frame.frameErrors);
      assert.deepEqual(errors,[]);
      log('PNG',{file,width,height,bytes:b.length,sha256:sha(b),...frame});
      shots.push(name);
    }
    async function titleCheck() {
      await check('title','.logo,.sub,.mm button,.langs',8);
      const data=await ev(()=>{
        const bottom=document.querySelector('.sub').getBoundingClientRect().bottom;
        const menu=document.querySelector('.mm').getBoundingClientRect().right;
        const cast=g.ents.map(e=>{
          const p=new THREE.Vector3(), c=e.c;
          let left=Infinity,top=Infinity;
          for(let i=0;i<c.PV.length;i+=3) {
            p.fromArray(c.PV,i).add(c.pivot.position).applyMatrix4(c.root.matrixWorld).project(SG.camera);
            left=Math.min(left,(1+p.x)*innerWidth/2); top=Math.min(top,(1-p.y)*innerHeight/2);
          }
          return [e.id,e.team,Math.round(left-menu),Math.round(top-bottom)];
        });
        return {logo:document.querySelector('.logo').textContent,cast};
      });
      log('cast [id,team,menuGap,logoGap]',data);
      assert.equal(data.logo,'貓躲狗找');
      assert(data.cast.length===6 && data.cast.every(v=>v[2]>0 && v[3]>0));
    }
    for(const w of sizes) {
      await resize(w); await titleCheck(); await shot(w===1280?'01-title-1280':'02-title-1600');
    }
    const tabs=['users','friends','audio','video','general','faq'];
    for(const lang of ['en','ja','zh']) {
      await click('[data-lang='+lang+']');
      await click('[data-act=mm-options]');
      for(const w of sizes) {
        await resize(w);
        for(const tab of tabs) {
          await click('[data-tab='+tab+']');
          assert(await loc('.op .pane h3').innerText()===await loc('.side .on').innerText());
          await check('options '+lang+' '+tab,'.op .side button,.op .pane',8,false);
        }
      }
      await click('[data-act=op-back]');
      await click('[data-act=mm-create]');
      await loc('.mapimg').evaluate(el=>el.decode());
      const map=await ev(()=>{const m=document.querySelector('.mapimg');return [m.naturalWidth,m.naturalHeight];});
      log('menus',{lang,tabs,map});
      assert(map.every(n=>n>100));
      for(const w of sizes) {
        await resize(w); await check('host '+lang,'.hs .col',3);
        await check('host inputs','.hs .col > *',14,false);
      }
      if(lang!=='zh') await page.keyboard.press('Escape');
    }
    await page.mouse.move(2,2);
    await shot('03-host-settings');
    await resize(1280);
    await click('[data-act=hs-start]'); await step(.2);
    assert(await ev(()=>!!g.lobby));
    await check('lobby');
    const key=page.keyboard,mouse=page.mouse;
    await key.press('Enter'); await step(.2);
    await check('prep');
    await key.down('w'); await step(1.3); await key.up('w');
    assert.equal(await ev(()=>g.guide),1);
    await key.down('r');
    const icons=[];
    for(let i=0;i<2;i++) {
      const data=await loc('.pw2 .seg img').evaluateAll(async images=>Promise.all(images.map(async im=>{
        await im.decode();
        const cv=document.createElement('canvas'), x=cv.getContext('2d');
        cv.width=im.naturalWidth;cv.height=im.naturalHeight;x.drawImage(im,0,0);
        const pixels=x.getImageData(0,0,cv.width,cv.height).data.filter((v,i)=>i%4===3 && v>100).length;
        return {id:im.parentNode.dataset.pose,w:cv.width,h:cv.height,pixels};
      })));
      log('pose icons',data);
      assert.equal(data.length,8);
      assert(data.every(p=>p.w===64 && p.h===64 && p.pixels>100 && p.pixels<4096));
      icons.push(...data.map(p=>p.id));
      await check('wheel '+i,hud,11);
      await click('.pw2 .hub b');
    }
    assert.equal(new Set(icons).size,16);
    await loc('.pw2 [data-pose=loaf]').hover(); await key.up('r'); await step(.3);
    assert.equal(await ev(()=>g.guide),2);
    await key.down('r'); await click('.earb');
    assert(await ev(()=>g.me.c.earFlat));
    const blue='rgb(47, 125, 225)';
    for(const w of sizes) {
      await resize(w);
      await loc('.pw2 [data-pose=arch]').hover();
      const colors=await ev(()=>['.cur','.hov'].map(s=>{const el=document.querySelector('.pw2 '+s);return [el.dataset.pose,getComputedStyle(el).backgroundColor];}));
      log('wheel highlight',colors);
      assert.deepEqual(colors,[['loaf',blue],['arch',blue]]);
      await check('selected wheel',hud,11);
      await check('hub','.hub > *',5);
    }
    const before = await ev(()=>parseFloat(document.querySelector('.amt i').style.width));
    await mouse.wheel(0,-100);
    await page.waitForFunction(n=>parseFloat(document.querySelector('.amt i').style.width)===n+10,before,{timeout:3000});
    log('wheel amount %',{before,after:before+10});
    await shot('05-pose-wheel');
    await key.up('r'); await step(.25);
    assert.equal(await ev(()=>g.me.c.pose),'arch');
    await ev(()=>{g.setPose('stand');g.setEars(false);g.place('you',0,0,0,.32);Object.assign(g.cam,{yaw:0,pitch:.35,dist:2.65});});
    await step(.85);
    await mouse.move(415,455);
    await key.press('f'); await step(.85);
    assert.equal(await loc('.guide .tx').innerText(),'按住 空白 點一下旁邊的東西吸色，或點色票');
    const top=await ev(()=>['.team.c .cathead','.hourglass','.team.d .doghead'].map(s=>{
      const els=[...document.querySelectorAll(s)];
      return [s,els.length,getComputedStyle(els[0]).fill,els.every(el=>el.getBBox().width>10)];
    }));
    log('HUD',{top,guide:await loc('.guide .tx').innerText()});
    assert(top.every(v=>v[1]>0 && v[3]) && top[0][2]==='rgb(255, 255, 255)' && top[2][2]==='rgb(255, 102, 93)');
    for(const w of sizes) {
      await resize(w);
      assert(await loc('.pp').isVisible() && await loc('.modecap').isHidden() && await loc('.keycol').isHidden());
      await check('paint',hud,5);
      await check('palette','.pp > *',8);
      await check('teams','.top > *',3);
      if(w===1280) await shot('04-hud-paint-no-overlap');
      await key.down('Space'); await step(.05); await check('eyedropper',hud,6); await key.up('Space'); await step(.05);
      await key.press('f'); await step(.1);
      assert(await loc('.pp').isHidden() && await loc('.modecap').isVisible() && await loc('.keycol').isVisible());
      await check('restored',hud,5);
      await key.press('f'); await step(.4);
    }
    await key.down('Space'); await mouse.click(220,360); await key.up('Space'); await step(.1);
    assert.equal(await ev(()=>g.guide),4);
    await key.press('f'); await key.press('Enter'); await step(.6);
    for(const w of sizes) {await resize(w); await check('search');}
    await ev(()=>{g.settings.paintAids=true; g.start('cat');});
    await key.press('f'); await step(.9);
    for (const w of sizes) {
      await resize(w);
      assert(await loc('.sug').isVisible() && await loc('.guide .tx').innerText()==='按住 空白 點一下旁邊的東西吸色，或點色票');
      await check('early paint + aids',hud,5);
      await check('aids palette','.pp > *',9);
    }
    await ev(()=>{g.settings.paintAids=false;g.start('dog');}); await step(.2);
    for(const w of sizes) {await resize(w); await check('dog waiting');}
    await key.press('Enter'); await step(.4);
    for(const w of sizes) {await resize(w); await check('dog search');}

    // Use the same game actions as the round simulation, with deterministic found/safe cases.
    const events=await ev(()=>{
      g.settings.mode='basic'; g.start('cat','mochi'); g.skip(); g.step(.2);
      g.place('you',-.4,0,-3.7,.1);
      g.place('cat0',-2.45,0,-3.55,.25);
      g.place('cat1',1.4,0,-4.1,-.1);
      g.place('cat2',-1.6,0,-5.05,.2);
      const hit=g.dispatch({type:'shoot',dog:'dog0',hit:'cat0',now:g.simT});
      g.step(.6);
      g.dispatch({type:'tick',dt:g.state.left+1});
      g.fly.p.set(.1,1.38,.24); g.fly.yaw=Math.PI-.17; g.fly.pitch=-.16;
      g.step(.6);
      return hit.events.map(e=>e.type);
    });
    log('reveal setup',events); assert(events.includes('out'));
    await step(.05);
    const wall=await ev(()=>{
      const cam=SG.camera.position, cat=g.ent('cat0').c.center(new THREE.Vector3());
      const t=(-SG.ROOM.corridor/2-cam.z)/(cat.z-cam.z);
      const point=cam.clone().lerp(cat,t);
      return {camera:cam.toArray(),cat:cat.toArray(),t,wall:point.toArray(),halfDoor:SG.ROOM.door/2,height:SG.ROOM.H};
    });
    log('line of sight to found cat',wall);
    assert(wall.t>0 && wall.t<1 && wall.wall[0]<-wall.halfDoor && wall.wall[1]>0 && wall.wall[1]<wall.height);
    const outlines=await ev(()=>g.ents.filter(e=>e.hull?.visible).map(e=>[e.id,e.hull.material.color.getHexString(),e.hull.material.depthTest]));
    log('reveal hulls',outlines);
    assert(outlines.some(e=>e[1]==='ff3a22') && outlines.some(e=>e[1]==='2f8cff') && outlines.every(e=>!e[2]));
    for(const w of sizes) {
      await resize(w); await check('reveal',hud,7);
      assert(await loc('.tag.found').isVisible());
      assert(await loc('.result tr').count()>=10);
    }
    await shot('06-reveal-answer');
    await key.press('Tab'); await step(.1); assert(await loc('.result.mini').isVisible());
    await check('collapsed',hud,7);
    await key.press('Tab'); await click('.result .btn:last-child'); await step(.2);
    assert.equal(await ev(()=>g.mode),'title');
    await page.close();
    page=await launch(app);
    await titleCheck(); await shot('07-desktop-app-check');
    await click('[data-act=mm-create]'); await click('[data-act=hs-start]'); await step(.15);
    assert(await ev(()=>!!g.lobby));
    await page.close();
    assert.deepEqual(errors,[]); assert.equal(shots.length,7);
    log('PASS',{...totals,shots,errors});
  } finally { await browser.close(); }
}
main().catch(e=>{console.error(e);process.exitCode=1;});
