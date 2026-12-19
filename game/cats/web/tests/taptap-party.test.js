'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
const read=f=>fs.readFileSync(path.join(__dirname,'../src/'+f+'.js'),'utf8');
const boards={overlookScore:'l1ugp4bg9zkxu0mu90',wins:'3ci8kp0j5ndwj6qybv'};
function fixture(coins=90,config={}){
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
    createInterstitialAd:o=>{options=o;return {show:()=>calls.push('interstitial')};}
  };
  const g={mode:'title',pick:{cat:{breed:'mochi'}},opts:{},settings:{map:'house',mode:'basic',maxPlayers:6}};
  const ctx={tap,CATS_TAPTAP:config,innerWidth:844,location:{search:'',href:'https://example.org/'},URLSearchParams,URL,crypto,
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
test('H5 rewards omit adUnitId unless a unit is configured',async()=>{
  for(const rewarded of ['','reward-unit']){
    const {P,options}=fixture(90,{rewarded});
    assert(await P.ads.showRewarded());
    assert.equal(options().orientation,'landscape');
    if(rewarded)assert.equal(options().adUnitId,rewarded);
    else assert(!('adUnitId' in options()));
  }
});
test('submitScores sends nonnegative integers to the two configured TapTap boards',()=>{
  const {P,tap}=fixture(90,boards),sent=[];
  tap.getLeaderboardManager=()=>({submitScores:({scores})=>sent.push(structuredClone(scores))});
  P.submitScore({overlookScore:'12.6',wins:3.2,catches:10});
  P.submitScore({overlookScore:-4,wins:'invalid'});
  assert.deepEqual(sent,[
    [{leaderboardId:boards.overlookScore,score:13},{leaderboardId:boards.wins,score:3}],
    [{leaderboardId:boards.overlookScore,score:0},{leaderboardId:boards.wins,score:0}]
  ]);
});
test('friends merges scores and data by player without querying the public boards',async()=>{
  const {P,tap}=fixture(90,boards),requests=[];
  tap.getLeaderboardManager=()=>({loadLeaderboardScores:o=>{
    requests.push([o.leaderboardId,o.collection,o.maxSize]);
    if(o.leaderboardId===boards.overlookScore)o.success({scores:[{user:{openId:'a',nickName:'猫'},score:22}]});
    else o.success({data:[{player:{id:'a',nickname:'猫'},score:3},{id:'b',name:'狗',score:1}]});
  }});
  assert.deepEqual(structuredClone(await P.friends()),[{name:'猫',overlookScore:22,wins:3},{name:'狗',wins:1}]);
  assert.deepEqual(requests,[[boards.overlookScore,'friends',20],[boards.wins,'friends',20]]);
});
test('empty score friends and failed friend queries each retry once without collection',async()=>{
  const {P,tap}=fixture(90,boards),requests=[];
  tap.getLeaderboardManager=()=>({loadLeaderboardScores:async o=>{
    requests.push([o.leaderboardId,'collection' in o?o.collection:'public',o.maxSize]);
    if(o.collection){
      if(o.leaderboardId===boards.overlookScore)return {scores:[]};
      throw Error('friends denied');
    }
    return [{id:'a',name:'猫',score:o.leaderboardId===boards.overlookScore?18:2}];
  }});
  assert.deepEqual(structuredClone(await P.friends()),[{name:'猫',overlookScore:18,wins:2}]);
  for(const id of Object.values(boards))
    assert.deepEqual(requests.filter(([k])=>k===id),[[id,'friends',20],[id,'public',20]]);
});
test('failed public fallback preserves the other board',async()=>{
  const {P,tap}=fixture(90,boards);
  tap.getLeaderboardManager=()=>({loadLeaderboardScores:o=>{
    if(o.leaderboardId===boards.wins)throw Error('offline');
    return [{name:'猫',score:12}];
  }});
  assert.deepEqual(structuredClone(await P.friends()),[{name:'猫',overlookScore:12}]);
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
  const {A,P,advance,g,options}=fixture();
  let n=0;
  function finish(count){
    while(count--){A.begin('r'+(++n),'house',true,'cat');A.finish(false,0,0);}
  }
  finish(3);assert(!await P.ads.showInterstitial());
  advance(120000);finish(2);assert(!await P.ads.showInterstitial());
  finish(1);assert(await P.ads.showInterstitial());assert(!await P.ads.showInterstitial());
  assert.deepEqual({...options()},{});
  advance(179999);finish(3);assert(!await P.ads.showInterstitial());
  advance(1);finish(3);g.mode='play';assert(!await P.ads.showInterstitial());
  g.mode='title';finish(3);A.invite();assert(!await P.ads.showInterstitial());
  P.config.interstitial='interstitial-unit';
  finish(3);assert(await P.ads.showInterstitial());
  assert.deepEqual({...options()},{adUnitId:'interstitial-unit'});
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

// Isolated browser globals sharing the same origin and the actual mock manager.
function battleLab(t){
  const registry=new Map(),channels=new Set(),clients=[];
  class Channel{
    constructor(name){assert.equal(name,'cats.tapbattle.mock.v1');channels.add(this);}
    postMessage(data){
      for(const other of channels)if(other!==this)setImmediate(()=>other.onmessage({data:structuredClone(data)}));
    }
  }
  function open(name,secure=true){
    const webCrypto=secure?crypto:{getRandomValues:crypto.getRandomValues.bind(crypto)};
    const ctx={crypto:webCrypto,URLSearchParams,URL,performance,setTimeout,clearTimeout,setInterval,clearInterval,
      TextEncoder,atob,BroadcastChannel:Channel,innerWidth:844,location:{search:'?tapmock=1',href:'http://localhost/'},
      localStorage:{getItem:k=>registry.get(k),setItem:(k,v)=>registry.set(k,v)},navigator:{userAgent:''},
      addEventListener(){},document:{addEventListener(){},documentElement:{classList:{add(){}},style:{setProperty(){}}}},
      SGCore:require('../src/core/rules'),SG:{...require('../src/render/maps'),RULES:require('../data/rules.json'),
        i18n:{t:k=>k},mapLoader:{getEntry:()=>null,isLoaded:map=>map==='house'},ui2:{prepareMap:async map=>loaded.push(map)}}};
    const loaded=[],calls=[],messages=[],errors=[];
    ctx.window=ctx;vm.createContext(ctx);
    for(const f of ['platform/compat','platform/adapter','platform/taptap-bridge','net/tap-battle'])vm.runInContext(read(f),ctx);
    ctx.SG.platform.displayName=()=>name;
    const mgr=ctx.tap.getOnlineBattleManager();
    let listener;
    for(const [key,fn] of Object.entries(mgr))mgr[key]=o=>{
      if(key==='registerListener')listener=o;
      if(key==='connect')assert(listener);
      calls.push([key,o]);return fn(o);
    };
    const c={ctx,loaded,calls,messages,errors,mgr,get state(){return messages.findLast(m=>m.type==='state');}};
    c.client=ctx.SG.tapBattle.createClient({joined:m=>c.joined=m,receive:m=>messages.push(m),
      closed:e=>c.closed=e,report:e=>errors.push(e)});
    c.listener=listener;clients.push(c);return c;
  }
  t.after(()=>clients.forEach(c=>c.client.disconnect()));
  return open;
}
const until=async fn=>{
  const end=Date.now()+8000;
  while(!fn()){
    if(Date.now()>end)assert.fail('timeout '+fn);
    await new Promise(resolve=>setTimeout(resolve,20));
  }
};
test('TapBattle callbacks, exact schema, code lookup, direct card, password, kick, leave and match',async t=>{
  // Exercise password interoperability with a guest on an insecure origin.
  const open=battleLab(t),a=open('布丁'),b=open('团子',false);
  const code=await a.client.create({name:'派对',maxPlayers:16,map:'garden',password:'猫',partyPass:3});
  assert.match(code,/^[A-HJ-NP-Z2-9]{5}$/);assert.deepEqual(a.loaded,['garden']);
  const req=a.calls.find(([k])=>k==='createRoom')[1].data;
  assert.equal(req.roomCfg.name,'派对');assert.equal(req.roomCfg.type,'party');
  assert.equal(req.roomCfg.maxPlayerCount,16);assert.equal(req.playerCfg.customStatus,0);
  assert.equal(JSON.parse(req.playerCfg.customProperties).nickname,'布丁');
  assert(!req.roomCfg.customProperties.includes('猫'));
  const [room]=await b.client.list();
  assert.equal(room.locked,true);assert.equal(room.code,code);
  assert.equal(b.calls.at(-1)[1].data.limit,50);
  const id=room.roomId;
  assert.equal(a.ctx.SG.platform.card(a.joined).query,'room='+id+'&code='+code);
  await assert.rejects(b.client.join(code.toLowerCase(),'bad'),{reason:'wrong'});
  await b.client.join(code.toLowerCase(),'猫');
  assert(b.calls.some(([k,o])=>k==='getRoomList'&&o.data.limit===100&&o.data.offset===0&&o.data.roomType==='party'));
  assert.equal(b.calls.find(([k])=>k==='joinRoom')[1].data.roomId,id);
  await until(()=>b.state?.actors.length===2);
  const target=b.joined.tapPlayerId;
  a.client.send({type:'kick',id:b.joined.id});
  await until(()=>b.messages.some(m=>m.type==='kicked')||b.closed?.reason==='kicked');
  assert.equal(a.calls.find(([k])=>k==='kickRoomPlayer')[1].playerId,target);
  b.client.leave();
  const n=b.calls.length;
  await b.client.join(id,'猫');
  assert(!b.calls.slice(n).some(([k])=>k==='getRoomList'));
  await until(()=>b.state?.actors.some(p=>p.id===b.joined.id));
  a.client.leave();
  await until(()=>b.state.host===b.joined.id);
  assert.equal(b.state.actors.length,1);assert(b.messages.some(m=>m.reason==='newHost'));
  b.client.leave();
  await b.client.match({maxPlayers:6,name:'New'});
  const cfg=b.calls.find(([k])=>k==='matchRoom')[1].data.roomCfg;
  assert(!('name' in cfg));
  for(const c of [req.roomCfg,cfg])assert.equal(JSON.stringify(c.matchParams),'{"level":"1","score":"0"}');
  await until(()=>b.calls.some(([k,o])=>k==='updateRoomProperties'&&o.data.name==='New'));
  assert.deepEqual(a.errors,[]);assert.deepEqual(b.errors,[]);
});
test('TapBattle dual aliases, object payloads, echo and target filtering, quips only, native errors',async t=>{
  const open=battleLab(t),a=open('A'),b=open('B');
  await a.client.create({map:'house'});await b.client.match({maxPlayers:6});
  await until(()=>b.state);
  const l=b.listener;
  for(const pair of [['onPlayerEntered','playerEnterRoom'],['onPlayerLeft','playerLeaveRoom'],
    ['onRoomPropertiesChanged','onRoomPropertiesChange'],['onPlayerCustomPropertiesChanged','onPlayerCustomPropertiesChange'],
    ['onCustomMessageReceived','onCustomMessage']])for(const k of pair)assert.equal(typeof l[k],'function');
  const playerId=a.joined.tapPlayerId,me=b.joined.tapPlayerId;
  const msg={to:me,m:{type:'notice',reason:'once'}};
  l.onCustomMessageReceived({playerId,message:JSON.stringify(msg)});
  l.onCustomMessage({fromPlayerId:playerId,msg});
  l.onCustomMessage({fromPlayerId:me,msg});
  l.onCustomMessage({fromPlayerId:playerId,msg:{...msg,to:'other'}});
  assert.equal(b.messages.filter(m=>m.reason==='once').length,1);
  l.onRoomPropertiesChange({customProperties:{code:b.joined.code}});
  l.onPlayerCustomPropertiesChange({playerId,properties:{nickname:'A'}});
  const start=b.calls.length;
  for(const m of [{type:'chat',text:'free'},{type:'rtc',signal:'offer'},...[6,-1,0,5].map(index=>({type:'quick',index}))])b.client.send(m);
  await until(()=>a.messages.some(m=>m.type==='quick'));
  const sent=b.calls.slice(start).filter(([k])=>k==='sendCustomMessage').map(([,o])=>o.data.msg).join('');
  assert(!sent.includes('chat')&&!sent.includes('rtc')&&!sent.includes('"index":6'));
  assert.deepEqual(a.messages.filter(m=>m.type==='quick').map(m=>m.index),[0]);
  l.onBattleServiceError({code:2,msg:'PC'});l.onBattleServiceError({errno:3,errMsg:'mobile'});
  for(const errno of [15,20])l.onBattleServiceError({errno});
  assert.deepEqual(b.errors.map(e=>[e.code,e.msg]),[[2,'PC']]);
  l.onDisconnected({errno:4,errMsg:'bye'});assert.equal(b.closed.code,4);assert.equal(b.closed.msg,'bye');
});
test('TapBattle shared rolling 11/s under 60 Hz, UTF-8 batches, bounded reassembly and dual WebP',async t=>{
  const a=battleLab(t)('A'),api=a.ctx.SG.tapBattle;
  let now=0,id=0;
  const timers=new Map(),sent=[],received=[];
  a.ctx.setTimeout=(fn,ms)=>{timers.set(++id,{fn,at:now+ms});return id;};
  a.ctx.clearTimeout=i=>timers.delete(i);
  async function advance(end){
    while(timers.size){
      const [key,job]=[...timers][0];if(job.at>end)break;
      timers.delete(key);now=job.at;await job.fn();
    }
    now=end;
  }
  const rx=api.receiver('B',(from,m)=>received.push(m));
  const q=api.scheduler(async(name,{data})=>{
    const raw=data.msg??data.customProperties;
    assert(Buffer.byteLength(raw)<=1800);
    sent.push({at:now,raw,name});
    if(name==='sendCustomMessage'){
      if(data.type===1)assert.deepEqual([...data.receivers],['B']);else assert.equal(data.type,0);
      const p=JSON.parse(raw);
      if(p._b)assert(Buffer.byteLength(raw)<=1750);
      rx.read('A',p);
    }
  },assert.fail,()=>now);
  const webp=n=>{
    const b=Buffer.alloc(5120,n);b.write('RIFF');b.writeUInt32LE(b.length-8,4);b.write('WEBPVP8L',8);
    b.writeUInt32LE(b.length-20,16);b[20]=47;b.writeUInt32LE(511+(511<<14),21);
    return 'data:image/webp;base64,'+b.toString('base64');
  };
  const skin={type:'skin',alb:webp(1),orm:webp(2)};
  assert(api.validSkin(skin.alb)&&api.validSkin(skin.orm));
  assert(!api.validSkin(skin.orm.slice(0,-4)));
  q.enqueue({type:'quick',index:0});q.enqueue({type:'state',events:[{type:'hit'}]});
  q.enqueue(skin,'B');
  const large={type:'notice',name:'猫🐈"\\'.repeat(700)};q.enqueue(large,'B');
  for(let i=0;i<240;i++){
    if(i%17===0)q.update({customProperties:JSON.stringify({count:i})});
    q.enqueue({type:'move',i},'B');
    await advance((i+1)*1000/60);
  }
  await advance(7000);
  const peak=Math.max(...sent.map(s=>sent.filter(p=>p.at>=s.at&&p.at<s.at+1000).length));
  assert.equal(peak,11);
  assert(sent.some(s=>s.name==='updateRoomProperties'));
  assert(sent.some(s=>JSON.parse(s.raw)._b));
  assert.deepEqual(JSON.parse(JSON.stringify(received.find(m=>m.type==='skin'))),skin);
  assert.equal(received.find(m=>m.type==='notice').name,large.name);
  assert.equal(received.filter(m=>m.type==='move').at(-1).i,239);
  assert(received.filter(m=>m.type==='move').length<48);
  const before=received.length;
  const chunks=sent.map(s=>JSON.parse(s.raw)).filter(p=>p._c);
  rx.read('X',chunks[0]);rx.sweep('X');
  for(const part of chunks.slice(1).filter(p=>p._c===chunks[0]._c))rx.read('X',part);
  assert.equal(received.length,before);
  q.reset();
});
test('TapBattle 16-seat bot round, prep visibility, host migration keeps seed, actors and round clock',async t=>{
  const open=battleLab(t),a=open('A'),b=open('B');
  await a.client.create({maxPlayers:16,map:'house',bots:true,mode:'basic',seek:90});
  await b.client.join(a.joined.roomId);
  await until(()=>b.state);
  a.client.send({type:'wish',side:'cat'});b.client.send({type:'wish',side:'dog'});
  await until(()=>a.state.roster.some(p=>p.wish==='dog'));
  a.client.send({type:'start'});
  await until(()=>b.state.st.phase==='prep');
  assert.equal(b.state.st.order.length,16);
  assert(b.state.actors.every(p=>p.team==='dog'));
  assert.equal(b.state.actors[0].id,b.joined.id);
  a.client.send({type:'kick',id:b.joined.id});
  assert(!a.calls.some(([k])=>k==='kickRoomPlayer'));
  for(const c of [a,b])c.client.send({type:'vote',phase:'prep'});
  await until(()=>b.state.st.phase==='seek');
  const prev=b.state;assert.equal(prev.actors.length,16);
  a.client.leave();
  await until(()=>b.state.host===b.joined.id);
  assert.equal(b.state.roomSeed,prev.roomSeed);
  assert.equal(b.state.st.phase,'seek');
  assert.equal(b.state.st.players[a.joined.id].connected,false);
  assert.equal(b.state.actors.find(p=>p.id===b.joined.id).v.x,prev.actors.find(p=>p.id===b.joined.id).v.x);
  await until(()=>b.state.st.left<prev.st.left);
  assert.deepEqual(b.errors,[]);
});
test('TapBattle mock rejects byte and shared rate violations',async t=>{
  const a=battleLab(t)('A');
  await a.client.create({name:'test'});
  const mgr=a.mgr,failures=[];
  const send=msg=>mgr.sendCustomMessage({data:{msg,type:0},fail:e=>failures.push(e.errMsg)});
  send('猫'.repeat(683));
  for(let i=0;i<15;i++)send('{}');
  mgr.updateRoomProperties({data:{customProperties:'{}'},fail:e=>failures.push(e.errMsg)});
  assert.deepEqual(failures,['2048 bytes','15/sec']);
});
test('TapBattle hunter succeeds during prep without prior hider transforms, recovers a hidden clone',async t=>{
  const open=battleLab(t),a=open('A'),b=open('B'),c=open('C');
  await a.client.create({maxPlayers:3,mode:'basic',map:'house'});
  await b.client.join(a.joined.roomId);await until(()=>b.state);
  await c.client.join(a.joined.roomId);await until(()=>c.state);
  b.client.send({type:'wish',side:'dog'});
  await until(()=>a.state.roster.some(p=>p.wish==='dog'));
  a.client.send({type:'start'});
  await until(()=>c.state.st.phase==='prep');
  c.client.send({type:'clone',slot:1});
  await until(()=>c.state.actors.some(p=>p.id===c.joined.id&&p.clones.length===1));
  assert.equal(b.state.actors.length,1);
  assert.equal(b.state.actors[0].team,'dog');
  const seed=c.state.roomSeed;
  a.client.leave();
  await until(()=>b.state.host===b.joined.id&&c.state.host===b.joined.id);
  assert.equal(c.state.roomSeed,seed);
  await until(()=>c.state.actors.some(p=>p.id===c.joined.id&&p.clones.length===1));
  for(const client of [b,c])client.client.send({type:'vote',phase:'prep'});
  await until(()=>c.state.st.phase==='seek');
  assert.equal(c.state.actors.find(p=>p.id===c.joined.id).clones[0].slot,1);
  for(const client of [a,b,c])assert.deepEqual(client.errors,[]);
});
test('TapTap net blocks raw chat, microphone and RTC, even without a battle manager',async()=>{
  const {ctx,g}=fixture();
  let attempted=0;
  ctx.navigator.mediaDevices={getUserMedia(){attempted++;}};
  ctx.RTCPeerConnection=function(){attempted++;};ctx.isSecureContext=true;
  vm.runInContext(read('net/net'),ctx);
  const n=ctx.SG.net;
  n.init(g,{on(){}});
  g.net={peers:[]};
  for(const enabled of [false,true]){
    if(enabled)ctx.tap.getOnlineBattleManager=()=>assert.fail('voice started a room');
    assert.equal(n.isTapBattle(),enabled);
    n.send({type:'chat',text:'unsafe'});n.send({type:'rtc',signal:'request'});
    await n.voice('v');await n.voice('b');
    assert.equal(n.audioPeers().length,0);
  }
  assert.equal(attempted,0);
});
test('TapBattle all five modes, guest-free bot fill, map preload and host pass exhaustion',async t=>{
  const open=battleLab(t);
  for(const mode of ['basic','double','team','infection','reverse']){
    const a=open(mode);
    await a.client.create({map:'house',bots:true,maxPlayers:6,mode});
    await a.client.send({type:'settings',settings:{map:'gallery',partyPass:0}});
    assert.deepEqual(a.loaded,['gallery']);
    a.client.send({type:'start'});
    assert.equal(a.messages.at(-1).reason,'passNeeded');
    a.client.send({type:'treat',map:'gallery',pass:1});
    a.client.send({type:'wish',side:'cat'});
    a.client.send({type:'start'});
    const m=a.state;
    assert.equal(m.st.phase,'prep');assert.equal(m.st.order.length,6);
    assert.equal(m.settings.mode,mode);assert.equal(m.pass,0);
    assert.equal(m.st.players[a.joined.id].team,'cat');
    if(mode==='team')assert.equal(m.st.battle.half,1);
    if(mode==='reverse')assert.equal(m.settings.seek,90);
    if(mode==='double')assert.equal(m.actors.length,1);
    a.client.send({type:'lobby'});a.client.send({type:'start'});
    assert.equal(a.messages.at(-1).reason,'passNeeded');
    assert.deepEqual(a.errors,[]);a.client.leave();
  }
});

test('old WebView: non-enumerable shims, iterables, abort, clones and portable SHA-256',async()=>{
  const ctx={TextEncoder,DOMException,setTimeout,crypto:{subtle:crypto.subtle}};
  ctx.window=ctx;
  vm.createContext(ctx);
  vm.runInContext(`
    delete globalThis.crypto.subtle;
    delete window.globalThis;
    class AbortSignal {}
    class AbortController {
      constructor(){this.signal=new AbortSignal();}
      abort(reason){this.signal.aborted=true;this.signal.reason=reason;}
    }
    window.AbortSignal=AbortSignal;
    for(const [obj,key] of [[Object,'hasOwn'],[Object,'fromEntries'],[String.prototype,'at'],
      [Array.prototype,'at'],[Object.getPrototypeOf(Uint8Array.prototype),'at'],
      [Array.prototype,'flat'],[Array.prototype,'flatMap'],[String.prototype,'replaceAll'],
      [Promise,'allSettled'],[Promise,'any'],[window,'AggregateError'],[window,'structuredClone']])
      delete obj[key];
  `,ctx);
  vm.runInContext(read('platform/compat'),ctx);
  const run=code=>vm.runInContext(code,ctx);
  assert(run('globalThis===window && !crypto.subtle'));
  assert(run("!Object.keys(Array.prototype).includes('at') && !Object.keys(Object).includes('hasOwn')"));
  assert(run("Object.hasOwn(Object.fromEntries(new Map([['__proto__',4]])),'__proto__')"));
  assert(run("[,1,[2,[3]]].flat(2).join()==='1,2,3' && [1,,2].flatMap(x=>[x,x]).join()==='1,1,2,2'"));
  assert(run("[1,2].at(-1)===2 && '猫狗'.at(-2)==='猫' && new Uint16Array([7]).at(-1)===7"));
  assert(run("'a.a'.replaceAll('.','!')==='a!a' && 'ab'.replaceAll('',(_,i)=>i)==='0a1b2'"));
  assert.throws(()=>run("'cat'.replaceAll(/a/,'b')"),{name:'TypeError'});
  assert.equal(await run("Promise.any([Promise.reject(1),Promise.resolve(2)])"),2);
  await assert.rejects(run('Promise.any([])'),{name:'AggregateError'});
  assert.equal(await run("Promise.allSettled([1,Promise.reject('x')]).then(r=>r[0].value+r[1].reason)"),'1x');
  assert(run(`(()=>{
    const a={map:new Map(),bytes:new Uint8Array([1,2])};a.map.set(a,a.bytes);
    const b=structuredClone(a);
    return b!==a&&b.bytes.buffer!==a.bytes.buffer&&b.map.get(b)===b.bytes;
  })()`));
  assert.match(ctx.crypto.randomUUID(),/^[a-f0-9]{8}-(?:[a-f0-9]{4}-)4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/);
  const signal=run('AbortSignal.timeout(0)');
  signal.throwIfAborted();
  await new Promise(resolve=>setTimeout(resolve,10));
  assert.throws(()=>signal.throwIfAborted(),{name:'TimeoutError'});
  for(const data of ['', 'abc','猫躲狗找','x'.repeat(56),'ab'.repeat(200)]){
    assert.equal(ctx.SG.portableSha256(new TextEncoder().encode(data)),
      require('node:crypto').createHash('sha256').update(data).digest('hex'));
  }
});

test('TapTap without a manager or configured server rejects online requests before opening a socket',async()=>{
  const {ctx,tap,P}=fixture();
  let attempts=0;
  ctx.WebSocket=function(){attempts++;};
  vm.runInContext(read('net/net'),ctx);
  const n=ctx.SG.net;
  assert.equal(n.canOnline(),false);
  assert.throws(()=>n.list(),{reason:'noNet'});
  assert.throws(()=>n.join('ABCDE'),{reason:'noNet'});
  await assert.rejects(n.create({}),{reason:'noNet'});
  assert.equal(attempts,0);
  tap.getOnlineBattleManager=()=>({});
  assert(n.isTapBattle()&&n.canOnline());
  delete tap.getOnlineBattleManager;
  P.config.server='ws://localhost/ws';
  assert(n.canOnline());
  delete P.config.server;
  P.name='web';
  assert(n.canOnline());
  delete ctx.tap;
  ctx.CATS_TAPTAP={};
  vm.runInContext(read('net/net'),ctx);
  assert.equal(ctx.SG.net.canOnline(),false);
});

test('TapTap guests can watch a rewarded video before account consent and retry a declined login',async()=>{
  const {P,tap}=fixture();
  assert.equal(P.isTapBuild,true);
  assert.equal(P.tapAuthed,false);
  assert.equal(await P.ads.showRewarded(),true);
  let requests=0;
  tap.login=o=>{requests++;o.fail({errMsg:'declined'});};
  assert.deepEqual(await Promise.all([P.ensureTapAccount(),P.ensureTapAccount()]),[false,false]);
  assert.equal(requests,1);
  assert.equal(P.tapAuthed,false);
  tap.login=o=>{requests++;o.success({});};
  tap.getUserInfo=o=>o.success({userInfo:{nickName:'小蓝'}});
  assert.equal(await P.ensureTapAccount(),true);
  assert.equal(P.tapAuthed,true);
  assert.equal(await P.ensureTapAccount(),true);
  assert.equal(requests,2);
});

test('generated mobile rules match the canonical walk and patrol speeds',()=>{
  const rules=require('../data/rules.json'),ctx={window:{}};
  vm.runInNewContext(fs.readFileSync(path.join(__dirname,'../data/rules.js'),'utf8'),ctx);
  assert.deepEqual(JSON.parse(JSON.stringify(ctx.window.SG_RULES)),rules);
  assert.deepEqual([rules.cat.walkSpeed,rules.dog.speed,rules.bot.patrolSpeed],[3.12,3.38,3.4]);
});

// Exercise the browser closures with the production map data, without WebGL.
function section(source,start,end){
  const i=source.indexOf(start),j=source.indexOf(end,i);
  assert(i>=0&&j>i,start);
  return source.slice(i,j);
}
const maps=require('../src/render/maps'),rules=require('../data/rules.json');
test('five prep zones exclude cats and props and admit nine unobstructed hunter pads',()=>{
  const expected={house:[-12.95,-4.05,-10.95,-.12],market:[-13.55,-6.4,-13.55,-8.25],
    street:[-3.45,3.45,-12.65,-6.4],gallery:[-2.45,4.75,5.35,10.65],garden:[-3.95,4.5,5.35,11.75]};
  for(const [id,[x0,x1,z0,z1]] of Object.entries(expected)){
    const L=maps.layouts[id];
    assert.deepEqual(L.entry,{x0,x1,z0,z1});
    assert(!maps.inEntry(x0,z1-.1,id)&&!maps.inEntry(x1-.1,z0,id));
    assert.equal(L.gates.length,id==='house'?2:4);
    for(const g of L.gates)assert(g.wall&&g.noClimb&&g.y1>=L.ceiling);
    if(id==='house')assert.deepEqual(L.gates.map(g=>[g.x0,g.z0,g.x1,g.z1]),
      [[-4.08,-9.8,-4.02,-7.3],[-9.85,-.15,-7.45,-.09]]);
    for(const [x,z] of [L.start,...L.spots,...L.hide])assert(!maps.inEntry(x,z,id));
    for(let i=0;i<9;i++){
      const [x,z,y]=maps.dogPad(i,id);
      assert(maps.inEntry(x,z,id));
      assert(!maps.pushOut(L.blocks.concat(L.gates),x,z,rules.dog.bodyRad,y+.24,y+1.48,[],null,null,.24));
    }
    for(const {x,z} of maps.randomClusters(id,104))assert(!maps.inEntry(x,z,id));
  }
});
test('tuck restores by the house table and wall, never through a wall or a low ceiling',()=>{
  const plan=maps.layouts.house,platforms=plan.blocks.slice(),messages=[];
  const room={plan,platforms},me={team:'cat',standR:.32,standH:1,step:rules.move.stepUp,
    c:{setPose(pose){this.pose=pose;}}};
  const G={me,paint:{on:false}},SG={...maps,ui:{toast:s=>messages.push(s)},i18n:{t:k=>k}};
  const source=read('game');
  vm.runInNewContext(section(read('render/room'),'function groundAt(x, z, y, rad)','/* ---- small rigid-body')+
    'Object.assign(room,{groundAt,blocked,segWalls,segSolid:(...args)=>segWalls(...args,true)});'+
    section(source,'function pushOut(x,z,r','function moveEnt(')+
    section(source,'function standSpace(me)','G.rotateCatPose='),
    {G,SG,room,platforms,bounds:plan.bounds,base:()=>0,RULES:rules,bus:{emit(){}}});
  function tuck(x,z){
    Object.assign(me,{x,z,y:0,h:.47,velx:1,velz:1});me.c.pose='tuck';
  }
  for(const [x,z] of [[-2.37,5.29],[-3.22,3.58]]){
    tuck(x,z);
    assert(room.blocked(x,z,0,.32,me.step,1));
    assert.equal(G.setPose('stand'),true,[x,z].join());
    assert.equal(me.c.pose,'stand');
    assert.deepEqual([...me.good],[me.x,me.y,me.z]);
    const d=Math.hypot(me.x-x,me.z-z);
    assert(d>.001&&d<=.580001&&!room.blocked(me.x,me.z,me.y,.32,me.step,1));
    assert.equal(room.segWalls(x,.12,z,me.x,.12,me.z),1);
    assert.equal(Math.hypot(me.velx,me.velz),0);
  }
  tuck(-2.37,4.67);
  assert.equal(G.setPose('stand'),false);
  assert.equal(me.c.pose,'tuck');
  assert.deepEqual(messages,['headLowTip']);
  tuck(-2.37,5.29);
  platforms.push({x0:-3,x1:-1,z0:5.4,z1:5.41,y0:0,y1:2,wall:true,noTop:true});
  assert.equal(G.setPose('stand'),false);
});
test('host and server accept low-to-standing sweep, reject blocked endpoint and sealed gates',()=>{
  const server=fs.readFileSync(path.resolve(__dirname,'../../server/room-server.js'),'utf8');
  for(const source of [read('net/tap-battle'),server]){
    const move=vm.runInNewContext(section(source,'function movement(','// Validate container')+'movement',
      {D:maps,SG:{RULES:rules},defaults:rules,poses:['stand','tuck'],clamp:(x,a,b,d=a)=>Number.isFinite(x)?Math.max(a,Math.min(b,x)):d});
    const L=maps.layouts.house,old={x:-2.37,y:0,z:5.29,yaw:0,pose:'tuck',height:.47};
    const stand={...old,pose:'stand',height:1,z:5.56};
    assert.equal(move(old,stand,.05,L,true,true).pose,'stand');
    assert.equal(move(old,{...stand,z:5.42},.05,L,true,true),old);
    const dog={...stand,x:-4.6,z:-8.5},exit={...dog,x:-3.45};
    assert.equal(move(dog,exit,.2,L,false,true),dog);
    assert.equal(move(dog,exit,.2,L,false,false).x,exit.x);
  }
});
test('prep to seek shuts cat paint, wheel, picker and practice range before phase notification',()=>{
  const G={state:{phase:'seek',players:{you:{}},mode:'basic'},me:{team:'cat'},cam:{},ents:[],decoys:[],
    paint:{on:true},setPaintMode(on){this.paint.on=on;}};
  const room={sealed:true,seal(on){this.sealed=on;}},els={pw2:{},bp:{}},E={pw:{}};
  const handlers={},bus={on:(k,f)=>handlers[k]=f,emit:(k,d)=>handlers[k]?.(d)};
  const ui=read('ui/ui2');
  bus.on('phase',()=>{
    assert.equal(G.paint.on,false);assert.equal(room.sealed,false);
    for(const panel of [els.pw2,E.pw,els.bp])assert.equal(panel.visible,false);
  });
  vm.runInNewContext(section(ui,'function closeWheel()','function poseBar()')+
    section(ui,"bus.on('clearPanels',","bus.on('phase',clearPanels)")+
    section(read('game'),'function changePhase(','/* bots choose a spot')+"onEvent({type:'phase',phase:'seek'});",
    {G,room,els,E,show:(e,on)=>e.visible=on,bus,clearInterval,splats:null,cats:()=>[],dogsOf:()=>[],rnd:()=>0});
  assert.equal(els.pw2.visible,false);
});

test('TapTap room codes accept complete IDs, short codes and all localized invites only',()=>{
  const parse=vm.runInNewContext(section(read('ui/ui2'),'function extractRoomCode','async function openFind')+'extractRoomCode');
  for(const [text,expected] of [
    [' room_xxxx ','room_xxxx'],['abc23','ABC23'],['房号: ABC23','ABC23'],
    ['来《猫躲狗找》开黑，房号：room_aB-12','room_aB-12'],
    ['',''],[null,''],['random text',''],['ABC230',''],['房号：ABCDEZ',''],
    ['房号: O0I11',''],['room_',''],['room_'+'a'.repeat(28),'']
  ])assert.equal(parse(text),expected,text);
  const {ctx}=fixture(),i18n=ctx.SG.i18n;
  for(const lang of Object.keys(i18n.languages)){
    i18n.set(lang);
    for(const key of ['tapPhrase','tapCaption','inviteText'])assert.equal(parse(i18n.t(key,'ABC23')),'ABC23',lang+' '+key);
  }
});

test('TapTap clipboard uses callbacks and promises before browser fallback',async()=>{
  const {tap,P,ctx}=fixture();
  let saved;
  ctx.navigator.clipboard={readText:async()=>'XYZ23',writeText:async v=>{saved='web '+v;}};
  tap.getClipboardData=o=>{queueMicrotask(()=>o.success({data:'ABC23'}));};
  tap.setClipboardData=async o=>{saved='tap '+o.data;};
  assert.equal(await P.readClipboard(),'ABC23');
  await P.writeClipboard('ABC23');assert.equal(saved,'tap ABC23');
  tap.getClipboardData=()=>Promise.reject(Error('denied'));
  tap.setClipboardData=o=>o.fail(Error('denied'));
  assert.equal(await P.readClipboard(),'XYZ23');
  await P.writeClipboard('XYZ23');assert.equal(saved,'web XYZ23');
});

test('TapTap DOM stays text-free through menus, joining, play and results; web fields still work',async t=>{
  const {chromium}=require('playwright');
  const service=(await import('../../server/room-server.js')).createRoomServer();
  const {port}=await service.listen(0,'127.0.0.1');
  t.after(()=>service.close());
  const browser=await chromium.launch({args:process.platform==='darwin'?['--use-angle=metal','--enable-gpu','--ignore-gpu-blocklist']:['--enable-unsafe-swiftshader']});
  t.after(()=>browser.close());
  const errors=[];
  async function open(tap){
    const page=await browser.newPage({viewport:tap?{width:667,height:375}:{width:1280,height:720},hasTouch:tap,isMobile:tap,locale:'zh-CN'});
    page.setDefaultTimeout(12000);
    page.on('pageerror',e=>errors.push(e.message));
    page.on('dialog',d=>{errors.push(d.type());d.dismiss();});
    if(tap)await page.addInitScript(()=>{
      window.unexpected=[];
      // Catch short-lived fallbacks even if removed before the next page check.
      const forbidden='textarea,[contenteditable],input:not([type=number]):not([type=checkbox]):not([type=range]):not([type=radio]):not([type=hidden]),input.chat';
      new MutationObserver(records=>{
        for(const change of records)for(const el of change.addedNodes){
          if(el.nodeType===1&&(el.matches(forbidden)||el.querySelector(forbidden)))unexpected.push(el.tagName);
        }
      }).observe(document,{subtree:true,childList:true});
    });
    await page.goto('http://127.0.0.1:'+port+'/?nolock=1&q=low'+(tap?'&tapmock=1':''));
    await page.waitForFunction(()=>window.__ready||window.__error);
    assert.equal(await page.evaluate(()=>window.__error),undefined);
    return page;
  }
  const p=await open(true);
  const click=selector=>p.locator(selector).first().click();
  async function check(screen){
    assert.deepEqual(await p.evaluate(()=>[
      document.querySelectorAll('textarea, [contenteditable], input:not([type=checkbox]):not([type=radio]):not([type=range]):not([type=number]):not([type=hidden])').length,
      !document.querySelector('input.chat'),unexpected
    ]),[0,true,[]],screen);
    assert.deepEqual(errors,[],screen);
  }
  await check('title');
  await p.evaluate(()=>{tap.getUserInfo=async()=>({nickName:'很长很长的彩虹派对猫咪昵称',avatarUrl:'https://example.invalid/avatar.png'});});
  await click('.party-profile .sync');
  await p.waitForFunction(()=>document.querySelector('.profile-name').textContent.includes('彩虹'));
  assert(await p.locator('.profile-name').evaluate(el=>el.scrollWidth>el.clientWidth&&getComputedStyle(el).textOverflow==='ellipsis'));
  for(const [width,height] of [[844,390],[667,375]]){
    await p.setViewportSize({width,height});
    assert(await p.evaluate(()=>document.querySelector('.party-profile').getBoundingClientRect().right<
      document.querySelector('.logo').getBoundingClientRect().left),'nickname overlaps logo at '+width);
    await check('sync '+width);
  }
  await click('[data-act=mm-options]');
  for(const tab of ['users','friends','audio','video','general','faq']){
    await click('[data-tab='+tab+']');await check('options '+tab);
  }
  await click('[data-act=op-back]');
  await click('.party-links .shop');await check('shop');
  for(const tab of ['cat','dog','skin','gear','arsenal']){
    await click('[data-category='+tab+']');await check('shop '+tab);
  }
  await click('.boutique .close');
  await click('[data-act=mm-create]');await check('solo');
  await click('[data-host="1"]');await p.selectOption('.room-name',{index:3});
  for(const lang of ['zh-TW','ja','en','zh-CN']){
    await p.evaluate(lang=>SG.i18n.set(lang),lang);
    assert(await p.evaluate(()=>{
      const name=document.querySelector('select.room-name');
      return name.options.length===4&&name.value===SG.i18n.t('roomHappy')&&name.offsetWidth>0;
    }));
    await check('create '+lang);
  }
  await click('.host .more');await check('online rules');
  assert.equal(await p.locator('.room-options [type=checkbox]:visible').count(),2);
  await click('[data-host="0"]');
  assert.equal(await p.locator('select.room-name:visible,.room-options [type=checkbox]:visible').count(),0);
  await click('[data-host="1"]');await click('.host .more');
  await p.evaluate(()=>{SG.net.create=async opts=>{window.created=opts;};});
  await click('[data-act=hs-start]');
  assert.deepEqual(await p.evaluate(()=>[created.name,created.password,created.bots,created.public]),['快乐捉迷藏小屋','',true,true]);
  await p.evaluate(()=>{
    SG.net.list=async()=>[{roomId:'room_mock',map:'house',mode:'basic',code:'ABC23',name:'派对',phase:'lobby',players:1,maxPlayers:2,proto:SG.net.PROTO_VERSION,locked:true}];
    SG.net.join=async code=>{window.joinedCode=code;throw Object.assign(Error(),{reason:'required'});};
    Object.defineProperty(navigator,'clipboard',{value:{readText:async()=>{throw Error('denied');}}});
  });
  await click('[data-act=mm-find]');await check('find');
  await p.evaluate(()=>SG.i18n.set('en'));await p.waitForSelector('.room-row.idle');
  await click('.room-bar .renew');await click('.room-row.idle button');
  const status=key=>p.waitForFunction(k=>document.querySelector('.finder [role=status]').textContent===SG.i18n.t(k),key);
  await status('noPasswordRoom');await check('locked room');
  await click('.paste-code');await status('pasteHint');await check('clipboard denied');
  await p.evaluate(()=>{tap.getClipboardData=o=>o.success({data:'房号：room_Xyz-42'});});
  await click('.paste-code');await status('noPasswordRoom');
  assert.equal(await p.evaluate(()=>joinedCode),'room_Xyz-42');
  await check('password challenge');await click('.find-box .back');
  await click('[data-act=mm-create]');await click('[data-host="0"]');await click('[data-act=hs-start]');
  await p.waitForFunction(()=>!!SG.game.lobby);await check('lobby');
  await p.evaluate(()=>{SG.game.toTitle();SG.game.start('cat');});
  await check('prep');await p.keyboard.press('Escape');await p.waitForSelector('.pause-panel');
  await check('pause');await click('[data-act=resume]');
  await p.keyboard.press('t');assert.equal(await p.locator('.quips button:visible').count(),6);
  await check('quick chat');await click('.quips button');
  await p.keyboard.press('f');await click('.palette-btn');
  await p.evaluate(()=>SG.ui.P.setRGB([17,34,51]));
  assert.equal(await p.textContent('.hex-readout'),'#112233');await check('paint');
  await click('.palette-close');await click('.finish');
  await p.evaluate(()=>{SG.game.skip();SG.game.step(.3);});assert.equal(await p.evaluate(()=>SG.game.state.phase),'seek');await check('seek');
  await p.evaluate(()=>{SG.game.toTitle();SG.game.SHOTS.reveal();});assert.equal(await p.evaluate(()=>SG.game.state.phase),'reveal');await check('reveal');
  await p.close();

  const web=await open(false);
  await web.fill('.party-profile input','Mochi');await web.locator('.party-profile input').blur();
  assert.equal(await web.evaluate(()=>SG.platform.getIdentity().nickname),'Mochi');
  await web.click('[data-act=mm-create]');
  await web.fill('input.room-name','Friends');await web.fill('.host [type=password]','test');
  await web.click('[data-act=hs-back]');await web.click('[data-act=mm-find]');
  await web.fill('.room-bar .code','abc23');assert.equal(await web.inputValue('.code'),'ABC23');
  await web.click('.finder .gear');assert(await web.isVisible('.address input'));
  await web.click('.find-box .back');await web.evaluate(()=>SG.game.start('cat'));
  await web.keyboard.press('t');await web.fill('input.chat','hello');await web.keyboard.press('Enter');
  await web.keyboard.press('f');await web.fill('.prev input','#112233');
  assert.deepEqual(await web.evaluate(()=>SG.ui.P.getRGB()),[17,34,51]);
  assert.deepEqual(errors,[]);
});

test('TapTap defaults to Simplified Chinese except explicit traditional locales and saved preferences',()=>{
  function language(locale,saved,platform={name:'taptap'}){
    const SG={platform:{...platform,storage:{getItem:()=>saved,setItem:(k,v)=>saved=v}}};
    vm.runInNewContext(read('ui/i18n'),{window:{SG},navigator:{language:locale},document:{documentElement:{}}});
    return SG.i18n.lang;
  }
  for(const locale of ['en-US','ja-JP','','zh','zh-Hans','zh-hantx',undefined]){
    assert.equal(language(locale),'zh-CN');
    assert.equal(language(locale,null,{name:'web',isTapBuild:true}),'zh-CN');
  }
  for(const locale of ['zh-Hant-TW','zh-TW','zh-HK','zh-mo'])assert.equal(language(locale),'zh-TW');
  assert.equal(language('en-US','ja'),'ja');
  assert.equal(language('zh-TW','en'),'en');
  assert.equal(language('en-US',null,{name:'web'}),'en');
});

test('decodePack works without any streams and recovers from a broken native gzip implementation',async()=>{
  const {gzipSync,gunzipSync}=require('node:zlib');
  const mesh=gzipSync(JSON.stringify({vertices:123})).toString('base64');
  for(const broken of [false,true]){
    let calls=0;
    const SG={unityPacks:{house:{atlas:'stub',mesh}}};
    const ctx={SG,window:{SG,__gunzipSync(data){calls++;return gunzipSync(data);}},TextDecoder,atob,
      Blob:class{},Image:class{async decode(){}}};
    if(broken){
      ctx.Blob.prototype.stream=()=>{throw Error('WebView stream failure');};
      ctx.window.DecompressionStream=class{};
    }
    vm.runInNewContext(section(read('render/room'),'  function decode(','  // Keep the render index'),ctx);
    assert.equal((await SG.texturesReady).vertices,123);
    assert.equal(calls,1);
  }
});

test('TapBattle serializes 10 queued requests at 150ms latency, retries silently and prioritizes shots',async t=>{
  const {ctx}=battleLab(t)('A');
  let now=0,inFlight=0,maxInFlight=0,pending;
  const sent=[],errors=[],jobs=[],codes=[15,3,15];
  ctx.setTimeout=(fn,ms)=>jobs.push({fn,at:now+ms});
  const q=ctx.SG.tapBattle.scheduler((name,{data})=>{
    maxInFlight=Math.max(maxInFlight,++inFlight);
    sent.push({name,at:now,data});
    return new Promise((resolve,reject)=>pending=()=>{
      now+=150;inFlight--;
      if(codes.length)reject({errno:codes.shift()});else resolve();
    });
  },e=>errors.push(e),()=>now);
  q.enqueue({type:'move'},'B');q.enqueue({type:'skin'},'C');
  for(let i=0;i<7;i++)q.enqueue({type:'quick',index:0},'T'+i);
  q.enqueue({type:'shoot'},'S');q.update({customProperties:'{}'});
  while(jobs.length){
    const job=jobs.shift();now=job.at;
    const work=job.fn();
    assert.equal(jobs.length,0);
    pending();await work;
  }
  assert.equal(maxInFlight,1);assert.equal(sent.length,14);
  assert.deepEqual(sent.slice(0,4).map(r=>r.at),[0,310,780,1570]);
  assert.equal(JSON.parse(sent[0].data.msg).m.type,'shoot');
  assert(sent.some(r=>r.name==='updateRoomProperties'));
  assert.deepEqual(errors,[]);
});

test('TapBattle login refresh, already connected, leave and room errors use exact codes',async t=>{
  for(const code of [13,101,14]){
    const a=battleLab(t)('A'),{mgr}=a;
    let login=0,connect=0;
    a.ctx.SG.platform.login=async()=>login++;
    const original=mgr.connect;
    mgr.connect=o=>{
      if(++connect>1)return original(o);
      if(code===14)return original({...o,success:r=>o.fail({...r,errno:14})});
      o.fail({errno:code});
    };
    await a.client.create({map:'house'});
    assert.equal(login,code===14?0:1);assert.equal(connect,1+login);
    mgr.leaveRoom=o=>o.fail({errno:20});
    a.client.leave();
    for(const [errno,reason] of [[23,'full'],[24,'missing']]){
      mgr.joinRoom=o=>o.fail({errno});
      await assert.rejects(a.client.join('room_missing'),{reason});
    }
    assert.deepEqual(a.errors,[]);
  }
});

test('TapBattle four humans use at most two private prep sends per tick, with no cat transforms for hunters',async t=>{
  const open=battleLab(t),[host,b,c,d]=['A','B','C','D'].map(n=>open(n));
  await host.client.create({map:'house',maxPlayers:4,mode:'basic'});
  for(const guest of [b,c,d])await guest.client.join(host.joined.roomId);
  await until(()=>d.state?.actors.length===4);
  d.client.send({type:'wish',side:'dog'});
  await until(()=>host.state.roster.some(r=>r.wish==='dog'));
  const start=host.calls.length;
  host.client.send({type:'start'});
  await until(()=>[b,c,d].every(p=>p.state.st.phase==='prep'));
  assert.equal(d.state.actors.length,1);
  assert.equal(d.state.actors[0].team,'dog');
  const sends=()=>host.calls.slice(start).filter(([k])=>k==='sendCustomMessage').map(([,o])=>o.data);
  const groups=sends().filter(data=>data.type===1);
  assert.equal(groups.length,2,JSON.stringify(groups.map(g=>[g.receivers,Buffer.byteLength(g.msg)])));
  assert(groups.some(g=>g.receivers.length===2&&[b,c].every(p=>g.receivers.includes(p.joined.tapPlayerId))));
  const actor=b.state.actors.find(p=>p.id===b.joined.id);
  b.client.send({type:'move',phase:'prep',v:{...actor.v,yaw:1.23456789,pose:'flamingo'}});
  await until(()=>c.state.actors.some(p=>p.v.pose==='flamingo'));
  await until(()=>d.state.st.elapsed>.5);
  for(const data of sends()){
    if(data.type===1&&!data.receivers.includes(d.joined.tapPlayerId))continue;
    assert(!/flamingo|1\.23456789/.test(data.msg));
    if(data.type===1)assert.deepEqual([...data.receivers],[d.joined.tapPlayerId]);
  }
  assert(sends().length<=2*(2+Math.ceil(host.state.st.elapsed*10)));
  assert.equal(host.calls.slice(start).filter(([k])=>k==='updateRoomProperties').length,1);
  for(const p of [host,b,c,d])assert.deepEqual(p.errors,[]);
});

test('TapBattle immediate turn fires from validated eyes and hits a partially visible cat, never through a solid wall',()=>{
  const source=read('net/tap-battle');
  for(const wall of [.72,2]){
    const p={id:'dog',v:{x:0,y:0,z:0,eye:1.16,height:1.4,yaw:Math.PI,pitch:0}};
    const cat={id:'cat',v:{x:.1,y:0,z:3,height:1,speed:0},size:1,clones:[]};
    const layout={blocks:[{x0:-1,x1:1,y0:0,y1:wall,z0:2.45,z1:2.6}]};
    const shots=[],actions=[];
    const shoot=vm.runInNewContext(section(source,'function aim(','function createBrowserHostRoom(')+
      section(source,'  function shoot(','  function leave(p)')+'shoot',{
        layout,st:{phase:'seek',seekElapsed:3,players:{dog:{hunter:true,lastShot:0,ammo:3},cat:{}}},
        settings:{},rules,randomInt:()=>1,all:()=>[p,cat],targets:()=>[cat],
        send:m=>shots.push(m),apply:a=>actions.push(a),movement:(v,target)=>target,
        clamp:(v,a,b)=>Math.max(a,Math.min(b,v))
      });
    const pitch=Math.atan2(-.31,3);
    shoot(p,[0,Math.sin(pitch),Math.cos(pitch)],10,{yaw:0,pitch,o:[.1,1.16,0]});
    assert.equal(shots.length,1);
    assert.equal(p.v.yaw,0);assert.equal(shots[0].o[0],.1);
    assert.equal(actions[0].hit,wall===2?null:'cat');
  }
});

test('TapBattle hunter owner receives no prep input from hiders, then validates their final poses at seek',async t=>{
  const open=battleLab(t),a=open('猎犬'),b=open('猫甲'),c=open('猫乙');
  await a.client.create({mode:'basic',map:'house',maxPlayers:3});
  for(const p of [b,c])await p.client.join(a.joined.roomId);
  await until(()=>c.state?.actors.length===3);
  a.client.send({type:'wish',side:'dog'});
  a.client.send({type:'start'});
  await until(()=>[b,c].every(p=>p.state.st.phase==='prep'));
  const start=b.calls.length;
  const v=b.state.actors.find(p=>p.id===b.joined.id).v;
  b.client.send({type:'move',phase:'prep',v:{...v,yaw:2.3456789,pose:'flamingo'}});
  b.client.send({type:'clone',slot:0});
  await until(()=>c.state.actors.some(p=>p.v.pose==='flamingo'&&p.clones.length));
  const sends=b.calls.slice(start).filter(([name])=>name==='sendCustomMessage');
  assert(sends.length>0);
  for(const [,o] of sends){
    assert.equal(o.data.type,1);assert.deepEqual([...o.data.receivers],[c.joined.tapPlayerId]);
  }
  assert(a.state.actors.every(p=>p.team==='dog'));
  for(const p of [a,b,c])p.client.send({type:'vote',phase:'prep'});
  await until(()=>a.state.st.phase==='seek'&&a.state.actors.some(p=>p.v.pose==='flamingo'&&p.clones.length));
  for(const p of [a,b,c])assert.deepEqual(p.errors,[]);
});

test('TapBattle skips idle moves and keeps stroke ends free of timed image snapshots',t=>{
  const {ctx}=battleLab(t)('A'),handlers={},sent=[];
  vm.runInContext(read('net/net'),ctx);
  const net=ctx.SG.net,g={settings:{map:'house'},net:{initialized:true},state:{phase:'prep'},
    pick:{cat:{breed:'mochi'},dog:{breed:'shiba'}},paint:{rgb:[0,0,0]},
    me:{x:0,y:0,z:0,yaw:0,pitch:0,size:1,c:{pose:'stand',poseAmount:1}}};
  net.init(g,{on:(k,f)=>handlers[k]=f});net.send=m=>sent.push(m);
  net.move();g.me.x=.014;g.me.yaw=.024;net.move();
  assert.equal(sent.length,1);
  g.me.x=.016;net.move();g.me.c.pose='tuck';net.move();
  assert.equal(sent.length,3);
  ctx.setTimeout=()=>assert.fail('idle paint scheduled an atlas');
  handlers.strokeEnd();
  net.clearPaint();
});

test('TapBattle shares a rolling 11-call budget across four busy human senders',async t=>{
  const open=battleLab(t),calls=[],timers=[];
  const roster=['A','B','C','D'].map(id=>({id,tapId:id}));
  let now=0;
  for(const {id} of roster){
    const {ctx}=open(id);
    ctx.setTimeout=(fn,ms)=>timers.push({fn,at:now+ms});
    const q=ctx.SG.tapBattle.scheduler(async()=>{calls.push({id,at:now});},assert.fail,()=>now);
    q.share(roster,'A',id);
    for(let i=0;i<24;i++)q.enqueue({type:'quick',index:i%6},'to'+i);
  }
  while(timers.length){
    timers.sort((a,b)=>a.at-b.at);
    const job=timers.shift();now=job.at;await job.fn();
  }
  assert.equal(calls.length,96);
  assert.equal(Math.max(...calls.map(({at})=>calls.filter(c=>c.at>=at&&c.at<at+1000).length)),11);
});

test('TapBattle admits 256, 512 and 1024 square still atlases only',t=>{
  const {validSkin}=battleLab(t)('skin').ctx.SG.tapBattle;
  for(const n of [128,256,257,512,1024,2048]){
    const png=Buffer.alloc(45),webp=Buffer.alloc(30);
    png.write('89504e470d0a1a0a0000000d49484452',0,'hex');png.write('IEND',37);
    webp.write('RIFF');webp.writeUInt32LE(22,4);webp.write('WEBPVP8 ',8);
    webp.writeUInt32LE(10,16);webp.writeUIntBE(0x9d012a,23,3);
    for(const height of [n,n+1]){
      const ok=n===height&&[256,512,1024].includes(n);
      png.writeUInt32BE(n,16);png.writeUInt32BE(height,20);
      webp.writeUInt16LE(n,26);webp.writeUInt16LE(height,28);
      for(const [kind,b] of [['png',png],['webp',webp]]){
        const prefix='data:image/'+kind+';base64,';
        assert.equal(validSkin(prefix+b.toString('base64')),ok);
        assert(!validSkin(prefix+b.subarray(0,-1).toString('base64')));
      }
    }
  }
});

test('wardrobe catalogue covers both teams, coats, gear, launchers and maps in all four languages',()=>{
  const {A,ctx}=fixture(),i18n=ctx.SG.i18n;
  assert.equal(new Set(A.catalog.map(r=>r.id)).size,A.catalog.length);
  const counts={};
  for(const r of A.catalog)counts[r.slot]=(counts[r.slot]||0)+1;
  assert.deepEqual(counts,{cat:20,dog:12,skin:30,head:16,back:16,gun:8,map:5});
  for(const lang of ['zh-CN','zh-TW','en','ja']){
    i18n.set(lang);
    assert.equal(i18n.lang,lang);
    for(const r of A.catalog){
      const name=i18n.t(r.name);
      assert(name&&name!==r.name,lang+' '+r.name);
    }
  }
});

test('every paid SKU supports 3-round trials, rarity thresholds and coins, all 107 equip and persist',async()=>{
  for(const row of fixture().A.catalog){
    const {id,slot,tier,price,views}=row;
    const {A,host,ctx}=fixture(1000);
    if(!row.free){
      assert(!A.equip(id));assert.equal(views,tier+1);assert([2,3,4].includes(views));
      assert(await A.unlock(id,false));assert.equal(A.pass(id),3);
      assert(A.equip(id));
      for(let i=1;i<=3;i++){
        for(let j=0;j<2;j++)A.begin('round'+i,id,true,slot==='cat'?'cat':'dog');
        assert.equal(A.pass(id),3-i,id);
        assert.equal(A.outfit()[slot],id);
      }
      A.begin('expired',id,true,'dog');assert.equal(A.outfit()[slot],undefined);
      for(let i=2;i<=views;i++){
        assert(await A.unlock(id,false));
        assert.equal(!!A.item(id).owned,i===views);
        if(i<views)assert.equal(A.pass(id),(i-1)*3);
      }
      assert(!await A.unlock(id,true));
      const paid=fixture(1000).A;
      assert(await paid.unlock(id,true));assert.equal(paid.data.coins,1000-price);
      assert(paid.equip(id));assert.equal(paid.outfit()[slot],id);
    }
    if(!A.outfit()[slot])assert(A.equip(id));
    assert.equal(JSON.parse(host.get('cats.party.v1')).outfit[slot],id);
    vm.runInContext(read('platform/party-iaa'),ctx);
    assert.equal(ctx.SG.party.outfit()[slot],id);
    assert(ctx.SG.party.equip(id));assert.equal(ctx.SG.party.outfit()[slot],undefined);
  }
});

test('daily 100 coin reward requires completion, is atomic and resets at UTC+8 midnight',async()=>{
  const {A,tap,advance,host}=fixture(0);
  tap.play=()=>tap.close({isEnded:false});assert(!await A.daily());assert.equal(A.data.coins,0);
  tap.play=()=>tap.close({isEnded:true});
  assert.deepEqual(await Promise.all([A.daily(),A.daily()]),[true,false]);
  advance(2*86400000-8*3600000-100000000-1);
  assert(!await A.daily());advance(1);assert(await A.daily());
  assert.equal(JSON.parse(host.get('cats.party.v1')).coins,200);
});
