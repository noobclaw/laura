/* Room transport. All wire IDs are server-assigned. Translate only identity
   fields, never user text or opaque WebRTC messages, to the game's "you". */
(function(SG){
  'use strict';
  // The submission archive can also open in a shell with no injected tap object.
  if(window.CATS_TAPTAP && SG.platform.name==='web')SG.platform.name='taptap';
  const {PROTO_VERSION}=SG.platform;
  const {t}=SG.i18n;
  const problem=reason=>Object.assign(Error(t(reason)),{reason});
  const desktop=window.CATS_DESKTOP;
  const preset=desktop?.defaultServerUrl||'wss://256btc.com/ws';
  const origin=/^https?:$/.test(location.protocol)?location.origin.replace(/^http/,'ws')+'/ws':preset;
  const N=SG.net={preset,origin,PROTO_VERSION};
  N.isTapBattle=()=>typeof (window.tap && window.tap.getOnlineBattleManager)==='function';
  N.canOnline=()=>N.isTapBattle() || SG.platform.name!=='taptap' || Boolean(SG.platform.config && SG.platform.config.server);
  const restricted=()=>SG.platform.name==='taptap'||N.isTapBattle();
  let client,chain=Promise.resolve();
  function battle(){
    if(client)return client;
    return client=SG.tapBattle.createClient({
      joined(m){
        G.net={...m,peers:[],saved:G.settings};
        if(SG.party?.data.wish)N.send({type:'wish',side:SG.party.data.wish});
        clearInterval(timer);timer=setInterval(()=>{N.move();flush();},105);
      },
      receive(m){
        const session=G.net;
        chain=chain.then(()=>{if(session&&G.net===session)return receive(m);})
          .catch(error=>{console.error('Tap room',m.type,error);notify(t('badData'));});
      },
      closed(e){G.toTitle();bus.emit('networkError',e.message);},
      report(e){notify(e.message);}
    });
  }
  let G,bus,ws,timer,retry,ops=[],address=SG.platform.config?.server||(desktop?preset:origin);
  try{address=SG.platform.storage.getItem('cats.server')||address;}catch{}
  N.address=()=>address;
  N.setAddress=value=>{
    let url;
    try{url=new URL(value.trim().replace(/^http/i,'ws'));}catch{throw problem('badUrl');}
    if(!/^wss?:$/.test(url.protocol)||url.username||url.password||url.hash)throw problem('badUrl');
    if(url.pathname==='/')url.pathname='/ws';
    address=url.href;
    try{SG.platform.storage.setItem('cats.server',address);}catch{}
    return address;
  };
  function notify(text){SG.ui.toast(text);}
  N.send=m=>{
    if(restricted()&&['chat','rtc'].includes(m.type))return;
    if(N.isTapBattle())return client?.send(m);
    if(ws?.readyState===1)ws.send(JSON.stringify(m));};
  const local=id=>id===G.net.id?'you':id;
  function translate(m){
    const st=m.st;
    if(st.battle){
      const b=st.battle;
      b.mvp=local(b.mvp);
      for(const k of ['sides','previous','points'])b[k]=Object.fromEntries(Object.entries(b[k]).map(([id,v])=>[local(id),v]));
    }
    st.order=st.order.map(local);
    st.players=Object.fromEntries(Object.values(st.players).map(p=>{
      p.id=local(p.id);p.found=p.found.map(local);return [p.id,p];
    }));
    st.winner=local(st.winner);st.lastCat=local(st.lastCat);
    for(const a of m.actors)a.id=local(a.id);
    for(const ev of m.events)for(const k of ['dog','cat','winner','by','id'])if(k in ev)ev[k]=local(ev[k]);
  }
  N.move=()=>{
    const e=G.me;
    if(!G.net?.initialized||G.net.mapRequest||performance.now()<G.net.unstuckUntil||!e||G.state.phase==='reveal'||e.out)return;
    const m={type:'move',phase:G.state.phase,breed:G.pick.cat.breed,dog:G.pick.dog.breed,size:e.size,
      v:{x:e.x,y:e.y,z:e.z,yaw:e.yaw,pitch:e.pitch||0,speed:e.speed,pose:e.c.pose,amount:e.c.poseAmount,
        flat:e.c.earFlat,air:e.air,eye:e.eyeH,height:e.h,cling:e.cling?{n:e.cling.n.slice(),f:e.cling.f.slice()}:null}};
    if(N.isTapBattle()){
      const prev=G.net.lastMove,v=m.v,a=prev?.v;
      if(prev&&prev.phase===m.phase&&prev.map===G.settings.map&&prev.breed===m.breed&&prev.dog===m.dog&&prev.size===m.size&&
        Math.hypot(a.x-v.x,a.y-v.y,a.z-v.z)<.015&&Math.abs(a.yaw-v.yaw)<.025&&Math.abs(a.pitch-v.pitch)<.025&&
        a.pose===v.pose&&a.amount===v.amount&&a.air===v.air&&a.flat===v.flat&&a.eye===v.eye&&a.height===v.height&&
        !!a.speed===!!v.speed&&(!a.cling&&!v.cling||a.cling&&v.cling&&
          a.cling.n.every((x,i)=>x===v.cling.n[i]&&a.cling.f[i]===v.cling.f[i])))return;
      G.net.lastMove={...m,map:G.settings.map};
    }
    N.send(m);
  };
  function flush(){
    while(ops.length)N.send({type:'paint',ops:ops.splice(0,100)});
  }
  function snapshotImage(bytes,n){
    const cv=document.createElement('canvas');cv.width=cv.height=n;
    cv.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(bytes.buffer,bytes.byteOffset,bytes.length),n,n),0,0);
    const tap=N.isTapBattle(),size=tap?256:512;
    const small=document.createElement('canvas');small.width=small.height=size;
    small.getContext('2d').drawImage(cv,0,0,size,size);
    try{
      const data=small.toDataURL('image/webp',tap?.74:.86);
      if(data.startsWith('data:image/webp;'))return data;
    }catch{}
    return small.toDataURL('image/png');
  }
  N.clearPaint=()=>{ops.length=0;};
  // The recipient reconciles small animation/interpolation differences after a replay.
  N.dogSkin=seed=>{
    const c=G.me.c;
    N.send({type:'skin',dogSeed:seed,hideFace:!!c.blank,alb:snapshotImage(c.alb,c.A),orm:snapshotImage(c.orm,c.A)});
  };
  N.snapshot=()=>{
    if(!G.net||!G.me||G.me.out||(G.me.team==='dog'&&G.state.phase==='seek')||!['lobby','prep','seek'].includes(G.state?.phase))return;
    const c=G.me.c;
    if(c._fx?.fillJob)G.fx.finishFill(c);
    N.move();flush();
    N.send({type:'skin',dogSkin:G.me.team==='dog',hideFace:!!c.blank,alb:snapshotImage(c.alb,c.A),orm:snapshotImage(c.orm,c.A)});
  };
  N.op=(kind,args)=>{
    const p=G.paint;
    if(N.isTapBattle()&&kind==='undo'){ops.push({kind});return;}
    if(N.isTapBattle()&&args.point){
      for(const k of ['point','u','v','dir','perp'])if(args[k])args[k]=args[k].map(x=>Math.round(x*10000)/10000);
    }
    ops.push({kind,...args,rgb:p.rgb.slice(),size:p.size,rough:p.rough,metal:p.metal,mirror:p.mirror,
      luminous:p.luminous,opacity:p.opacity,hard:p.hard?SG.RULES.paint.hardnessHard:SG.RULES.paint.hardnessSoft});
  };
  async function unpack(src,n){
    const img=new Image();img.src=src;await img.decode();
    if(img.width!==img.height||![256,512,1024].includes(img.width))throw Error('atlas size');
    const cv=document.createElement('canvas');cv.width=cv.height=n;
    const ctx=cv.getContext('2d');ctx.drawImage(img,0,0,n,n);
    return ctx.getImageData(0,0,n,n).data;
  }
  async function skin(m){
    const dog=m.dogSkin||m.dogSeed;
    const e=dog?(G.ent(m.id+'#h')||G.ent(m.id)):m.slot==null?G.ent(m.id):G.decoys.find(d=>d.decoyOf===m.id&&d.slot===m.slot);
    if(!e||e.team!==(dog?'dog':'cat'))return;
    const ticket=e.skinTicket=(e.skinTicket||0)+1;
    const c=e.c,[a,o]=await Promise.all([unpack(m.alb,c.A),unpack(m.orm,c.A)]);
    if(ticket!==e.skinTicket||e.c!==c)return;
    c.restore({a,o});if(dog)c.blank=!!m.hideFace;e.aligned=true;
    if(c._fx){c._fx.dirty={};c._fx.drips=[];G.fx.reflag(c);}
  }
  const vector=a=>new THREE.Vector3().fromArray(a);
  function paint(m){
    const e=G.ent(m.id);
    if(!e||e.team!==(m.dogSkin?'dog':'cat')||e===G.me)return;
    const c=e.c;
    if(m.dogSkin)c.blank=true;
    if(!c._fx)G.fx.attach(c);
    for(const op of m.ops){
      if(!op)continue;
      if(op.kind==='undo'){if(e.undo)c.undoStroke(e.undo);e.undo=null;continue;}
      if(!Array.isArray(op.rgb)||!Number.isFinite(op.size))continue;
      if(!c._stroke)c.beginStroke(op.luminous);
      if(op.kind==='fill'){
        G.fx.fill(c,op.rgb,op.rough,op.metal,op.parts,.1,null,op.opacity);G.fx.finishFill(c);
      }else if(op.kind==='stamp'&&Array.isArray(op.point)&&Array.isArray(op.u)&&Array.isArray(op.v)){
        G.fx.stamp(c,vector(op.point),vector(op.u),vector(op.v),op.size*2.45,op.id,op,op.flip);
      }else if(op.kind==='dab'&&Array.isArray(op.point)){
        if(op.pattern&&op.dir&&op.perp)c.paint(vector(op.point),op.size,op.rgb,op.rough,op.metal,op.hard,
          {type:op.pattern,dir:vector(op.dir),perp:vector(op.perp),scale:Math.max(.012,op.size*.5),rgb2:op.rgb2},op.opacity);
        else G.fx.dab(c,vector(op.point),op.size,op.rgb,op.rough,op.metal,op.hard,op.opacity);
      }
      if(op.kind==='end'||op.kind==='fill'||op.kind==='stamp')e.undo=c.endStroke()||e.undo;
    }
    e.skinTicket=(e.skinTicket||0)+1;G.fx.flush(c);e.aligned=false;
  }
  N.vote=()=>{
    const phase=G.state.phase;
    if(phase==='lobby')return N.send({type:'ready'});
    if(phase==='prep')N.move();
    N.send({type:'vote',phase});
  };
  const distance=e=>e&&G.me?Math.hypot(e.x-G.me.x,e.y-G.me.y,e.z-G.me.z):Infinity;
  N.like=id=>{
    const other=G.ents.filter(e=>e.pid!=='you'&&e.c.root.visible).sort((a,b)=>distance(a)-distance(b))[0];
    if(!G.liked&&(id||other))N.send({type:'like',id:id||other.pid});
  };
  function whistle(id,forced){
    const e=G.ent(id);if(!e)return;
    const d=distance(e);
    G.whistle(e,forced);
    bus.emit('whistle',{id,dist:d});
  }

  // Separate one-way audio sessions avoid simultaneous-offer glare. No
  // getUserMedia call on receipt of an offer, and no external LAN signalling.
  const links=new Map();
  let mic=null,muted=false,asking=false;
  N.audioPeers=()=>[...links.values()].map(l=>({id:l.id,state:l.pc.connectionState,volume:l.audio.volume,
    live:l.audio.srcObject?.getAudioTracks().some(t=>t.readyState==='live')||false}));
  function closeLink(key){
    const l=links.get(key);if(!l)return;
    l.pc.close();l.audio.pause();l.audio.srcObject=null;links.delete(key);
  }
  function dropVoice(){
    mic?.getTracks().forEach(t=>t.stop());mic=null;
    for(const key of links.keys())closeLink(key);
  }
  function relay(id,msg){if(!G.net?.peers.includes(id))return;N.send({type:'rtc',id,signal:JSON.stringify(msg)});}
  function volume(l){
    l.audio.volume=muted||SG.platform.hidden?0:Math.max(0,1-distance(G.ent(l.id+'#h')||G.ent(l.id))/12)**2;
  }
  N.refreshVolume=()=>links.forEach(volume);
  function link(id,out){
    const key=id+out;
    if(links.has(key))return links.get(key);
    const iceServers=G.net.lan || navigator.onLine===false ? [] : (SG.voiceIceServers || [
      {urls:'stun:stun.l.google.com:19302'},
      {urls:'stun:stun1.l.google.com:19302'},
      {urls:'stun:stun.cloudflare.com:3478'}
    ]);
    const pc=new RTCPeerConnection({iceServers}),audio=new Audio(),l={id,out,pc,audio,pending:[]};
    links.set(key,l);
    pc.onicecandidate=e=>{if(e.candidate)relay(id,{out,ice:e.candidate});};
    pc.ontrack=e=>{
      if(out)return;
      audio.srcObject=e.streams[0]||new MediaStream([e.track]);volume(l);
      audio.play().catch(()=>notify(t('clickVoice')));
    };
    pc.onconnectionstatechange=()=>{if(pc.connectionState==='failed')notify(t('weakVoice'));};
    return l;
  }
  async function offer(id){
    if(restricted()||!mic||links.has(id+true))return;
    try{
      const {pc}=link(id,true);
      for(const t of mic.getAudioTracks())pc.addTrack(t,mic);
      await pc.setLocalDescription(await pc.createOffer());
      relay(id,{out:true,sdp:pc.localDescription});
    }catch{notify(t('noVoice'));}
  }
  async function signal(m){
    if(restricted())return;
    try{
      const s=JSON.parse(m.signal),out=!s.out;
      if(s.stop){closeLink(m.id+out);return;}
      if(!window.RTCPeerConnection||out&&!mic)return;
      const l=link(m.id,out),pc=l.pc;
      if(s.ice){
        if(pc.remoteDescription)await pc.addIceCandidate(s.ice);else l.pending.push(s.ice);
      }else if(s.sdp){
        await pc.setRemoteDescription(s.sdp);
        for(const ice of l.pending.splice(0))await pc.addIceCandidate(ice);
        if(!out){
          await pc.setLocalDescription(await pc.createAnswer());
          relay(m.id,{out:false,sdp:pc.localDescription});
        }
      }
    }catch{notify(t('noVoice'));}
  }
  function peers(){
    for(const [key,l] of links)if(!G.net.peers.includes(l.id))closeLink(key);else volume(l);
    if(mic)for(const id of G.net.peers)offer(id);
  }
  N.voice=async k=>{
    if(restricted())return;
    if(k==='b'){muted=!muted;peers();return notify(muted?t('muted'):t('unmuted'));}
    if(mic){
      mic.getTracks().forEach(t=>t.stop());mic=null;
      for(const id of G.net.peers){relay(id,{out:true,stop:true});closeLink(id+true);}
      return notify(t('micOff'));
    }
    if(asking)return;
    const session=G.net;asking=true;
    try{
      if(!window.isSecureContext||!navigator.mediaDevices?.getUserMedia||!window.RTCPeerConnection)
        return notify(t('secure'));
      const stream=await navigator.mediaDevices.getUserMedia({audio:true});
      if(session!==G.net)return stream.getTracks().forEach(t=>t.stop());
      mic=stream;peers();notify(t('micOn'));
    }catch{notify(t('micError'));}
    finally{asking=false;}
  };
  async function receive(m){
    const session=G.net;
    if(m.type==='state'){
      if(!SG.mapLoader.isLoaded(m.settings.map)){
        try{
          await SG.ui2.prepareMap(m.settings.map,session.lan?N.base(session.url):undefined,session);
        }catch(err){
          if(session===G.net&&(ws||session.roomId))G.toTitle();
          if(err.name==='AbortError')return;
          throw err;
        }
        if(session!==G.net||(!ws&&!session.roomId))return;
      }
      session.peers=m.st.order.filter(id=>id!==session.id&&!m.st.players[id].bot&&m.st.players[id].connected);
      session.players=session.peers.length+1;
      translate(m);session.host=m.host===session.id;
      G.networkFrame(m);peers();return;
    }
    if(restricted()&&m.type==='chat')return;
    if(m.type==='rtc')return signal(m);
    if(m.id)m.id=local(m.id);
    switch(m.type){
      case 'score':
        for(const e of m.events)bus.emit('score',{...e,cat:local(e.cat),by:local(e.by)});
        return;
      case 'aligned':return G.networkAligned();
      case 'correct':
        G.net.lastMove=null;
        if(m.unstuck){
          G.net.unstuckUntil=0;
          if(G.me&&m.phase===G.state.phase)G.applySpawn(m.v);
          return;
        }
        if(G.me&&m.phase===G.state.phase)G.place(G.me.id,m.v.x,m.v.y,m.v.z,m.v.yaw);
        return;
      case 'seal':
        if(G.paint.on)G.setPaintMode(false);else if(G.me?.team==='cat'||G.me?.c._fx)N.snapshot();
        N.send({type:'sealed'});return;
      case 'skin':return skin(m);
      case 'paint':return paint(m);
      case 'blast':m.hit=local(m.hit);m.friend=local(m.friend);return G.networkBlast(m);
      case 'dry':return bus.emit('dryfire');
      case 'notice':return notify(t(m.reason,m.name));
      case 'kicked':G.toTitle();return bus.emit('networkError',t('kicked'));
      case 'quick':
        m.text=t('quip'+m.index);
        // fall through to the regular speech bubble and chat ribbon
      case 'chat':
        bus.emit('say',{...m,ms:5500});bus.emit('message',m);return;
      case 'meow':return whistle(m.id,m.forced);
      case 'like':
        if(m.from===session.id)G.liked=true;
        G.likes[m.id]=m.n;bus.emit('like',m);return;
    }
  }
  let generation=0;
  const pending=new Set();
  function connect(url,request,lan=null){
    return new Promise((resolve,reject)=>{
      const listing=request.type==='list';
      let socket;
      try{socket=new WebSocket(url);}catch{return reject(problem('badUrl'));}
      let joined=false,done=false,chain=Promise.resolve();
      function finish(error,value){
        if(done)return;
        done=true;clearTimeout(timeout);pending.delete(cancel);
        if(!joined)socket.close();
        if(error)reject(problem(error));else resolve(value);
      }
      const cancel=()=>finish('cancel');
      if(!listing)pending.add(cancel);
      const timeout=setTimeout(()=>finish('timeout'),8000);
      socket.onopen=()=>{
        if(done)return;
        socket.send(JSON.stringify({...request,proto:PROTO_VERSION,
          nickname:listing?undefined:SG.platform.displayName()}));
        request=null;
      };
      socket.onmessage=e=>{
        if(done&&!joined)return;
        let m;
        try{m=JSON.parse(e.data);}catch{return finish('badData');}
        if(!joined&&m.proto!==PROTO_VERSION)return finish('version');
        if(m.type==='error')return finish(m.reason||'noNet');
        if(listing&&m.type==='rooms')return finish(null,m.rooms);
        if(!listing&&!joined&&m.type==='joined'){
          joined=true;ws=socket;
          if(m.region==='lan')lan ||= {url:N.base(url)};
          G.net={...m,url,lan,peers:[],saved:G.net?.saved||G.settings};
          if(SG.party?.data.wish)N.send({type:'wish',side:SG.party.data.wish});
          clearInterval(timer);timer=setInterval(()=>{N.move();flush();},60);
          finish(null,m.code);return;
        }
        chain=chain.then(()=>{if(socket===ws)return receive(m);}).catch(error=>{
          console.error('Room message',m.type,error);notify(t('badData'));
        });
      };
      socket.onclose=()=>{
        if(!joined)return finish('noNet');
        if(socket!==ws||!G.net)return;
        ws=null;G.net.mapRequest?.abort();clearInterval(timer);dropVoice();N.clearPaint();
        const session=G.net;
        notify(t('reconnecting'));
        let n=0;
        async function resume(){
          if(G.net!==session)return;
          try{await connect(url,{type:'join',code:session.code,token:session.token},lan);}
          catch(e){if(G.net!==session)return;
            if(++n<4&&e.reason!=='version')retry=setTimeout(resume,1200);
            else{G.toTitle();bus.emit('networkError',t(e.reason==='version'?'version':'disconnected'));}}
        }
        retry=setTimeout(resume,600);
      };
    });
  }
  N.base=url=>N.isTapBattle()?location.href:new URL('/',url.replace(/^ws/,'http')).href;
  N.list=(url=address,region)=>{
    if(!N.canOnline())throw problem('noNet');
    return N.isTapBattle()?battle().list():connect(url,{type:'list',region});
  };
  N.nodes=region=>[...new Set(SG.platform.getRegions()
    .filter(n=>region==='all'||n.id===region).map(n=>n.url))];
  N.cancel=()=>{generation++;client?.cancel();for(const stop of pending)stop();};
  function begin(){
    if(G.net)G.toTitle();
    N.cancel();
    return generation;
  }
  N.match=async(options={})=>{
    if(!N.isTapBattle())throw problem('noNet');
    begin();
    return battle().match({name:t('defaultName'),map:'house',maxPlayers:6,...options});
  };
  N.join=(code,url=address,password,direct=false)=> {
    if(!N.canOnline())throw problem('noNet');
    begin();
    if(N.isTapBattle())return battle().join(code,password,direct);
    return connect(url,{type:'join',code:code.toUpperCase(),password});
  };
  N.create=async(settings,isLan)=>{
    if(!N.canOnline())throw problem('noNet');
    const ticket=begin();
    if(N.isTapBattle())return battle().create(settings);
    const region=isLan?'lan':settings.region||'asia-east';
    if(isLan&&desktop){
      // The existing shell owns one LAN service. Don't tear down another player's room.
      if(hosted){
        // Public lists omit private rooms. Check the service itself before reusing its port.
        const health=await fetch(N.base(hosted.wsUrl)+'healthz',{signal:AbortSignal.timeout(3000)})
          .then(r=>r.json()).catch(()=>null);
        if(health?.rooms)throw problem('lanBusy');
      }
      if(ticket!==generation)throw problem('cancel');
      hosted=null;
      let info;
      try{info=await desktop.startLanHost({...settings,region,proto:PROTO_VERSION});}
      catch{throw problem('noNet');}
      if(ticket!==generation){await desktop.stopLanHost();throw problem('cancel');}
      hosted={wsUrl:info.wsUrl};
      try{return await connect(info.wsUrl,{type:'join',code:info.code,token:info.token},info);}
      catch(error){hosted=null;await desktop.stopLanHost();throw error;}
    }
    if(isLan&&location.protocol==='file:')throw problem('lanWeb');
    const url=isLan?origin:N.nodes(region)[0]||address;
    return connect(url,{type:'create',settings,region},isLan?{url:N.base(url)}:null);
  };
  let hosted;
  // The desktop host stays alive across migration. Stop it once the room is empty.
  async function releaseHost(service){
    if(hosted!==service)return;
    try{
      const health=await fetch(N.base(service.wsUrl)+'healthz',{signal:AbortSignal.timeout(3000)}).then(r=>r.json());
      if(hosted!==service)return;
      if(!health.rooms){hosted=null;await desktop.stopLanHost();return;}
      setTimeout(()=>releaseHost(service),4000);
    }catch{if(hosted===service)setTimeout(()=>releaseHost(service),4000);}
  }
  N.leave=()=>{
    G.net?.mapRequest?.abort();
    N.cancel();clearTimeout(retry);clearInterval(timer);N.clearPaint();dropVoice();
    if(hosted&&G.net?.lan?.token){const service=hosted;setTimeout(()=>releaseHost(service),250);}
    if(client)client.leave();else N.send({type:'leave'});
    ws?.close();ws=null;
    if(G.net)G.settings=G.net.saved;
    G.net=null;G.tags=false;G.roomSeed=null;G.likes={};G.liked=false;
  };
  N.init=(game,events)=>{
    G=game;bus=events;
    window.addEventListener('pagehide',()=>client?.disconnect());
    bus.on('strokeEnd',()=>{if(G.net)N.op('end',{});});
    bus.on('paintmode',e=>{if(G.net&&!e.on&&G.me?.c._fx)N.snapshot();});
    bus.on('body',()=>{if(G.net&&!N.isTapBattle())N.snapshot();});
    window.addEventListener('pointerdown',()=>{for(const l of links.values())if(l.audio.srcObject&&l.audio.paused)l.audio.play().catch(()=>{});});
  };
})(window.SG);
