/* Optional TapTap host. Keep the adapter independently loadable by Node and Electron. */
(function(root){
  'use strict';
  const {SG}=root,P=SG.platform,q=new URLSearchParams(location.search);
  const config=P.config=root.CATS_TAPTAP||{};
  SG.mapCdnBase=config.cdn||SG.mapCdnBase;
  P.android=/Android/i.test(navigator.userAgent);
  P.isTapBuild=!!root.CATS_TAPTAP;
  P.tapAuthed=false;
  if(!P.isTapBuild&&!root.tap&&q.get('tapmock')==='1'){
    const mock=root.tap={mock:true,
      getMenuButtonBoundingClientRect:()=>({left:innerWidth-114,top:10,right:innerWidth-10,bottom:44,width:104,height:34}),
      setStorageSync:(k,v)=>sessionStorage.setItem(k,v),getStorageSync:k=>sessionStorage.getItem(k),
      login:()=>Promise.resolve({}),getUserInfo:()=>Promise.resolve({nickName:'Tap · Mochi'}),
      onShareAppMessage:f=>mock.card=f,onShow:f=>mock.show=f,onHide:f=>mock.hide=f,
      getLaunchOptionsSync:()=>({query:location.search}),shareAppMessage:o=>{mock.shared=o;return true;}};
    let manager;
    mock.getOnlineBattleManager=()=>manager??=mockBattle(mock);
  }
  const tap=root.tap,t=(...args)=>SG.i18n.t(...args);
  if(P.isTapBuild||tap)P.name='taptap';
  if(typeof tap?.getOnlineBattleManager==='function')P.getMapCdnBase=()=>'';
  // Same-origin, multi-tab test double. The registry stores only RoomInfo.
  // BroadcastChannel also echoes locally to exercise sender filtering.
  function mockBattle(mock){
    const key='cats.tapbattle.mock.v1',channel=new BroadcastChannel(key);
    const id=crypto.randomUUID(),encoder=new TextEncoder(),times=[];
    const log=mock.battleStats={calls:[],violations:[],methods:[]};
    let roomId,listener,connected=false;
    function dispatch({room,event,info}){
      if(room!==roomId||info.type===1&&!info.receivers?.includes(id))return;
      listener?.[event]?.(info);
      if(event==='onPlayerKicked'&&info.playerId===id)roomId=null;
    }
    channel.onmessage=e=>dispatch(e.data);
    function emit(event,info){
      const data={room:roomId,event,info};
      channel.postMessage(data);dispatch(data);
    }
    function check(value,ok){
      if(!ok){log.violations.push(value);throw Error(value);}
    }
    function size(value){
      const n=encoder.encode(value||'').length;
      check('2048 bytes',n<=2048);return n;
    }
    function operation(name,fn){
      return o=>{
        const run=()=>{
          try{
            log.methods.push(name);
            if(!connected&&name!=='connect')throw Error('disconnected');
            const rooms=JSON.parse(localStorage.getItem(key)||'{}'),room=rooms[roomId];
            const save=()=>localStorage.setItem(key,JSON.stringify(rooms));
            const data=o.data||{};
            if(name==='sendCustomMessage'||name==='updateRoomProperties'){
              const now=performance.now(),n=size(data.msg??data.customProperties);
              while(times.length&&now-times[0]>=1000)times.shift();
              check('15/sec',times.length<15);times.push(now);
              log.calls.push({name,now,bytes:n,chunk:data.msg&&JSON.parse(data.msg)._c});
            }
            const result=fn({rooms,room,save,data,o});
            o.success?.(result||{});
          }catch(e){o.fail?.({errno:1,errMsg:e.message});}
        };
        if(navigator.locks&&['createRoom','matchRoom','joinRoom','kickRoomPlayer','updateRoomProperties'].includes(name))
          navigator.locks.request(key,run);
        else run();
      };
    }
    function enter(name){
      return operation(name,({rooms,data,save})=>{
        const c=data.roomCfg,p=data.playerCfg;
        size(p.customProperties);
        let room=rooms[data.roomId];
        if(c){
          check('matchParams',c.matchParams?.level==='1'&&c.matchParams?.score==='0'&&c.type==='party');
          check('name',(name==='createRoom')===('name' in c));size(c.customProperties);
          if(name==='matchRoom')room=Object.values(rooms).find(r=>{
            const meta=JSON.parse(r.customProperties);
            return r.type===c.type&&meta.public!==false&&!meta.locked&&meta.phase==='lobby'&&r.players.length<r.maxPlayerCount;
          });
          if(!room){
            const rid='room_'+crypto.randomUUID().slice(0,20);
            room=rooms[rid]={...c,id:rid,ownerId:id,players:[],createTime:String(Date.now())};
          }
        }
        if(!room||room.players.length>=room.maxPlayerCount)throw Error('missing or full');
        roomId=room.id;
        const playerInfo={...p,id,status:1};room.players.push(playerInfo);save();
        emit('onPlayerEntered',{roomId,playerInfo});
        return {roomInfo:room};
      });
    }
    function remove({room,rooms,save},playerId){
      if(!room)return;
      room.players=room.players.filter(p=>p.id!==playerId);
      if(!room.players.length)delete rooms[roomId];
      else if(room.ownerId===playerId)room.ownerId=room.players[0].id;
      save();
      if(id!==playerId)emit('onPlayerKicked',{playerId});
      emit('onPlayerLeft',{playerId,roomId,ownerId:room.ownerId});
      if(id===playerId)roomId=null;
    }
    return {
      registerListener(l){listener=l;},
      connect:operation('connect',()=>{connected=true;return {playerId:id};}),
      createRoom:enter('createRoom'),matchRoom:enter('matchRoom'),joinRoom:enter('joinRoom'),
      getRoomList:operation('getRoomList',({rooms,data:d})=>({rooms:Object.values(rooms)
        .filter(r=>r.type===d.roomType).slice(d.offset,d.offset+d.limit)})),
      updateRoomProperties:operation('updateRoomProperties',({room,data,save})=>{
        if(room?.ownerId!==id)throw Error('owner');
        Object.assign(room,data);save();emit('onRoomPropertiesChanged',{...data,id:roomId,ownerId:id});
      }),
      sendCustomMessage:operation('sendCustomMessage',({room,data})=>{
        if(!room||![0,1].includes(data.type))throw Error('room');
        if(data.type===1)check('receivers',Array.isArray(data.receivers)&&data.receivers.length>0&&data.receivers.length<=20);
        emit('onCustomMessageReceived',{playerId:id,message:data.msg,type:data.type,receivers:data.receivers});
      }),
      kickRoomPlayer:operation('kickRoomPlayer',args=>{
        if(args.room?.ownerId!==id||JSON.parse(args.room.customProperties).phase!=='lobby')throw Error('owner');
        remove(args,args.o.playerId);
      }),
      leaveRoom:operation('leaveRoom',args=>remove(args,id)),
      disconnect:operation('disconnect',args=>{remove(args,id);connected=false;})
    };
  }
  function safe(fn){try{return fn();}catch{}}
  function request(api,key,args={},timeout=5000){
    return new Promise((resolve,reject)=>{
      const timer=setTimeout(()=>reject(Error(key)),timeout);
      const success=v=>{clearTimeout(timer);resolve(v);},fail=e=>{clearTimeout(timer);reject(e);};
      try{
        const r=api[key]({...args,success,fail,callback:{onSuccess:success,onFailure:fail}});
        if(r?.then)r.then(success,fail);
        else if(r!==undefined)r===false?fail(r):success(r);
      }catch(e){fail(e);}
    });
  }
  P.readClipboard=async()=>{
    if(tap?.getClipboardData){
      try{
        const result=await request(tap,'getClipboardData');
        return typeof result==='string'?result:result?.data;
      }catch{} // Fall through to the browser when the host API fails.
    }
    return navigator.clipboard?.readText();
  };
  P.writeClipboard=async data=>{
    if(tap?.setClipboardData){
      try{await request(tap,'setClipboardData',{data});return;}
      catch{} // A missing or denied browser API is handled by the caller.
    }
    await navigator.clipboard.writeText(data);
  };
  function send(api,key,args){
    if(typeof api?.[key]!=='function')return false;
    return safe(()=>{
      const fail=()=>SG.ui?.toast(t('tapFailed'));
      const res=api[key]({...args,fail,callback:{onFailure:fail,onSuccess:()=>{}}});
      res?.catch?.(fail);return res!==false;
    })||false;
  }
  function cloud(obj){
    const KVDataList=Object.entries(obj).map(([key,v])=>({key,value:String(v)}));
    if(!send(tap,'cloudSave',{data:obj}))send(tap,'setUserCloudStorage',{KVDataList});
  }
  if(tap){
    const store=P.storage,local={...store},memory=new Map();
    const keys=['cats.party.v1','cats.id','cats.nickname','cats.lang','cats.opts','cats.server'];
    store.getItem=k=>memory.get(k)??local.getItem(k);
    store.setItem=(k,v)=>{
      v=String(v);memory.set(k,v);
      const a=local.setItem(k,v),b=safe(()=>tap.setStorageSync(k,v)!==false);
      if(k==='cats.party.v1')cloud({[k]:v});
      return !!(a||b);
    };
    for(const key of keys){
      const browser=local.getItem(key),native=safe(()=>tap.getStorageSync(key));
      const v=browser||native;
      if(typeof v!=='string'||!v)continue;
      memory.set(key,v);
      if(!browser)local.setItem(key,v);
      if(v!==native)safe(()=>tap.setStorageSync(key,v));
    }
    function safeArea(){
      const r=safe(()=>tap.getMenuButtonBoundingClientRect()),el=document.documentElement;
      el.classList.add('tap-host');
      el.style.setProperty('--tap-top',Math.ceil((r?.bottom||r?.top+r?.height||48)+8)+'px');
      el.style.setProperty('--tap-right',Math.ceil((innerWidth-r?.left||r?.width+12||116)+10)+'px');
    }
    P.safeArea=safeArea;safeArea();root.addEventListener('resize',safeArea);
  }
  P.showGate=()=>{
    if(document.getElementById('tap-gate'))return;
    const gate=document.createElement('section');
    gate.id='tap-gate';
    gate.innerHTML='<div><strong>🐾</strong><h1></h1><p></p><a href="https://www.taptap.cn/app/1162490"></a></div>';
    gate.querySelector('h1').textContent=t('tapOnly');
    gate.querySelector('p').textContent=t('tapOpenHint');
    gate.querySelector('a').textContent='💚 '+t('tapOpen');
    document.body.appendChild(gate);
    document.getElementById('boot').hidden=true;
    gate.querySelector('a').focus();
  };
  async function profile(){
    const info=await request(tap,'getUserInfo');
    const u=info?.userInfo||info;
    if(!P.setProfile(u?.nickName||u?.nickname||u?.name,u?.avatarUrl||u?.avatar))return false;
    P.tapAuthed=true;
    SG.bus?.emit('tapProfile');
    return true;
  }
  if(P.isTapBuild && tap?.getUserInfo)profile().catch(()=>{});
  let pendingLogin;
  P.login=async()=>{
    try{
      if(tap?.login)await request(tap,'login');
      if(tap?.getUserInfo)return await profile();
      if(tap?.login)P.tapAuthed=true;
      return P.tapAuthed;
    }catch{return false;}
  };
  P.ensureTapAccount=async()=>{
    if(!P.isTapBuild||P.tapAuthed)return true;
    if(!pendingLogin)pendingLogin=P.login();
    try{return !!(await pendingLogin);}
    finally{pendingLogin=null;}
  };
  function parse(query){
    const q=new URLSearchParams(query?.sceneParam||query||'');
    if(q.has('sceneParam'))return new URLSearchParams(q.get('sceneParam'));
    return q;
  }
  let pending=parse(safe(()=>tap.getLaunchOptionsSync().query)),ready=false;
  function accept(query){
    const p=parse(query);
    if(!p.has('room'))return;
    if(!ready){pending=p;return;}
    SG.ui2.invite(p);
  }
  P.launch=params=>{ready=true;SG.ui2.invite(pending.has('room')?pending:params);};
  let hidden=false;
  function visibility(){
    P.hidden=hidden||document.hidden;
    const ctx=SG.audio?.ctx;
    safe(()=>ctx?.[P.hidden?'suspend':'resume']()?.catch?.(()=>{}));
    SG.net?.refreshVolume?.();
    if(P.hidden){SG.game?.stopInput?.();SG.touch?.reset?.();}
  }
  document.addEventListener('visibilitychange',visibility);
  safe(()=>tap.onHide(()=>{hidden=true;visibility();}));
  safe(()=>tap.onShow(res=>{hidden=false;P.safeArea?.();visibility();accept(res?.query);}));
  P.initAudio=()=>{
    const a=SG.audio,unlock=a.unlock.bind(a);
    a.unlock=()=>{if(!P.hidden)unlock();};visibility();
  };
  P.vibrate=(type='light')=>{
    if(SG.game?.opts.vibration===false||P.hidden)return;
    if(!send(tap,'vibrateShort',{type}))safe(()=>navigator.vibrate(type==='medium'?36:16));
  };
  P.card=(room=SG.game?.net)=>{
    const g=SG.game,s=g?.settings||{},map=SG.room?.map||'house';
    const n=room?.players||1,max=s.maxPlayers||6;
    const query=room?.roomId?'room='+encodeURIComponent(room.roomId)+'&code='+encodeURIComponent(room.code):room?.code?'room='+encodeURIComponent(room.code)+'&'+(room.lan?'lan=1':'region='+encodeURIComponent(room.region||'asia-east')):'';
    const imageUrl=new URL(SG.mapLoader?.getEntry(map)?.thumb||'maps/thumbs/house.webp',location.href).href;
    const title=room?.code?t('inviteText',room.code,t(map),t(s.mode),n,max,Math.max(0,max-n)):t('title');
    return {title,query,imageUrl};
  };
  P.share=card=>send(tap,'shareAppMessage',card)||send(tap,'showShareboard',{templateId:config.template,sceneParam:card.query});
  safe(()=>tap.onShareAppMessage(()=>P.card()));
  safe(()=>tap.onShareMessage(()=>({templateId:config.template,sceneParam:P.card().query})));
  P.submitScore=stats=>{
    const mgr=safe(()=>tap.getLeaderboardManager());
    const scores=Object.entries(stats).filter(([k])=>config[k]).map(([k,score])=>({
      leaderboardId:config[k],score:Number.isFinite(+score)?Math.max(0,Math.round(+score)):0
    }));
    if(scores.length)send(mgr,'submitScores',{scores});
    if(!send(tap?.leaderboard,'submitScore',stats)&&!send(tap,'leaderboard',stats))cloud(stats);
  };
  P.friends=async()=>{
    try{
      const mgr=tap?.getLeaderboardManager?.();
      if(mgr&&config.overlookScore){
        async function load(opts){
          const res=await request(mgr,'loadLeaderboardScores',opts);
          const list=res?.scores||res?.data||res;
          return Array.isArray(list)?list:[];
        }
        const rows=await Promise.all(['overlookScore','wins'].map(async k=>{
          if(!config[k])return [];
          const opts={leaderboardId:config[k],maxSize:20};
          const friends=await load({...opts,collection:'friends'}).catch(()=>null);
          if(friends&&(friends.length||k!=='overlookScore'))return friends;
          return load(opts).catch(()=>[]);
        }));
        const merged=new Map();
        for(const [i,list] of rows.entries())for(const r of list){
          const user=r.user||r.player||r,name=user.nickName||user.nickname||user.name;
          const id=user.openId||user.id||name;
          merged.set(id,{...merged.get(id),name,[i?'wins':'overlookScore']:r.score});
        }
        return [...merged.values()];
      }
      const res=await request(tap.leaderboard,'getFriends');
      return res?.data||res?.scores||res||[];
    }catch{return [];}
  };
  P.imageAction=async(canvas,album)=>{
    const data=canvas.toDataURL('image/png');
    let filePath=data;
    try{
      const fs=tap?.getFileSystemManager?.(),dir=tap?.env?.USER_DATA_PATH;
      if(fs&&dir){
        const path=dir+'/cats-party.png';
        await request(fs,'writeFile',{filePath:path,data:data.split(',')[1],encoding:'base64'});
        filePath=path;
      }
    }catch{}
    if(album){
      if(tap?.saveImageToPhotosAlbum){
        try{await request(tap,'saveImageToPhotosAlbum',{filePath});return;}catch{}
      }
      const a=document.createElement('a');a.download='cats-party.png';a.href=data;a.click();return;
    }
    const payload={...P.card(),filePath,imageUrl:filePath,images:[filePath]};
    for(const k of ['openMoment','publishMoment','shareImage','shareAppMessage'])if(send(tap,k,payload))return;
    try{
      const file=new File([await (await fetch(data)).blob()],'cats-party.png',{type:'image/png'});
      if(navigator.canShare?.({files:[file]}))return await navigator.share({files:[file]});
    }catch{}
    return P.imageAction(canvas,true);
  };
})(window);
