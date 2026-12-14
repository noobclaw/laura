#!/usr/bin/env node
'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {chromium}=require('playwright');
const out='/Users/taogege/.gemini/antigravity/brain/67319dc4-0117-4a40-abdf-485680f4e1c5/scratch/p3_evidence';
fs.mkdirSync(out,{recursive:true});
const errors=[],result={errors,performance:[]};
async function benchmark(id){
  const g=SG.game;
  if(SG.mapLoader)await SG.mapLoader.ensureMap(id);
  g.settings.map=id;g.start('cat');g.skip();
  const fxStart=performance.now();
  for(let k=0;k<10000;k++)SG.room.update(g.simT,g.me);
  const updateMs=(performance.now()-fxStart)/10000;
  const work=[],intervals=[];let last,n=0,frame=g.frames;
  await new Promise(resolve=>{
    function sample(t){
      if(frame!==g.frames){
        if(n++>=60){work.push(g.frameWork);intervals.push(t-last);}
        last=t;frame=g.frames;
      }
      if(work.length===600)return resolve();
      requestAnimationFrame(sample);
    }
    requestAnimationFrame(sample);
  });
  work.sort((a,b)=>a-b);
  return {id,updateMs,frames:work.length,p99:work[593],avg:work.reduce((a,b)=>a+b)/600,fps:600000/intervals.reduce((a,b)=>a+b),phase:g.state.phase};
}
async function run(){
  const service=(await import('../../server/room-server.js')).createRoomServer();
  const {port}=await service.listen(0,'127.0.0.1'),site='http://127.0.0.1:'+port+'/?seed=7';
  const browser=await chromium.launch({channel:'chrome',args:['--enable-unsafe-swiftshader']});
  result.chrome=browser.version();
  async function boot(page){
    await page.goto(site);
    await page.waitForFunction(()=>window.__ready||window.__error);
    assert.equal(await page.evaluate(()=>window.__error),undefined);
    await page.evaluate(()=>document.fonts.ready.then(()=>true));
  }
  async function client(name,width=1600,height=900){
    const page=await browser.newPage({locale:'zh-CN',viewport:{width,height}});
    page.setDefaultTimeout(15000);
    page.on('pageerror',e=>errors.push(String(e)));
    page.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.error(m.text());}});
    page.packs=[];
    page.on('request',r=>{if(r.url().includes('.pack.json'))page.packs.push(new URL(r.url()).pathname);});
    await page.addInitScript(n=>localStorage.setItem('cats.nickname',n),name);
    await boot(page);
    return page;
  }
  async function shot(page,file,scene=false){
    await page.waitForTimeout(450);
    assert.equal(await page.evaluate(()=>SG.game.lastError),undefined);
    const target=path.join(out,file+'.png');
    if(scene){
      // Read the actual post-processed canvas at the end of a game frame, without the HTML HUD.
      const image=await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>resolve(document.querySelector('#gl').toDataURL()))));
      fs.writeFileSync(target,Buffer.from(image.split(',')[1],'base64'));
    }else await page.screenshot({path:target});
    assert.ok(fs.statSync(target).size>100000);
    console.log(file);
  }
  try{
    const p=await client('小桔');
    result.start=await p.evaluate(()=>{
      const gl=SG.post.renderer.getContext(),ext=gl.getExtension('WEBGL_debug_renderer_info');
      return {bytes:performance.getEntriesByType('resource').concat(performance.getEntriesByType('navigation')).reduce((a,b)=>a+b.encodedBodySize,0),
        mounted:Object.keys(SG.unityPacks),renderer:ext&&gl.getParameter(ext.UNMASKED_RENDERER_WEBGL),three:THREE.REVISION};
    });
    console.log(result.start);assert.deepEqual(result.start.mounted,['house']);
    assert.ok(result.start.bytes<10000000);
    await p.click('[data-act=mm-create]');
    await p.waitForFunction(()=>[...document.querySelectorAll('.mapimg')].filter(x=>x.naturalWidth>0).length===5);
    const badges=await p.locator('.map-badge').allTextContents();
    assert.deepEqual(badges.slice(0,3),['内置','内置','内置']);
    assert.ok(badges.slice(3).every(v=>/^云端 · 0\.\d MB$/.test(v)));
    await shot(p,'01_map_picker_5maps');assert.deepEqual(p.packs,[]);
    await p.click('[data-act=hs-back]');
    result.firstLoad={};
    for(const [id,file] of Object.entries({market:'02_old_market_polished',street:'03_old_street_polished',gallery:'04_gallery_overview',garden:'05_garden_overview'})){
      result.firstLoad[id]=await p.evaluate(async id=>{
        const start=performance.now(),progress=[];
        await SG.mapLoader.ensureMap(id,{onProgress:p=>progress.push(p.loaded)});
        const ms=performance.now()-start;
        const g=SG.game;g.settings.map=id;g.start('cat');g.skip();
        const [eye,look,fov]=SG.mapViews[id];
        g.cam.free={p:new THREE.Vector3(...eye),t:new THREE.Vector3(...look),fov};
        return {ms,progress,status:SG.mapLoader.getStatus(id),tris:SG.room.stats.tris};
      },id);
      await shot(p,file,true);
      assert.equal(result.firstLoad[id].progress.at(-1),require('../maps/manifest.json').find(m=>m.id===id).bytes);
    }
    assert.equal(p.packs.length,4);
    await boot(p);
    result.cache=await p.evaluate(async()=>{
      await SG.mapLoader.scanned;
      const checks={};
      for(const id of ['gallery','garden']){
        const status=SG.mapLoader.getStatus(id),start=performance.now();
        await SG.mapLoader.ensureMap(id);
        checks[id]={status,ms:performance.now()-start};
      }
      return checks;
    });
    assert.equal(p.packs.length,4);
    assert.ok(Object.values(result.cache).every(x=>x.status==='cached'));
    await p.close();
    const a=await client('柚子'),b=await client('麻薯');
    await a.click('[data-act=mm-create]');await a.click('[data-host="1"]');
    await a.fill('.room-name','樱花游园会');await a.selectOption('.room-options select','asia-east');
    await a.click('[data-act=hs-start]');await a.waitForSelector('.room-card .edit-rules');
    await b.click('[data-act=mm-find]');await b.click('.room-row.idle button');
    await b.waitForSelector('.roster>div:nth-child(2)');
    await a.click('.room-card .edit-rules');await a.click('[data-map=garden]');await a.click('[data-act=hs-start]');
    for(const page of [a,b]){
      await page.waitForFunction(()=>SG.room.map==='garden'&&SG.game.lobby&&SG.game.net.initialized&&SG.mapLoader.isLoaded('garden'));
      assert.deepEqual(page.packs,['/maps/garden.pack.json']);
    }
    result.online=await Promise.all([a,b].map(p=>p.evaluate(()=>({host:SG.game.net.host,map:SG.room.map,actors:SG.game.state.order.length}))));
    await b.evaluate(()=>{
      SG.game.cam.free={p:new THREE.Vector3(-1.8,2.65,10.91),t:new THREE.Vector3(0,1.38,1),fov:70};
    });
    await shot(b,'06_online_cloud_map_switch');
    await a.close();await b.close();
    // Exercise the actual modal. Hold the first request, corrupt the second, allow retry.
    const solo=await client('单机');
    let calls=0,release;
    const hold=new Promise(r=>release=r);
    await solo.route('**/gallery.pack.json*',async route=>{
      if(++calls===1){await hold;return route.abort().catch(()=>{});}
      if(calls===2){
        const response=await route.fetch(),body=await response.body();
        body[64]^=1;
        return route.fulfill({response,body});
      }
      await route.continue();
    });
    await solo.click('[data-act=mm-create]');await solo.click('[data-map=gallery]');
    await solo.click('[data-act=hs-start]');await solo.click('.map-download button:first-of-type');
    release();
    assert.equal(await solo.evaluate(()=>SG.room.map),'house');
    await solo.click('[data-act=hs-start]');
    await solo.waitForSelector('.map-download .cat:visible');
    assert.equal(await solo.evaluate(()=>SG.mapLoader.isLoaded('gallery')),false);
    await solo.click('.map-download .cat');
    await solo.waitForFunction(()=>SG.room.map==='gallery'&&!!SG.game.lobby);
    assert.equal(calls,3);
    await solo.evaluate(()=>{SG.game.opts.quality='low';SG.game.applyOpts();SG.room.setNight(true);});
    await solo.waitForFunction(()=>SG.room.sun.shadow.map?.width===1024&&!SG.post.final.uFXAA.value);
    await solo.evaluate(()=>{SG.game.opts.quality='high';SG.game.applyOpts();SG.room.setNight(false);});
    await solo.waitForFunction(()=>SG.room.sun.shadow.map?.width===2048&&SG.post.final.uFXAA.value);
    result.cancelRetryAndQuality=true;
    await solo.close();

    // Different HTTP origins for LAN peer and host. Suppress Cache Storage to force IndexedDB.
    const lan=(await import('../../server/room-server.js')).createRoomServer();
    const info=await lan.listen(0,'127.0.0.1');
    const host=await client('局域网房主'),guest=await client('访客');
    try{
      await guest.addInitScript(()=>Object.defineProperty(window,'caches',{value:undefined}));
      await boot(guest);
      const addr='ws://127.0.0.1:'+info.port+'/ws';
      await host.goto('http://127.0.0.1:'+info.port+'/');
      await host.waitForFunction(()=>window.__ready);
      const code=await host.evaluate(()=>SG.net.create({...SG.game.settings,name:'LAN'},true));
      await guest.evaluate(([code,addr])=>SG.net.join(code,addr),[code,addr]);
      await guest.waitForFunction(()=>SG.game.net?.initialized);
      const download=guest.waitForRequest(r=>r.url().startsWith('http://127.0.0.1:'+info.port+'/maps/gallery.pack.json'));
      await host.evaluate(()=>SG.net.send({type:'settings',settings:{...SG.game.settings,map:'gallery'}}));
      await download;
      await guest.waitForFunction(()=>SG.room.map==='gallery'&&SG.mapLoader.getStatus('gallery')==='cached');
      await boot(guest);
      await guest.evaluate(()=>SG.mapLoader.ensureMap('gallery').then(()=>true));
      assert.deepEqual(guest.packs,['/maps/gallery.pack.json']);
      result.lanAndIndexedDB=true;
    }finally{await host.close();await guest.close();await lan.close();}
    console.log('PASS cancellation, retry, quality, cross-origin LAN and IndexedDB');
    const perf=await client('测试',1280,720);
    for(const id of ['house','market','street','gallery','garden']){
      const sample=await perf.evaluate(benchmark,id);
      console.log(sample);result.performance.push(sample);
      assert.equal(await perf.evaluate(()=>SG.game.lastError),undefined);
      assert.equal(sample.frames,600);assert.ok(sample.updateMs<.1);
    }
    assert.deepEqual(errors,[]);
  }finally{
    await browser.close();await service.close();
    fs.writeFileSync(path.join(out,'results.json'),JSON.stringify(result,null,2)+'\n');
  }
}
run().catch(e=>{console.error(e);process.exitCode=1;});
