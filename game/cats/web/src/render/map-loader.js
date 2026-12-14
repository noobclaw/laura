/* A manifest entry pins the exact bytes on every transport, including LAN HTTP. */
(function(SG){
  'use strict';
  const limit=20*1024*1024, desktop=globalThis.CATS_DESKTOP;
  const entries=new Map(SG.mapManifest.map(e=>[e.id,e]));
  const inflight=new Map(),cached=new Set(),errors=new Set();
  const key=e=>e.id+'@'+e.version+':'+e.sha256;
  const url=e=>new URL('./maps/.cache/'+key(e),location.href).href;
  const loaded=id=>!!entries.has(id)&&!!SG.unityPacks[id]?.image;
  function status(id){
    if(!entries.has(id)||errors.has(id))return 'error';
    if(entries.get(id).builtin)return 'builtin';
    if(cached.has(id))return 'cached';
    if(loaded(id))return 'ready';
    return inflight.has(id)?'downloading':'cloud';
  }
  let database;
  function store(e,action,text){
    database??=new Promise((resolve,reject)=>{
      const req=indexedDB.open('cats-map-cache',1);
      req.onupgradeneeded=()=>req.result.createObjectStore('packs');
      req.onsuccess=()=>resolve(req.result);
      req.onerror=()=>reject(req.error);
    });
    return database.then(db=>new Promise((resolve,reject)=>{
      const tx=db.transaction('packs',action==='put'?'readwrite':'readonly');
      const obj=tx.objectStore('packs');
      const req=action==='put'?obj.put(text,key(e)):obj[action](key(e));
      tx.oncomplete=()=>resolve(req.result);
      tx.onabort=()=>reject(tx.error);
    }));
  }
  async function read(e,probe=false){
    try{
      if(desktop)return probe?await desktop.hasMapCache(e.id,e.sha256):await desktop.readMapCache(e.id,e.sha256);
      const c=await caches.open('cats-maps-v1'),r=await c.match(url(e));
      if(r)return probe?true:await stream(r,e);
    }catch{}
    try{return await store(e,probe?'count':'get');}catch{return null;}
  }
  async function write(e,text){
    if(desktop)return desktop.writeMapCache(e.id,e.sha256,text);
    try{await (await caches.open('cats-maps-v1')).put(url(e),new Response(text));}
    catch{await store(e,'put',text);}
  }
  // Badge metadata only. Never load the packs just to render the picker.
  const scanned=Promise.all(SG.mapManifest.filter(e=>!e.builtin).map(async e=>{
    if(await read(e,true))cached.add(e.id);
  }));
  // Standalone consumers (including the isolated LAN loader) can omit the boot scripts.
  if(!SG.portableSha256)SG.portableSha256=function(bytes){
    const data=new DataView(new ArrayBuffer((bytes.length+72)&~63));
    new Uint8Array(data.buffer).set(bytes);data.setUint8(bytes.length,128);
    data.setUint32(data.byteLength-4,bytes.length*8);
    const state=new Uint32Array(8),k=new Uint32Array(64),w=new Uint32Array(64);
    for(let p=2,i=0;i<64;p++){
      let prime=true;
      for(let j=2;j*j<=p;j++)if(p%j===0){prime=false;break;}
      if(prime){
        if(i<8)state[i]=Math.sqrt(p)*4294967296;
        k[i++]=Math.cbrt(p)*4294967296;
      }
    }
    const r=(x,n)=>x>>>n|x<<(32-n);
    for(let off=0;off<data.byteLength;off+=64){
      let [a,b,c,d,e,f,g,h]=state;
      for(let i=0;i<64;i++){
        if(i<16)w[i]=data.getUint32(off+i*4);
        else{
          const u=w[i-15],v=w[i-2];
          w[i]=w[i-16]+(r(u,7)^r(u,18)^u>>>3)+w[i-7]+(r(v,17)^r(v,19)^v>>>10);
        }
        const t=h+(r(e,6)^r(e,11)^r(e,25))+((e&f)^(~e&g))+k[i]+w[i];
        const q=(r(a,2)^r(a,13)^r(a,22))+((a&b)^(a&c)^(b&c));
        h=g;g=f;f=e;e=d+t|0;d=c;c=b;b=a;a=t+q|0;
      }
      [a,b,c,d,e,f,g,h].forEach((v,i)=>state[i]+=v);
    }
    return Array.from(state,x=>x.toString(16).padStart(8,'0')).join('');
  };
  async function validate(data,e){
    const bytes=typeof data==='string'?new TextEncoder().encode(data):data;
    if(bytes.length!==e.bytes||bytes.length>limit)throw Error('Map size');
    const digest=globalThis.crypto && crypto.subtle && crypto.subtle.digest?
      Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),n=>n.toString(16).padStart(2,'0')).join(''):
      SG.portableSha256(bytes);
    if(digest!==e.sha256)throw Error('Map SHA-256');
    const text=new TextDecoder().decode(bytes),pack=JSON.parse(text);
    if(typeof pack.atlas!=='string'||!pack.atlas.startsWith('data:image/')||
       typeof pack.mesh!=='string'||!pack.mesh.trim())throw Error('Map structure');
    return {pack,text};
  }
  async function stream(response,e,progress,signal){
    if(!response.ok||Number(response.headers.get('content-length'))>limit||!response.body){
      await response.body?.cancel();throw Error('Map response '+response.status);
    }
    const reader=response.body.getReader(),total=e.bytes,data=new Uint8Array(total);
    let loaded=0;
    try{
      while(true){
        signal?.throwIfAborted();
        const {value,done}=await reader.read();
        if(done)break;
        if(loaded+value.length>total)throw Error('Map size');
        data.set(value,loaded);loaded+=value.length;
        progress?.({loaded,total,frac:loaded/total});
      }
    }finally{await reader.cancel().catch(()=>{});}
    return data.subarray(0,loaded);
  }
  async function load(e,{baseUrl,signal},progress){
    const {id,bytes,builtin}=e;
    if(!Number.isSafeInteger(bytes)||bytes<=0||bytes>limit)throw Error('Map size');
    signal?.throwIfAborted();
    let result,hit=false;
    if(!builtin){
      await scanned;
      const data=await read(e);
      if(data)try{result=await validate(data,e);hit=true;}catch{cached.delete(id);}
    }
    if(!result){
      const base=!builtin&&(baseUrl||SG.platform?.getMapCdnBase?.());
      const local=desktop&&location.protocol==='file:';
      const target=(base?new URL(e.file,base.replace(/\/?$/,'/')).href:e.file)+'?v='+e.version;
      signal?.throwIfAborted();
      let data;
      if(local&&!base)data=await desktop.readLocalMap(id);
      else{
        let response;
        try{response=await fetch(target,{signal,credentials:'omit',cache:'no-cache'});}
        catch(err){if(!local||signal?.aborted)throw err;}
        if(local&&!response?.ok)data=await desktop.readLocalMap(id);
        else data=await stream(response,e,progress,signal);
      }
      result=await validate(data,e);
    }
    signal?.throwIfAborted();
    const pack=await SG.decodePack(id,result.pack,signal);
    signal.throwIfAborted();
    if(!builtin){
      try{
        if(!hit)await write(e,result.text);
        cached.add(id);
      }catch{ /* Quota or private mode: the verified in-memory pack still works. */ }
    }
    return pack;
  }
  function ensureMap(id,{baseUrl,signal,onProgress}={}){
    const e=entries.get(id);
    if(!e)return Promise.reject(Error('Unknown map'));
    if(signal?.aborted)return Promise.reject(new DOMException('Map request cancelled','AbortError'));
    let job=inflight.get(id);
    if(!job){
      if(id==='house')return SG.texturesReady;
      if(loaded(id))return Promise.resolve(SG.unityPacks[id]);
      errors.delete(id);
      const controller=new AbortController(),subscribers=new Set();
      job={controller,subscribers};
      inflight.set(id,job);
      job.promise=load(e,{baseUrl,signal:controller.signal},p=>{
        for(const sub of subscribers)sub.onProgress?.(p);
      }).catch(err=>{
        if(!controller.signal.aborted&&err.name!=='AbortError')errors.add(id);
        throw err;
      }).finally(()=>{
        if(inflight.get(id)===job)inflight.delete(id);
        for(const sub of subscribers)sub.signal?.removeEventListener('abort',sub.abort);
        subscribers.clear();
      });
    }
    // Count callers independently even when they share a progress callback or have no signal.
    const sub={signal,onProgress};
    job.subscribers.add(sub);
    if(!signal)return job.promise;
    return new Promise((resolve,reject)=>{
      sub.abort=()=>{
        job.subscribers.delete(sub);
        reject(new DOMException('Map request cancelled','AbortError'));
        if(!job.subscribers.size){
          // Let an immediate retry start a fresh job before the old one settles.
          inflight.delete(id);
          job.controller.abort();
        }
      };
      signal.addEventListener('abort',sub.abort,{once:true});
      job.promise.then(resolve,reject);
    });
  }
  SG.mapLoader={getManifest:()=>SG.mapManifest,getEntry:id=>entries.get(id),isLoaded:loaded,
    getStatus:status,ensureMap,scanned};
})(typeof module==='object'?module.exports:window.SG);
