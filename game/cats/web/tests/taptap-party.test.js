'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
const read=f=>fs.readFileSync(path.join(__dirname,'../src/'+f+'.js'),'utf8');
function fixture(coins=90){
  const local=new Map(),host=new Map([['cats.nickname','小蓝'],['cats.id','test-id'],['cats.lang','ja'],
    ['cats.opts','{"res":1}'],['cats.server','ws://localhost/ws']]);
  if(coins!==null)host.set('cats.party.v1',JSON.stringify({coins,items:{},records:[]}));
  const calls=[],events={},variables={};
  let now=100000000,options;
  const tap={
    getMenuButtonBoundingClientRect:()=>({left:730,bottom:44}),
    getStorageSync:k=>host.get(k),setStorageSync:(k,v)=>host.set(k,v),
    setUserCloudStorage:o=>calls.push(o.KVDataList),
    getLaunchOptionsSync:()=>({query:{room:'ABC23',region:'eu'}}),
    onShow:f=>tap.show=f,onHide:f=>tap.hide=f,
    onShareAppMessage:f=>tap.forward=f,
    createRewardedVideoAd:o=>{
      options=o;return {
        onClose:f=>tap.close=f,onError:f=>tap.error=f,
        load:()=>calls.push('load'),show:()=>tap.play()
      };
    },
    play:()=>tap.close({isEnded:true}),
    createInterstitialAd:()=>({show:()=>calls.push('interstitial')})
  };
  const g={mode:'title',pick:{cat:{breed:'mochi'}},opts:{},settings:{map:'house',mode:'basic',maxPlayers:6}};
  const ctx={tap,innerWidth:844,location:{search:'',href:'https://example.org/'},URLSearchParams,URL,crypto,
    setTimeout,clearTimeout,Date:{now:()=>now},navigator:{language:'en',userAgent:'Android; wv'},
    addEventListener(){},localStorage:{getItem:k=>local.get(k),setItem:(k,v)=>local.set(k,v)},
    document:{documentElement:{style:{setProperty:(k,v)=>variables[k]=v},classList:{add(){}}},
      addEventListener:(k,fn)=>events[k]=fn},
    SG:{game:g,ui2:{invite:p=>calls.push(p.toString())},ui:{toast(){}},room:{map:'house'}}};
  ctx.window=ctx;vm.createContext(ctx);
  for(const f of ['platform/adapter','platform/taptap-bridge','ui/i18n','platform/party-iaa'])
    vm.runInContext(read(f),ctx);
  return {ctx,local,host,calls,tap,g,P:ctx.SG.platform,A:ctx.SG.party,variables,events,
    advance:ms=>now+=ms,options:()=>options};
}
test('fresh players get 120 coins and saved balances including zero are preserved',()=>{
  for(const [coins,expected] of [[null,120],[0,0],[40,40]]){
    const {A,host,local}=fixture(coins);
    assert.equal(A.data.coins,expected);
    for(const store of [host,local])assert.equal(JSON.parse(store.get('cats.party.v1')).coins,expected);
  }
});
test('solo wishes cost once, survive fixed roles and clear only on a match',async()=>{
  const {A,g,local}=fixture(null);
  assert(!await A.wish('dog',true));
  g.lobby={on:false};
  assert(await A.wish('dog',true));
  assert.equal(A.data.coins,40);assert.equal(A.data.wish,'dog');
  assert(!await A.wish('cat',false));
  g.lobby=null;
  g.settings.mode='reverse';A.begin('fixed','house',false,'dog');
  assert.equal(A.data.wish,'dog');
  g.settings.mode='basic';A.begin('match','house',false,'dog');
  assert.equal(A.data.wish,null);
  assert.equal(JSON.parse(local.get('cats.party.v1')).wish,null);
  g.lobby={on:true};
  assert(await A.wish('cat',false));
  g.settings.mode='double';A.begin('double','house',false,'cat');
  assert.equal(A.data.wish,'cat');
  g.settings.mode='basic';A.begin('next','house',false,'cat');
  assert.equal(A.data.wish,null);assert.equal(A.data.coins,40);
});
test('a reward callback from a previous solo lobby cannot grant a wish',async()=>{
  const {A,g,tap}=fixture(null);
  g.lobby={};
  tap.play=()=>{g.lobby={};tap.close({isEnded:true});};
  assert(!await A.wish('cat',false));assert(!A.data.wish);
});
test('restore before locale and identity, mirror all six keys, back up party data',()=>{
  const {local,host,P,A,ctx,variables,calls}=fixture();
  assert.equal(P.getIdentity().nickname,'小蓝');assert.equal(ctx.SG.i18n.lang,'ja');
  assert.equal(A.data.coins,90);assert.equal(P.android,true);
  assert.deepEqual(variables,{'--tap-top':'52px','--tap-right':'124px'});
  assert.equal(host.size,6);
  for(const [key,v] of host){
    assert.equal(local.get(key),v);P.storage.setItem(key,'new');
    assert.equal(host.get(key),'new');assert.equal(local.get(key),'new');
  }
  assert.equal(calls.at(-1)[0].key,'cats.party.v1');
});
test('cold, warm, sceneParam and LAN forward, foreground only when both signals allow',()=>{
  const {ctx,P,calls,tap,g,events}=fixture();
  P.launch(new URLSearchParams());
  tap.show({query:{room:'DEF34',lan:1}});
  tap.show({query:{sceneParam:'room=GHI45&region=eu'}});
  assert.deepEqual(calls.slice(-3),['room=ABC23&region=eu','room=DEF34&lan=1','room=GHI45&region=eu']);
  g.net={code:'ABC23',region:'eu',players:3};
  assert.equal(tap.forward().query,'room=ABC23&region=eu');
  g.net.lan=true;assert.equal(tap.forward().query,'room=ABC23&lan=1');
  ctx.SG.audio={ctx:{suspend:()=>calls.push('mute'),resume:()=>calls.push('resume')}};
  tap.hide();assert.equal(calls.at(-1),'mute');ctx.document.hidden=true;tap.show({});
  assert.equal(calls.at(-1),'mute');ctx.document.hidden=false;events.visibilitychange();assert.equal(calls.at(-1),'resume');
});
test('native rewards require strict true, retry once, duplicate callback ignored, daily cap',async()=>{
  const {P,tap,options,calls,advance}=fixture();
  for(const value of [null,{},false,{isEnded:false},{isEnded:1}]){
    tap.play=()=>{tap.close(value);tap.close({isEnded:true});};
    assert.equal(await P.ads.showRewarded(),false);
  }
  assert.equal(options().orientation,'landscape');
  let i=0;tap.play=()=>{if(!i++)throw Error('retry');tap.close({isEnded:true});};
  for(let j=0;j<20;j++)assert.equal(await P.ads.showRewarded(),true);
  assert(calls.includes('load'));assert.equal(await P.ads.showRewarded(),false);
  advance(86400000);assert.equal(await P.ads.showRewarded(),true);
});
test('three completed views unlock cosmetics, free base items, 3 host rounds only',async()=>{
  const {A,tap}=fixture();
  assert(A.allowed('mochi')&&A.allowed('eyes'));
  for(const id of A.items){
    assert(!A.allowed(id));
    for(let i=1;i<=3;i++){await A.unlock(id,false);assert.equal(!!A.item(id).owned,i===3);}
  }
  tap.play=()=>tap.close({isEnded:false});
  assert(!await A.unlock('garden'));assert(!A.allowed('garden'));
  tap.play=()=>tap.close({isEnded:true});
  await A.unlock('gallery');A.begin('guest','gallery',false,'cat');assert.equal(A.pass('gallery'),3);
  for(let i=0;i<3;i++){
    A.begin('host'+i,'gallery',true,'dog');A.begin('host'+i,'gallery',true,'dog');
    assert.equal(A.pass('gallery'),2-i);
  }
  assert(!A.allowed('gallery'));
  A.data.coins=600;assert(await A.unlock('garden',true));assert.equal(A.pass('garden'),-1);
});
test('settlement, re-render and concurrent double claim are idempotent',async()=>{
  const {A,tap}=fixture();
  A.begin('a','house',true,'cat');
  const r=A.finish(true,15,0);
  assert.equal(A.finish(true,15,0),r);assert.equal(A.data.wins,1);
  tap.play=()=>tap.close({isEnded:false});assert(!await A.double(r));
  tap.play=()=>tap.close({isEnded:true});
  assert.deepEqual(await Promise.all([A.double(r),A.double(r)]),[true,false]);
  assert(!await A.double(r));assert.equal(A.data.coins,90+2*r.amount);
});
test('interstitial only on third return after 120s, 180s spacing, no active game or pending invite',async()=>{
  const {A,P,advance,g}=fixture();
  let n=0;
  function finish(count){
    while(count--){A.begin('r'+(++n),'house',true,'cat');A.finish(false,0,0);}
  }
  finish(3);assert(!await P.ads.showInterstitial());
  advance(120000);finish(2);assert(!await P.ads.showInterstitial());
  finish(1);assert(await P.ads.showInterstitial());assert(!await P.ads.showInterstitial());
  advance(179999);finish(3);assert(!await P.ads.showInterstitial());
  advance(1);finish(3);g.mode='play';assert(!await P.ads.showInterstitial());
  g.mode='title';finish(3);A.invite();assert(!await P.ads.showInterstitial());
  finish(3);assert(await P.ads.showInterstitial());
});
test('all party labels and quick replies have four translations',()=>{
  const {ctx}=fixture(),i=ctx.SG.i18n;
  const keys=[...read('ui/i18n').split('const table={')[1].split('"gallery":')[0].matchAll(/"([A-Za-z0-9]+)":/g)].map(m=>m[1]);
  assert(keys.length>=50);
  for(const k of keys){
    const row=Object.keys(i.languages).map(lang=>{i.set(lang);return i.t(k);});
    assert(row.every(s=>s&&s!==k));if(k.startsWith('quip'))assert(new Set(row).size>=3);
  }
});
test('protocol 2, PNG IHDR and VP8, VP8L, VP8X bounds, bad signatures, dimensions and lengths',async()=>{
  const {validSkin,PROTO_VERSION}=await import('../../server/room-server.js');
  assert.equal(PROTO_VERSION,2);
  const url=(b,type='webp')=>'data:image/'+type+';base64,'+b.toString('base64');
  function chunk(tag,n){
    const b=Buffer.alloc(18);b.write(tag);b.writeUInt32LE(10,4);
    if(tag==='VP8 '){b.writeUIntBE(0x9d012a,11,3);b.writeUInt16LE(n,14);b.writeUInt16LE(n,16);}
    if(tag==='VP8L'){b[8]=47;b.writeUInt32LE(n-1+((n-1)<<14),9);}
    if(tag==='VP8X'){b.writeUIntLE(n-1,12,3);b.writeUIntLE(n-1,15,3);}
    return b;
  }
  const web=(...chunks)=>{
    const b=Buffer.concat([Buffer.from('RIFF....WEBP'),...chunks]);b.writeUInt32LE(b.length-8,4);return b;
  };
  for(const n of [512,1024,256,0,513]){
    const ok=[512,1024].includes(n),png=Buffer.alloc(45);
    png.write('89504e470d0a1a0a0000000d49484452',0,'hex');png.writeUInt32BE(n,16);png.writeUInt32BE(n,20);png.write('IEND',37);
    assert.equal(validSkin(url(png,'png')),ok);png[12]=0;assert(!validSkin(url(png,'png')));
    if(!n)continue;
    for(const chunks of [[chunk('VP8 ',n)],[chunk('VP8L',n)],[chunk('VP8X',n),chunk('VP8 ',n)]]){
      const b=web(...chunks);assert.equal(validSkin(url(b)),ok);
      for(let i=0;i<b.length;i++)assert(!validSkin(url(b.subarray(0,i))));
      b.writeUInt32LE(0xffffffff,16);assert(!validSkin(url(b)));
    }
  }
  assert(!validSkin(url(web(chunk('VP8X',512),chunk('VP8L',1024)))));
  assert(!validSkin(url(web(chunk('VP8X',512)))));
  assert(!validSkin(url(Buffer.alloc(2621441))));
  assert(!validSkin(null));assert(!validSkin('data:image/webp;base64,!!'));
});
test('real socket: duo wishes, guest enters free, quick-chat cooldown, pass exhaustion, 16 seats',async t=>{
  const {createRoomServer}=await import('../../server/room-server.js');
  const service=createRoomServer(),{port}=await service.listen(0,'127.0.0.1');
  const clients=[];
  t.after(async()=>{for(const client of clients)client.close();await service.close();});
  async function open(request){
    const socket=new WebSocket('ws://127.0.0.1:'+port+'/ws');
    clients.push(socket);
    const queue=[];
    socket.onmessage=e=>queue.push(JSON.parse(e.data));
    const send=m=>socket.send(JSON.stringify({proto:2,...m}));
    socket.onopen=()=>send(request);
    const wait=async(type,predicate=()=>true)=>{
      const deadline=Date.now()+4000;
      while(Date.now()<deadline){
        const i=queue.findIndex(m=>m.type===type&&predicate(m));
        if(i>=0)return queue.splice(0,i+1).at(-1);
        await new Promise(resolve=>setTimeout(resolve,10));
      }
      throw Error('timeout '+type+' '+queue.at(-1)?.st?.phase);
    };
    return {send,wait,queue,...await wait('joined')};
  }
  const host=await open({type:'create',settings:{map:'garden',maxPlayers:2,partyPass:3,mode:'basic'}});
  host.send({type:'treat',map:'garden',pass:3});
  const guest=await open({type:'join',code:host.code});
  await guest.wait('notice',m=>m.reason==='treated');
  host.send({type:'wish',side:'cat'});guest.send({type:'wish',side:'dog'});
  guest.send({type:'quick',index:2});guest.send({type:'quick',index:5});
  await host.wait('quick',m=>m.index===2);
  for(let i=0;i<3;i++){
    host.send({type:'start'});
    const m=await host.wait('state',m=>m.st.phase==='prep');
    assert.equal(m.st.order.length,2);
    if(!i)assert.equal(m.st.players[host.id].team,'cat');
    host.send({type:'lobby'});await host.wait('state',m=>m.st.phase==='lobby');
  }
  host.send({type:'start'});await host.wait('notice',m=>m.reason==='passNeeded');
  assert(!guest.queue.some(m=>m.type==='quick'&&m.index===5));
  const large=await open({type:'create',settings:{map:'house',maxPlayers:16,mode:'team',bots:true}});
  large.send({type:'start'});
  const m=await large.wait('state',m=>m.st.phase==='prep');
  assert.equal(m.st.order.length,16);
  assert.equal(Object.values(m.st.players).filter(p=>p.bot).length,15);
  assert.equal(Object.values(m.st.players).filter(p=>p.team==='dog').length,8);
});
test('coin purchases, wish retained on conflict, free first aid, no charge after prep',async()=>{
  const {A,g,ctx}=fixture(),sent=[],fills=[];
  ctx.SG.net={send:m=>sent.push(m)};
  g.net={host:false};g.lobby={};
  assert(await A.wish('dog',true));assert.equal(A.data.coins,10);assert.equal(sent[0].side,'dog');
  assert(!await A.wish('cat',true));
  g.lobby=null;g.state={phase:'prep'};g.paint={on:true,opacity:1};
  g.suggest=()=>[[23,30,45]];g.fillAll=()=>fills.push(g.paint.opacity);
  ctx.SG.bus={emit(){}};ctx.SG.ui.show=()=>{};
  ctx.SG.ui.els={tools:{querySelector(){},style:{setProperty(){}}}};
  A.begin('one','house',false,'cat');assert.equal(A.data.wish,'dog');
  assert(await A.aid());assert(!await A.aid());assert.equal(A.data.coins,10);
  assert.equal(g.paint.pattern,'stripe');assert.deepEqual(fills,[.78]);
  A.begin('two','house',false,'dog');assert.equal(A.data.wish,null);
  assert(!await A.aid(true));A.data.coins=210;
  assert(await A.aid(true));assert.equal(A.data.coins,180);
  assert(await A.unlock('shades',true));assert(A.item('shades').owned);
  A.begin('three','house',false,'cat');g.state.phase='seek';assert(!await A.aid());
  assert.equal(A.data.coins,0);
});
