(function(SG){
  'use strict';
  const {t}=SG.i18n;
  const T=SG.touch={init(g,bus){
    const {h,els}=SG.ui,gl=document.querySelector('#gl'),hud=els.hud;
    const pad=h('div','touch-pad','<i></i>',hud),keys=h('div','touch-keys','',hud);
    const chat=h('button','btn quip','',hud),list=h('div','panel quips hide','',hud);
    const aid=h('button','btn aid','',hud);
    const active=new Map(),held=new Map();
    let next=0,last=-1000,dash=false,stick,turn=false,drag=false,pinch=0;
    const send=SG.ui2.sendKey;
    function releasePad(){
      stick=null;pad.firstChild.style.transform='';
      g.touchSprint=false;
      for(const k of ['w','a','s','d'])g.keys[k]=false;
    }
    function move(e){
      if(e.pointerId!==stick)return;
      const r=pad.getBoundingClientRect(),x=e.clientX-r.left-r.width/2,y=e.clientY-r.top-r.height/2;
      const len=Math.hypot(x,y),radius=r.width*.37,f=Math.min(1,radius/len),dead=Math.max(7,len*.35);
      pad.firstChild.style.transform='translate('+x*f+'px,'+y*f+'px)';
      Object.assign(g.keys,{w:y< -dead,s:y>dead,a:x< -dead,d:x>dead});
      g.touchSprint=(dash||len>=radius*.92)&&len>dead;
    }
    pad.onpointerdown=e=>{
      if(stick!=null)return;
      e.preventDefault();stick=e.pointerId;pad.setPointerCapture(stick);
      dash=e.timeStamp-last<300;last=e.timeStamp;move(e);
    };
    pad.onpointermove=move;
    pad.onpointerup=pad.onpointercancel=pad.onlostpointercapture=e=>{if(e.pointerId===stick)releasePad();};
    function mouse(type,e){
      gl.dispatchEvent(new MouseEvent(type,{bubbles:true,cancelable:true,clientX:e.clientX,clientY:e.clientY}));
    }
    function stop(){
      if(drag)mouse('mouseup',{});drag=false;
    }
    T.reset=()=>{
      if(stick!=null)releasePad();
      for(const k of held.values())send(k,false);
      held.clear();active.clear();stop();pinch=0;
    };
    window.addEventListener('blur',T.reset);
    const distance=()=>{const [a,b]=active.values();return Math.hypot(a.clientX-b.clientX,a.clientY-b.clientY);};
    gl.addEventListener('pointerdown',e=>{
      if(!g.opts.touch||e.pointerType==='mouse'||g.mode!=='play'||g.menuOpen)return;
      e.preventDefault();gl.setPointerCapture(e.pointerId);active.set(e.pointerId,e);
      if(active.size>=2){stop();pinch=distance();return;}
      if(g.paint.on&&!turn){drag=true;mouse('mousedown',e);}
    });
    gl.addEventListener('pointermove',e=>{
      const prev=active.get(e.pointerId);if(!prev)return;
      active.set(e.pointerId,e);
      if(active.size>1){
        const d=distance();
        if(pinch&&d)gl.dispatchEvent(new WheelEvent('wheel',{deltaY:Math.log(pinch/d)/.0014}));
        pinch=d;return;
      }
      if(pinch)return;
      if(drag)return mouse('mousemove',e);
      const dx=e.clientX-prev.clientX,dy=e.clientY-prev.clientY;
      if(!g.me||g.menuOpen)return;
      const cam=g.fly||(g.me.team==='dog'&&!g.paint.on?g.me:g.cam);
      cam.yaw-=dx*.007*g.opts.sens;
      cam.pitch=Math.max(-1.25,Math.min(1.3,(cam.pitch||0)+dy*.006*g.opts.sens*(cam===g.cam?1:-1)*(g.opts.invertY?-1:1)));
      g.paint.view=null;g.paint.hold=null;g.looked=true;
    });
    for(const ev of ['pointerup','pointercancel','lostpointercapture'])gl.addEventListener(ev,e=>{
      if(active.delete(e.pointerId)&&!active.size){stop();pinch=0;}
    });
    function key(label,code){
      const b=h('button','btn','',keys);b.textContent=t(label);b.dataset.key=typeof code==='string'?code:label;
      if(typeof code==='function'){b.onclick=code;return b;}
      b.onpointerdown=e=>{
        e.preventDefault();b.setPointerCapture(e.pointerId);held.set(e.pointerId,code);send(code,true);
      };
      b.onpointerup=b.onpointercancel=b.onlostpointercapture=e=>{
        if(held.delete(e.pointerId))send(code,false);
      };
      return b;
    }
    function refresh(){
      T.reset();document.documentElement.classList.toggle('touch',g.opts.touch);
      keys.replaceChildren();list.classList.add('hide');chat.textContent='💬 '+t('quipTitle');
      aid.textContent='✨ '+t('aidTitle')+(SG.party.aided?' ✓':!SG.party.data.aided?' · '+t('freeOnce'):'');
      aid.disabled=SG.party.aided;
      aid.classList.toggle('hide',!g.paint.on||g.state?.phase!=='prep');
      if(g.fly){
        key('rotateShort','4');key('back','5');
      }else if(g.paint.on){
        key('back','F');key('pick',()=>{turn=false;els.tools.querySelector('[data-tool=pick]').click();refresh();});
        key('undo','Z');key(turn?'paintShort':'rotateShort',()=>{turn=!turn;refresh();}).classList.toggle('dog',turn);
      }else if(g.me?.team==='dog'){
        key('k_jump','Space');key('k_crouch','Control');key('rotateShort','Right');key('fireShort','Left');
        if(g.state.phase==='prep')key('paintShort','F');
      }else{
        key('jumpWall','Space');key('k_pose',()=>bus.emit('wheel',{open:document.querySelector('.pw2').classList.contains('hide')}));
        key('paintShort','F');key('whistle','1');key('clones','Q');
      }
    }
    T.refresh=refresh;
    chat.onclick=()=>{
      g.unlockPointer();list.replaceChildren();list.classList.toggle('hide');
      for(let i=0;i<6;i++){
        const text=t('quip'+i),b=h('button','btn','',list);b.textContent=text;
        b.onclick=()=>{
          list.classList.add('hide');
          if(performance.now()<next)return;
          next=performance.now()+2000;
          if(g.net)SG.net.send({type:'quick',index:i});
          else bus.emit('say',{text,id:'you',ms:3500});
          chat.disabled=true;setTimeout(()=>chat.disabled=false,2000);
        };
      }
    };
    aid.onclick=async()=>{
      if(!SG.party.data.aided){await SG.party.aid();return refresh();}
      const d=SG.ui2.dialog(t('aidTitle'));
      for(const coins of [false,true]){
        const b=h('button','btn',coins?'🪙 30':'▶ '+t('watchAd'),d);
        b.onclick=async()=>{d.close();await SG.party.aid(coins);refresh();};
      }
    };
    for(const ev of ['phase','mode','role','paintmode','menu','spectate','mode2'])bus.on(ev,()=>{
      turn=false;refresh();
      if(ev==='paintmode'&&g.paint.on&&g.opts.touch&&!els.pp.classList.contains('off'))bus.emit('foldPaint');
    });
    SG.i18n.onChange(refresh);refresh();
  }};
})(window.SG);
