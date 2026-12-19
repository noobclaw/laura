'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {chromium}=require('playwright');
const graphics=process.platform==='darwin'?['--use-angle=metal','--enable-gpu','--ignore-gpu-blocklist']:['--enable-unsafe-swiftshader'];
const out=process.env.CATS_EVIDENCE||'/Users/taogege/.gemini/antigravity/brain/67319dc4-0117-4a40-abdf-485680f4e1c5/scratch/v107_final_shots';
fs.mkdirSync(out,{recursive:true});
const viewport={width:844,height:390},errors=[],result={viewport,hasTouch:true,errors,safe:{}};
const file=name=>path.join(out,name+'.png');
// Keep the seven review captures separate from optional diagnostic evidence.
const diagnostics=!!process.env.CATS_EVIDENCE;
async function noCustomInput(page,key){
  const state=await page.evaluate(()=>({
    fields:document.querySelectorAll('textarea, [contenteditable], input:not([type=checkbox]):not([type=radio]):not([type=range]):not([type=number]):not([type=hidden])').length,
    noChat:!document.querySelector('input.chat')
  }));
  assert.deepEqual(state,{fields:0,noChat:true},key+' contains editable text');
}
async function capture(p,name){
  assert.deepEqual(p.viewportSize(),viewport);
  await noCustomInput(p,name);
  assert.equal(await p.evaluate(()=>devicePixelRatio),2);
  await p.screenshot({path:file(name)});
}
function fake({name,query,coins}){
  // Legacy exercises explicitly configured WebSockets on the loopback service.
  window.CATS_TAPTAP={server:location.origin.replace(/^http/,'ws')+'/ws'};
  const memory=window.mirror={'cats.nickname':name,'cats.lang':'zh-CN'};
  if(coins!=null)memory['cats.party.v1']=JSON.stringify({coins,items:{},records:[]});
  window.tap={
    getMenuButtonBoundingClientRect:()=>({left:730,top:10,width:104,height:34,right:834,bottom:44}),
    getStorageSync:k=>memory[k],setStorageSync:(k,v)=>memory[k]=v,
    login:o=>o.success({}),getUserInfo:o=>o.success({userInfo:{nickName:name+'喵'}}),
    getLaunchOptionsSync:()=>({query}),onShow:f=>tap.show=f,onHide:f=>tap.hide=f,
    shareAppMessage:o=>{tap.share=o;},onShareAppMessage:f=>tap.card=f,
    vibrateShort:()=>tap.buzz=(tap.buzz||0)+1,openMoment:o=>tap.moment=o.filePath,
    saveImageToPhotosAlbum:o=>{tap.album=o.filePath;o.success();},
    setUserCloudStorage:o=>tap.cloud=o.KVDataList,
    leaderboard:{submitScore:o=>tap.stats=o,getFriends:o=>o.success([{name:'奶酪队长',overlookScore:36,wins:4},{name:'阿布',overlookScore:21,wins:2}])}
  };
  document.addEventListener('DOMContentLoaded',()=>{
    const cap=document.createElement('div');cap.textContent='•••  │  ◉';
    cap.style.cssText='position:fixed;z-index:999;right:10px;top:10px;width:104px;height:34px;line-height:32px;text-align:center;border-radius:19px;background:#0d152abf;border:1px solid #fffa;color:white;pointer-events:none';
    document.body.append(cap);
  });
}
async function checkReveal(p,key){
  const area=await p.evaluate(()=>{
    const vote=document.querySelector('#hud.revealing .vote'),panel=document.querySelector('.result:not(.hide)');
    if(!panel||!vote)return null;
    const a=vote.getBoundingClientRect(),b=panel.getBoundingClientRect();
    return Math.max(0,Math.min(a.right,b.right)-Math.max(a.left,b.left))*
      Math.max(0,Math.min(a.bottom,b.bottom)-Math.max(a.top,b.top));
  });
  (result.voteOverlap||={})[key]=area;
  assert.equal(area,0,key+' vote/result overlap');
}
async function checkLobby(p){
  await p.waitForSelector('.hall107 .room-start .dog');
  assert.equal(await p.locator('.room-card').count(),0);
  assert.equal(await p.locator('.hall107 .badge107').count(),await p.evaluate(()=>SG.game.lobby.n));
  assert(await p.evaluate(()=>!!SG.game.hall));
}
async function checkPoster(p){
  // Compare the painted pixels (including the quiet zone) to the public TapTap QR.
  const url='https://www.taptap.cn/app/1162490';
  const matches=await p.evaluate(url=>{
    const cv=document.querySelector('.poster canvas'),ref=document.createElement('canvas');
    ref.width=ref.height=180;
    const ctx=ref.getContext('2d');
    ctx.fillStyle='white';ctx.fillRect(0,0,180,180);
    const path=new DOMParser().parseFromString(SG.ui2.qrSVG(url),'image/svg+xml').querySelector('path');
    ctx.translate(16,16);ctx.scale(4,4);ctx.fillStyle='black';ctx.fill(new Path2D(path.getAttribute('d')));
    const actual=cv.getContext('2d').getImageData(1064,490,180,180).data;
    return ctx.getImageData(0,0,180,180).data.every((v,i)=>v===actual[i]);
  },url);
  assert(matches,'Unexpected poster QR');
  result.posterQR=url;
}
async function safe(p,key){
  await noCustomInput(p,key);
  if(key==='result')await checkReveal(p,key);
  const hit=await p.evaluate(()=>{
    const r=tap.getMenuButtonBoundingClientRect();
    return [...document.querySelectorAll('button,input,select,[role=button],.hit')].filter(b=>{
      const s=getComputedStyle(b),a=b.getBoundingClientRect();
      return s.visibility==='visible'&&s.pointerEvents!=='none'&&a.width&&a.height&&a.right>r.left&&a.left<r.right&&a.bottom>r.top&&a.top<r.bottom;
    }).map(b=>b.outerHTML.slice(0,90));
  });
  console.log(key,hit);result.safe[key]=hit.length;assert.deepEqual(hit,[]);
  const scopes={home:'#title',solo:'.game-actions',wish:'.wish-picker',create:'.host',shop:'.boutique',invite:'.party-invite',lobby:'.hall107',result:'.result',poster:'.poster',paint:'.touch-paint-hud'};
  if(scopes[key]){
    const collisions=await p.locator(scopes[key]).evaluate(el=>{
      const buttons=[...el.querySelectorAll('button,input,select')].filter(b=>b.offsetWidth&&getComputedStyle(b).visibility==='visible');
      const pairs=[];
      buttons.forEach((b,i)=>{
        const a=b.getBoundingClientRect();
        for(const other of buttons.slice(i+1)){
          const c=other.getBoundingClientRect();
          if(b.matches('.radial')&&other.matches('.radial')){
            if(Math.hypot(a.left+a.right-c.left-c.right,a.top+a.bottom-c.top-c.bottom)<a.width+c.width+16)
              pairs.push([b.textContent,other.textContent]);
            continue;
          }
          if(Math.min(a.right,c.right)-Math.max(a.left,c.left)>1&&Math.min(a.bottom,c.bottom)-Math.max(a.top,c.top)>1)
            pairs.push([b.textContent,other.textContent]);
        }
      });
      return pairs;
    });
    assert.deepEqual(collisions,[],key+' controls overlap '+JSON.stringify(collisions));
    (result.buttons||={})[key]=collisions.length;
  }
}
async function run(){
  const service=(await import('../../server/room-server.js')).createRoomServer({web:process.env.CATS_WEB});
  const {port}=await service.listen(0,'127.0.0.1');
  const site='http://127.0.0.1:'+port+'/?admock=1&q=low';
  const browser=await chromium.launch({headless:true,args:[...graphics,'--disable-background-timer-throttling']});
  result.chromium=browser.version();
  let p,received=[];
  async function client(name,query,coins){
    const page=await browser.newPage({viewport,isMobile:true,hasTouch:true,locale:'zh-CN',permissions:['clipboard-read','clipboard-write']});
    page.setDefaultTimeout(12000);
    page.on('pageerror',e=>{errors.push(String(e));console.log(e.stack);});
    page.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.log(m.text());}});
    page.on('websocket',ws=>ws.on('framereceived',({payload})=>{
      if(typeof payload==='string'&&payload.startsWith('{"type":"skin"'))received.push({name,...JSON.parse(payload)});
    }));
    await page.addInitScript(fake,{name,query,coins});await page.goto(site);
    await page.waitForFunction(()=>window.__ready||window.__error);
    assert.equal(await page.evaluate(()=>window.__error),undefined);
    await page.evaluate(async()=>{SG.game.opts.fpsCap=24;await document.fonts.ready;});
    return page;
  }
  const tap=sel=>p.locator(sel).first().tap();
  async function shot(key,name){
    await p.waitForTimeout(280);await safe(p,key);return p.screenshot({path:name&&diagnostics?file(name):undefined});
  }
  try{
    const desktop=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:2,locale:'zh-CN'});
    await desktop.goto(site.split('?')[0]);
    await desktop.waitForFunction(()=>window.__ready||window.__error);
    result.desktop=await desktop.evaluate(()=>[SG.platform.name,SG.game.opts.touch,!!window.__ready]);
    assert.deepEqual(result.desktop,['web',false,true]);
    if(diagnostics)await desktop.screenshot({path:file('06_desktop_title')});
    assert.equal(await desktop.locator('.party-profile input,input.chat,.prev input').count(),3);
    await desktop.locator('[data-act=mm-create]').click();
    assert.equal(await desktop.locator('input.room-name,input[type=password]').count(),2);
    assert.equal(await desktop.locator('.host [data-map]').count(),6);
    await desktop.locator('[data-act=hs-back]').click();
    await desktop.evaluate(()=>SG.game.start('cat'));
    await desktop.keyboard.press('f');
    await desktop.waitForSelector('.pp .channels');
    if(diagnostics)await desktop.screenshot({path:file('07_desktop_paint')});
    await desktop.close();
    const android=await browser.newPage({viewport,hasTouch:true,isMobile:true,userAgent:'Mozilla/5.0 (Linux; Android 14; wv) AppleWebKit/537.36 Chrome/133 Mobile Safari/537.36'});
    android.on('pageerror',err=>errors.push(String(err)));
    await android.goto(site.split('?')[0]+'?tapmock=1');
    await android.waitForFunction(()=>window.__ready||window.__error);
    assert.equal(await android.evaluate(()=>window.__error),undefined);
    result.android=await android.evaluate(()=>{
      const {quality,post,shadows,touch}=SG.game.opts;
      return {quality,post,shadows,touch,host:SG.platform.name};
    });
    assert.deepEqual(result.android,{quality:'high',post:true,shadows:true,touch:true,host:'taptap'});
    await noCustomInput(android,'android');
    await android.close();
    // Separate returning player so the shop purchase does not seed the new-player check.
    p=await client('布丁',{},260);
    const balance=()=>p.locator('.party-profile .balance.coin-ic').innerText();
    assert.equal(await balance(),'260');
    await tap('.party-links .shop');await tap('[data-category=gear]');await tap('[data-item=shades]');await tap('.pay107');
    await tap('.boutique .close');
    assert.equal(await balance(),'80');
    await tap('[data-act=mm-create]');await tap('[data-host="0"]');await tap('[data-act=hs-start]');
    await p.waitForSelector('.walk107');
    await checkLobby(p);
    await tap('.solo-rules');await p.waitForSelector('.hs[data-edit=solo]');
    await tap('[data-act=hs-back]');
    await shot('solo','07_solo_lobby_wish');
    await tap('.walk107');await tap('.hall107 .wish');await safe(p,'wish');
    await tap('.wish-picker .mp-buttons:last-child button:last-child');
    await p.waitForFunction(()=>SG.party.data.wish==='dog');
    assert.deepEqual(await p.evaluate(()=>[SG.game.lobby.on,SG.party.data.coins]),[false,0]);
    await p.keyboard.press('Enter');
    const started=()=>p.evaluate(()=>[SG.game.state.phase,SG.game.me.team,JSON.parse(mirror['cats.party.v1']).wish]);
    result.solo={enter:await started()};
    assert.deepEqual(result.solo.enter,['prep','dog',null]);
    await p.evaluate(()=>{SG.game.toTitle();SG.game.enterLobby();});
    await tap('.walk107');await tap('.hall107 .wish');await tap('.wish-picker .dog');await tap('dialog:last-of-type .cat');
    await p.waitForFunction(()=>SG.party.data.wish==='cat');
    await p.evaluate(()=>{
      const g=SG.game,l=g.lobby;
      g.place('you',l.x,l.y,l.z,0);g.step(.05);
      if(!l.on)throw Error('expected player on hunter pad');
      l.t=.01;g.step(.05);
    });
    result.solo.countdown=await started();
    assert.deepEqual(result.solo.countdown,['prep','cat',null]);
    await p.close();
    p=await client('橘子');
    await tap('.sync');
    assert.equal(await p.textContent('.party-profile .profile-name'),'橘子喵');
    await p.locator('.party-links .party-board').tap();await tap('.boutique .close');
    assert.equal(await balance(),'120');
    await shot('home','01_taptap_home_and_capsule_safe');
    await p.evaluate(()=>tap.hide());await p.waitForFunction(()=>SG.audio.ctx.state==='suspended');
    await p.evaluate(()=>tap.show({}));await p.waitForFunction(()=>SG.audio.ctx.state==='running');
    result.audio='running → suspended → running';
    await tap('[data-act=mm-options]');await safe(p,'settings');await tap('[data-act=op-back]');
    await tap('[data-act=mm-find]');await safe(p,'find');await tap('.find-box .back');
    await tap('.party-links .shop');await tap('[data-item=origami]');await tap('.ad107');await tap('dialog:last-of-type .cat');
    await p.waitForFunction(()=>SG.party.item('origami').trials===3);
    assert(await p.evaluate(()=>mirror['cats.party.v1']===localStorage.getItem('cats.party.v1')));
    await tap('.fitting .close');await tap('.party-board');await tap('.boutique .mp-buttons button:last-child');await tap('.boutique .mp-buttons button:first-child');
    await shot('shop','04_party_shop_and_leaderboard');await tap('.boutique .close');
    await tap('[data-act=mm-create]');
    for(const n of [2,12,6]){
      await tap('[data-seats="'+n+'"]');assert.equal(await p.inputValue('.room-options [type=number]'),String(n));
    }
    await tap('[data-host="1"]');await tap('.host .more');
    await p.fill('.room-options [type=number]','16');
    assert(await p.locator('.room-options [type=checkbox]').last().isChecked());
    await tap('.host .more');await tap('[data-seats="6"]');await tap('[data-act=pick-map]');await tap('[data-map=gallery]');
    await shot('create','02_party_create_2_to_16_and_treat');
    await tap('.treat');await tap('dialog:last-of-type .btn:last-child');
    assert(!await p.evaluate(()=>SG.party.allowed('gallery')));
    await tap('.treat');await tap('dialog .cat');
    await p.waitForFunction(()=>SG.party.allowed('gallery'));
    await tap('.host .more');
    await p.locator('.room-options [type=checkbox]').last().uncheck();
    await p.fill('[data-f=seek]','10');await tap('.more[aria-controls=host-options]');
    await tap('[data-act=hs-start]');await p.waitForFunction(()=>SG.game.net?.initialized);
    const code=await p.evaluate(()=>SG.game.net.code);
    const a=await client('团子',{room:code,region:'asia-east'}),b=await client('可可');
    await b.evaluate(room=>tap.show({query:{room,region:'asia-east'}}),code);
    for(const page of [p,a,b]){
      await page.waitForFunction(()=>SG.game.net?.players===3&&!!SG.game.lobby);
      assert.equal(await page.evaluate(()=>SG.room.map),'gallery');
    }
    result.room={code,cold:true,hot:true,players:3,map:'gallery'};
    assert(!await a.evaluate(()=>SG.party.allowed('gallery')));
    assert(!await b.evaluate(()=>SG.party.allowed('gallery')));
    await checkLobby(p);
    await safe(p,'lobby');
    await tap('.hall107 .share');await tap('.tap-invite');await tap('.copy-party');await p.waitForTimeout(1450);
    result.share=await p.evaluate(async()=>({query:tap.share.query,capsule:tap.card().query,copy:await navigator.clipboard.readText()}));
    assert.equal(result.share.query,'room='+code+'&region=asia-east');assert.equal(result.share.query,result.share.capsule);
    assert(result.share.copy.includes(code)&&!result.share.copy.includes('http'));
    assert.equal(await p.locator('.party-invite .qr,.party-invite p').count(),0);
    await tap('.copy-code');assert.equal(await p.evaluate(()=>navigator.clipboard.readText()),code);
    await shot('invite','03_taptap_invite_and_multi_friends_lobby');
    await tap('dialog .close');await tap('.walk107');await tap('.wish');await tap('dialog .dog');await tap('dialog:last-of-type .cat');
    await p.waitForFunction(()=>SG.party.data.wish==='cat');
    await tap('.room-start .cat');
    await p.waitForFunction(()=>SG.game.state.phase==='prep');
    assert.deepEqual(await p.evaluate(()=>[SG.game.me.team,SG.party.data.wish,SG.party.pass('gallery')]),['cat',null,2]);
    await safe(p,'prep');
    const dog=await a.evaluate(()=>SG.game.me.team==='dog')?a:b;
    const other=dog===a?b:a;
    await safe(dog,'dog');
    const third=await dog.evaluate(()=>SG.game.third);
    await dog.locator('.more107').tap();await dog.locator('[data-key=Right]').tap();
    assert.notEqual(await dog.evaluate(()=>SG.game.third),third);
    await dog.locator('[data-key=Left]').tap();
    const cdp=await p.context().newCDPSession(p);
    const point=(x,y,id=1)=>({x,y,id});
    async function touch(type,...touchPoints){await cdp.send('Input.dispatchTouchEvent',{type:'touch'+type,touchPoints});}
    const r=await p.locator('.touch-pad').boundingBox();
    const pos=()=>p.evaluate(()=>[SG.game.me.x,SG.game.me.z,SG.game.cam.yaw]);
    const before=await pos();
    // Pure lateral input cannot satisfy the keyboard's forward-only condition.
    const x=r.x+r.width/2,y=r.y+r.height/2;
    assert.equal(await p.evaluate(()=>SG.game.me.stamina),1);
    await touch('Start',point(x,y));await touch('Move',point(x-r.width*.45,y));
    result.walk=await (await p.waitForFunction(()=>{
      const {me,touchSprint}=SG.game,speed=SG.RULES.cat.walkSpeed;
      if(Math.abs(me.speed-speed)<.01)return {speed:me.speed,stamina:me.stamina,touchSprint};
    },null,{timeout:5000})).jsonValue();
    assert(Math.abs(result.walk.speed-3.12)<.01&&result.walk.stamina===1&&!result.walk.touchSprint);
    console.log('walk',result.walk);
    await touch('End');
    assert.equal(await p.evaluate(()=>SG.game.touchSprint),false);
    await touch('Start',point(610,150));await touch('Move',point(665,170));await touch('End');
    const after=await pos();assert.notDeepEqual(before.slice(0,2),after.slice(0,2));assert.notEqual(before[2],after[2]);
    result.movement={before,after};
    await p.locator('[data-key=k_pose]').tap();await safe(p,'pose');
    await p.locator('.pw2 [data-pose=kneel]').first().tap();
    await p.locator('[data-key="1"]').tap();
    await tap('[data-key=F]');await p.waitForFunction(()=>SG.game.paint.on);
    await tap('.aid');await p.waitForFunction(()=>SG.party.aided);
    const orig=await p.evaluate(()=>SG.game.cam.dist);
    await touch('Start',point(380,180),point(490,180,2));await touch('Move',point(345,180),point(525,180,2));await touch('End');
    assert.notEqual(await p.evaluate(()=>SG.game.cam.dist),orig);
    await touch('Start',point(421,193));await touch('Move',point(448,203));await touch('End');
    await tap('[data-key=F]');await tap('.quip');await tap('.quips button:nth-child(4)');await p.waitForSelector('.mp-message:not(.hide)');
    assert(await p.isDisabled('.quip'));
    await other.waitForFunction(()=>document.querySelector('.mp-message').textContent.includes(SG.i18n.t('quip3')));
    await tap('[data-key=F]');await p.waitForTimeout(450);
    await shot('paint','05_mobile_touch_paint_and_quickchat');
    const metric=await p.evaluate(()=>{
      const c=SG.game.me.c;SG.net.snapshot();
      const cv=document.createElement('canvas');cv.width=cv.height=c.A;
      const size=bytes=>{
        cv.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(bytes),c.A,c.A),0,0);
        return atob(cv.toDataURL().split(',')[1]).length;
      };
      return {png:size(c.alb)+size(c.orm),id:SG.game.net.id,n:c.A};
    });
    await other.waitForFunction(()=>SG.game.ents.some(e=>e.pid!=='you'&&e.aligned&&e.c.A===1024));
    await p.waitForTimeout(600);
    const skin=received.filter(m=>m.name!=='橘子'&&m.id===metric.id).at(-1);assert(skin);
    const bytes=s=>Buffer.from(s.split(',')[1],'base64').length;
    const webp=bytes(skin.alb)+bytes(skin.orm);
    assert(1-webp/metric.png>=.85);
    assert(skin.alb.startsWith('data:image/webp'));
    const dims=await a.evaluate(async src=>{const i=new Image();i.src=src;await i.decode();return [i.width,i.height];},skin.alb);
    assert.deepEqual(dims,[512,512]);assert.equal(metric.n,1024);
    result.skin={...metric,dims,webp,savedPercent:+((1-webp/metric.png)*100).toFixed(2)};
    console.log(result.skin);
    await tap('[data-key=F]');
    for(const page of [p,a,b])await page.evaluate(()=>SG.net.vote());
    await p.waitForFunction(()=>SG.game.state.phase==='seek');
    await safe(p,'seek');
    await p.waitForFunction(()=>SG.game.state.phase==='reveal',null,{timeout:30000});
    await p.waitForTimeout(750);
    const score=await shot('result');
    await tap('.party-rewards .cat');await tap('dialog .cat');
    await p.waitForFunction(()=>SG.party.data.lastResult.double);
    await tap('.party-rewards .dog');await tap('.poster .moment');await tap('.poster .save');
    result.poster=await p.evaluate(()=>{
      const cv=document.querySelector('.poster canvas');
      return [cv.width,cv.height,tap.moment===cv.toDataURL(),tap.album===tap.moment,tap.buzz,tap.stats?.wins];
    });
    assert.deepEqual(result.poster.slice(0,4),[1280,720,true,true]);
    await checkPoster(p);
    const poster=await shot('poster');
    // Contact sheet made from the two actual phone captures and measured wire sizes.
    const sheet=await browser.newPage({viewport:{width:844,height:828}});
    await sheet.setContent('<body style="margin:0;background:#102641;color:white;font:bold 17px/48px system-ui;text-align:center"><img style="display:block" src="data:image/png;base64,'+score.toString('base64')+'">1024² PNG  '+metric.png+' B　→　512² WebP  '+webp+' B　·　−'+result.skin.savedPercent+'%　/　1280 × 720<img style="display:block" src="data:image/png;base64,'+poster.toString('base64')+'">');
    if(diagnostics)await sheet.screenshot({path:file('06_result_2x_poster_moment_webp')});
    assert.deepEqual(errors,[]);
    console.log(result);if(diagnostics)fs.writeFileSync(path.join(out,'verify.json'),JSON.stringify(result,null,2));
  }catch(e){if(diagnostics)await p?.screenshot({path:path.join(out,'debug.jpg')});throw e;}
  finally{await browser.close();await service.close();}
}

// Default verification uses only the submission archive. --legacy retains the
// previous WebSocket + platform-without-battle integration scenario.
async function serverless(){
  const {execFileSync}=require('node:child_process'),http=require('node:http');
  const name='cats-taptap-h5-V1.0.7',zip=path.resolve(process.env.HOME,'Desktop/猫躲狗找',name+'.zip');
  const entries=execFileSync('unzip',['-Z1',zip],{encoding:'utf8'}).trim().split('\n');
  assert(entries.every(e=>e.startsWith(name+'/')&&!e.includes('..')));
  const tmp=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'cats-battle-'));
  const root=path.join(tmp,name);
  execFileSync('unzip',['-q',zip,'-d',tmp]);
  const html=fs.readFileSync(path.join(root,'index.html'),'utf8');
  assert(html.includes('<script src="app.min.js"></script>'));
  assert(!entries.some(e=>/\/(src|data|fonts|assets|tools|tests)\//.test(e)));
  assert(!/<script\b[^>]*src\s*=\s*["']?\s*(?:https?:|\/\/)/i.test(html));
  const data=fs.readFileSync(zip);
  assert(data.length<4.5*1024*1024);
  assert(!html.includes('document.fonts.load'));
  result.zip={bytes:data.length,sha256:require('node:crypto').createHash('sha256').update(data).digest('hex'),entries:entries.length};
  const server=http.createServer((req,res)=>{
    const pathname=new URL(req.url,'http://localhost').pathname;
    if(pathname==='/favicon.ico')return res.writeHead(204).end();
    const f=path.resolve(root,'.'+(pathname==='/'?'/index.html':pathname));
    if(!f.startsWith(root+path.sep)||!fs.existsSync(f)||!fs.statSync(f).isFile())return res.writeHead(404).end();
    const types={'.js':'text/javascript','.css':'text/css','.html':'text/html;charset=utf-8','.json':'application/json','.webp':'image/webp','.otf':'font/otf'};
    res.setHeader('Content-Type',types[path.extname(f)]||'application/octet-stream');
    fs.createReadStream(f).pipe(res);
  });
  assert.equal(server.listenerCount('upgrade'),0);
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const origin='http://127.0.0.1:'+server.address().port;
  const browser=await chromium.launch({headless:true,args:[...graphics,'--disable-background-timer-throttling','--disable-renderer-backgrounding','--disable-backgrounding-occluded-windows']});
  result.chromium=browser.version();
  const context=await browser.newContext({viewport,deviceScaleFactor:2,hasTouch:true,isMobile:true,locale:'zh-CN'});
  const pages=[],network=result.network={websocket:0,rtc:0,healthz:0,external:0};
  context.on('request',r=>{
    const u=new URL(r.url());
    if(u.pathname==='/healthz')network.healthz++;
    if(/^https?:$/.test(u.protocol)&&u.origin!==origin)network.external++;
  });
  // Install the local test SDK before loading the archive. A public query flag
  // must never turn an external visit into a TapTap client.
  const bridge=fs.readFileSync(path.resolve(__dirname,'../src/platform/taptap-bridge.js'),'utf8');
  const mock=bridge.slice(bridge.indexOf('  function mockBattle'),bridge.indexOf('  function safe('));
  async function inject(p){
    p.on('dialog',d=>{errors.push(d.type());d.dismiss();});
    await p.addInitScript({content:mock+`
      let manager;
      window.tap={mock:true,getMenuButtonBoundingClientRect:()=>({left:innerWidth-114,top:10,right:innerWidth-10,bottom:44}),
        getOnlineBattleManager:()=>manager||(manager=mockBattle(tap)),
        onShow:f=>tap.show=f,onHide:f=>tap.hide=f,shareAppMessage:o=>{tap.shared=o;return true;},
        login:()=>Promise.resolve({}),getUserInfo:()=>Promise.resolve({nickName:localStorage.getItem('cats.nickname')||'布丁'})};
    `});
  }
  async function client(nickname,old=false){
    const p=await context.newPage();pages.push(p);
    p.setDefaultTimeout(18000);
    p.on('pageerror',e=>{errors.push(e.stack);console.log(e.stack);});
    p.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.log(m.text());}});
    p.on('websocket',()=>network.websocket++);
    await p.addInitScript(n=>{
      localStorage.setItem('cats.nickname',n);
      window.attempts={WebSocket:0,RTCPeerConnection:0};
      for(const k of Object.keys(attempts))window[k]=new Proxy(window[k],{
        construct(target,args){attempts[k]++;return Reflect.construct(target,args);}
      });
      window.decoded=[];
      const decode=Image.prototype.decode;
      Image.prototype.decode=async function(){
        await decode.call(this);
        if(this.src.startsWith('data:image/webp;'))decoded.push([this.width,this.height,this.src.length]);
      };
      document.addEventListener('DOMContentLoaded',()=>{
        const cap=document.createElement('div');cap.textContent='•••   │   ◉';
        cap.style.cssText='position:fixed;z-index:999;right:10px;top:10px;width:104px;height:34px;line-height:32px;text-align:center;border-radius:19px;background:#0d152abf;color:white;pointer-events:none';
        document.body.append(cap);
      });
    },nickname);
    if(!old)await inject(p);
    if(old)await p.route('**/css/ui.css*',async route=>{
      // Emulate discarded declarations while keeping the archive's actual fallbacks.
      const css=fs.readFileSync(path.join(root,'css/ui.css'),'utf8');
      const body=css.replace(/@supports not \(width: min\(1px,\s*2px\)\)/,'@media all')
        .replace(/([;{])([a-z-]+:[^;{}]*(?:dvh|\b(?:min|max|clamp)\()[^;{}]*)(?=;|})/g,'$1');
      assert(body.includes('@media all')&&!body.includes('dvh'));
      await route.fulfill({body,contentType:'text/css'});
    });
    if(old)await p.addInitScript(()=>{
      window.tap={getMenuButtonBoundingClientRect:()=>({left:730,top:10,width:104,height:34,right:834,bottom:44})};
      const missing=[
        [Object,'hasOwn'],[Object,'fromEntries'],[Array.prototype,'at'],[String.prototype,'at'],
        [Object.getPrototypeOf(Uint8Array.prototype),'at'],[Array.prototype,'flat'],[Array.prototype,'flatMap'],
        [String.prototype,'replaceAll'],[Promise,'allSettled'],[Promise,'any'],[window,'AggregateError'],
        [Element.prototype,'replaceChildren'],[DocumentFragment.prototype,'replaceChildren'],
        [Element.prototype,'matches'],[Element.prototype,'closest'],
        [AbortSignal,'timeout'],[AbortSignal.prototype,'throwIfAborted'],[window,'structuredClone'],
        [Crypto.prototype,'subtle'],[Crypto.prototype,'randomUUID'],
        [HTMLDialogElement.prototype,'showModal'],[HTMLDialogElement.prototype,'close'],
        [CanvasRenderingContext2D.prototype,'roundRect'],[Blob.prototype,'stream'],[window,'DecompressionStream'],[window,'TransformStream']
      ];
      for(const [obj,key] of missing){
        delete obj[key];
        if(key in obj)throw Error('Failed to remove '+key);
      }
      window.removed=missing.length;
      Object.defineProperty(navigator,'userAgent',{value:'Mozilla/5.0 (Linux; Android 9; wv) Chrome/75 Mobile'});
    });
    await p.goto(origin+'/?admock=1&q=low&nolock=1');
    await p.waitForFunction(()=>window.__ready||window.__error);
    assert.equal(await p.evaluate(()=>window.__error),undefined);
    assert.equal(await p.evaluate(async legacy=>{
      if(!legacy)SG.game.opts.fpsCap=24;
      await document.fonts.ready;
      return SG.net.isTapBattle();
    },old),!old);
    return p;
  }
  const click=(p,selector)=>p.locator(selector).first().tap();
  async function check(p,key,photo){
    await p.waitForTimeout(300);
    await noCustomInput(p,key);
    if(key==='result'||key==='old-result')await checkReveal(p,key);
    const collisions=await p.evaluate(()=>{
      const cap=tap.getMenuButtonBoundingClientRect(),bad=[];
      const root=document.querySelector('dialog[open]')||document.querySelector('.ov2')||document;
      const controls=[...root.querySelectorAll('button,input,select,[role=button],.hit')];
      function rect(el){
        const style=getComputedStyle(el);
        if(style.visibility!=='visible'||style.pointerEvents==='none')return;
        let {left,right,top,bottom}=el.getBoundingClientRect();
        for(let node=el.parentElement;node;node=node.parentElement){
          const cs=getComputedStyle(node),r=node.getBoundingClientRect();
          if(cs.overflowY!=='visible'){top=Math.max(top,r.top);bottom=Math.min(bottom,r.bottom);}
          if(cs.overflowX!=='visible'){left=Math.max(left,r.left);right=Math.min(right,r.right);}
        }
        if(right>left&&bottom>top&&bottom>0&&top<innerHeight)return {left,right,top,bottom};
      }
      function overlap(el,a,other,b){
        if(el.matches('.radial')&&other.matches('.radial')){
          const dx=a.left+a.right-b.left-b.right,dy=a.top+a.bottom-b.top-b.bottom;
          return Math.hypot(dx,dy)<a.right-a.left+b.right-b.left+16;
        }
        return intersects(a,b);
      }
      const intersects=(a,b)=>a.right>b.left&&a.left<b.right&&a.top<b.bottom&&a.bottom>b.top;
      if(document.querySelector('#hud.painting .touch-paint-hud')&&document.documentElement.classList.contains('touch')){
        const timer=document.querySelector('#hud .plaque')?.getBoundingClientRect();
        if(timer?.width)for(const el of document.querySelectorAll('.paint-actions>*,.palette-close')){
          const box=el.getBoundingClientRect();
          if(box.width&&intersects(timer,box))bad.push(['timer',el.outerHTML.slice(0,68)]);
        }
      }
      const visible=controls.map(el=>[el,rect(el)]).filter(([,r])=>r);
      for(const [i,[el,r]] of visible.entries()){
        if(intersects(r,cap))bad.push(['capsule',el.outerHTML.slice(0,68),r]);
        for(const [other,o] of visible.slice(i+1))if(!el.contains(other)&&!other.contains(el)&&overlap(el,r,other,o))
          bad.push([el.outerHTML.slice(0,68),other.outerHTML.slice(0,68),r,o]);
      }
      return bad;
    });
    console.log(key,collisions);result.safe[key]=collisions.length;
    if(photo&&diagnostics)await p.screenshot({path:file(photo)});
    assert.deepEqual(collisions,[]);
  }
  const desktop={width:1280,height:720};
  async function both(p,key,photo){
    await check(p,key,photo);
    await p.setViewportSize(desktop);
    await p.evaluate(()=>{SG.game.opts.touch=false;SG.touch.refresh();});
    await check(p,key+'-desktop');
    await p.setViewportSize(viewport);
    await p.evaluate(()=>{SG.game.opts.touch=true;SG.touch.refresh();});
  }
  const phase=(p,name)=>p.waitForFunction(v=>SG.game.state?.phase===v,name);
  async function hd(){
    const mobile={viewport,deviceScaleFactor:2,hasTouch:true,isMobile:true,locale:'zh-CN',
      userAgent:'Mozilla/5.0 (Linux; Android 14; wv) AppleWebKit/537.36 Chrome/133 Mobile Safari/537.36'};
    const external=await browser.newPage(mobile);
    await external.goto(origin+'/?tapmock=1&shot=paint');
    await external.waitForSelector('#tap-gate');
    await external.keyboard.press('Escape');
    assert.equal(await external.locator('#tap-gate a').getAttribute('href'),'https://www.taptap.cn/app/1162490');
    assert.deepEqual(await external.evaluate(()=>[SG.platform.name,SG.platform.isTapBuild,SG.game.mode]),['taptap',true,'boot']);
    assert.equal(await external.evaluate(()=>typeof window.tap),'undefined');
    await noCustomInput(external,'gate');
    if(diagnostics)await external.screenshot({path:file('08_mobile_external_browser_gate')});
    result.externalGate=true;
    await external.close();
    const p=await browser.newPage(mobile);pages.push(p);
    p.setDefaultTimeout(20000);
    p.on('pageerror',e=>{errors.push(e.stack);console.log(e.stack);});
    p.on('console',m=>{if(m.type()==='error'){errors.push(m.text());console.log(m.text());}});
    await inject(p);
    await p.addInitScript(()=>{
      localStorage.setItem('cats.opts',JSON.stringify({quality:'low',shadows:false,post:false,res:.85,sfx:.6}));
      localStorage.setItem('cats.nickname','布丁');
      document.addEventListener('DOMContentLoaded',()=>{
        const cap=document.createElement('div');cap.textContent='•••   │   ◉';
        cap.style.cssText='position:fixed;z-index:999;right:10px;top:10px;width:104px;height:34px;line-height:32px;text-align:center;border-radius:19px;background:#0d152abf;color:white;pointer-events:none';
        document.body.append(cap);
      });
    });
    await p.goto(origin+'/?seed=7&nolock=1');
    await p.waitForFunction(()=>window.__ready||window.__error);
    assert.equal(await p.evaluate(()=>window.__error),undefined);
    assert.equal(await p.evaluate(()=>typeof window.__gunzipSync),'function');
    await p.evaluate(()=>document.fonts.ready);
    result.hd=await p.evaluate(()=>{
      const o=JSON.parse(localStorage.getItem('cats.opts')),P=SG.post;
      return {quality:o.quality,res:o.res,optsVer:o.optsVer,sfx:o.sfx,post:o.post,shadows:SG.room.sunLight.castShadow,
        width:P.width,height:P.height,hdr:P.hdr,environment:!!SG.scene.environment,samples:P.samples,
        fxaa:P.final.uFXAA.value,ao:P.final.uAO.value,bloom:P.final.uBloom.value,sharp:P.final.uSharp.value};
    });
    console.log('HD',result.hd);
    assert.deepEqual(result.hd,{quality:'high',res:1,optsVer:2,sfx:.6,post:true,shadows:true,width:1688,height:780,
      hdr:true,environment:true,samples:2,fxaa:false,ao:.31,bloom:.14,sharp:.28});
    const narrow={width:667,height:375};
    await check(p,'hd-title','00_mobile_hd_title_menu_and_fonts');
    await p.setViewportSize(narrow);await check(p,'small-title','small_title');await p.setViewportSize(viewport);
    const tap=sel=>click(p,sel);
    await tap('.party-links .shop');
    await p.waitForFunction(()=>document.querySelectorAll('.goods107 img[src]').length>=6);
    await check(p,'fitting');
    assert.deepEqual(await p.evaluate(()=>[SG.platform.config.overlookScore,SG.platform.config.wins,!!SG.platform.config.rewarded]),
      ['l1ugp4bg9zkxu0mu90','3ci8kp0j5ndwj6qybv',false]);
    await capture(p,'06_shop_iaa');
    const pic=()=>p.getAttribute('.mannequin','src'),image=await pic();
    await p.mouse.move(140,125);await p.mouse.down();await p.mouse.move(235,133,{steps:4});await p.mouse.up();
    await p.waitForFunction(v=>document.querySelector('.mannequin').src!==v,image);
    for(const [key,n] of Object.entries({cat:20,dog:12,skin:30,gear:32,arsenal:13})){
      await tap('[data-category='+key+']');
      assert.equal(await p.locator('.goods107 button').count(),n);
      for(let i=0;i<n;i+=6){
        await p.evaluate(k=>{const grid=document.querySelector('.goods107');grid.scrollTop=grid.children[k].offsetTop-grid.firstChild.offsetTop;},i);
        await p.waitForFunction(count=>document.querySelectorAll('.goods107 img[src]').length>=count,Math.min(n,i+6));
      }
      assert(await p.evaluate(()=>[...document.querySelectorAll('.goods107 img')].every(im=>im.src.startsWith('data:image/png')&&im.src.length>1200)));
      assert.equal(await p.evaluate(()=>new Set([...document.querySelectorAll('.goods107 img')].map(im=>im.src)).size),n,key+' must have distinct 3D previews');
      await noCustomInput(p,key);
    }
    await tap('[data-category=skin]');
    await tap('.buy107 .ad107');await tap('dialog[open]:last-of-type .cat');
    await tap('.buy107 .equip');
    assert.equal(await p.evaluate(()=>SG.party.outfit().skin),'skin0');
    await tap('[data-category=gear]');await tap('.buy107 .ad107');await tap('dialog[open]:last-of-type .cat');
    await tap('.buy107 .equip');
    await tap('[data-category=arsenal]');await tap('[data-item=candyGun]');
    await tap('.buy107 .ad107');await tap('dialog[open]:last-of-type .cat');await tap('.buy107 .equip');
    await tap('.fitting header button:not(.close)');await tap('dialog[open]:last-of-type .cat');
    await p.waitForFunction(()=>SG.party.claimed&&SG.party.data.coins===220);
    await tap('.boutique .close');
    await p.evaluate(()=>{
      SG.platform.tapAuthed=false;tap.requests=0;
      tap.login=()=>{tap.requests++;return Promise.reject(Error('declined'));};
    });
    await tap('.party-board');await p.waitForFunction(()=>tap.requests===1);
    await tap('.boutique .close');
    await tap('[data-act=mm-find]');
    assert.equal(await p.locator('.finder').count(),0);
    await tap('[data-act=mm-create]');
    await tap('[data-host="1"]');
    assert.equal(await p.evaluate(()=>tap.requests),3);
    assert.equal(await p.locator('[data-host].dog').getAttribute('data-host'),'0');
    assert.equal(await p.locator('.host input:visible,.host [data-map]').count(),0);
    await p.waitForTimeout(2200);
    assert(await p.evaluate(()=>{
      const map=document.querySelector('.map-picked').getBoundingClientRect();
      const start=document.querySelector('[data-act=hs-start]').getBoundingClientRect();
      return map.right<start.left && start.bottom<=innerHeight;
    }),'Both columns and CTA must fit the first screen');
    await check(p,'hd-create','00b_mobile_simplified_create_room');
    await p.setViewportSize(narrow);await check(p,'small-host','small_host');await p.setViewportSize(viewport);
    await tap('[data-act=pick-map]');
    assert.equal(await p.locator('dialog [data-map]').count(),6);
    await tap('[data-map=market]');
    await p.waitForFunction(()=>document.querySelector('.map-picked b').textContent===SG.i18n.t('market'));
    await tap('[data-act=pick-map]');await tap('[data-map=house]');
    await tap('[data-act=hs-start]');
    await p.waitForFunction(()=>!!SG.game.lobby);
    await checkLobby(p);
    await check(p,'hd-solo');
    await tap('.solo-rules');await p.waitForSelector('.hs[data-edit=solo]');
    await tap('[data-act=hs-back]');
    await p.evaluate(()=>{SG.game.toTitle();SG.game.start('dog');});
    async function fan(team,primary,count,diameter){
      await check(p,'hd-'+team);
      const buttons=await p.locator('.touch-keys:visible button:visible').evaluateAll(bs=>bs.map(b=>{
        const r=b.getBoundingClientRect();
        return [b.dataset.key||b.dataset.paintAct,r.width,r.height,getComputedStyle(b).borderRadius,!!b.querySelector('svg')];
      }));
      assert.equal(buttons.length,count);
      assert.deepEqual(buttons[0],[primary,diameter,diameter,'50%',true]);
      assert(buttons.slice(1).every(([,w,h,r,svg])=>svg&&w===h&&w>=50&&w<=54&&r==='50%'));
      await p.setViewportSize(narrow);await check(p,'small-'+team,'small_'+team);await p.setViewportSize(viewport);
    }
    assert.equal(await p.locator('.stage-banner:visible').count(),0);
    await fan('dog-prep','Left',2,86);
    assert.equal(await p.evaluate(()=>SG.game.me.c.outfit.gun),'candyGun');
    // Capture the actual archive's first-person view from inside the house.
    await p.evaluate(()=>{
      const g=SG.game;
      g.place('you',-5.99,0,-8.55,Math.PI/2);
      g.me.pitch=.161;g.step(g.state.left-18);
    });
    await p.waitForTimeout(200);
    await noCustomInput(p,'gate');
    assert.deepEqual(await p.evaluate(()=>[SG.i18n.lang,SG.room.sealed,SG.game.me.team,
      SG.scene.getObjectByName('glassGates').visible]),['zh-CN',true,'dog',true]);
    if(diagnostics)await p.screenshot({path:file('gateView')});
    await p.evaluate(()=>SG.game.step(SG.game.state.left-4.9));
    await p.waitForTimeout(100);
    await capture(p,'03_gate_door');
    await p.evaluate(()=>SG.game.step(SG.game.state.left-.15));
    await p.waitForFunction(()=>!SG.room.sealed&&SG.scene.getObjectByName('glassGates').children[0].children[0].position.y>0);
    await p.waitForFunction(()=>!SG.scene.getObjectByName('glassGates').visible);
    assert.equal(await p.evaluate(()=>SG.game.state.phase),'seek');
    await p.evaluate(()=>{const g=SG.game;g.place('you',-1.76,0,-3.35,2.51);g.me.pitch=.04;g.step(4);});
    await check(p,'hd-dog-seek','01_mobile_hd_dog_radial_buttons');
    // Position the actors via the game's test controls, then fire a normal pellet.
    const found=await p.evaluate(()=>{
      const g=SG.game,cat=g.ent('cat0');
      g.place('cat0',-1.76,0,-1.4,Math.PI);cat.c.setPose('sit');cat.c.settle();
      g.place('you',-1.76,0,-2.92,0);
      g.me.pitch=-.24;g.meowT=.06;g.step(.12);
      const delta=cat.c.center(new THREE.Vector3()).sub(SG.camera.position);
      g.me.yaw=Math.atan2(delta.x,delta.z);
      g.me.pitch=Math.atan2(delta.y,Math.hypot(delta.x,delta.z));g.step(.035);
      g.hudMouse(0,true);g.step(.145);g.paused=true;
      return g.state.players.cat0.out;
    });
    assert(found,'shot must catch the target');
    await p.waitForSelector('.caught107 b:visible');await p.waitForTimeout(210);
    await capture(p,'05_seek_catch');
    await p.evaluate(()=>{const g=SG.game;g.paused=false;g.state.left=.1;g.step(.78);});
    await p.waitForSelector('.podium107:visible');await check(p,'solo-result');
    await capture(p,'05b_result_podium');
    await p.evaluate(()=>SG.game.step(8.2));await checkLobby(p);
    await tap('.room-start .dog');await p.evaluate(()=>SG.game.step(1.1));
    await tap('.room-start .dog');await p.evaluate(()=>SG.game.step(3.3));await checkLobby(p);
    await tap('.room-start .dog');await p.evaluate(()=>SG.game.step(3.3));await phase(p,'prep');
    await p.evaluate(()=>{const g=SG.game;g.toTitle();g.start('cat');g.place('you',1.9,.012,.6,2.3);
      g.setPose('sit');Object.assign(g.cam,{yaw:2.5,pitch:.22,dist:2.3});g.step(.5);});
    await fan('cat','Space',5,84);
    await check(p,'hd-cat-prep','02_mobile_hd_cat_radial_buttons');
    await tap('[data-key=F]');
    await p.waitForFunction(()=>SG.game.paint.on);
    await check(p,'hd-paint');
    assert.equal(await p.locator('.paint-keys button:visible').count(),4);
    assert.equal(await p.locator('.paint-side [data-cm]:visible').count(),3);
    assert.equal(await p.locator('.quick-colors button:visible').count(),7);
    await p.setViewportSize(narrow);await check(p,'small-paint','small_paint');await p.setViewportSize(viewport);
    await p.waitForSelector('.paint-actions .aid svg');
    await p.evaluate(()=>{const g=SG.game;g.inspectPaint('front');g.step(.32);});
    await check(p,'hd-tools','03_mobile_chameleon_paint_ui');
    await capture(p,'04_hide_paint');
    assert.equal(await p.locator('.pp:visible,.paint-dock:visible,.touch-pad:visible,.quip:visible').count(),0);
    const act=k=>tap('[data-paint-act='+k+']'),undo=()=>p.evaluate(()=>SG.game.paint.undo.length);
    await tap('[data-cm="18"]');assert.equal(await p.evaluate(()=>SG.game.paint.size),.18);
    await tap('.quick-colors button:nth-child(3)');
    const cdp=await p.context().newCDPSession(p);
    const touch=(type,x,y)=>cdp.send('Input.dispatchTouchEvent',{type:'touch'+type,touchPoints:x?[{id:1,x,y}]:[]});
    const point=await p.evaluate(()=>{
      for(let i=0;i<=90;i+=6)for(const y of [195+i,195-i])if(SG.game.canPaintAt(422,y))return [422,y];
    });
    assert(point,'cat must be accessible at screen center');
    await touch('Start',...point);await touch('Move',point[0]+10,point[1]+5);await touch('End');
    assert.equal(await undo(),1);
    await act('undo');assert.equal(await undo(),0);
    await act('fill');await p.waitForFunction(()=>SG.game.paint.undo.length===1);
    await act('undo');await tap('.palette-btn');await act('mirror');assert(await p.evaluate(()=>SG.game.paint.mirror));
    await act('pattern');assert.equal(await p.evaluate(()=>SG.game.paint.pattern),'stripe');
    await act('brush');await tap('.palette-close');
    const yaw=await p.evaluate(()=>SG.game.cam.yaw);
    await touch('Start',145,170);await touch('Move',185,184);await touch('End');
    assert.notEqual(await p.evaluate(()=>SG.game.cam.yaw),yaw);assert.equal(await undo(),0);
    await act('pick');await touch('Start',192,135);await touch('Move',198,142);
    await p.waitForSelector('.loupe:visible');
    await p.evaluate(()=>window.addEventListener('pointerup',()=>{
      window.lastPreview=document.querySelector('.loupe b').textContent;
    },{capture:true,once:true}));
    await touch('End');
    const lit=await p.evaluate(()=>lastPreview);
    assert.deepEqual(await p.evaluate(()=>[SG.game.paint.tool,SG.game.paint.rgb]),['brush',lit.slice(1).match(/../g).map(v=>parseInt(v,16))]);
    await tap('.palette-btn');await act('stamps');
    assert.equal(await p.locator('.stamps button:visible').count(),6);
    assert((await p.locator('.pp').boundingBox()).width<=236);
    await check(p,'hd-palette','04_mobile_paint_color_popover_and_stamps');
    assert.match(await p.textContent('.pp span.hex-readout'),/^#[A-F0-9]{6}$/);
    await p.setViewportSize(narrow);await check(p,'small-palette','small_palette');await p.setViewportSize(viewport);
    await tap('.palette-close');
    assert.equal(await p.locator('.pp:visible').count(),0);
    await tap('.palette-btn');await act('stamps');await tap('[data-stamp=eyes]');
    assert.equal(await p.evaluate(()=>SG.game.paint.stamp),'eyes');
    assert.equal(await p.locator('.pp:visible').count(),0);
    await tap('.finish');assert(!await p.evaluate(()=>SG.game.paint.on));
    // Use the actual render targets but simulate a driver rejecting the first
    // N attempts. Restoring the WebGL function also tests the normal resize.
    result.probes=await p.evaluate(()=>{
      const post=SG.post,gl=post.renderer.getContext(),check=gl.checkFramebufferStatus.bind(gl),states=[];
      try{
        for(const reject of [1,2,3,0]){
          let count=0;
          gl.checkFramebufferStatus=target=>++count<=reject?gl.FRAMEBUFFER_INCOMPLETE_ATTACHMENT:check(target);
          post.setSize(844-reject,390,2,'high');
          states.push([count,post.hdr,post.samples,post.final.uFXAA.value]);
        }
      }finally{delete gl.checkFramebufferStatus;}
      return states;
    });
    assert.deepEqual(result.probes,[[2,true,0,true],[3,false,2,false],[4,false,0,true],[1,true,2,false]]);
    result.keyboard=[];
    for(const [side,speed] of [['cat',3.12],['dog',3.38]]){
      await p.evaluate(team=>{
        const g=SG.game;g.paused=true;g.toTitle();g.start(team);
        if(team==='dog'){g.skip();g.step(4);}
        g.step(.3);
      },side);
      for(const key of ['w','ArrowUp']){
        await p.evaluate(()=>{
          const g=SG.game;g.place('you',-.125,0,2.875,Math.PI);g.cam.yaw=0;g.me.velx=g.me.velz=0;
        });
        await p.keyboard.press(key);await p.keyboard.down(key);await p.keyboard.down('Shift');
        const actual=await p.evaluate(()=>{
          const g=SG.game;g.step(.45);
          return {speed:g.me.speed,stamina:g.me.stamina,touchSprint:g.touchSprint};
        });
        assert(Math.abs(actual.speed-speed)<.01&&!actual.touchSprint);
        if(side==='cat')assert.equal(actual.stamina,1);
        result.keyboard.push({side,key,...actual});
        await p.keyboard.up('Shift');await p.keyboard.up(key);
      }
    }
    await p.evaluate(()=>{const g=SG.game;g.toTitle();g.start('cat');g.paused=false;g.opts.fpsCap=22;});
    await p.waitForTimeout(1600);
    assert.equal(await p.evaluate(()=>SG.post.width),1688);
    for(const width of [1435,1266])await p.waitForFunction(w=>SG.post.width===w,width,{timeout:8000});
    assert.equal(await p.evaluate(()=>JSON.parse(localStorage['cats.opts']).res),1);
    result.dynScale=[1688,1435,1266];
    console.log('keyboard',result.keyboard,'dynamic widths',result.dynScale);
    assert.deepEqual(errors,[]);
    await p.close();pages.pop();
  }
  async function oldWebView(){
    const p=await client('小橘',true);
    const old=result.oldWebView=await p.evaluate(()=>({
      removed,platform:SG.platform.name,android:SG.platform.android,online:SG.net.canOnline(),
      subtle:!!crypto.subtle,ready:!!window.__ready,maps:SG.maps.length
    }));
    assert.deepEqual(old,{removed:26,platform:'taptap',android:true,online:false,subtle:false,ready:true,maps:5});
    assert.equal(await p.locator('[data-act=mm-find]:visible').count(),0);
    await check(p,'old-title','08_old_title');
    await click(p,'.party-links .shop');
    await check(p,'old-shop','09_old_shop');
    await click(p,'.boutique .close');
    await p.waitForSelector('.boutique',{state:'detached'});
    await click(p,'[data-act=mm-create]');
    assert.deepEqual(await p.locator('[data-host]').evaluateAll(nodes=>nodes.map(n=>[n.dataset.host,n.classList.contains('dog')])),[['0',true]]);
    assert.equal(await p.locator('.room-options:visible').count(),0);
    for(const size of [2,12,6]){
      await click(p,'[data-seats="'+size+'"]');
      assert.equal(await p.inputValue('.room-options [type=number]'),String(size));
    }
    await click(p,'[data-mode=basic]');
    await click(p,'[data-act=pick-map]');await click(p,'[data-map=gallery]');
    await check(p,'old-host','10_old_host');
    await click(p,'.host .more');await p.fill('[data-f=seek]','10');await click(p,'.host .more');
    let release;
    const hold=new Promise(resolve=>release=resolve);
    await p.route('**/maps/gallery.pack.json*',async route=>{await hold;await route.continue();});
    await click(p,'[data-act=hs-start]');
    try{
      await p.waitForSelector('.map-download[open]');
      await check(p,'old-download','11_old_download');
    }finally{release();}
    await p.waitForFunction(()=>SG.game.lobby&&SG.room.map==='gallery');
    old.seats=await p.evaluate(()=>SG.game.lobby.n);
    assert.equal(old.seats,6);
    await check(p,'old-lobby','12_old_lobby');
    await click(p,'.room-start .cat');await phase(p,'prep');
    assert.equal(await p.evaluate(()=>SG.game.state.order.length),6);
    await click(p,'.game-actions .vote');await phase(p,'seek');
    await p.waitForSelector('.corner .rank:not(.hide)',{state:'attached'});
    await check(p,'old-seek','13_old_seek');
    const gaps=await p.evaluate(()=>{
      const rect=sel=>document.querySelector(sel).getBoundingClientRect();
      return [rect('.touch-pad').top-rect('.minimap').bottom,rect('.touch-keys').top-rect('.sus').bottom];
    });
    assert(gaps.every(gap=>gap>=0),'Touch controls obscured: '+gaps);
    old.fps=await p.evaluate(async()=>{
      const start=performance.now(),frames=SG.game.frames;
      await new Promise(resolve=>setTimeout(resolve,2000));
      return +((SG.game.frames-frames)*1000/(performance.now()-start)).toFixed(1);
    });
    await p.waitForFunction(()=>SG.game.state.phase==='reveal',null,{timeout:60000});
    await check(p,'old-result','14_old_result');
    old.round='lobby → prep → seek → reveal';
    old.sizes=[old.seats];
    for(const [size,map] of [[2,'market'],[12,'street']]){
      await p.evaluate(()=>SG.game.toTitle());
      await click(p,'[data-act=mm-create]');
      await click(p,'[data-seats="'+size+'"]');
      await click(p,'[data-act=pick-map]');await click(p,'[data-map='+map+']');
      await click(p,'[data-act=hs-start]');
      await p.waitForFunction(id=>SG.game.lobby&&SG.room.map===id,map);
      assert.equal(await p.evaluate(()=>SG.game.lobby.n),size);await check(p,'party-'+size);
      await click(p,'.room-start .cat');await phase(p,'prep');
      assert.equal(await p.evaluate(()=>SG.game.state.order.length),size);
      old.sizes.push(size);
    }
    await p.evaluate(()=>SG.ui2.prepareMap('garden'));
    old.loaded=await p.evaluate(()=>SG.maps.filter(id=>SG.mapLoader.isLoaded(id)));
    assert.equal(old.loaded.length,5);
    assert.deepEqual(await p.evaluate(()=>attempts),{WebSocket:0,RTCPeerConnection:0});
    assert.deepEqual(errors,[]);
    await p.close();
    pages.pop();
  }
  try{
    if(!process.argv.includes('--online')&&!process.argv.includes('--old'))await hd();
    if(process.argv.includes('--hd'))return;
    if(!process.argv.includes('--online'))await oldWebView();
    if(process.argv.includes('--old'))return;
    const a=await client('布丁'),b=await client('团子');
    await both(a,'title');
    assert.equal(await a.textContent('.party-profile span.profile-name'),'布丁');
    assert(await a.isVisible('.party-profile .sync'));
    await a.evaluate(()=>{tap.getUserInfo=()=>Promise.resolve({nickName:'布丁',avatarUrl:'https://example.invalid/avatar.png'});});
    await click(a,'.party-profile .sync');
    await a.waitForSelector('.party-profile .avatar');
    await click(a,'[data-act=mm-options]');await check(a,'options');
    await click(a,'.privacy-link');await both(a,'privacy','06_privacy_modal');
    await click(a,'dialog .close');await click(a,'[data-act=op-back]');
    await click(a,'[data-act=mm-create]');
    assert(await a.isVisible('select.room-name'));
    await click(a,'[data-host="1"]');await capture(a,'01_create_join');await click(a,'[data-seats="2"]');
    assert.deepEqual(await a.locator('.room-name option').allTextContents(),['好友躲猫猫派对','周末双排专房','彩虹猫咪同乐会','快乐捉迷藏小屋']);
    assert.equal(await a.inputValue('select.room-name'),'好友躲猫猫派对');
    await check(a,'create-online');
    await a.setViewportSize({width:667,height:375});await check(a,'small-online');
    await a.setViewportSize(viewport);
    await a.selectOption('select.room-name',{index:1});
    await click(a,'.host .more');
    await check(a,'online-options');
    assert.equal(await a.locator('.room-options [type=checkbox]:visible').count(),2);
    await a.locator('.room-options [type=checkbox]').last().uncheck();
    await click(a,'.host .more');await click(a,'[data-act=pick-map]');await click(a,'[data-map=garden]');
    assert.equal(await a.locator('[data-host="2"]:visible,.room-options select:visible').count(),0);
    await both(a,'host','02_host_tapbattle');
    await click(a,'.treat');await click(a,'dialog .cat');
    await a.waitForFunction(()=>SG.party.allowed('garden'));
    await click(a,'.host .more');await a.fill('[data-f=seek]','10');await click(a,'.host .more');
    await click(a,'[data-act=hs-start]');
    await a.waitForFunction(()=>SG.game.net?.initialized);
    const {code,roomId}=await a.evaluate(()=>SG.game.net);
    assert.match(code,/^[A-HJ-NP-Z2-9]{5}$/);
    await click(a,'.hall107 .share');await click(a,'.tap-invite');
    assert.equal(await a.evaluate(()=>tap.shared.query),'room='+roomId+'&code='+code);
    await a.evaluate(()=>{tap.setClipboardData=o=>{tap.copied=o.data;o.success({});};});
    await click(a,'.copy-party');
    const phrase=await a.evaluate(()=>tap.copied);
    assert(phrase.includes(code));
    await a.evaluate(()=>{
      tap.setClipboardData=o=>o.fail(Error('denied'));
      Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async()=>{throw Error('denied');}}});
    });
    await click(a,'.copy-code');
    await a.waitForSelector('.party-invite .toast.on');
    await check(a,'invite');await click(a,'dialog .close');
    await click(b,'[data-act=mm-find]');await b.waitForSelector('.room-row.idle');
    assert.equal(await b.locator('.gear:visible,.tabs-pair:visible,.room-bar select:visible').count(),0);
    assert.equal(await b.locator('.address,.room-bar .code').count(),0);
    assert(await b.isVisible('.room-bar .match'));
    assert(await b.isVisible('.room-bar .paste-code'));
    assert((await b.innerText('.room-row.idle')).includes('周末双排专房'));
    await check(b,'find-mobile');
    await both(b,'find','03_find_quickmatch');
    await b.setViewportSize({width:667,height:375});await check(b,'small-find');await b.setViewportSize(viewport);
    for(const invalid of ['', '房号：ABC234']){
      await b.evaluate(data=>{tap.getClipboardData=o=>o.success({data});},invalid);
      await click(b,'.room-bar .paste-code');
      await b.waitForFunction(()=>document.querySelector('.finder [role=status]').textContent===SG.i18n.t('pasteHint'));
      await noCustomInput(b,'invalid paste');
    }
    await b.evaluate(data=>{tap.getClipboardData=()=>Promise.resolve({data});},phrase);
    await click(b,'.room-bar .paste-code');
    for(const p of pages)await p.waitForFunction(()=>SG.game.net?.players===2&&!!SG.game.lobby);
    for(const p of pages)assert.equal(await p.evaluate(()=>SG.room.map),'garden');
    await a.waitForSelector('.hall107 .count107:visible');
    await checkLobby(a);await checkLobby(b);
    await both(a,'lobby','04_lobby_duo_synced');await check(b,'guest');
    await b.evaluate(()=>SG.game.toTitle());await a.waitForFunction(()=>SG.game.net.players===1);
    const lists=await b.evaluate(()=>tap.battleStats.methods.filter(k=>k==='getRoomList').length);
    await b.evaluate(query=>tap.show({query}),await a.evaluate(()=>tap.shared.query));
    await b.waitForFunction(()=>SG.game.net?.players===2&&!!SG.game.lobby);
    assert.equal(await b.evaluate(()=>tap.battleStats.methods.filter(k=>k==='getRoomList').length),lists);
    await b.evaluate(()=>SG.game.toTitle());await a.waitForFunction(()=>SG.game.net.players===1);
    await click(b,'[data-act=mm-find]');await click(b,'.room-bar .match');
    for(const p of pages)await p.waitForFunction(()=>SG.game.net?.players===2&&!!SG.game.lobby);
    assert.equal(await b.evaluate(()=>SG.game.net.roomId),roomId);
    await b.evaluate(()=>SG.net.snapshot());
    await a.waitForFunction(()=>SG.game.ents.some(e=>e.pid!=='you'&&e.aligned));
    await a.evaluate(()=>SG.net.send({type:'wish',side:'cat'}));
    await click(b,'.room-start .dog');await click(a,'.room-start .dog');
    await a.waitForFunction(()=>SG.game.lobby?.autoAt>SG.game.simT);
    for(const p of pages)await phase(p,'prep');
    for(const p of pages)assert.equal(await p.locator('.touch-keys:visible button').count(),5);
    await both(a,'prep');await both(b,'hunter');
    assert.equal(await a.evaluate(()=>SG.game.me.team),'cat');
    await a.setViewportSize(desktop);
    await a.evaluate(()=>{SG.game.opts.touch=false;SG.touch.refresh();});
    await a.keyboard.press('t');await check(a,'quick-desktop');
    await a.setViewportSize(viewport);
    await a.evaluate(()=>{SG.game.opts.touch=true;SG.touch.refresh();});
    await a.keyboard.press('t');await check(a,'quick');
    assert.equal(await a.locator('.quips button:visible').count(),6);
    await a.keyboard.press('4');
    await b.waitForFunction(()=>document.querySelector('.mp-message').textContent.includes(SG.i18n.t('quip3')));
    await click(b,'.quip');await click(b,'.quips button:nth-child(2)');
    await a.waitForFunction(()=>document.querySelector('.mp-message').textContent.includes(SG.i18n.t('quip1')));
    for(const k of ['v','b'])await a.keyboard.press(k);
    await noCustomInput(a,'after-quick-chat');
    await click(a,'[data-key=F]');await a.waitForFunction(()=>SG.game.paint.on);
    const cdp=await context.newCDPSession(a);
    for(const [type,x,y] of [['touchStart',421,193],['touchMove',443,199],['touchEnd']])
      await cdp.send('Input.dispatchTouchEvent',{type,touchPoints:x?[{x,y,id:1}]:[]});
    await both(a,'paint','05_ingame_skin_quips');
    await click(a,'.finish');
    await b.evaluate(()=>decoded.length=0);
    assert.equal(await a.evaluate(()=>SG.party.pass('garden')),2);
    await click(b,'.game-actions .vote');
    for(const p of pages)await phase(p,'seek');
    await b.waitForFunction(()=>decoded.filter(([w,h])=>w===256&&h===256).length>=2&&SG.game.ents.some(e=>e.pid!=='you'&&e.aligned));
    result.atlases=await b.evaluate(()=>decoded.filter(([w,h])=>w===256&&h===256).slice(-2));
    assert.equal(await b.locator('.touch-keys:visible button').count(),4);
    await check(b,'seek');
    for(const p of pages)await phase(p,'reveal');
    await both(b,'result');await click(b,'.party-rewards .dog');
    await b.waitForSelector('.poster canvas');await both(b,'poster','07_result_poster');
    await checkPoster(b);
    await click(b,'.poster .close');
    for(const p of [a,b]){
      await p.waitForFunction(()=>SG.game.lobby&&SG.game.net?.players===2);
      assert.equal(await p.evaluate(()=>SG.game.net.roomId),roomId);
    }
    await click(a,'.room-start .cat');
    for(const p of [a,b])await phase(p,'prep');
    assert.equal(await a.evaluate(()=>SG.game.me.team),'dog');
    assert.equal(await b.evaluate(()=>SG.game.me.team),'cat');
    result.duoRotation=true;
    for(const p of [a,b])await p.evaluate(()=>SG.net.vote());
    for(const p of [a,b])await phase(p,'seek');
    for(const p of [a,b])await phase(p,'reveal');
    const seed=await b.evaluate(()=>SG.game.roomSeed);
    await a.evaluate(()=>SG.game.toTitle());
    await b.waitForFunction(()=>SG.game.net?.host&&SG.game.net.players===1);
    assert.deepEqual(await b.evaluate(()=>[SG.game.mode,SG.game.roomSeed,SG.game.net.roomId]),['play',seed,roomId]);
    result.migration=true;
    await b.waitForFunction(()=>SG.game.lobby&&SG.game.net?.host);
    assert.equal(await b.evaluate(()=>SG.game.net.roomId),roomId);
    await b.evaluate(()=>SG.game.toTitle());
    result.packets=[];
    for(const p of pages){
      const {stats,attempts}=await p.evaluate(()=>({stats:tap.battleStats,attempts}));
      network.rtc+=attempts.RTCPeerConnection;
      assert.equal(attempts.WebSocket,0);assert.deepEqual(stats.violations,[]);
      const calls=stats.calls,peak=Math.max(...calls.map(c=>calls.filter(x=>x.now>=c.now&&x.now<c.now+1000).length));
      const maxBytes=Math.max(...calls.map(c=>c.bytes)),chunks=calls.filter(c=>c.chunk).length;
      result.packets.push({calls:calls.length,properties:calls.filter(c=>c.name==='updateRoomProperties').length,peak,maxBytes,chunks});
      console.log(result.packets.at(-1));assert(peak<=11&&maxBytes<=1800&&chunks>0);
    }
    // A second, six-seat party with four independent TapBattle clients.
    await click(a,'[data-act=mm-create]');await click(a,'[data-host="1"]');
    await click(a,'[data-seats="6"]');await click(a,'[data-act=pick-map]');await click(a,'[data-map=house]');
    await click(a,'[data-act=hs-start]');await a.waitForFunction(()=>SG.game.net?.initialized&&SG.game.lobby);
    await click(a,'.hall107 aside button');
    await click(a,'.ad107');await click(a,'dialog:last-of-type .cat');await click(a,'.equip');
    await click(a,'.fitting .close');
    assert.equal(await a.evaluate(()=>SG.game.me.c.outfit.cat),'mecha');
    const joinQuery=await a.evaluate(()=>({room:SG.game.net.roomId,code:SG.game.net.code}));
    const c=await client('奶糖'),d=await client('可乐');
    for(const [p,breed] of [[b,'daifuku'],[c,'azuki'],[d,'tofu']]){
      await p.evaluate(query=>tap.show({query}),joinQuery);
      await p.waitForFunction(()=>SG.game.net?.initialized&&SG.game.lobby);
      await p.evaluate(key=>{SG.game.setBody(key,1);SG.net.move();},breed);
    }
    await a.waitForFunction(()=>SG.game.net.players===4);
    await click(d,'.enroll107');
    for(const p of [b,d,a])await click(p,'.room-start .dog');
    await a.waitForFunction(()=>SG.game.lobby.roster.actors.filter(a=>a.ready).length===2);
    await a.waitForTimeout(450);
    await check(a,'party-four');await capture(a,'02_waiting_lobby');
    await click(a,'.badge107');await click(a,'.room-start .dog');
    await click(c,'.room-start .dog');
    await a.waitForTimeout(400);
    await click(a,'.room-start .dog');await a.waitForFunction(()=>SG.game.lobby?.autoAt);
    await click(c,'.room-start .dog');await a.waitForFunction(()=>SG.game.lobby&&!SG.game.lobby.autoAt);
    await a.waitForTimeout(3100);await checkLobby(a);
    assert.deepEqual(network,{websocket:0,rtc:0,healthz:0,external:0});assert.deepEqual(errors,[]);
    console.log(JSON.stringify(result));
    if(diagnostics)fs.writeFileSync(path.join(out,'serverless.json'),JSON.stringify(result,null,2));
  }catch(err){
    for(const [i,page] of pages.entries())if(!page.isClosed()){
      console.log(await page.evaluate(()=>[window.__error,window.SG?.game?.state?.phase,document.body.innerText.slice(-400)]));
      if(diagnostics)await page.screenshot({path:file('debug-'+i),timeout:5000}).catch(()=>{});
    }
    throw err;
  }finally{
    await browser.close();server.close();fs.rmSync(tmp,{recursive:true,force:true});
  }
}
(process.argv.includes('--legacy')?run():serverless()).catch(e=>{console.error(e);process.exitCode=1;});
