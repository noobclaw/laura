#!/usr/bin/env node
'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {chromium}=require('playwright');
const out='/Users/taogege/.gemini/antigravity/brain/d1de9266-4676-4146-a015-3ccaee292c5a/scratch/p2_evidence';
fs.mkdirSync(out,{recursive:true});
const results={checks:[],errors:[],screenshots:[],node:process.version};
function check(name,passed,data){
  results.checks.push({name,passed:!!passed,data});
  console.log(passed?'PASS':'FAIL',name,data??'');assert.ok(passed,name);
}
const viewport={width:1440,height:900};
async function shot(p,file){
  await p.evaluate(()=>document.fonts.ready.then(()=>true));
  await p.waitForTimeout(350);
  const target=path.join(out,file+'.png');
  const png=await p.screenshot({path:target,animations:'disabled'});
  check(file,png.readUInt32BE(16)===1440&&png.readUInt32BE(20)===900);
  results.screenshots.push(target);
  return png;
}
async function english(p,selector){
  const text=await p.locator(selector).evaluate(el=>{
    const copy=el.cloneNode(true);
    copy.querySelectorAll('.locale, [hidden], .hide').forEach(n=>n.remove());
    return copy.textContent+' '+[...copy.querySelectorAll('input')].map(i=>i.value+' '+i.placeholder).join(' ');
  });
  check('English '+selector,!/[\p{Script=Han}]/u.test(text),text.match(/.{0,6}\p{Script=Han}.{0,6}/gu));
}
async function verify(){
  const {createRoomServer}=await import('../../server/room-server.js');
  const service=createRoomServer(),{port}=await service.listen(0,process.argv.includes('--lan')?'0.0.0.0':'127.0.0.1');
  const site='http://127.0.0.1:'+port+'/';
  const europe=createRoomServer(),remote=await europe.listen(0,'127.0.0.1');
  const eu='ws://127.0.0.1:'+remote.port+'/ws';
  let browser;
  const pass=crypto.randomUUID().slice(0,10);
  async function load(p,url=site){
    await p.goto(url);
    await p.waitForFunction(()=>window.__ready||window.__error);
    assert.equal(await p.evaluate(()=>window.__error),undefined);
    await p.evaluate(()=>{SG.game.opts.fpsCap=15;});
  }
  async function host(p,lan){
    await p.click('[data-act=mm-create]');
    await p.click('[data-host="'+(lan?2:1)+'"]');
    await p.fill('.room-name',lan?'Paw Party':'Moonlight Club');
    await p.fill('.room-options [type=password]',pass);
    if(!lan)await p.selectOption('.room-options select','asia-east');
    await p.click('[data-act=hs-start]');
    await p.waitForSelector('.room-card .edit-rules');
    return p.evaluate(()=>SG.game.net.code);
  }
  async function leave(p){
    await p.click('.room-card .mp-buttons:last-of-type button:last-child');
    await p.waitForSelector('[data-act=mm-find]');
  }
  async function password(p,value){
    await p.fill('dialog input',value);
    await p.click('dialog .cat');
  }
  async function globalRooms(p){
    await p.click('[data-act=mm-find]');
    await p.waitForSelector('.room-row.idle');
    await p.waitForFunction(()=>[...document.querySelectorAll('.room-bar option')].every(o=>o.text.includes('ms')));
  }
  try{
    browser=await chromium.launch({channel:'chrome',headless:true,args:['--enable-unsafe-swiftshader']});
    results.chrome=browser.version();
    const [a,b]=await Promise.all(['en-US','zh-CN'].map(async locale=>{
      const p=await browser.newPage({viewport,locale});
      p.on('pageerror',e=>{results.errors.push(e.stack);console.error(e);});
      p.on('console',m=>{if(m.type()==='error'){console.error(m.text());results.errors.push(m.text());}});
      await load(p);return p;
    }));
    check('distinct anonymous identities',(await a.evaluate(()=>SG.platform.getIdentity().id))!==(await b.evaluate(()=>SG.platform.getIdentity().id)));
    const lan=await host(a,true);
    await b.click('[data-act=mm-find]');
    await b.click('.tabs-pair button:last-child');
    await b.waitForSelector('.room-row.idle');
    await b.click('.room-bar .share');
    await b.waitForSelector('dialog .qr svg');
    const png=await shot(b,'03_lan_share_qr');
    const link=await b.evaluate(async data=>{
      const image=await createImageBitmap(await (await fetch('data:image/png;base64,'+data)).blob());
      const detector=new BarcodeDetector({formats:['qr_code']});
      const hits=await detector.detect(image);
      return hits[0]?.rawValue;
    },png.toString('base64'));
    const ip=await (await fetch(site+'api/lan')).text();
    const shareSite=ip?site.replace('127.0.0.1',ip):site;
    check('Chrome decoded screenshot to LAN room URL',link===shareSite+'?lan=1&room='+lan,link);
    await b.context().grantPermissions(['clipboard-read','clipboard-write'],{origin:site});
    await b.click('dialog .mp-buttons button:first-child');
    check('copy code',await b.evaluate(()=>navigator.clipboard.readText())===lan);
    await b.click('dialog .mp-buttons .cat');
    check('copy direct link',await b.evaluate(()=>navigator.clipboard.readText())===link);
    await load(b,link);
    await password(b,pass);
    await b.waitForSelector('.room-card .roster>div:nth-child(2)');
    check('QR auto-join',await b.evaluate(code=>SG.game.net.code===code&&!!SG.game.net.lan,lan));
    await leave(b);await leave(a);
    if(shareSite!==site)await load(b);
    const code=await host(a,false);
    await b.evaluate(eu=>{SG.regionServers={eu};},eu);
    const extra=[];
    for(const [name,region,map,mode] of [['Maple Street','eu','street','basic'],['Sunset Paws','us-west','market','double']]){
      const peer=new WebSocket(region==='eu'?eu:site.replace(/^http/,'ws')+'ws');extra.push(peer);
      await new Promise((resolve,reject)=>{
        peer.onopen=()=>peer.send(JSON.stringify({type:'create',proto:2,region,settings:{name,map,mode}}));
        peer.onerror=reject;peer.onmessage=e=>{if(JSON.parse(e.data).type==='joined')resolve();};
      });
    }
    await globalRooms(b);
    const info=await b.evaluate(()=>({
      rows:document.querySelectorAll('.room-row.idle').length,
      hidden:!document.querySelector('.address').getClientRects().length,
      labels:[...document.querySelectorAll('.room-bar option')].map(o=>o.text),
      height:document.querySelector('.room-bar').offsetHeight,
      locked:document.querySelector('.room-list').innerText.includes('🔒'),
      badges:document.querySelectorAll('.room-list .rule-badges').length
    }));
    check('compact global list with latency',info.rows===3&&info.hidden&&info.locked&&!info.badges&&info.labels.length===6&&info.height<60,info);
    await shot(b,'01_find_rooms_zh_cn');
    await b.click('.gear');check('gear reveals address',await b.isVisible('.address'));await b.click('.gear');
    const refreshStart=Date.now();
    await b.click('.renew');check('refresh disabled',await b.isDisabled('.renew'));
    await b.waitForSelector('.renew:enabled');
    check('refresh cooldown 2s',Date.now()-refreshStart>=1990);
    await b.selectOption('.room-bar select','eu');
    await b.waitForSelector('.room-row.idle');
    check('logical region filter',await b.locator('.room-row.idle').count()===1);
    await b.click('.back');
    await b.selectOption('#title select','en');
    await english(b,'#title');
    await b.click('[data-act=mm-create]');await b.click('[data-host="1"]');
    await b.click('.host .more');await english(b,'.host');
    await b.click('[data-act=hs-back]');
    await b.click('[data-act=mm-options]');await b.click('[data-tab=general]');
    for(const lang of ['ja','zh-TW','en']){
      await b.selectOption('.op select',lang);
      check('settings linked '+lang,await b.inputValue('#title select')===lang&&await b.evaluate(()=>localStorage.getItem('cats.lang'))===lang);
    }
    await b.click('[data-act=op-back]');
    await globalRooms(b);await english(b,'.find-box');
    await shot(b,'02_find_rooms_en');
    await b.locator('.room-row.idle').filter({hasText:'Moonlight'}).locator('button').click();
    await b.waitForSelector('dialog input');
    await b.click('dialog .close');
    await b.fill('.room-bar .code',code);await b.click('.room-bar .cat');
    await password(b,'wrong');
    await b.waitForFunction(()=>document.querySelector('dialog small')?.textContent.includes('Incorrect'));
    check('wrong password denied',service.summary(code).players===1&&await b.evaluate(()=>!SG.game.net));
    await password(b,pass);
    await b.waitForSelector('.room-card .roster>div:nth-child(2)');
    check('correct password joined as guest',await b.evaluate(code=>!SG.game.net.host&&!SG.game.net.lan&&SG.game.net.code===code,code));
    await english(b,'.room-card');
    await leave(a);
    await b.waitForSelector('.room-card .edit-rules');
    const text=await b.locator('.toast').textContent();
    check('host migration and notification',text.includes('now the host')&&service.summary(code).players===1&&await b.evaluate(()=>SG.game.net.host),text);
    await shot(b,'04_multiplayer_lobby_host_migration');
    await leave(b);
    await globalRooms(b);
    await b.locator('.room-row.idle').filter({hasText:'Maple Street'}).locator('button').click();
    await b.waitForSelector('.room-card .roster>div:nth-child(2)');
    check('new session on separate EU server',await b.evaluate(url=>SG.game.net.url===url&&
      SG.game.net.region==='eu'&&!SG.game.net.host&&!SG.game.net.locked&&!SG.game.net.lan,eu));
    await leave(b);
    for(const peer of extra)peer.close();
    await b.click('[data-act=mm-create]');await b.click('[data-act=hs-start]');
    await b.waitForFunction(()=>!!SG.game.lobby);
    await b.keyboard.press('Enter');
    await b.waitForFunction(()=>SG.game.state?.phase==='prep');
    await b.keyboard.press('f');
    await b.waitForSelector('.pp:not(.off)');
    for(const [lang,label] of [['ja','周囲のおすすめ色'],['zh-TW','附近顏色推薦'],['zh-CN','附近颜色推荐'],['en','Nearby colours']]){
      await b.evaluate(lang=>SG.i18n.set(lang),lang);
      check(lang+' palette',await b.textContent('.sug-title')===label);
    }
    await english(b,'.pp');await english(b,'.cbar');
    await b.evaluate(()=>{SG.game.setPaintMode(false);SG.game.skip();});
    await b.waitForFunction(()=>SG.game.state?.phase==='seek');
    await english(b,'.keycol');
    await b.evaluate(()=>{SG.game.state.left=.01;SG.game.step(.1);});
    await b.waitForSelector('.result:not(.hide)');
    await english(b,'.result');
    check('browser errors',!results.errors.length,results.errors);
    results.passed=true;
  }finally{await browser?.close();await Promise.all([service.close(),europe.close()]);}
}
verify().catch(e=>{results.passed=false;results.errors.push(e.stack);console.error(e);process.exitCode=1;})
  .finally(()=>fs.writeFileSync(path.join(out,'results.json'),JSON.stringify(results,null,2)+'\n'));
