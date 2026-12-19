(function(SG){
  'use strict';
  const P=SG.platform,{t}=SG.i18n,tap=window.tap,cfg=P.config;
  const key='cats.party.v1',boot=Date.now(),q=new URLSearchParams(location.search);
  const demo=!cfg.rewarded&&(q.get('admock')==='1'||tap?.mock||(!tap?.createRewardedVideoAd&&!/Android|iPhone|iPad|Mobile/i.test(navigator.userAgent)));
  const maps=['gallery','garden'],items=['origami','muscle','octopus','shades','question'];
  // Keep wire breeds and saved sticker IDs stable. Each product has a separate wardrobe slot.
  const catalog=[],index=new Map();
  function add(slot,ids,bases,levels){
    ids.split(' ').forEach((id,i)=>{
      const tier=+levels[i],free=tier===0;
      const product={id,slot,category:slot==='head'||slot==='back'?'gear':slot==='map'||slot==='gun'?'arsenal':slot,
        i,base:bases?bases.split(' ')[i]:id,tier,free,views:free?0:tier+1,
        price:free?0:slot==='map'?600:id==='shades'?180:[0,180,360,600][tier],name:slot==='map'?id:'goods'+slot+i};
      catalog.push(product);index.set(id,product);
    });
  }
  add('cat','mecha bowCat detective soda bunny sprout snow ghost astronaut dino bee panda crystal mochi daifuku tofu origami muscle azuki octopus',
    'tofu mochi mochi daifuku azuki mochi daifuku mochi tofu muscle azuki daifuku origami mochi daifuku tofu origami muscle azuki octopus','32112121322130002202');
  add('dog','saint robotDog frenchie angelDog patrol pinkDog pirateDog cyber dalmatian shiba corgi husky',
    'shiba husky corgi shiba husky shiba corgi husky corgi shiba corgi husky','231321231000');
  add('skin',Array.from({length:30},(_,i)=>'skin'+i).join(' '),null,'321132121311212321123121312123');
  add('head','crown halo horns shades headset bow duck leaf cap pirate space chef witch blossom topHat bolt',null,'3222221112322211');
  add('back','wings bat jet bag butterfly bowCape nebula booster rotor rainbow donut carrot flash goldCape ice balloons',null,'3221223212112232');
  add('gun','rainbowGun candyGun bubbleGun wand cannon graffiti frost sakura',null,'01223212');
  add('map','house market street garden gallery',null,'00033');
  const today=()=>Math.floor((Date.now()+8*3600000)/86400000);
  let data={coins:120,items:{},wins:0,catches:0,overlookScore:0,records:[],rounds:0};
  try{
    const old=JSON.parse(P.storage.getItem(key));
    if(Number.isSafeInteger(old?.coins)){
      data.coins=old.coins;
      if(old.items&&typeof old.items==='object'&&Array.isArray(old.records))data={...data,...old};
    }
  }catch{}
  if(!data.outfit||typeof data.outfit!=='object')data.outfit={};
  const save=()=>P.storage.setItem(key,JSON.stringify(data));
  save();
  function preview(){
    return new Promise(resolve=>{
      const d=SG.ui2.dialog(t('adPreview'));
      for(const [i,k] of ['adFinish','adExit'].entries()){
        const b=SG.ui.h('button','btn '+(i?'':'cat'),t(k),d);
        b.onclick=()=>d.close(i?'skip':'ended');
      }
      d.addEventListener('close',()=>resolve(d.returnValue==='ended'),{once:true});
    });
  }
  async function show(ad){
    try{await ad.show();}
    catch{await ad.load();await ad.show();}
  }
  function video(){
    return new Promise(resolve=>{
      const opts={orientation:'landscape'};
      if(cfg.rewarded)opts.adUnitId=cfg.rewarded;
      const ad=tap.createRewardedVideoAd(opts);
      let done=false,retried=false;
      const finish=ok=>{
        if(done)return;
        done=true;clearTimeout(timer);resolve(ok);
        ad.offClose?.(close);ad.offError?.(error);
      };
      const close=r=>finish(r?.isEnded===true);
      const error=()=>{
        if(done)return;
        if(retried)return finish(false);
        retried=true;
        Promise.resolve().then(()=>ad.load()).then(()=>{if(!done)return ad.show();}).catch(()=>finish(false));
      };
      const timer=setTimeout(()=>finish(false),120000);
      ad.onClose(close);ad.onError?.(error);
      Promise.resolve().then(()=>ad.show()).catch(()=>{if(!retried)error();});
    });
  }
  let busy=false,invited=false,due=false,lastAd=0,round='',result=null,active=new Set();
  P.ads={
    supported:!!(demo||tap?.createRewardedVideoAd),
    async showRewarded(){
      const day=Math.floor((Date.now()+8*3600000)/86400000);
      if(day!==data.day||!Number.isInteger(data.views)){data.day=day;data.views=0;}
      if(busy||data.views>=20||!this.supported)return false;
      busy=true;
      try{
        const ok=await (demo?preview():video());
        if(ok){data.views++;save();}
        return ok;
      }catch{return false;}finally{busy=false;}
    },
    async showInterstitial(){
      if(!due)return false;
      due=false;
      const now=Date.now(),g=SG.game;
      if(busy||invited||P.hidden||now-boot<120000||now-lastAd<180000||
        !(g.lobby||g.mode==='title')||!tap?.createInterstitialAd)return false;
      busy=true;
      try{
        const ad=tap.createInterstitialAd(cfg.interstitial?{adUnitId:cfg.interstitial}:{});
        await show({show:()=>{if(!g.lobby&&g.mode!=='title'||P.hidden||invited)throw Error();return ad.show();},load:()=>ad.load()});
        lastAd=Date.now();return true;
      }catch{return false;}finally{busy=false;}
    }
  };
  const item=id=>data.items[id]||{trials:0,views:0};
  const price=id=>index.has(id)?index.get(id).price:180;
  const allowed=id=>index.has(id)?index.get(id).free||!!item(id).owned||item(id).trials>0:
    id!=='question'||!!item(id).owned||item(id).trials>0;
  const outfit=()=>Object.keys(data.outfit).reduce((o,k)=>{
    const id=data.outfit[k];
    if(index.get(id)?.slot===k&&(allowed(id)||active.has(id)))o[k]=id;
    return o;
  },{});
  const use=id=>{
    const entry=item(id);
    if(!entry.owned&&entry.trials>0){entry.trials--;active.add(id);}
  };
  let paying=false;
  async function pay(cost,valid,grant){
    if(paying||!valid())return false;
    paying=true;
    try{
      if(cost>data.coins){SG.ui?.toast(t('poor'));return false;}
      if(!cost&&!await P.ads.showRewarded()){SG.ui?.toast(t('noReward'));return false;}
      if(!valid())return false;
      data.coins-=cost;grant();save();return true;
    }finally{paying=false;}
  }
  const A=SG.party={
    data,item,items,maps,allowed,price,catalog,outfit,product:id=>index.get(id),
    get claimed(){return data.daily===today();},
    daily(){return pay(0,()=>!A.claimed,()=>{data.daily=today();data.coins+=100;});},
    equip(id){
      const row=index.get(id);
      if(!row||!allowed(id))return false;
      const slot=row.slot;
      if(data.outfit[slot]===id)delete data.outfit[slot];else data.outfit[slot]=id;
      save();SG.game.refreshOutfit?.(slot);return true;
    },
    clearBody(){
      delete data.outfit.cat;
      SG.game.pick.cat.wardrobe=false;save();
    },
    endRound(){round='';active.clear();},
    invite(){invited=true;},
    unlock(id,coins){
      return pay(coins?price(id):0,()=>(id==='question'||index.has(id)&&!index.get(id).free)&&!item(id).owned,()=>{
        const e=data.items[id]=item(id);
        if(coins)e.owned=true;
        else{
          e.trials+=3;
          if(++e.views>=(index.get(id)?.views||3))e.owned=true;
        }
      });
    },
    pass(id){return item(id).owned?-1:item(id).trials;},
    wear(id){
      if(active.has(id))return true;
      if(!allowed(id))return false;
      if(round&&!item(id).owned&&item(id).trials>0){use(id);data.active=[...active];save();}
      return true;
    },
    supportsWish(){
      const {net,settings}=SG.game;
      return settings.mode!=='double' && (settings.mode!=='reverse'||!!net);
    },
    wish(side,coins){
      const {net,lobby}=SG.game;
      const valid=()=>lobby&&lobby===SG.game.lobby&&net===SG.game.net&&A.supportsWish()&&
        !data.wish&&(side==='cat'||side==='dog');
      return pay(coins?80:0,valid,()=>{
        data.wish=side;
        if(net)SG.net.send({type:'wish',side});
      });
    },
    begin(id,map,owner,role){
      if(round===id)return;
      round=id;active.clear();result=null;due=false;
      if(id===data.lastStart){
        active=new Set(data.active||[]);return;
      }
      data.lastStart=id;
      if(owner&&maps.includes(map))use(map);
      const worn=outfit();
      for(const slot of [role,'skin','head','back',role==='dog'?'gun':''])if(worn[slot])use(worn[slot]);
      if(role==='cat'&&!worn.cat)use(SG.game.pick.cat.breed);
      if(role===data.wish&&A.supportsWish())data.wish=null;
      data.active=[...active];save();
    },
    finish(won,score,catches){
      if(result)return result;
      if(data.lastResult?.id===round)return result=data.lastResult;
      const amount=20+(won?10:0)+Math.min(50,Math.max(0,Math.floor(score/5)+catches*4));
      data.coins+=amount;data.wins+=Number(won);data.catches+=catches;
      data.overlookScore=Math.max(data.overlookScore,score);
      const {wins,overlookScore}=data;
      data.records.unshift({name:P.getIdentity().nickname,overlookScore:score,wins});
      data.records.sort((a,b)=>b.overlookScore-a.overlookScore);data.records.length=Math.min(data.records.length,10);
      result=data.lastResult={id:round,amount,double:false};
      invited=false;due=++data.rounds%3===0;
      save();P.submitScore({overlookScore,wins,catches:data.catches});return result;
    },
    double(r){
      return pay(0,()=>r===result&&!!r&&!r.double,()=>{r.double=true;data.coins+=r.amount;P.vibrate('medium');});
    },
    get aided(){return !!round&&data.aided===round;},
    async aid(coins){
      const g=SG.game,id=round;
      const valid=()=>!!id&&round===id&&!A.aided&&g.paint.on&&g.state.phase==='prep';
      if(!valid())return false;
      const color=g.suggest()[0];
      if(!color)return false;
      function apply(){
        const p=g.paint,opacity=p.opacity;
        data.aided=id;p.rgb=color;p.opacity=.78;p.tool='brush';p.pattern='stripe';p.stamp=null;
        SG.bus.emit('picked',{rgb:color,metal:p.metal,rough:p.rough});
        g.fillAll();p.opacity=opacity;SG.bus.emit('tool',{tool:'pattern'});
        const tools=SG.ui.els.tools;
        SG.ui.show(tools.querySelector('[data-tool=pattern]'),true);
        tools.style.setProperty('grid-template-columns','repeat(8,1fr)','important');P.vibrate();
      }
      if(!data.aided){apply();save();return true;}
      return pay(coins?30:0,valid,apply);
    },
    init(g,bus){
      bus.on('phase',e=>{
        if(e.phase!=='prep')return;
        if(g.state?.battle?.half===2&&round){
          const worn=outfit();
          A.wear(worn[g.side]||g.pick[g.side].breed);
          if(g.side==='dog'&&worn.gun)A.wear(worn.gun);
          return;
        }
        const id=g.net?g.net.code+'-'+g.roomSeed:crypto.getRandomValues(new Uint32Array(3)).join('-');
        A.begin(id,SG.room.map,!!g.net?.host,g.side);
        g.paint.pattern='';
      });
      bus.on('mode',e=>{
        if(e.mode==='title'||e.lobby){
          A.endRound();g.paint.pattern='';g.paint.stamp=null;
          if(!g.pick.cat.wardrobe&&!allowed(g.pick.cat.breed))g.pick.cat.breed='mochi';
          g.syncOutfit?.();
          P.ads.showInterstitial();
        }
      });
      let pulse=0;
      bus.on('danger',e=>{if((e.aim||e.v>.55)&&Date.now()-pulse>1000){pulse=Date.now();P.vibrate();}});
      bus.on('score',e=>{
        if(e.cat==='you'&&g.state?.players.you?.tauntBoostUntil>g.state.seekElapsed&&Date.now()-pulse>700){
          pulse=Date.now();P.vibrate();
        }
      });
      for(const ev of ['found','clonePopped'])bus.on(ev,e=>{if([e.dog,e.by,e.cat].includes('you'))P.vibrate('medium');});
    }
  };
})(window.SG);
