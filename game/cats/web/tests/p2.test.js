'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const {test}=require('node:test');
const {once}=require('node:events');
const {randomUUID,createHash}=require('node:crypto');
const dgram=require('node:dgram');
const {PROTO_VERSION:proto}=require('../src/platform/adapter');

function client(locale,saved,desktop=false){
  const values=new Map([['cats.lang',saved]]);
  const root={crypto,navigator:{language:locale},document:{documentElement:{}},CATS_DESKTOP:desktop,
    localStorage:{getItem:k=>values.get(k),setItem:(k,v)=>values.set(k,v)}};
  root.window=root;vm.createContext(root);
  for(const file of ['platform/adapter','ui/i18n'])
    vm.runInContext(fs.readFileSync(path.resolve(__dirname,'../src/'+file+'.js'),'utf8'),root);
  return {sg:root.SG,...root.SG,values};
}
test('automatic locale, legacy zh, persistence and live changes',()=>{
  for(const [input,expected] of Object.entries({'zh-Hans':'zh-CN','zh-CN':'zh-CN','zh-SG':'zh-CN',
    'zh-TW':'zh-TW','zh-HK':'zh-TW',zh:'zh-TW','ja-JP':'ja','de-DE':'en'})){
    const {i18n,values}=client(input);
    assert.equal(i18n.lang,expected);assert.equal(values.get('cats.lang'),expected);
  }
  const {i18n,values}=client('en','zh');
  assert.equal(i18n.lang,'zh-TW');
  let count=0;i18n.onChange(()=>count++);
  for(const lang of ['en','ja','zh-CN','zh-TW']){
    i18n.set(lang);assert.equal(values.get('cats.lang'),lang);
    for(const k of ['wrong','full','started','timeout','version','missing','nearby','newHost'])
      assert.notEqual(i18n.t(k),k);
  }
  assert.equal(count,4);
});
test('platform identity, ad stubs and independent region overrides',async()=>{
  const root=client('en'),p=root.platform;
  assert.equal(p.name,'web');assert.equal(client('en',null,true).platform.name,'electron');
  assert.equal(p.getIdentity().nickname,root.values.get('cats.nickname'));
  assert.equal(p.getIdentity().id,root.values.get('cats.id'));
  assert.equal(p.ads.supported,false);
  for(const fn of ['showRewarded','showInterstitial'])assert.equal(await p.ads[fn]('test'),false);
  assert.equal(p.getRegions().map(x=>x.id).join(),'all,asia-east,asia-se,eu,us-west,us-east');
  root.sg.regionServers={eu:'ws://localhost:18769/ws'};
  assert.equal(p.getRegions().find(r=>r.id==='eu').url,root.sg.regionServers.eu);
  assert.equal(p.PROTO_VERSION,proto);
});
async function fixture(t){
  const {createRoomServer,PROTO_VERSION}=await import('../../server/room-server.js');
  assert.equal(PROTO_VERSION,proto);
  const service=createRoomServer(),{port}=await service.listen(0,'127.0.0.1');
  const site='http://127.0.0.1:'+port;
  const sockets=[];
  t.after(async()=>{for(const s of sockets)s.close();await service.close();});
  async function peer(first){
    const socket=new WebSocket(site.replace('http','ws')+'/ws');
    sockets.push(socket);
    const messages=[];
    socket.onmessage=e=>messages.push(JSON.parse(e.data));
    await once(socket,'open');
    const send=m=>socket.send(JSON.stringify({proto,...m}));
    send(first);
    async function wait(type,filter=()=>true,ms=3000){
      const end=Date.now()+ms;
      do{
        const found=messages.find(m=>m.type===type&&filter(m));
        if(found)return found;
        await new Promise(r=>setTimeout(r,20));
      }while(Date.now()<end);
      assert.fail('Missing '+type);
    }
    return {wait,send,messages,close:()=>socket.close()};
  }
  return {service,site,peer};
}
test('protocol mismatch blocks list, join and creation',async t=>{
  const {service,peer,site}=await fixture(t);
  assert.equal((await (await fetch(site+'/healthz')).json()).proto,proto);
  for(const type of ['list','create','join'])for(const version of [undefined,1,99]){
    const client=await peer({type,proto:version});
    assert.equal((await client.wait('error')).reason,'version');
  }
  assert.equal(service.list().length,0);
});
test('locked room, no secrets, full, missing, started and logical regions',async t=>{
  const {service,site,peer}=await fixture(t);
  const password=randomUUID(),settings={maxPlayers:2,region:'eu',password};
  const host=await peer({type:'create',settings});
  const {code}=await host.wait('joined');
  const info=service.summary(code);
  assert.equal(info.locked,true);assert.equal(info.region,'eu');assert.equal(info.proto,proto);
  const filtered=await peer({type:'list',region:'asia-east'});
  assert.equal((await filtered.wait('rooms')).rooms.length,0);
  const list=await peer({type:'list',region:'eu'});
  assert.equal((await list.wait('rooms')).rooms[0].locked,true);
  const http=await (await fetch(site+'/api/rooms')).text();
  const payload=JSON.stringify([http,info,list.messages,await host.wait('state')]);
  for(const secret of [password,createHash('sha256').update(password).digest('hex'),'password','token'])
    assert.ok(!payload.includes(secret));
  for(const [request,reason] of [[{code:'00000'},'missing'],[{code},'required'],[{code,password:'bad'},'wrong']]){
    const guest=await peer({type:'join',...request});
    assert.equal((await guest.wait('error')).reason,reason);
  }
  assert.equal(service.summary(code).players,1);
  const guest=await peer({type:'join',code,password});
  await guest.wait('joined');
  const full=await peer({type:'join',code,password});
  assert.equal((await full.wait('error')).reason,'full');
  host.send({type:'start'});await host.wait('state',m=>m.st.phase==='prep');
  const late=await peer({type:'join',code,password});
  assert.equal((await late.wait('error')).reason,'started');
});
test('LAN reservation, private visibility and host succession by join order',async t=>{
  const {service,peer}=await fixture(t);
  const password=randomUUID();
  const invite=service.createRoom({public:false,password,region:'lan'});
  const join={type:'join',code:invite.code};
  const holder=await peer({...join,token:invite.token});
  await holder.wait('joined');
  assert.equal(service.list().length,0);
  const next=await peer({...join,password}),second=await next.wait('joined');
  const last=await peer({...join,password}),third=await last.wait('joined');
  holder.send({type:'leave'});
  for(const p of [next,last])assert.equal((await p.wait('notice')).host,second.id);
  next.close();
  await last.wait('state',m=>m.host===third.id);
  assert.equal(service.summary(join.code).players,1);
});
test('in-game timeout preserves reconnect grace and skips bots',async t=>{
  const {peer}=await fixture(t);
  const owner=await peer({type:'create',settings:{bots:true,maxPlayers:4,prep:60}});
  const {code,id}=await owner.wait('joined');
  const guest=await peer({type:'join',code});
  const second=await guest.wait('joined');
  owner.send({type:'start'});await guest.wait('state',m=>m.st.phase==='prep');
  const start=Date.now();owner.close();
  const event=await guest.wait('notice',m=>m.reason==='newHost',13000);
  assert.ok(Date.now()-start>=9900);
  assert.equal(event.host,second.id);assert.notEqual(event.host,id);
  await guest.wait('state',m=>m.host===second.id);
});
test('real UDP broadcast carries only public LAN metadata',async t=>{
  const {broadcast,scan}=await import('../../server/lan.js');
  const socket=dgram.createSocket('udp4');
  socket.bind(0,'127.0.0.1');await once(socket,'listening');
  const {port}=socket.address();socket.close();
  const row={code:'ABCDE',port:18769,players:1,maxPlayers:6,phase:'lobby',name:'Cats',
    host:'Paw',map:'market',mode:'team',locked:true,password:randomUUID()};
  const result=Promise.withResolvers();
  const scanner=scan(rows=>{if(rows.length)result.resolve(rows[0]);},{port});
  const beacon=broadcast(()=>row,{address:'127.0.0.1',interval:100,port});
  const timer=setTimeout(()=>result.reject(Error('UDP timeout')),3000);
  t.after(()=>{clearTimeout(timer);scanner.close();beacon.close();});
  const data=await result.promise;
  assert.equal(data.proto,proto);assert.equal(data.region,'lan');assert.equal(data.locked,true);
  assert.equal(data.map,row.map);assert.equal(data.mode,row.mode);assert.ok(!('password' in data));
});
test('client timeouts close pending sockets and reject stale replies',async()=>{
  const {sg}=client('ja');
  let fire,latest;
  class Socket{
    constructor(){latest=this;}
    close(){this.closed=true;}
  }
  const root={SG:sg,location:{protocol:'file:'},WebSocket:Socket,
    setTimeout:(fn,ms)=>{assert.equal(ms,8000);fire=fn;},clearTimeout(){}};
  root.window=root;
  vm.runInNewContext(fs.readFileSync(path.resolve(__dirname,'../src/net/net.js'),'utf8'),root);
  const request=sg.net.list();
  fire();
  await assert.rejects(request,{message:sg.i18n.t('timeout')});
  assert.ok(latest.closed);
  latest.onmessage({data:JSON.stringify({type:'rooms',proto,rooms:[]})});
  const mismatch=sg.net.list();
  latest.onmessage({data:JSON.stringify({type:'rooms',proto:1,rooms:[]})});
  await assert.rejects(mismatch,{message:sg.i18n.t('version')});
});
