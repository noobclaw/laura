(function(SG){
  'use strict';
  const {t}=SG.i18n;
  const T=SG.touch={init(g,bus){
    const {h,els}=SG.ui,gl=document.querySelector('#gl'),hud=els.hud;
    const pad=h('div','touch-pad','<i></i>',hud),keys=h('div','touch-keys','',hud);
    const chat=h('button','btn quip','',hud),list=h('div','panel quips hide','',hud);
    const aid=h('button','btn aid','',hud);
    const active=new Map(),held=new Map();
    let next=0,stick,drag=false,pinch=0;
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
      g.touchSprint=false;
    }
    pad.onpointerdown=e=>{
      if(stick!=null)return;
      e.preventDefault();stick=e.pointerId;pad.setPointerCapture(stick);
      move(e);
    };
    pad.onpointermove=move;
    pad.onpointerup=pad.onpointercancel=pad.onlostpointercapture=e=>{if(e.pointerId===stick)releasePad();};
    function mouse(type,e){
      gl.dispatchEvent(new MouseEvent(type,{bubbles:true,cancelable:true,clientX:e.clientX,clientY:e.clientY}));
    }
    function stop(){
      if(drag)mouse('mouseup',{clientX:g.mouse.x,clientY:g.mouse.y});
      drag=false;g.paint.preview=false;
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
      if(!g.paint.on)return;
      if(g.paint.tool==='pick'){
        g.paint.preview=true;g.mouse.x=e.clientX;g.mouse.y=e.clientY;
      }else if(g.canPaintAt(e.clientX,e.clientY)){
        drag=true;mouse('mousedown',e);
      }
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
      if(g.paint.preview){g.mouse.x=e.clientX;g.mouse.y=e.clientY;return;}
      if(drag)return mouse('mousemove',e);
      const dx=e.clientX-prev.clientX,dy=e.clientY-prev.clientY;
      if(!g.me||g.menuOpen)return;
      const cam=g.fly||(g.me.team==='dog'&&!g.paint.on?g.me:g.cam);
      cam.yaw-=dx*.007*g.opts.sens;
      cam.pitch=Math.max(-1.25,Math.min(1.3,(cam.pitch||0)+dy*.006*g.opts.sens*(cam===g.cam?1:-1)*(g.opts.invertY?-1:1)));
      g.paint.view=null;g.paint.hold=null;g.looked=true;
    });
    for(const ev of ['pointerup','pointercancel','lostpointercapture'])gl.addEventListener(ev,e=>{
      if(!active.delete(e.pointerId)||active.size)return;
      if(ev==='pointerup'&&g.paint.preview&&g.paint.on){
        g.pickAt(e.clientX,e.clientY,false);
        g.paint.tool='brush';bus.emit('tool',{tool:'brush'});
      }
      stop();pinch=0;
    });
    const paths={
      fire:'M12 2v5m0 10v5M2 12h5m10 0h5M20 12a8 8 0 1 1-16 0 8 8 0 1 1 16 0M12 12h.1',
      up:'M5 11l7-7 7 7M12 4v13M5 21h14',down:'M5 10l7 7 7-7M12 3v14M5 21h14',
      eye:'M2 12Q12-4 22 12Q12 28 2 12ZM15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0',
      paw:'M5 17Q12 4 19 17Q21 22 15 21Q12 20 9 21Q3 22 5 17ZM3 9v2m5-7v3m8-3v3m5 2v2',
      brush:'M8 14L18 3q4-2 3 3L11 17ZM8 14q-4 0-5 7 8 0 8-4',
      pose:'M3 8l9 3 9-4M12 11l-2 5-6 4m6-4 6-1 4 6M14 5a2 2 0 1 1-4 0 2 2 0 1 1 4 0',
      clone:'M11 8a4 4 0 1 1-8 0 4 4 0 1 1 8 0M1 20q6-12 12 0M15 4q9 4 0 8M16 15q4 0 6 5',
      note:'M8 17V6l12-3v12M8 17a3 3 0 1 1-6 0 3 3 0 1 1 6 0M20 15a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
      pick:'M12 2Q4 12 5 16a7 7 0 0 0 14 0Q20 12 12 2ZM9 15q0 3 3 3',
      pattern:'M4 21V4q4-3 8 0t9 0v11q-5 3-9 0t-8 0M5 9h15M12 4v11',
      stamps:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M7 10h2m6 0h2M8 15q4 5 8 0',
      undo:'M9 4L3 10l6 6M3 10h11q7 0 7 10',fill:'M3 13l9-9 9 9-9 9zM3 13h18M5 2l7 8',
      mirror:'M12 2v20M8 6v12H2zM16 6v12h6z',next:'M3 7h17l-5-5M21 17H4l5 5'
    };
    function circle(parent,label,icon,right,bottom,size){
      const b=h('button','btn radial'+(size>70?' primary':''),
        '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+paths[icon]+'"/></svg><span></span>',parent);
      b.lastChild.textContent=t(label);
      Object.assign(b.style,{right:right+'px',bottom:bottom+'px',width:size+'px',height:size+'px'});
      return b;
    }
    function key(label,code,icon,x,y,size=50){
      const b=circle(keys,label,icon,x,y,size);b.dataset.key=code;
      if(code==='k_pose'){
        b.classList.toggle('selected',!!g.me&&!['stand','crouch'].includes(g.me.c.pose));
        b.onclick=()=>bus.emit('wheel',{open:true});
        return;
      }
      b.onpointerdown=e=>{
        e.preventDefault();b.setPointerCapture(e.pointerId);held.set(e.pointerId,code);send(code,true);
      };
      b.onpointerup=b.onpointercancel=b.onlostpointercapture=e=>{
        if(held.delete(e.pointerId))send(code,false);
      };
    }
    const paint=h('div','touch-paint-hud','',hud),top=h('div','paint-actions','',paint);
    const coverage=h('b','','',top),done=h('button','btn finish','',top);
    done.onclick=()=>{send('F',true);send('F',false);};
    const left=h('div','paint-side','',paint),strip=h('div','paint-colors','',paint);
    const nearby=h('div','nearby','',strip),quick=h('div','quick-colors','',strip);
    const palette=h('button','palette-btn','',strip);
    const close=h('button','palette-close','×',els.pp);
    const radial=h('div','touch-keys paint-keys','',paint),p=g.paint;
    function popover(on){
      els.pp.classList.toggle('mobile-open',on);
      palette.setAttribute('aria-expanded',String(on));
    }
    palette.onclick=()=>popover(!els.pp.classList.contains('mobile-open'));
    close.onclick=()=>popover(false);
    document.addEventListener('pointerdown',e=>{
      if(!g.opts.touch||!p.on||els.pp.contains(e.target)||palette.contains(e.target))return;
      popover(false);
      if(!e.target.closest('.stamps,[data-paint-act=stamps]'))paint.classList.remove('show-stamps');
    },true);
    function swatches(){
      if(!g.opts.touch||!p.on)return;
      nearby.replaceChildren();quick.replaceChildren();
      function swatch(parent,rgb,fn,title){
        const b=h('button','','',parent);
        b.style.backgroundColor='rgb('+rgb.join(',')+')';b.onclick=fn;
        b.setAttribute('aria-label',title||b.style.backgroundColor);
      }
      for(const chip of els.sug.children)if(chip.rgb)swatch(nearby,chip.rgb,()=>chip.click(),chip.title);
      for(const rgb of SG.ui.quickColors())swatch(quick,rgb,()=>SG.ui.P.setRGB(rgb));
    }
    function sync(){
      if(!g.opts.touch||!p.on)return;
      coverage.textContent=t('painted')+' '+(100-(g.whiteLeft??100))+'%';
      const tool=p.tool==='pick'?'pick':p.stamp?'stamps':p.pattern?'pattern':'brush';
      for(const b of paint.querySelectorAll('[data-paint-act]')){
        const k=b.dataset.paintAct;
        b.classList.toggle('selected',k===tool||k==='mirror'&&p.mirror);
        if(k==='pattern')b.lastChild.textContent=t(p.pattern||'pattern');
      }
      for(const b of left.querySelectorAll('[data-cm]'))b.classList.toggle('selected',+b.dataset.cm===Math.round(p.size*100));
    }
    function paintTools(){
      left.replaceChildren();radial.replaceChildren();
      done.textContent='✓ '+t('doneShort');palette.textContent='🎨 '+t('paletteShort');
      close.setAttribute('aria-label',t('back'));
      if(p.size===SG.RULES.paint.brushDefaultCm/100){p.size=.09;SG.ui.P.size.set(9);}
      [4,9,18].forEach((cm,i)=>{
        const b=h('button','size-dot','<i></i>'+t('sizesShort')[i],left);
        b.dataset.cm=cm;b.title=cm+' cm';
        b.firstChild.style.width=b.firstChild.style.height=(6+i*5)+'px';
        b.onclick=()=>{p.size=cm/100;SG.ui.P.size.set(cm);sync();};
      });
      for(const [k,label] of [['undo','undo'],['fill','fillShort'],['mirror','mirrorShort']]){
        const b=circle(left,label,k,0,0,44);b.dataset.paintAct=k;
        b.onclick=()=>{els.tools.querySelector('[data-tool='+k+']').click();sync();};
      }
      for(const [k,label,x,y,size] of [['pick','pick',4,4,82],['brush','brushShort',112,6,50],
        ['pattern','pattern',90,78,50],['stamps','stampsShort',14,110,50]]){
        const b=circle(radial,label,k,x,y,size);b.dataset.paintAct=k;
        b.onclick=()=>{
          if(k==='stamps'){paint.classList.toggle('show-stamps');return;}
          const tool=k==='pick'&&p.tool==='pick'?'brush':k;
          if(tool==='pattern'&&p.pattern==='dots')p.pattern='';
          if(tool==='pick')p.pattern='';
          els.tools.querySelector('[data-tool='+tool+']').click();sync();
        };
      }
      swatches();sync();
    }
    els.stamps.addEventListener('click',()=>{paint.classList.remove('show-stamps');sync();});
    bus.on('swatches',swatches);
    for(const ev of ['whiteLeft','picked','tool','mirror','brush'])bus.on(ev,sync);
    function refresh(ev){
      if(!ev?.keepStick)T.reset();
      document.documentElement.classList.toggle('touch',g.opts.touch);
      keys.replaceChildren();list.classList.add('hide');chat.textContent='💬 '+t('quipTitle');
      popover(false);paint.classList.remove('show-stamps');
      if(g.opts.touch&&p.on)done.dataset.key='F';
      else delete done.dataset.key;
      if(g.opts.touch){
        top.insertBefore(aid,done);paint.appendChild(els.stamps);
      }else{
        hud.appendChild(aid);els.pp.insertBefore(els.stamps,els.wl);
      }
      aid.innerHTML=g.opts.touch
        ?'<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M10 3Q11 12 20 13Q11 14 10 23Q9 14 0 13Q9 12 10 3M19 0Q19 5 24 5Q19 6 19 11Q18 6 13 5Q18 5 19 0"/></svg>'
        :'✨ ';
      aid.append(t(g.opts.touch?'aidShort':'aidTitle')+(SG.party.aided?' ✓':!g.opts.touch&&!SG.party.data.aided?' · '+t('freeOnce'):''));
      aid.disabled=SG.party.aided;
      aid.classList.toggle('hide',!p.on||g.state?.phase!=='prep');
      if(g.fly){
        key('nextShort','4','next',4,4,84);key('freeShort','5','eye',112,6);
      }else if(p.on){
        if(g.opts.touch)paintTools();
      }else if(g.me?.cling){
        key('wallJump','Space','up',4,4,84);
        const release=circle(keys,'letGo','down',100,8,58);
        release.dataset.key='Shift';release.onclick=()=>g.release(g.me);
        if(g.me.team==='dog')key('fireShort','Left','fire',12,105,60);
        else {key('coatShort','F','brush',99,78);key('k_pose','k_pose','pose',14,108);}
      }else if(g.lobby){
        key('climbShort','Space','paw',4,4,84);
        if(g.lobby.on&&g.settings.mode!=='double')key('coatShort','F','brush',112,4);
      }else if(g.me?.team==='dog'){
        key('fireShort','Left','fire',4,4,86);
        key('jumpShort','Space','up',112,6,52);key('duckShort','Control','down',90,78,52);
        key('viewShort','Right','eye',14,110,52);
        if(g.state.phase==='prep')key('coatShort','F','brush',162,46);
      }else{
        key('climbShort','Space','paw',4,4,84);key('coatShort','F','brush',112,4);
        key('k_pose','k_pose','pose',102,66);key('clones','Q','clone',62,112);key('whistle','1','note',2,110);
      }
    }
    T.refresh=refresh;
    for(const event of ['pose','cling','lotteryPad'])bus.on(event,()=>refresh({keepStick:true}));
    bus.on('frame',()=>{
      if(!g.opts.touch||g.me?.team!=='dog'||p.on)return;
      const fire=keys.querySelector('[data-key=Left]');
      if(!fire)return;
      const now=g.net?g.state.seekElapsed:g.simT;
      const heat=g.state.phase==='seek'?(g.state.players.you.overheatUntil||0)-now:0;
      const text=heat>0?t('coolSecs',(Math.ceil(heat*10)/10).toFixed(1)):t('fireShort');
      fire.classList.toggle('hot',heat>0);
      if(fire.lastChild.textContent!==text)fire.lastChild.textContent=text;
    });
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
        const b=h('button',coins?'btn coin-ic':'btn',coins?'30':'▶ '+t('watchAd'),d);
        b.onclick=async()=>{d.close();await SG.party.aid(coins);refresh();};
      }
    };
    for(const ev of ['clearPanels','phase','mode','role','paintmode','menu','spectate','mode2'])bus.on(ev,refresh);
    SG.i18n.onChange(refresh);refresh();
  }};
})(window.SG);
