/* Optional TapTap host. Keep the adapter independently loadable by Node and Electron. */
(function(root){
  'use strict';
  const {SG}=root,P=SG.platform,q=new URLSearchParams(location.search);
  const config=P.config=root.CATS_TAPTAP||{};
  SG.mapCdnBase=config.cdn||SG.mapCdnBase;
  P.android=/Android/i.test(navigator.userAgent);
  if(!root.tap&&q.get('tapmock')==='1'){
    const mock=root.tap={mock:true,
      getMenuButtonBoundingClientRect:()=>({left:innerWidth-110,bottom:45}),
      setStorageSync:(k,v)=>sessionStorage.setItem(k,v),getStorageSync:k=>sessionStorage.getItem(k),
      login:()=>Promise.resolve({}),getUserInfo:()=>Promise.resolve({nickName:'Tap · Mochi'}),
      onShareAppMessage:f=>mock.card=f,onShow:f=>mock.show=f,onHide:f=>mock.hide=f,
      getLaunchOptionsSync:()=>({query:location.search}),shareAppMessage:o=>{mock.shared=o;return true;}};
  }
  const tap=root.tap,t=(...args)=>SG.i18n.t(...args);
  if(tap)P.name='taptap';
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
  P.login=async()=>{
    try{
      let res=tap.login?await request(tap,'login'):{};
      if(tap.getUserInfo)res=await request(tap,'getUserInfo');
      const u=res?.userInfo||res;
      return P.setProfile(u?.nickName||u?.nickname||u?.name,u?.avatarUrl||u?.avatar);
    }catch{return false;}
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
    const query=room?.code?'room='+encodeURIComponent(room.code)+'&'+(room.lan?'lan=1':'region='+encodeURIComponent(room.region||'asia-east')):'';
    const imageUrl=new URL(SG.mapLoader?.getEntry(map)?.thumb||'maps/thumbs/house.webp',location.href).href;
    const title=room?.code?t('inviteText',room.code,t(map),t(s.mode),n,max,Math.max(0,max-n)):t('title');
    return {title,query,imageUrl};
  };
  P.share=card=>send(tap,'shareAppMessage',card)||send(tap,'showShareboard',{templateId:config.template,sceneParam:card.query});
  safe(()=>tap.onShareAppMessage(()=>P.card()));
  safe(()=>tap.onShareMessage(()=>({templateId:config.template,sceneParam:P.card().query})));
  P.submitScore=stats=>{
    const mgr=safe(()=>tap.getLeaderboardManager());
    const scores=Object.entries(stats).filter(([k])=>config[k]).map(([k,score])=>({leaderboardId:config[k],score}));
    if(scores.length)send(mgr,'submitScores',{scores});
    if(!send(tap?.leaderboard,'submitScore',stats)&&!send(tap,'leaderboard',stats))cloud(stats);
  };
  P.friends=async()=>{
    try{
      const mgr=tap?.getLeaderboardManager?.();
      if(mgr&&config.overlookScore){
        const rows=await Promise.all(['overlookScore','wins'].map(async k=>config[k]?
          (await request(mgr,'loadLeaderboardScores',{leaderboardId:config[k],collection:'friends',maxSize:20})).scores:[]));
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
