'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const path=require('node:path'),fs=require('node:fs'),vm=require('node:vm'),os=require('node:os');
const crypto=require('node:crypto'),http=require('node:http');
const D=require('../src/render/maps'),manifest=require('../maps/manifest.json');
const read=name=>fs.readFileSync(path.resolve(__dirname,'..',name));
const hash=data=>crypto.createHash('sha256').update(data).digest('hex');

test('manifest, bytes, triangle streams, static thumbnails, boot scripts',()=>{
  assert.deepEqual(D.mapManifest,manifest);
  assert.deepEqual(D.maps,['house','market','street','gallery','garden']);
  assert.deepEqual(manifest.filter(e=>e.builtin).map(e=>e.id),D.maps.slice(0,3));
  const html=read('index.html').toString();
  assert.match(html,/unity_scenes\/house\.js/);
  assert.doesNotMatch(html,/unity_scenes\/(street|market)\.js|pack\.json/);
  for(const e of manifest){
    const data=read(e.file),thumb=read(e.thumb);
    assert.equal(data.length,e.bytes);assert.equal(hash(data),e.sha256);
    assert.equal(e.version,'20261214p3');
    assert.equal(thumb.toString('ascii',8,12),'WEBP');
    assert.ok(thumb.length>=15000&&thumb.length<=45000);
    if(e.id==='house')continue;
    const pack=JSON.parse(data),b=require('node:zlib').gunzipSync(Buffer.from(pack.mesh,'base64'));
    assert.match(pack.atlas,/^data:image\/webp;base64,/);
    const off=b.readUInt32LE(0)+4,meta=JSON.parse(b.subarray(4,off));
    assert.equal(b.length-off,meta.vertices*27+e.triangles*12);
    assert.equal(meta.chunks.at(-1)[1],e.triangles*3);
    if(!e.builtin)assert.ok(e.bytes<=1200000&&e.triangles>=20000&&e.triangles<=55000);
  }
});

function loader(transport,secure=true,entry=manifest[3]){
  const saved=new Map();
  const SG={mapManifest:[entry],unityPacks:{},decodePack:async(id,p)=>SG.unityPacks[id]={image:p.atlas}};
  const cache={match:k=>saved.get(k)?.clone(),put:(k,r)=>saved.set(k,r)};
  const context={window:{SG},location:{href:'http://localhost/'},URL,Response,TextEncoder,TextDecoder,AbortController,DOMException,
    crypto:secure?crypto.webcrypto:null,fetch:transport,caches:{open:async()=>cache}};
  vm.runInNewContext(read('src/render/map-loader.js').toString(),context);
  return {SG,saved,...SG.mapLoader};
}
test('concurrent requests, streaming progress, insecure LAN SHA and persistent hit',async()=>{
  for(const secure of [true,false]){
    let count=0;
    const e=manifest[3],data=read(e.file);
    const l=loader(async url=>{
      assert.match(url,/^https:\/\/example.test\/cdn\/maps\/gallery/);count++;
      return new Response(new ReadableStream({start(c){c.enqueue(data.subarray(0,1337));c.enqueue(data.subarray(1337));c.close();}}));
    },secure);
    const progress=[],job=l.ensureMap(e.id,{baseUrl:'https://example.test/cdn',onProgress:p=>progress.push(p.loaded)});
    assert.equal(l.ensureMap(e.id),job);await job;
    assert.deepEqual(progress,[1337,e.bytes]);assert.equal(l.getStatus(e.id),'cached');
    delete l.SG.unityPacks[e.id];await l.ensureMap(e.id);assert.equal(count,1);
    assert.ok([...l.saved.keys()][0].endsWith(e.id+'@'+e.version+':'+e.sha256));
  }
});
function pendingDownload(){
  const e=manifest[3],signals=[];
  let start,finish;
  const started=new Promise(resolve=>{start=resolve;});
  const l=loader((url,{signal})=>new Promise((resolve,reject)=>{
    signals.push(signal);
    signal.addEventListener('abort',()=>reject(signal.reason),{once:true});
    finish=()=>resolve(new Response(read(e.file)));
    start();
  }));
  return {e,l,signals,started,finish:()=>finish()};
}
for(const cancelled of [0,1])test('cancel only map subscriber '+(cancelled+1)+' before fetch completes',async()=>{
  const {e,l,signals,started,finish}=pendingDownload();
  const controllers=[new AbortController(),new AbortController()],progress=[[],[]];
  const requests=controllers.map(({signal},i)=>l.ensureMap(e.id,{signal,onProgress:p=>progress[i].push(p.loaded)}));
  await started;
  controllers[cancelled].abort();
  assert.equal(signals[0].aborted,false);
  // The cancelled caller must settle before we release the pending fetch.
  await assert.rejects(Promise.race([requests[cancelled],new Promise(resolve=>setImmediate(resolve))]),{name:'AbortError'});
  finish();
  assert.equal(await requests[1-cancelled],l.SG.unityPacks[e.id]);
  assert.equal(signals.length,1);
  assert.deepEqual(progress[cancelled],[]);
  assert.equal(progress[1-cancelled].at(-1),e.bytes);
  assert.equal(l.getStatus(e.id),'cached');
});
test('abort the shared fetch only after the last map subscriber cancels',async()=>{
  const {e,l,signals,started}=pendingDownload();
  const a=new AbortController(),b=new AbortController();
  const first=l.ensureMap(e.id,{signal:a.signal}),second=l.ensureMap(e.id,{signal:b.signal});
  await started;
  b.abort();
  assert.equal(signals[0].aborted,false);
  a.abort();
  assert.equal(signals.length,1);
  assert.equal(signals[0].aborted,true);
  await Promise.all([first,second].map(p=>assert.rejects(p,{name:'AbortError'})));
  assert.equal(l.getStatus(e.id),'cloud');
  assert.equal(l.saved.size,0);
  assert.ok(!l.isLoaded(e.id));
});
test('reject tampering, invalid structures, overrun, invalid id and cancellation before cache writes',async()=>{
  const e=manifest[3],data=read(e.file);data[72]^=1;
  const l=loader(async()=>new Response(data));
  await assert.rejects(l.ensureMap(e.id),/SHA-256/);
  await assert.rejects(l.ensureMap('../garden'),/Unknown/);
  await assert.rejects(l.ensureMap(e.id,{signal:AbortSignal.abort()}),{name:'AbortError'});
  assert.equal(l.saved.size,0);assert.ok(!l.isLoaded(e.id));
  for(const raw of ['{}','{"atlas":"http://x","mesh":"x"}','{"atlas":"data:image/png","mesh":""}']){
    const bad=loader(async()=>new Response(raw),true,{...e,sha256:hash(raw),bytes:raw.length});
    await assert.rejects(bad.ensureMap(e.id),/structure/);assert.equal(bad.saved.size,0);
  }
  await assert.rejects(loader(async()=>new Response(Buffer.alloc(e.bytes+1))).ensureMap(e.id),/size/);
  await assert.rejects(loader(()=>assert.fail(),true,{...e,bytes:20971521}).ensureMap(e.id),/size/);
});

const upperGoals={
  gallery:[7851,10763,8739,8004,3227,412,6810,4449,334,4089,1531,8766,8805,6037,4321,2908,5716,6520,1043,2011,371,8786,12025,5962,4592,353],
  garden:[8903,14727,10412,9523,444,339,10359,5473,4943,406,1156,6986,7575,2553,10385,9437,4778,7834,3731,2368,7408,2071,425,5882,16058,8343]
};
test('five maps: full navigation, crowded patrol and obstructed spawn clearance',()=>{
  const radius=require('../data/rules.json').dog.bodyRad;
  for(const id of D.maps){
    const L=D.layouts[id],N=L.nav;
    assert.ok(L.route[1][2]>=2);
    for(let c=0;c<N.ok.length;c++)if(N.ok[c]){
      const [x,z,y]=N.point(c);
      assert.ok(!D.pushOut(L.blocks,x,z,radius,y+.24,y+1.48,[],null,null,.24),id+' '+N.point(c));
    }
    const slots=new Map();
    for(let seed=1;seed<=256;seed++){
      const props=D.randomClusters(id,seed*65537);
      for(const {x,z} of props)slots.set(x+','+z,{block:{x0:x-.305,x1:x+.305,z0:z-.305,z1:z+.305,y0:0,y1:.9}});
    }
    assert.equal(slots.size,48);
    const nav=D.roundNav(L,[...slots.values()],radius+.035);
    for(const c of L.tour.concat(upperGoals[id]||[]))assert.ok(nav.ok[c]);
    for(let i=0;i<9;i++){
      const [x,z,y]=D.dogPad(i,id),blocks=L.blocks.concat({x0:x-.3,x1:x+.3,z0:z-.3,z1:z+.3,y0:0,y1:1.8});
      const q=D.hunterSpawn(L,blocks,x,z,y,L.dogYaw,radius);
      assert.ok(!D.pushOut(blocks,q.x,q.z,radius,q.y,q.y+1.48,[],null,null,0));
      for(let j=0;j<=65;j++)assert.ok(!D.pushOut(blocks,q.x+Math.sin(L.dogYaw)*j/100,q.z+Math.cos(L.dogYaw)*j/100,.15,.6,1.5,[],null,null,0));
    }
  }
});
test('server manifest, CORS, static paths and raw traversal',async()=>{
  const s=(await import('../../server/room-server.js')).createRoomServer();
  const {port}=await s.listen(0,'127.0.0.1'),site='http://127.0.0.1:'+port;
  try{
    const r=await fetch(site+'/api/maps');
    assert.equal(r.headers.get('access-control-allow-origin'),'*');assert.deepEqual(await r.json(),manifest);
    for(const e of manifest)for(const file of [e.thumb,e.file].filter(x=>x.startsWith('maps/'))){
      const response=await fetch(site+'/'+file);
      assert.equal(response.headers.get('access-control-allow-origin'),'*');
      assert.match(response.headers.get('cache-control'),/max-age/);
      assert.deepEqual(Buffer.from(await response.arrayBuffer()),read(file));
    }
    for(const file of ['/maps/../index.html','/maps/%2E%2E%2fdata/rules.json','/maps/manifest.js','/maps/thumbs/..%5cmanifest.json']){
      const status=await new Promise((resolve,reject)=>http.get({host:'127.0.0.1',port,path:file},res=>{res.resume();resolve(res.statusCode);}).on('error',reject));
      assert.equal(status,404);
    }
  }finally{await s.close();}
});
test('Electron IPC validates frame, map, digest, size and confines files',async()=>{
  const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'cats-test-')),handlers=new Map();
  const electron={app:{getPath:()=>tmp,whenReady:()=>new Promise(()=>{}),on(){}},ipcMain:{handle:(name,fn)=>handlers.set(name,fn)}};
  const dir=path.resolve(__dirname,'../../desktop');
  const frame={url:require('node:url').pathToFileURL(path.join(dir,'app/index.html')).href};
  const evt={senderFrame:frame,sender:{mainFrame:frame}};
  try{
    vm.runInNewContext(read('../desktop/main.js').toString(),{Buffer,__dirname:dir,
      require:n=>n==='electron'?electron:n==='./app/maps/manifest.json'?manifest:require(n)});
    const put=handlers.get('cats:writeMapCache'),get=handlers.get('cats:readMapCache');
    const e=manifest[4],text=read(e.file).toString();
    assert.throws(()=>get({...evt,senderFrame:{}},e));
    for(const patch of [{id:'../map'},{id:'A'},{id:'z'.repeat(33)},{sha256:'a'.repeat(63)},{sha256:'F'.repeat(64)},{sha256:'a'.repeat(64)}])
      await assert.rejects(get(evt,{...e,...patch}));
    for(const bad of [text+' ','A'.repeat(20971521)])await assert.rejects(put(evt,{...e,text:bad}));
    await put(evt,{...e,text});assert.equal(await get(evt,e),text);
    assert.equal(fs.readdirSync(path.join(tmp,'map-cache')).length,1);
  }finally{fs.rmSync(tmp,{recursive:true,force:true});}
});
test('HTML escaping and dynamic name sinks',()=>{
  const source=read('src/ui/ui.js').toString(),SG={i18n:{}};
  vm.runInNewContext(source,{window:{SG},THREE:{Vector3:class{}}});
  assert.equal(SG.ui.esc(`&<>"'`),'&amp;&lt;&gt;&quot;&#39;');
  for(const sink of ['esc(en.name)','esc(nameOf(b.mvp))','esc(e.name)','esc(title)','esc(c.name)'])assert.ok(source.includes(sink));
  assert.ok(source.match(/esc\(nameOf\(id\)\)/g).length>=5);
});
