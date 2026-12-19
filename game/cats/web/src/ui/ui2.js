/* 貓躲狗找 — menus and HUD pieces that follow the layout logic of the original (functions and placement, not artwork):
   main menu, room setup and advanced rules, options, lobby with the hunter lottery, body picker,
   radial pose wheel (8 / 10 + stand), right-edge key column, bottom-centre clone slots and context keys. */
(function () {
  'use strict';
  var SG = (window.SG = window.SG || {}), G, bus, ui, E, h, show, root, hud, els = {};
  const {t}=SG.i18n;
  var MODES = ['infection','basic','double','team','reverse'], MAPS = [...SG.maps,'random'];
  var menuIcons = {
    create: 'M3 11 12 3l9 8M5 10v11h14V10M9 15h6m-3-3v6',
    find: 'M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0Zm-2 5 6 6',
    options: 'M3 6h4m4 0h10M3 18h10m4 0h4M7 6a2 2 0 1 0 4 0 2 2 0 1 0-4 0Zm6 12a2 2 0 1 0 4 0 2 2 0 1 0-4 0Z',
    quit: 'M12 3v9m-5-7a9 9 0 1 0 10 0',
  };
  function menuLabel(k) {
    return '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' + menuIcons[k] + '"/></svg>' + t(k);
  }
  function key(k) { return '<span class="key">' + k + '</span>'; }
  function cyc(parent, label, vals, get, set, fmt) { // ‹ value › selector, as in the original's settings
    var r = h('div', 'cyc', (label ? '<label>' + label + '</label>' : '') + '<div><b class="pv hit">‹</b><span></span><b class="nx hit">›</b></div>', parent), sp = r.querySelector('span');
    function draw() { sp.textContent = fmt ? fmt(get()) : get(); } function step(d) { var i = vals.indexOf(get()); set(vals[(i + d + vals.length) % vals.length]); draw(); if (SG.audio) SG.audio.play('click'); }
    r.querySelector('.pv').onclick = function () { step(-1); }; r.querySelector('.nx').onclick = function () { step(1); }; draw(); r.draw = draw; return r;
  }
  function num(S, parent, label, k, min, max) { var r = h('div', 'numf', '<label>' + label + '</label><input type="number" min="' + min + '" max="' + max + '">', parent), i = r.lastChild; i.dataset.f = k; i.value = S[k]; i.onchange = function () { S[k] = Math.max(min, Math.min(max, Math.round(+i.value || 0))); i.value = S[k];  }; i.addEventListener('keydown', function (e) { e.stopPropagation(); }); return r; }
  function tog(parent, label, k, obj, on) { obj = obj || G.settings; return cyc(parent, label, [false, true], function () { return !!obj[k]; }, function (v) { obj[k] = v; if (on) on(v); }, function (v) { return v ? t('on') : t('off'); }); }

  /* ------------------------------------------------------------------ main menu (on the title) */
  function localePicker(parent){
    const el=h('select','locale','',parent);
    el.dataset.k='lang';el.setAttribute('aria-label',t('lang'));
    for(const [id,name] of Object.entries(SG.i18n.languages))el.add(new Option(name,id));
    el.value=G.opts.lang;el.onchange=()=>SG.i18n.set(el.value);
    return el;
  }
  const party=SG.party,platform=SG.platform;
  const isTap=platform.name==='taptap'||platform.isTapBuild;
  async function account(){
    if(await platform.ensureTapAccount())return true;
    ui.toast(t('tapRequired'));
    return false;
  }
  const compact=()=>G.opts.touch||isTap;
  function action(parent,label,fn,cls=''){
    const b=h('button','btn '+cls,'',parent);
    b.textContent=label;b.onclick=fn;return b;
  }
  function profile(ti){
    els.profile?.remove();
    const box=els.profile=h('div','party-profile','',ti),id=platform.getIdentity();
    if(id.avatar&&isTap){
      // Use the same local icon as the roster. Never fetch a profile URL in game.
      h('span','avatar','',box).textContent=Array.from(platform.displayName())[0];
    }else if(id.avatar){
      const img=h('img','','',box);img.referrerPolicy='no-referrer';
      img.onerror=()=>img.remove();img.src=id.avatar;
    }
    if(isTap)h('span','profile-name','',box).textContent=id.nickname;
    else{
      const field=h('input','','',box);
      field.value=id.nickname;field.maxLength=20;field.setAttribute('aria-label',t('myName'));
      field.onchange=()=>{platform.setProfile(field.value);field.value=platform.getIdentity().nickname;};
    }
    els.balance=h('span','balance coin-ic','',box);
    els.balance.textContent=party.data.coins;
    if(window.tap?.login||window.tap?.getUserInfo)action(box,t(G.opts.touch?'syncShort':'tapSync'),async e=>{
      e.target.disabled=true;
      if(!await platform.login())ui.toast(t('tapFailed'));
      profile(ti);
    },'sync');
  }
  function shop(board=false){
    if(!board)return fitting();
    const d=dialog(t('boardTitle'));
    d.classList.add('boutique');
    const grid=h('div','boutique-grid','',d);
    const rank=h('section','','',grid);
    const tabs=h('div','mp-buttons','',rank),scores=h('div','scores','',rank);
    async function list(friends){
      const count=++request;
      if(friends && !await account())return;
      if(count!==request||!d.open)return;
      for(const b of tabs.children)b.classList.toggle('dog',b===tabs.children[+!friends]);
      scores.replaceChildren();h('b','',t('rankHead'),scores);
      const rows=friends?await platform.friends():party.data.records;
      if(count!==request)return;
      if(friends&&!rows.length)h('small','',t('localOnly'),scores);
      const entries=Array.isArray(rows)?rows.slice():[];
      if(!entries.length||friends&&!entries.some(x=>x.name===platform.getIdentity().nickname))
        entries.push({name:platform.getIdentity().nickname,overlookScore:party.data.overlookScore,wins:party.data.wins});
      entries.sort((a,b)=>b.overlookScore-a.overlookScore).slice(0,10).forEach((e,i)=>{
        const row=h('div','','',scores);
        h('span','','',row).textContent=(i+1)+'  '+(e.name||e.nickname||'—');
        h('b','','',row).textContent=(+e.overlookScore||0)+' / '+(+e.wins||0);
      });
    }
    let request=0;
    action(tabs,t('friendsRank'),()=>list(true));action(tabs,t('localRank'),()=>list(false));
    list(false);
    if(board)list(true);
    if(board){rank.classList.add('featured');rank.scrollIntoView({block:'nearest'});}
  }
  function fitting(){
    const d=dialog(''),buttons=['cat','dog','skin','gear','arsenal'];
    d.classList.remove('invite');d.classList.add('boutique','fitting');d.firstChild.remove();
    const top=h('header','','',d),close=d.querySelector('.close');
    h('strong','','🛍️ '+t('fitting'),top);
    const coins=h('b','glass107','',top);
    const gift=action(top,'',async()=>{
      if(!await party.daily())ui.toast(t('noReward'),d);
      balance();
    },'pill107');
    close.textContent='✕  '+t('back');close.className='close pill107';top.append(close);
    const left=h('section','stage107','',d);
    const preview=h('img','mannequin','',left);preview.draggable=false;
    h('small','turn107','⟳ 360°',left);
    const details=h('div','details107','',left),actions=h('div','buy107','',left);
    const right=h('section','rack107','',d),tabs=h('nav','','',right),grid=h('div','goods107','',right);
    const stock=party.catalog;
    let current,dispose,frame,team='cat';
    function balance(){
      if(els.balance)els.balance.textContent=party.data.coins;
      coins.textContent='🪙 '+party.data.coins.toLocaleString();
      gift.textContent=party.claimed?'✓ '+t('collected'):'📺 '+t('dailyGift');
      gift.disabled=party.claimed;
    }
    function status(){
      balance();
      const worn=party.outfit();
      for(const node of grid.children){
        const id=node.dataset.item,r=party.product(id),e=party.item(id);
        node.classList.toggle('chosen',id===current.id);
        const b=node.lastChild;
        b.classList.toggle('greenText',party.allowed(id));
        b.textContent=worn[r.slot]===id?'✓ '+t('wearing'):r.free||e.owned?'✓ '+t('mineNow'):
          e.trials?t('remaining',e.trials):e.views?'📺 '+e.views+'/'+r.views:'🪙 '+r.price;
      }
      const r=current,id=r.id,e=party.item(id),owned=e.owned||r.free;
      details.replaceChildren();actions.replaceChildren();
      h('strong','','',details).textContent=t(r.name);
      h('b','tier'+r.tier,'✦ '+t('tier'+r.tier),details);
      h('small','',owned?t('mineNow'):e.trials?t('remaining',e.trials):t('tryThree'),details);
      const buy=async pay=>{
        if(!await party.unlock(id,pay))ui.toast(t(pay?'poor':'noReward'),d);
        else platform.vibrate();
        if(d.open)status();
      };
      if(party.allowed(id))action(actions,'✓ '+t(worn[r.slot]===id?'takeOff':'putOn'),()=>{
        party.equip(id);status();
      },'equip jelly107 green107');
      if(!owned){
        action(actions,'📺 '+t('freeUnlock')+' ('+e.views+'/'+r.views+')',()=>buy(false),e.trials?'ad107 pill107':'ad107 jelly107 green107');
        action(actions,'🪙 '+t('buyNow',r.price),()=>buy(true),'pay107 pill107');
      }
    }
    function select(r){
      current=r;dispose?.();
      if(r.slot==='cat'||r.slot==='dog')team=r.slot;
      const outfit=party.outfit();outfit[r.slot]=r.id;
      dispose=SG.studio.display(preview,r,outfit,true,team);
      status();
    }
    function load(){
      cancelAnimationFrame(frame);
      frame=requestAnimationFrame(()=>{
        if(!d.open)return;
        const rect=grid.getBoundingClientRect();
        for(const img of grid.querySelectorAll('img:not([src])')){
          const pos=img.getBoundingClientRect();
          if(pos.bottom<rect.top-100||pos.top>rect.bottom+100)continue;
          const r=party.product(img.parentNode.dataset.item);
          SG.studio.display(img,r,{[r.slot]:r.id},false,r.slot==='dog'?'dog':'cat');
          load();break;
        }
      });
    }
    grid.onscroll=load;
    buttons.forEach((key,i)=>{
      const rows=stock.filter(x=>x.category===key);
      const b=h('button','','<span>'+['🐱','🐶','🎨','👑','🔫'][i]+'　('+rows.length+')</span>'+t('tab'+key),tabs);
      b.dataset.category=key;b.onclick=()=>{
        for(const n of tabs.children)n.classList.toggle('chosen',b===n);
        grid.replaceChildren();grid.scrollTop=0;
        for(const row of rows){
          const tile=h('button','tier'+row.tier,'<img><strong></strong><small></small>',grid);
          tile.dataset.item=row.id;tile.onclick=()=>select(row);
          tile.children[1].textContent=t(row.name);
        }
        select(rows[0]);load();
      };
    });
    tabs.firstChild.click();
    d.addEventListener('close',()=>{cancelAnimationFrame(frame);dispose?.();});
    return d;
  }
  function wishButton(parent){
    const label='🎯 '+t(party.data.wish?party.data.wish+'Team':'wishTitle');
    const button=action(parent,label,wish,'wish');
    button.disabled=!!party.data.wish;
    return button;
  }
  function wish(){
    const d=dialog('🎯 '+t('wishTitle'));
    d.classList.add('wish-picker');
    h('p','',t('wishNote'),d);
    for(const side of ['cat','dog']){
      const row=h('div','mp-buttons','',d);
      h('b','',t(side+'Team'),row);
      for(const coins of [false,true])action(row,coins?'80':'▶ '+t('watchAd'),async()=>{
        if(await party.wish(side,coins)){
          d.close();
          const button=hud.querySelector('.hall107 .wish');
          if(button){button.textContent='🎯 '+t(side+'Team');button.disabled=true;}
        }else d.querySelector('p').textContent=t(coins?'poor':'noReward');
      },coins?'coin-ic':'dog');
    }
  }
  function buildMenu() {
    const ti=E.title;
    els.mm?.remove();els.langs?.remove();
    els.langs=localePicker(ti);profile(ti);
    var m = els.mm = h('div', 'mm', '', ti);
    [['create', openHost], ['find',openFind], ['options', function () { openOptions('audio'); }],
     ['quit', function () { if (G.electron) window.close(); else ui.toast(t('quitWeb')); }]
    ].forEach(function (b) {
      if(b[0]==='find'&&!SG.net.canOnline())return;
      var x = h('button', 'btn', menuLabel(b[0]), m);
      x.dataset.act = 'mm-' + b[0]; x.onclick = b[1];
    });
    if(!G.electron)m.querySelector('[data-act=mm-quit]').classList.add('web-quit');
    const row=h('div','party-links','',m);
    action(row,'🛍 '+t('shopTitle'),()=>shop(),'shop');
    action(row,'🏆 '+t('boardTitle'),()=>shop(true),'party-board');
  }
  function info(title,text){
    const m=h('div','ov2','<div class="panel box"></div>',root);
    h('h3','','',m.firstChild).textContent=title;
    h('p','','',m.firstChild).textContent=text;
    action(m.firstChild,t('back'),()=>m.remove());
  }

  /* ------------------------------------------------------------------ room settings */
  function configureSolo(settings){
    // Team and double have fixed rosters. Other modes reserve at least one cat.
    const size=settings.mode==='double'?4:settings.mode==='team'?6:settings.soloSize;
    const dogs=settings.mode==='team'?3:Math.min(size-1,settings.dogs);
    if(settings.mode!=='team'&&settings.mode!=='double')settings.dogs=dogs;
    Object.assign(SG.RULES.solo,{botDogsWhenCat:dogs,botCatsWhenCat:size-dogs-1,botCatsWhenDog:size-dogs});
  }
  function roomFields(parent){
    const box=h('div','roomfields','<h4><i>1</i> '+t('playHow')+'</h4><div class="mp-buttons"></div>',parent);
    const options=h('div','room-options',`
      <div>${isTap?'':`<input class="room-name" aria-label="${t('roomName')}" maxlength="22" value="${t('defaultName')}">`}
      <label>${t('people')} <input type="number" min="2" max="16" value="6"></label>
      <label><input type="checkbox" checked> ${t('public')}</label><label><input type="checkbox" checked> ${t('bots')}</label></div>
      <div>${isTap?'':`<input type="password" maxlength="64" autocomplete="new-password" aria-label="${t('password')}" placeholder="${t('password')} · ${t('optional')}">`}
      <select aria-label="${t('region')}"></select></div>`,box);
    const count=options.querySelector('[type=number]'),password=options.querySelector('[type=password]');
    const [pub,bots]=options.querySelectorAll('[type=checkbox]');
    const region=options.querySelector('select'),hint=h('small','','',box);
    const name=isTap?h('select','room-name','',parent.querySelector('header')):options.querySelector('.room-name');
    if(isTap){
      name.setAttribute('aria-label',t('roomName'));
      for(const key of ['roomFriends','roomDuo','defaultName','roomHappy'])name.add(new Option(t(key)));
    }
    const native=SG.net.isTapBattle(),online=SG.net.canOnline();
    if(online&&!native)for(const node of SG.platform.getRegions().slice(1))region.add(new Option(t(node.id),node.id));
    const seats=h('div','seats','',options);options.prepend(seats);
    const mark=()=>{for(const b of seats.children)b.classList.toggle('dog',+count.value===+b.dataset.seats);};
    for(const n of [2,6,12])action(seats,t('seats'+n),()=>{count.value=n;mark();}).dataset.seats=n;
    count.oninput=mark;
    count.onchange=()=>{count.value=Math.max(2,Math.min(+count.max,Math.round(+count.value)));mark();};
    let selected=0;
    const modes=!online?['solo']:native?['solo','tapOnline']:['solo','online','local'];
    modes.forEach((key,index)=>{
      const label=compact()&&index<2?(index?'hostParty':'aiParty'):key;
      const b=h('button','btn',t(label),box.children[1]);
      b.dataset.host=index;
      const select=()=>{
        selected=index;
        for(const el of parent.querySelectorAll('[data-host]'))el.classList.toggle('dog',el===b);
        options.hidden=!index&&!compact();
        if(compact()){
          name.hidden=!index;
          if(password)password.hidden=!index;
          pub.parentNode.hidden=bots.parentNode.hidden=!index;
        }
        region.hidden=native||index!==1;hint.textContent='';
      };
      b.onclick=async()=>{
        if(index&&platform.isTapBuild&&!platform.tapAuthed&&!await account()){
          return parent.querySelector('[data-host="0"]').click();
        }
        select();
      };
      // Showing the default never prompts. Ask for consent on a user action.
      if(index===(online&&(!compact()||isTap)?1:0))select();
    });
    if(compact()){
      if(!online){box.firstChild.hidden=true;box.children[1].hidden=true;count.max=12;}
      box.firstChild.textContent=t('playHow');
      h('h4','',t('partySize'),box);
      box.appendChild(seats);
      count.value=G.settings.soloSize||6;
    }else if(!online){
      // Keep local party size separate from the hidden network fields.
      box.insertBefore(seats,hint);
      seats.appendChild(count.parentNode);
      count.max=12;
      count.value=G.settings.soloSize||6;
    }
    mark();
    return async function(){
      if(!online||(!selected&&compact())){
        count.onchange();
        G.settings.soloSize=+count.value;
        configureSolo(G.settings);
      }
      if(!selected)return G.enterLobby();
      hint.textContent=t('connecting');
      await SG.net.create({...G.settings,partyPass:party.pass(G.settings.map),name:name.value,maxPlayers:+count.value,public:pub.checked,
        bots:bots.checked,password:isTap?'':password.value,region:region.value},selected===2);
    };
  }
  function badges(parent,r){
    const wrap=h('div','rule-badges','',parent);
    const add=(text,kind='')=>h('b',kind,'',wrap).textContent=text;
    add(t(r.mode));add(t(r.map),'place');
    add(t('hideTime')+' '+r.prepSec+'s / '+t('seekTime')+' '+r.seekSec+'s');
    add(t('k_taunt')+' '+(r.meowEvery?r.meowEvery+'s':t('off')));
    const count=r.ammoText.match(/\d+/);
    add(count?t('rounds',count[0]):t('unlimited'),'supply');
    for(const k of ['Mono','Horror','Mosaic'])if(G.settings['f'+k])add(t(k.toLowerCase()),'filter');
  }

  // QR Model 2, version 5-L. One Reed-Solomon block, byte mode, mask 0.
  function qrSVG(url){
    const bytes=new TextEncoder().encode(url),bits=[];
    if(bytes.length>106)return '';
    function push(v,n){while(n)bits.push(v>>--n&1);}
    push(4,4);push(bytes.length,8);
    for(const byte of bytes)push(byte,8);
    push(0,4);
    for(let i=0;bits.length<108*8;i++)push(i%2?17:236,8);
    function mul(x,y){
      let v=0;
      for(;y;y>>=1){if(y&1)v^=x;x=(x<<1)^(x&128?285:0);}
      return v;
    }
    let poly=[1],root=1;
    for(let i=0;i<26;i++){
      poly=[...poly,0].map((v,j)=>v^mul(poly[j-1]||0,root));
      root=mul(root,2);
    }
    const parity=Array(26).fill(0);
    for(let i=0;i<bits.length;i+=8){
      const v=bits.slice(i,i+8).reduce((n,b)=>2*n+b,0)^parity.shift();
      parity.push(0);
      for(let j=0;j<26;j++)parity[j]^=mul(poly[j+1],v);
    }
    parity.forEach(v=>push(v,8));
    const n=37,m=Array.from({length:n},()=>Array(n).fill(null));
    for(let i=0;i<n;i++)m[6][i]=m[i][6]=!(i%2);
    for(const [x,y] of [[3,3],[3,33],[33,3],[30,30]]){
      const align=x===30,r=align?2:4;
      for(let i=-r;i<=r;i++)for(let j=-r;j<=r;j++){
        const d=Math.max(Math.abs(i),Math.abs(j));
        if(m[y+i]&&x+j>=0&&x+j<n)m[y+i][x+j]=align?d!==1:d!==2&&d!==4;
      }
    }
    for(let i=0;i<15;i++){
      const bit=(0x77c4>>i)&1;
      if(i<8)m[i<6?i:i+1][8]=m[8][n-1-i]=bit;
      else m[8][i===8?7:14-i]=m[n-15+i][8]=bit;
    }
    m[n-8][8]=1;
    let offset=0,up=true;
    for(let right=n-1;right>0;right-=2){
      if(right===6)right--;
      for(let k=0;k<n;k++)for(let x=right;x>=right-1;x--){
        const y=up?n-1-k:k;
        if(m[y][x]===null)m[y][x]=(bits[offset++]||0)^((x+y)%2===0);
      }
      up=!up;
    }
    let path='';
    m.forEach((row,y)=>row.forEach((bit,x)=>{if(bit)path+='M'+x+' '+y+'h1v1h-1z';}));
    return '<svg viewBox="-4 -4 45 45" shape-rendering="crispEdges"><rect x="-4" y="-4" width="45" height="45" fill="white"/><path fill="black" d="'+path+'"/></svg>';
  }
  function dialog(title){
    const d=h('dialog','panel invite','',root);
    h('h3','',title,d);
    const close=h('button','btn close','×',d);
    close.setAttribute('aria-label',t('back'));close.onclick=()=>d.close();
    d.onclose=()=>d.remove();d.addEventListener('keydown',e=>e.stopPropagation());d.showModal();G.stopInput();G.unlockPointer();
    return d;
  }
  async function copy(value,button){
    try{
      if(isTap)await platform.writeClipboard(value);
      else await navigator.clipboard.writeText(value);
    }
    catch{
      if(isTap)return ui.toast(t('copyFailed'),button.closest('dialog'));
      const field=h('textarea','','',button.parentNode);field.value=value;field.select();
      const ok=document.execCommand('copy');field.remove();
      if(!ok)return window.prompt(t('copy'),value);
    }
    const label=button.innerHTML;button.disabled=true;button.textContent=t('copied');
    setTimeout(()=>{button.disabled=false;button.innerHTML=label;},1300);
  }
  async function share(code,url,lan){
    if(isTap){
      if(!code)return;
      const d=dialog(t('tapShare')),card=()=>platform.card(G.net||{code,lan});
      d.classList.add('party-invite');
      h('strong','room-code','',d).textContent=code;
      const caption=h('div','invite-caption','',d);
      caption.textContent=t('tapCaption',code);
      const buttons=h('div','mp-buttons','',d);
      action(buttons,'💚 '+t('tapInvite'),()=>{if(!platform.share(card()))ui.toast(t('tapFailed'));},'tap-invite');
      action(buttons,'📋 '+t('copyParty'),e=>copy(t('tapPhrase',code),e.currentTarget),'copy-party');
      action(buttons,'📋 '+t('copyCode'),e=>copy(code,e.currentTarget),'copy-code');
      return;
    }
    const link=new URL(SG.net.base(url));
    if(code)link.searchParams.set('room',code);
    if(lan)link.searchParams.set('lan','1');
    else if(code)link.searchParams.set('region',G.net?.region||'asia-east');
    const d=dialog(code?t('scan'):t('lan'));
    if(lan&&link.origin===location.origin&&['localhost','127.0.0.1'].includes(link.hostname)){
      try{
        const ip=await fetch('/api/lan',{signal:AbortSignal.timeout(1500)}).then(r=>r.text());
        if(/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(ip))link.hostname=ip;
      }catch{} // Keep the loopback warning for listeners bound only to this computer.
      if(!d.open)return;
    }
    h('div','qr',qrSVG(link.href)||t('longLink'),d);
    if(code)h('strong','','',d).textContent=code;
    h('p','','',d).textContent=link.href;
    if(['localhost','127.0.0.1','[::1]'].includes(link.hostname))h('small','',t('loopback'),d);
    const buttons=h('div','mp-buttons','',d);
    if(code){
      d.classList.add('party-invite');
      const card=()=>platform.card(G.net||{code,lan});
      const caption=h('div','invite-caption','',d);caption.textContent=card().title;
      action(buttons,'💚 '+t('tapInvite'),()=>{if(!platform.share(card()))caption.textContent=t('tapFailed');},'tap-invite');
      action(buttons,'📋 '+t('copyParty'),e=>copy(card().title+' '+link.href,e.currentTarget),'copy-party');
    }
    const b=h('button','btn cat',t('copyLink'),buttons);b.onclick=()=>copy(link.href,b);
  }
  function extractRoomCode(text){
    if(typeof text!=='string')return '';
    const value=text.trim();
    const match=/^(room_[a-z0-9_-]{1,27}|[A-HJ-NP-Z2-9]{5})$/i.exec(value)||
      /(?:房[号號]|部屋(?:番号)?|\broom(?: code)?\b|\band enter\b)\s*[:：]?\s*(room_[a-z0-9_-]{1,27}|[A-HJ-NP-Z2-9]{5})(?![a-z0-9_-])/i.exec(value);
    if(!match)return '';
    return match[1].length===5?match[1].toUpperCase():match[1];
  }
  async function openFind(invite){
    if(platform.isTapBuild && !platform.tapAuthed && !await account())return;
    if(els.closeFind)return;
    const D=window.CATS_DESKTOP,N=SG.net,native=N.isTapBattle();
    const o=h('div','ov2 finder','',root),panel=h('div','panel find-box',`
      <header><h3>${t('find')}</h3>${isTap?'':`<button class="btn gear" aria-label="${t('server')}" aria-expanded="false">⚙</button>`}<button class="btn back">Esc　${t('back')}</button></header>
      ${isTap?'':`<div class="address" hidden><input aria-label="${t('server')}" spellcheck="false">
        <button class="btn">${N.preset}</button><button class="btn">${t('localhost')} 127.0.0.1</button></div>`}
      <div class="room-bar">
        <div class="tabs-pair"><button class="btn">${t('global')}</button><button class="btn">${t('lan')}</button></div>
        <select aria-label="${t('region')}"></select><button class="btn share" hidden>${t('share')}</button>
        ${isTap?`<button class="btn cat paste-code">📋 ${t('pasteCode')}</button>`:`
        <input class="code" aria-label="${t('enterCode')}" maxlength="5" placeholder="${t('code')}" autocomplete="off">
        <button class="btn cat">${t('join')}</button>`}
        <button class="btn renew" aria-label="${t('refresh')}" title="${t('refresh')}">↻</button>
        <label><input type="checkbox" checked> ${t('onlyWaiting')}</label>
      </div><div class="room-list"></div><small role="status"></small>`,o);
    if(isTap){
      o.classList.add('find107');
      const tabs=h('nav','tabs107','',panel.querySelector('header'));
      action(tabs,'⌂  '+t('newRoom'),()=>{els.closeFind();openHost();});
      action(tabs,'⚲  '+t('find'),()=>refresh(false),'chosen');
    }
    const back=panel.querySelector('.back'),gear=panel.querySelector('.gear');
    const [online,lan,shareBtn,quick,renew]=panel.querySelectorAll('.room-bar button');
    if(G.opts.touch)back.textContent=t('back');
    const code=panel.querySelector('.code'),waiting=panel.querySelector('[type=checkbox]'),region=panel.querySelector('select');
    const list=panel.querySelector('.room-list'),status=panel.lastChild,address=panel.querySelector('.address');
    let nearby=false,version=0,off,latest=[],joining=false,partial=false;
    const latency=new Map();
    if(native){
      region.hidden=online.parentNode.hidden=true;
      if(code){gear.hidden=true;code.maxLength=32;code.placeholder=t('roomKey');}
      const match=h('button','btn dog match',t('quickMatch'),panel.querySelector('.room-bar'));
      match.parentNode.prepend(match);
      match.onclick=async()=>{
        if(joining || (platform.isTapBuild && !await account()))return;
        joining=match.disabled=quick.disabled=true;status.textContent=t('matching');
        try{await N.match({maxPlayers:6});close();}
        catch(e){error(e);}
        finally{joining=match.disabled=quick.disabled=false;}
      };
    }
    const close=els.closeFind=()=>{version++;off?.();N.cancel();o.remove();els.closeFind=els.refreshFind=null;};
    els.refreshFind=async()=>{
      const value=code?.value,filter=waiting.checked,area=region.value;
      close();await openFind({lan:nearby});
      const next=root.querySelector('.finder');
      if(!next)return;
      if(code)next.querySelector('.code').value=value;
      next.querySelector('[type=checkbox]').checked=filter;
      if(!native&&!nearby&&area!=='all'){const select=next.querySelector('select');select.value=area;select.onchange();}
    };
    back.onclick=close;
    function error(e){status.textContent=e.message||t('noNet');}
    function measure(){
      if(native)return;
      region.replaceChildren();latency.clear();
      for(const {id,url} of SG.platform.getRegions()){
        const opt=new Option(t(id),id);region.add(opt);
        if(!latency.has(url)){
          const start=performance.now();
          latency.set(url,fetch(N.base(url)+'healthz',{cache:'no-store',signal:AbortSignal.timeout(4000)})
            .then(async r=>r.ok&&(await r.json()).ok?Math.max(1,Math.round(performance.now()-start))+' ms':'—').catch(()=>'—'));
        }
        latency.get(url).then(ms=>{opt.textContent=t(id)+' · '+ms;});
      }
    }
    function ask(value,url,direct){
      if(isTap){status.textContent=t('noPasswordRoom');return;}
      const d=dialog(t('password'));
      const field=h('input','','',d);field.type='password';field.maxLength=64;field.autocomplete='off';
      field.setAttribute('aria-label',t('password'));
      const hint=h('small','','',d);hint.setAttribute('role','alert');
      const b=h('button','btn cat',t('join'),d);
      field.onkeydown=e=>{if(e.key==='Enter')b.click();};
      b.onclick=async()=>{
        if(!field.value){hint.textContent=t('required');return;}
        b.disabled=true;hint.textContent=t('connecting');
        try{await N.join(value,url,field.value,direct);d.close();close();}
        catch(e){hint.textContent=e.message;field.select();b.disabled=false;}
      };
      d.addEventListener('close',()=>{if(o.isConnected&&b.disabled)N.cancel();});
      field.focus();
    }
    async function join(value,row){
      if(joining || (platform.isTapBuild && !await account()))return;
      const direct=!!row?.roomId;
      if(native){value=value.trim();if(!value||value.length>32)return error(Error(t('roomKey')));}
      else if(!/^[A-HJ-NP-Z2-9]{5}$/i.test(value))return error(Error(t('badCode')));
      if(row&&row.proto!==N.PROTO_VERSION)return error(Error(t('version')));
      if(row?.locked)return ask(value,row.ws,direct);
      if(!row&&nearby&&D)return error(Error(t('missing')));
      const urls=native?[undefined]:row?[row.ws]:nearby?[N.origin]:N.nodes(region.value);
      joining=quick.disabled=true;status.textContent=t('connecting');
      try{
        for(const url of urls){
          try{await N.join(value,url,undefined,direct);close();return;}
          catch(e){
            if(e.reason==='required'){status.textContent='';return ask(value,url,direct);}
            if(!['missing','timeout','noNet'].includes(e.reason)||url===urls.at(-1))throw e;
          }
        }
      }catch(e){error(e);}finally{joining=quick.disabled=false;}
    }
    function display(rows){
      latest=rows;
      if(waiting.checked)rows=rows.filter(r=>r.phase==='lobby');
      list.replaceChildren();
      if(!joining)status.textContent=partial?t('partial'):rows.length?'':t(nearby?'noLan':'noRooms');
      const head=h('div','room-row head','',list);
      for(const label of [t('roomName'),t(native?'code':'region'),t('map')+' · '+t('mode'),t('people'),t('status')])h('span','',label,head);
      for(const r of rows){
        const row=h('div','room-row','',list);
        const idle=r.phase==='lobby';
        for(const v of [(r.locked?'🔒 ':'')+r.name,native?r.code:t(r.region),t(r.map)+' · '+t(r.mode),
          r.players+'/'+r.maxPlayers,t(idle?'waiting':'playing')])h('span','','',row).textContent=v;
        row.classList.toggle('idle',idle);
        const b=h('button','btn dog',t('join'),row);
        b.disabled=!idle||r.players>=r.maxPlayers;
        b.onclick=()=>join(native?r.roomId:r.code,r);
      }
    }
    async function refresh(useLan){
      if(joining || (platform.isTapBuild && !await account()))return;
      const v=++version;nearby=!native&&useLan;off?.();off=null;partial=false;
      online.classList.toggle('dog',!nearby);lan.classList.toggle('dog',nearby);
      region.hidden=native||nearby;shareBtn.hidden=!nearby;
      status.textContent=t('searching');latest=[];list.replaceChildren();
      try{
        if(native){const rows=await N.list();if(v===version)display(rows);return;}
        if(nearby&&D){
          const update=rows=>{if(v===version)display(rows.map(r=>({...r,ws:r.url.replace(/^http/,'ws')+'ws'})));};
          off=D.onLanRooms(update);update(await D.scanLanRooms());return;
        }
        if(nearby&&location.protocol==='file:')return display([]);
        const id=nearby?'lan':region.value;
        const result=await Promise.allSettled((nearby?[N.origin]:N.nodes(id)).map(async ws=>
          (await N.list(ws,id)).map(r=>({...r,ws}))));
        if(v!==version)return;
        if(result.every(r=>r.status==='rejected'))throw result[0].reason;
        partial=result.some(r=>r.status==='rejected');
        display(result.flatMap(r=>r.value||[]));
      }catch(e){if(v===version&&e.reason!=='cancel')error(e);}
    }
    waiting.onchange=()=>display(latest);
    online.onclick=region.onchange=()=>refresh(false);lan.onclick=()=>refresh(true);
    renew.onclick=()=>{renew.disabled=true;setTimeout(()=>renew.disabled=false,2000);refresh(nearby);};
    if(address){
      const server=address.querySelector('input'),[pub,local]=address.querySelectorAll('button');
      gear.onclick=()=>{address.hidden=!address.hidden;gear.setAttribute('aria-expanded',!address.hidden);};
      server.value=N.address();
      function change(value){
        try{server.value=N.setAddress(value);measure();refresh(false);}catch{error(Error(t('badUrl')));}
      }
      pub.onclick=()=>change(N.preset);local.onclick=()=>change('ws://127.0.0.1:18769/ws');
      server.onchange=()=>change(server.value);
      server.onkeydown=e=>{if(e.key==='Enter')server.blur();};
    }
    const matched=()=>latest.find(r=>r.code===code?.value);
    if(isTap){
      quick.onclick=async()=>{
        if(joining)return;
        quick.disabled=true;
        let value;
        try{value=extractRoomCode(await platform.readClipboard());}
        catch{} // Denied clipboard access uses the same hint as an empty clipboard.
        if(!o.isConnected||joining)return;
        quick.disabled=false;
        if(!value){status.textContent=t('pasteHint');return;}
        await join(value,null);
      };
    }else{
      if(!native)code.oninput=()=>{code.value=code.value.toUpperCase();};
      code.onkeydown=e=>{if(e.key==='Enter')quick.click();};
      quick.onclick=()=>join(code.value,native?null:matched());
    }
    shareBtn.onclick=()=>{
      const value=code?.value||'';
      const row=matched()||(!value&&latest.length===1?latest[0]:null);
      if(!row&&D){
        if(!latest.length)return error(Error(t('noLan')));
        const d=dialog(t('share'));
        for(const item of latest){
          const btn=h('button','btn','',d);btn.textContent=item.name+' · '+item.code;
          btn.onclick=()=>{d.close();share(item.code,item.ws,true);};
        }
        return;
      }
      if(!row&&location.protocol==='file:')return error(Error(t('lanWeb')));
      if(value&&!/^[A-HJ-NP-Z2-9]{5}$/.test(value))return error(Error(t('badCode')));
      share(row?.code||value,row?.ws||N.origin,true);
    };
    measure();
    if(!invite?.code){refresh(!!invite?.lan);code?.focus();}
    if(invite?.code){
      if(code)code.value=invite.code;
      party.invite();
      if(native)return join(invite.code,{roomId:invite.direct&&invite.code,proto:N.PROTO_VERSION});
      join(invite.code,{ws:invite.lan?N.origin:N.nodes(invite.region||'all')[0]||N.address(),proto:N.PROTO_VERSION});
    }
  }
  function multiplayerHUD(){
    const net=SG.net;

    const msg=h('div','mp-message hide','',hud);
    let tid,lastRoom;
    SG.i18n.onChange(()=>{if(G.net&&lastRoom)renderRoom(lastRoom);});
    bus.on('message',m=>{
      msg.textContent=m.name+'　'+m.text;show(msg,true);
      clearTimeout(tid);tid=setTimeout(()=>show(msg,false),5500);
    });
    bus.on('networkError',text=>info(t('netTitle'),text));
    bus.on('mode',()=>{
      if(els.hs?.dataset.edit==='online'&&!G.net){els.hs.remove();els.hs=null;}
      lastRoom=null;show(msg,false);hud.classList.toggle('online',!!G.net);
      if(ui.liveTags){Object.values(ui.liveTags).forEach(e=>e.remove());ui.liveTags=null;}
    });
    bus.on('room',renderRoom);
    function renderRoom(m){
      lastRoom=m;
      const session=G.net;
      if(els.hs?.dataset.edit&&(!G.lobby||!session.host)){els.hs.remove();els.hs=null;}
      if(!G.lobby){
        if(['prep','reveal'].includes(m.st.phase)){
          const need=Object.values(m.st.players).filter(p=>p.connected&&!p.bot);
          const txt=t(G.opts.touch?'skip':'voteSkip')+'　'+Object.keys(m.st.votes).filter(id=>m.st.players[id===session.id?'you':id]?.connected).length+'/'+need.length;
          if(E.vote.textContent!==txt)E.vote.textContent=txt;
        }
        return;
      }
      lobbyHud();
    }
  }
  async function prepareMap(id,baseUrl,session){
    const loader=SG.mapLoader,entry=loader.getEntry(id);
    if(!entry)throw Error(t('mapError'));
    const modal=h('dialog','map-download','',document.body);
    const title=h('h3','','',modal),bar=h('progress','','',modal),detail=h('p','','',modal);
    const cancel=h('button','btn',t('cancel'),modal),retry=h('button','btn cat',t('mapRetry'),modal);
    const controller=new AbortController(),signal=controller.signal;
    if(session)session.mapRequest=controller;
    cancel.onclick=()=>controller.abort();
    modal.oncancel=e=>{e.preventDefault();controller.abort();};
    function onProgress({loaded,total,frac}){
      bar.value=frac;
      detail.textContent=Math.floor(frac*100)+'% · '+(loaded/1e6).toFixed(2)+' / '+(total/1e6).toFixed(2)+' MB';
    }
    try{
      if(!entry.builtin&&loader.getStatus(id)!=='cached')modal.showModal();
      for(;;){
        signal.throwIfAborted();
        title.textContent=t('mapLoading')+' · '+t(id);
        retry.hidden=true;
        onProgress({loaded:0,total:entry.bytes,frac:0});
        try{
          await loader.ensureMap(id,{baseUrl,signal,onProgress});
          signal.throwIfAborted();
          return;
        }catch(err){
          signal.throwIfAborted();
          if(!modal.open)modal.showModal();
          title.textContent=t('mapError')+' · '+t(id);
          retry.hidden=false;
          await new Promise(resolve=>{
            retry.onclick=resolve;
            signal.onabort=resolve;
          });
        }
      }
    }finally{
      modal.remove();
      if(session)session.mapRequest=null;
    }
  }
  function mapList(parent,S){
    const ls=h('div','maplist','',parent);
    for(const id of MAPS){
      const b=h('button',S.map===id?'on':'','',ls);
      b.dataset.map=id;
      b.style.gridColumn='auto';
      b.style.minWidth='0';
      if(id==='random'){
        h('div','dice','🎲',b);h('span','',t('randomMap'),b);
      }else{
      const img=h('img','mapimg','',b);
      img.src=G.mapPhoto(id);img.alt=t(id);
      h('span','',t(id),b);
      const badge=h('small','map-badge','',b),entry=SG.mapLoader.getEntry(id);
      function drawBadge(){
        const ready=['cached','ready'].includes(SG.mapLoader.getStatus(id));
        badge.textContent=entry.builtin?t('mapLocal'):ready?t('mapCached'):t('mapCloud',(entry.bytes/1e6).toFixed(1));
        badge.classList.toggle('cloud',!entry.builtin&&!ready);
      }
      drawBadge();SG.mapLoader.scanned.then(drawBadge);
      }
      b.onclick=()=>{S.map=id;ls.querySelectorAll('button').forEach(x=>x.classList.toggle('on',x===b));};
    }
  }
  function openHost() {
    if (els.hs) els.hs.remove();
    G.unlockPointer();G.stopInput();
    const editing=G.lobby&&(!G.net||G.net.host);

    const S=editing?{...G.settings}:G.settings;
    let treat;
    const o=els.hs=h('div','ov2 hs','',root);
    const card=h('div','host panel','',o);
    const mobile=compact();
    const title=h('header','',editing?t('host'):t('create'),card);
    if(isTap)S.reveal=8;
    const create=editing?()=>{
      if(G.net)return SG.net.send({type:'settings',settings:S});
      else {
        const previous=G.settings;
        G.settings=S;
        if(S.soloSize)configureSolo(S);
        return Promise.resolve(G.enterLobby()).catch(err=>{
          G.settings=previous;
          if(previous.soloSize)configureSolo(previous);
          throw err;
        });
      }
    }:roomFields(card);
    if(editing)o.dataset.edit=G.net?'online':'solo';
    let picked,picker;
    function preview(){
      if(!picked)return;
      picked.replaceChildren();
      if(S.map==='random')h('div','dice','🎲',picked);
      else{
        const img=h('img','mapimg','',picked);
        img.src=isTap&&S.map==='house'?SG.studio.cover():G.mapPhoto(S.map);img.alt=t(S.map);
        if(isTap)o.style.setProperty('--cover107','url("'+img.src+'")');
        const entry=SG.mapLoader.getEntry(S.map);
        h('small','map-badge',entry.builtin?t('mapLocal'):SG.mapLoader.isLoaded(S.map)?t('mapCached'):t('mapCloud',(entry.bytes/1e6).toFixed(1)),picked);
      }
      h('b','',t(S.map==='random'?'randomMap':S.map),picked);
      h('span','pill107','🗺  '+t('pickMap'),picked);
      if(isTap){
        const dots=h('div','dots107','',picked);
        for(const id of SG.maps)h('i',id===S.map?'chosen':'','',dots);
      }
    }
    function pickMap(){
      picker=dialog(t('choose'));picker.classList.add('map-picker');
      const previous=S.map;
      mapList(picker,S);
      picker.appendChild(deal);
      picker.querySelector('.maplist').addEventListener('click',()=>{
        offer();
        if(!locked())picker.close('ok');
      });
      picker.addEventListener('close',()=>{
        if(picker.returnValue!=='ok')S.map=previous;
        preview();picker=null;
      });
      offer();
    }
    if(mobile){
      card.classList.add('compact');
      picked=h('button','map-picked','',card);
      picked.dataset.act='pick-map';picked.onclick=pickMap;preview();
    }else{
      h('h4','',(editing?'':'<i>2</i> ')+t('choose'),card);
      mapList(card,S);
    }
    const deal=h('div','deal','',mobile?null:card);
    const hosting=()=>editing?!!G.net:card.querySelector('[data-host].dog')?.dataset.host!=='0';
    const locked=()=>hosting()&&!party.allowed(S.map)&&S.map!=='random';
    function offer(){
      if(mobile&&!picker)return;
      deal.replaceChildren();
      delete deal.dataset.error;
      if(!party.maps.includes(S.map)||(editing?!G.net:card.querySelector('[data-host].dog')?.dataset.host==='0'))return;
      const id=S.map,e=party.item(id);
      if(e.owned||e.trials){h('b','',e.owned?t('forever'):t('remaining',e.trials),deal);return;}
      async function buy(coins){
        if(await party.unlock(id,coins)){
          if(!coins)treat=id;
          offer();
          if(picker&&S.map===id)picker.close('ok');
        }else deal.dataset.error=t(coins?'poor':'noReward');
      }
      action(deal,'▶ '+t('treatMap'),()=>buy(false),'dog treat');
      action(deal,'600 · '+t('forever'),()=>buy(true),'coin-ic');
    }
    card.querySelector('.maplist')?.addEventListener('click',offer);
    card.querySelector('.roomfields .mp-buttons')?.addEventListener('click',offer);
    offer();
    h('h4','',(editing?'':'<i>3</i> ')+t('mode'),card);
    const row=h('div','mode-row','',card),modes=h('select','','',row);
    modes.dataset.f='mode';modes.setAttribute('aria-label',t('mode'));
    const interval=num(S,row,t('meow'),'meowEvery',0,600).lastChild;
    interval.id='taunt-seconds';interval.previousElementSibling.htmlFor=interval.id;
    interval.value=S.forcedMeow?S.meowEvery:0;
    interval.onchange=()=>{
      const v=Math.max(0,Math.min(600,Math.round(+interval.value||0)));
      S.forcedMeow=v>0;
      S.meowEvery=v?Math.max(SG.RULES.cat.forcedMeowMinSec,v):0;
      interval.value=S.meowEvery;
    };
    const cap=h('div','modecap2','',card);
    const footer=h('footer','','',card),brief=h('div','','',footer);
    const summary=h('div','summary','',brief),more=h('button','more','⚙ '+t('moreRules'),brief);
    const advanced=h('div','advanced','',card),L=h('div','','',advanced),M=h('div','','',advanced);
    if(mobile){
      const fields=card.querySelector('.roomfields'),options=card.querySelector('.room-options');
      if(options)advanced.prepend(options);
      L.prepend(interval.parentNode);
      const right=h('div','party-settings','',card);
      if(fields)right.appendChild(fields);
      right.append(row.previousElementSibling,row,footer);
      row.previousElementSibling.textContent=t('mode');
      card.appendChild(advanced);
    }
    advanced.id='host-options';more.setAttribute('aria-controls',advanced.id);
    function expand(on){
      advanced.hidden=!on;more.setAttribute('aria-expanded',String(on));
      if(on)requestAnimationFrame(()=>advanced.scrollIntoView({block:'nearest'}));
    }
    more.onclick=()=>expand(advanced.hidden);expand(!!editing);
    function update(){
      const filters=[S.fMono&&t('mono'),S.fHorror&&t('horror'),S.fMosaic&&t('mosaic')].filter(Boolean);
      summary.textContent=t('hideTime')+' '+S.prep+'s · '+t('seekTime')+' '+(S.mode==='reverse'?90:S.seek)+'s · '+
        t('k_taunt')+' '+(S.forcedMeow?S.meowEvery+'s':t('off'))+' · '+(S.unlimited?t('unlimited'):t('rounds',S.ammo))+' · '+(filters.join(' / ')||t('noFilters'));
    }
    card.addEventListener('click',update);
    card.addEventListener('change',update);
    h('h5','',t('timing'),L);
    num(S,L, t('prep'), 'prep', 5, 999999); var seekInput = num(S,L, t('seek'), 'seek', 10, 999999).lastChild; if(!isTap)num(S,L, t('reveal'), 'reveal', 5, 999999);
    tog(L, t('board'), 'board',S).dataset.k = 'board'; num(S,L, t('boardEvery'), 'boardEvery', 1, 600);
    var d=M;h('h5','',t('assist'),M);
    ['night', 'breedEyes', 'paintAids', 'knockNoise'].forEach(function (k) { tog(d, t(k), k,S).dataset.k = k; });
    const dogInput=num(S,L, t('dogs'), 'dogs', 1, 3).lastChild;
    cyc(L, t('limit'), [false, true], function () { return !S.unlimited; }, function (v) { S.unlimited = !v; am.style.display = v ? '' : 'none'; }, function (v) { return v ? t('on') : t('off'); }).dataset.k = 'ammoLimit'; var am = num(S,L, t('ammo') + ' (1–99)', 'ammo', 1, 99); am.style.display = S.unlimited ? 'none' : ''; // the original's optional rule since 2.3.0, at the bottom of the list
    const bk=h('button','btn',key('Esc')+' '+t('back'),title);
    bk.dataset.act='hs-back';bk.onclick=()=>{SG.net.cancel();o.remove();els.hs=null;};
    const st=h('button','btn cat big',editing?t('apply'):mobile?'🚀 '+t('playNow'):t('start'),footer);
    st.dataset.act='hs-start';
    st.onclick=async()=>{
      st.disabled=true;
      try{
        if(S.map==='random'){
          const pool=SG.maps.filter(id=>party.allowed(id));
          S.map=pool[Math.floor(Math.random()*pool.length)];
        }
        const online=hosting();
        if(online&&platform.isTapBuild&&!await account())return;
        if(online&&!party.allowed(S.map)){
          if(mobile)return pickMap();
          deal.scrollIntoView({block:'nearest'});deal.dataset.error=t('passNeeded');return;}
        S.partyPass=party.pass(S.map);
        await create();
        if(G.net&&treat===S.map)SG.net.send({type:'treat',map:S.map,pass:S.partyPass});
        o.remove();els.hs=null;
      }
      catch(e){if(e.name==='AbortError')return;(card.querySelector('.roomfields small')||h('small','','',footer)).textContent=e.message;}
      finally{st.disabled=false;}
    };
    h('h5','',t('filters'),M).title=t('filterHint');
    tog(M, t('mono'), 'fMono',S).dataset.k = 'fMono'; var LV = t('levels');
    [['fHorror', 'horror'], ['fMosaic', 'mosaic']].forEach(function (f) { cyc(M, t(f[1]), [0, 1, 2, 3], function () { return +S[f[0]] || 0; }, function (v) { S[f[0]] = v; }, function (v) { return LV[v]; }).dataset.k = f[0]; });
    for(const id of MODES)modes.add(new Option(t(id),id));
    modes.value=S.mode;
    if(isTap&&!editing){
      o.classList.add('create107');card.classList.add('new107');
      const tabs=h('nav','tabs107','',title);
      title.firstChild.remove();title.prepend(tabs);
      action(tabs,'⌂  '+t('newRoom'),()=>{},'chosen');
      action(tabs,'⚲  '+t('find'),async()=>{
        if(platform.isTapBuild&&!platform.tapAuthed&&!await account())return;
        bk.click();openFind();
      });
      title.append(more,bk);bk.textContent='✕  '+t('back');more.textContent='⚙ '+t('rules');
      const fields=card.querySelector('.roomfields'),form=fields.parentNode;
      fields.querySelectorAll('h4').forEach(el=>el.remove());
      const name=title.querySelector('.room-name'),options=advanced.querySelector('.room-options');
      const modeButtons=h('div','mode107','',form);
      const buttons=fields.querySelector('.mp-buttons'),seats=fields.querySelector('.seats');
      const segment=(label,node)=>{
        const line=h('div','segment107','',form);h('span','',t(label),line);line.append(node);
        return line;
      };
      segment('playHow',buttons);segment('partySize',seats);
      const preset=segment('presetName',name);
      segment('mode',modeButtons);
      const bots=options.querySelectorAll('label')[2];
      const filler=h('div','filler107','',form);
      const check=h('button','','',filler);
      const toggle=()=>{check.textContent=(bots.firstChild.checked?'✅  ':'◻  ')+t('autoBot');};
      check.onclick=()=>{bots.firstChild.click();toggle();};toggle();
      const mark=()=>{
        preset.hidden=filler.hidden=name.hidden;
        toggle();
      };
      for(const b of buttons.children){
        if(+b.dataset.host<2)b.textContent=+b.dataset.host?'🌐 '+t('friendPlay'):'🤖 '+t('aiParty');
        const choose=b.onclick;b.onclick=async()=>{await choose();mark();};
      }
      buttons.addEventListener('click',offer);buttons.addEventListener('click',update);
      if(buttons.children[1])buttons.prepend(buttons.children[1]);
      [...seats.children].forEach((b,i)=>b.textContent=t(['pair','party6','party12'][i]));
      for(const k of MODES.slice(0,3)){
        const b=action(modeButtons,t(k==='double'?'duoMode':k),()=>{modes.value=k;modes.onchange();});
        b.dataset.mode=k;
      }
      row.previousElementSibling.remove();advanced.append(row);fields.querySelector('small').className='notice107';
      form.append(footer);st.textContent='🚀  '+t('makeParty');st.classList.add('jelly107');
      h('small','',t('loopHint'),footer);mark();
      options.onchange=toggle;
      const previous=more.onclick;
      more.onclick=()=>{
        previous();o.classList.toggle('advanced107',!advanced.hidden);
        if(!advanced.hidden)advanced.prepend(buttons.parentNode);
        else form.prepend(advanced.querySelector('.segment107'));
      };
    }
    modes.onchange=()=>{S.mode=modes.value;drawCap();};
    function drawCap() {
      dogInput.disabled = S.mode==='team'||S.mode==='double';
      for(const b of card.querySelectorAll('[data-mode]'))b.classList.toggle('dog',b.dataset.mode===S.mode);
      const seats=card.querySelector('.roomfields>.seats');
      if(seats)seats.hidden=dogInput.disabled;
      dogInput.value = dogInput.disabled?'':S.dogs;
      dogInput.placeholder = dogInput.disabled?'—':'';
      seekInput.disabled = S.mode === 'reverse';
      seekInput.value = seekInput.disabled ? 90 : S.seek;
      cap.textContent=t(S.mode+'D').replace(/<br>/g,' ');update(); } drawCap();
  }
  /* ------------------------------------------------------------------ options */
  function openOptions(tab) {
    if (els.op) els.op.remove();
    var O = G.opts, o = els.op = h('div', 'ov2 op', '', root), L = h('div', 'side', '', o), P = h('div', 'pane panel', '', o), A = SG.audio;
    ['users', 'friends', 'audio', 'video', 'general', 'faq'].forEach(function (k) { var b = h('button', 'btn' + (k === tab ? ' on' : ''), t(k), L); b.dataset.tab = k; b.onclick = function () { openOptions(k); }; });
    var bk = h('button', 'btn', key('Esc') + ' ' + t('back'), L); bk.dataset.act = 'op-back'; bk.onclick = function () { o.remove(); els.op = null; buildMenu(); };
    if(isTap){
      action(P,t('privacyTitle'),()=>{
        const d=dialog(t('privacyTitle'));d.classList.add('privacy');
        h('p','','',d).textContent=t('privacyBody');
      },'privacy-link');
    }
    h('h3', '', t(tab), P);
    var sl = function (label, min, max, val, fmt, on) { return ui.slider(P, label, { wide: true, min: min, max: max, value: val, fmt: fmt, on: on }); }, pc = function (v) { return Math.round(v) + '%'; };
    if (tab === 'users') h('p','','',P).textContent=G.state?G.state.order.map(id=>G.ent(id)?.name||id).join(' · '):t('empty');
    if (tab === 'friends') h('p', '', t('nofriends'), P);
    if (tab === 'audio') { sl(t('master'), 0, 100, A ? A.volume * 100 : 70, pc, function (v) { if (A) A.setVolume(O.master=v / 100); }).row.dataset.s = 'master'; sl(t('sfx'), 0, 100, O.sfx * 100, pc, function (v) { O.sfx = v / 100; if (A) A.setLevel('sfx', O.sfx); }).row.dataset.s = 'sfx'; sl(t('amb'), 0, 100, O.amb * 100, pc, function (v) { O.amb = v / 100; if (A) A.setLevel('amb', O.amb); }).row.dataset.s = 'amb'; sl(t('music'), 0, 100, O.music * 100, pc, function (v) { O.music = v / 100; if (A) { A.levels.mus = O.music; if (A.mus && A.mus.gainNode) A.mus.gainNode.gain.value = O.music; } }).row.dataset.s = 'music'; tog(P, t('searchMusic'), 'searchMusic', O).dataset.k = 'searchMusic'; }
    if (tab === 'video') { cyc(P, t('quality'), ['low', 'high'], function () { return O.quality; }, function (v) { O.quality = v; G.applyOpts(); }, function (v) { return t(v); }); sl(t('res'), 50, 150, O.res * 100, pc, function (v) { O.res = v / 100; G.applyOpts(); }).row.dataset.s = 'res'; tog(P, t('shadows'), 'shadows', O, G.applyOpts).dataset.k = 'shadows'; tog(P, t('post'), 'post', O, G.applyOpts).dataset.k = 'post'; cyc(P, t('fps'), [0, 60, 120, 144], function () { return O.fpsCap; }, function (v) { O.fpsCap = v; }, function (v) { return v ? v + ' fps' : t('uncapped'); }).dataset.k = 'fpsCap'; tog(P, t('fpsOn'), 'showFps', O).dataset.k = 'showFps'; }
    if (tab === 'general') {tog(P,t('touchHud'),'touch',O,()=>SG.touch.refresh());tog(P,t('vibration'),'vibration',O); localePicker(h('label','',t('lang')+' ',P)); sl(t('sens'), 30, 300, O.sens * 100, pc, function (v) { O.sens = v / 100; }).row.dataset.s = 'sens'; tog(P, t('invert'), 'invertY', O).dataset.k = 'invertY'; sl(t('fov'), 80, 110, O.fov, function (v) { return Math.round(v) + '°'; }, function (v) { O.fov = Math.round(v); }).row.dataset.s = 'fov'; }
    if(tab==='faq')h('div','faq','<p>'+t('faqCats')+'</p><p>'+t('faqDogs')+'</p>',P);
  }

  /* ------------------------------------------------------------------ HUD: right-edge key column, bottom-centre clone slots + context keys */
  let folded=false;
  const held=new Map();
  const keyName=k=>k==='Space'?' ':k.length===1?k.toLowerCase():k;
  function highlight() {
    for (const btn of hud.querySelectorAll('[data-bind]')) {
      const k=btn.dataset.bind;
      const on=G.keys[keyName(k)] || [...held.values()].includes(k) ||
        (k==='Left' && G.mouse.down[0]) || (k==='Right' && G.mouse.down[2]);
      btn.classList.toggle('pressed',!!on);
    }
  }
  function sendKey(k,down) {
    if (k==='Left' || k==='Right') G.hudMouse(k==='Left'?0:2,down);
    else window.dispatchEvent(new KeyboardEvent(down?'keydown':'keyup',{key:keyName(k),cancelable:true}));
    highlight();
  }
  function bindBar(bar) {
    // Capture on the persistent bar. The individual cap may be replaced
    // mid-press, for example when a jump turns into a climb.
    bar.onpointerdown=e=>{
      const btn=e.target.closest('[data-bind]');
      if (!btn) return;
      e.preventDefault(); e.stopPropagation();
      if (e.button!==0) return;
      const k=btn.dataset.bind;
      bar.setPointerCapture(e.pointerId);
      held.set(e.pointerId,k);
      SG.audio?.unlock(); SG.audio?.play('click');
      if (k==='R') {
        if (els.pw2.classList.contains('hide')) bus.emit('wheel',{open:true});
        else show(els.pw2,false);
      } else sendKey(k,true);
      highlight();
    };
    bar.onpointerup=bar.onpointercancel=bar.onlostpointercapture=e=>{
      const k=held.get(e.pointerId);
      if (!k) return;
      e.preventDefault(); e.stopPropagation(); held.delete(e.pointerId);
      if (k==='Space' && e.type!=='pointerup') G.paint.sampling=false;
      if (k!=='R') sendKey(k,false);
      highlight();
    };
    bar.onclick=e=>{
      const btn=e.target.closest('[data-bind]');
      if (!btn) return;
      e.preventDefault(); e.stopPropagation();
      if (!e.detail) { // keyboard or assistive activation
        const k=btn.dataset.bind;
        if (k==='R') bus.emit('wheel',{open:true});
        else { sendKey(k,true); sendKey(k,false); }
      }
    };
    bar.oncontextmenu=e=>e.preventDefault();
  }
  function keycol() {
    const c=els.keycol, me=G.me, st=G.state;
    if (!me || !st || G.mode!=='play' || st.phase==='reveal') { c.replaceChildren(); return; }
    const row=(k,label,on=false,cap=k)=>'<button class="kc'+(on?' on':'')+'" data-bind="'+k+'">'+key(cap)+'<span>'+label+'</span></button>';
    let s=G.lobby?'':row('K',folded?'‹':t('foldKeys')+' ›',false);
    if (!folded || G.lobby) {
      if(!me.out&&!G.fly&&!G.paint.on)s+=row('H',t('spawn'));
      s+=row('T',t(isTap?'quipTitle':'k_chat'));
      if (G.fly) s+=G.fly.hide?row('5',t('backToBody')):row('4',t('watch'))+row('5',t('free'))+row('Left',t('next'),false,t('left'));
      else if (me.team==='cat') {
        if (st.phase==='prep') s+=row(G.net?'J':'B',t('body'));
        s+=row('1',t('k_taunt'))+row('R',t('k_pose'))+row('F',t('k_paint'))+
          row('Right',t('k_lock'),G.viewLock,t('right'))+row('2',t('k_tags'),G.tags)+
          row('3',t('k_thru'),G.seeThrough!==false)+row('5',t('free'));
        if(st.phase==='prep') s+=row('Y',t('skip'));
      } else s+=(st.phase==='prep'?row('F',t('k_paint')):'')+row('Left',t('k_fire'),false,t('left'))+row('Right',t('k_third'),G.third,t('right'))+
        row('E',t('rear'))+row('2',t('k_tags'),G.tags);
      if(G.net) s+=row('V',t('k_mic'))+row('B',t('k_ear'));
    }
    c.innerHTML=s;
    if (!G.lobby) {
      c.firstChild.setAttribute('aria-expanded',String(!folded));
      c.firstChild.title=t(folded?'expandKeys':'foldKeys');
    }
    highlight();
  }
  function slotTimers() {
    els.cbar.querySelectorAll('[data-slot]').forEach((el,i)=>{
      const sl=G.decoySlots[i], sec=sl.e?0:Math.ceil(sl.cd);
      el.classList.toggle('used',!!sl.e);
      el.classList.toggle('cd',sec>0);
      const text=sec?sec+'s':'';
      if(el.firstChild.textContent!==text)el.firstChild.textContent=text;
    });
  }
  function cbar() {
    const c=els.cbar,me=G.me,st=G.state;
    if (!me || !st || G.mode!=='play' || st.phase==='reveal') { c.replaceChildren(); return; }
    const cap=(k,label,text=k)=>'<button class="cb" data-bind="'+k+'"><b>'+text+'</b> · '+label+'</button>';
    const space=label=>cap('Space',label,'<i aria-hidden="true">⎵</i> '+t('space'));
    let s='';
    if (me.team==='cat' && !G.fly && !G.paint.on) {
      s='<div class="slots"><small>'+t('clones')+'</small><button class="key" data-bind="Q">Q</button>'+
        G.decoySlots.map((_,i)=>'<i class="dia" data-slot="'+i+'"><u></u></i>').join('')+
        '<button class="key" data-bind="X">X</button></div>';
    }
    s+='<div class="ctx">';
    if (G.fly) s+=cap('4',G.fly.hide?t('fly'):t('watch'))+cap('5',G.fly.hide?t('backToBody'):t('free'));
    else if (G.paint.on) {
      const labels=[t('front'),t('sideView'),t('backView')];
      s+='<div class="views">'+cap('C','↻')+['front','side','back'].map((v,i)=>
        '<button class="cb" data-view="'+v+'">'+labels[i]+'</button>').join('')+'</div>';
      s+=space(t('pick'))+cap('F',t('donePaint'));
    } else if(me.team==='cat'&&!me.out&&!me.cling&&st.phase==='seek'){
      s+=cap('1',t('taunt2'))+cap('Right',t('k_lock'),t('right'))+cap('5',t('peek'))+space(t('jumpWall'));
    } else {
      if(me.cling)s+=space(t('kickOff'))+cap('WASD',t('climbWall'))+cap('Shift',t('rel'));
      else s+=space(t(me.team==='cat'?'jumpWall':'k_jump'))+cap('Control',t('k_crouch'),'Ctrl');
    }
    c.classList.toggle('with-views',!!G.paint.on&&!G.fly);
    c.innerHTML=s+'</div>'; slotTimers(); highlight();
    for(const b of c.querySelectorAll('[data-view]'))b.onclick=()=>{G.inspectPaint(b.dataset.view);b.blur();};
    markView();
  }
  function markView(){
    const active=['front','side','back','side'][G.paint.view];
    for(const b of els.cbar.querySelectorAll('[data-view]'))b.setAttribute('aria-pressed',b.dataset.view===active);
  }
  /* ------------------------------------------------------------------ radial pose wheel: 8 / 10 + stand, mouse selected; second page with the rest */
  var page = 0, hover = null, amtPose = null;
  function poseIcon(pose) { try { return SG.poseIconURL ? SG.poseIconURL(pose, { size: 64, ears:'up', yaw:pose==='point'?1.02:.43, pitch:/prone|starfish/.test(pose)?.98:.26 }) : ''; } catch (e) { return ''; } }
  function drawWheel() {
    var w = els.pw2, PG = SG.POSE_PAGES, INFO = SG.POSE_INFO || {}, cur = G.me && G.me.c;
    w.innerHTML='<button class="pw2-close">×</button><div class="hub">'+
      '<button data-act="flip-page">⇄ '+t('flipBatch')+' ('+(page+1)+'/'+PG.length+')</button>'+
      '<div class="tune"><button>−</button><div class="amt"><i></i></div><button>+</button></div>'+
      '<small class="amtl"></small></div>';
    w.firstChild.setAttribute('aria-label',t('back'));
    w.firstChild.onclick=closeWheel;
    w.querySelector('[data-act=flip-page]').onclick=()=>{
      page=(page+1)%PG.length;hover=amtPose=null;drawWheel();
    };
    w.querySelectorAll('.tune button').forEach((b,i)=>b.onclick=()=>{setHover(null);scrollAmount(i?1:-1);});
    var mk = function (pose, label, ang, cls) { var ic = pose === 'stand' ? '' : poseIcon(pose), b = h('button', 'seg ' + (cls || '') + (cur && cur.pose === pose ? ' cur' : ''), (ic ? '<img src="' + ic + '" alt="">' : '') + '<span>' + label + '</span>', w); b.dataset.pose = pose; b.style.left = Math.cos(ang) * 188 + 'px'; b.style.top = Math.sin(ang) * 188 + 'px'; b.onmouseenter = function () { setHover(b); }; b.onclick = function () { pick(pose); }; return b; };
    w.classList.toggle('dense',page===1);
    mk('stand','🧍 '+t('restoreStand'),Math.PI/2,'cancel'+(cur&&cur.pose!=='stand'?' restore':''));
    var NP = PG[page].length; for (var i = 0; i < NP; i++) { var p = PG[page][i]; if (p) mk(p, (INFO[p].walkable?'★ ':'')+SG.i18n.label(INFO[p].label), Math.PI / 2 + (i + 1) * (Math.PI * 2 / (NP + 1))); }
    var c = G.me && G.me.c;
    var eb = h('button', 'more earb', (G.opts.touch?'':'E · ') + t('ears') + ' · ' + t(c && c.earFlat ? 'flat' : 'upright'), w.querySelector('.hub')); eb.dataset.act = 'ears'; eb.onclick = function (e) { e.stopPropagation(); G.setEars(!G.me.c.earFlat); hover = null; drawWheel(); };
    amount();
  }
  function setHover(b) { hover = b ? b.dataset.pose : null; els.pw2.querySelectorAll('.seg').forEach(function (x) { x.classList.toggle('hov', x === b); }); amount(); }
  /* the bar in the hub: how far the hovered (or current) pose goes; the mouse wheel changes it while R is held */
  function amount() { var c = G.me && G.me.c, hub = els.pw2.querySelector('.amt'); if (!hub || !c) return; var pose = hover && hover !== 'stand' ? hover : c.pose, INFO = (SG.POSE_INFO || {})[pose], a = pose === c.pose ? c.poseAmount : (amtPose && amtPose[0] === pose ? amtPose[1] : INFO ? INFO.amount : 0.5);
    hub.firstChild.style.width = Math.round((a == null ? 0.5 : a) * 100) + '%'; hub.style.visibility = pose === 'stand' || pose === 'crouch' ? 'hidden' : ''; els.pw2.querySelector('.amtl').textContent = pose === 'stand' || pose === 'crouch' ? '' : t('poseAmountLabel') + ' · '  + Math.round((a == null ? 0.5 : a) * 100) + '%'; }
  function scrollAmount(dir) { var c = G.me && G.me.c; if (!c) return; var pose = hover && hover !== 'stand' ? hover : c.pose; if (pose === 'stand' || pose === 'crouch') return; var INFO = (SG.POSE_INFO || {})[pose];
    if (pose === c.pose) G.setPoseAmount(c.poseAmount + dir * 0.1); // the pose you are in changes live
    else { var a0 = amtPose && amtPose[0] === pose ? amtPose[1] : INFO ? INFO.amount : 0.5; amtPose = [pose, Math.max(0, Math.min(1, a0 + dir * 0.1))]; }
    amount(); }
  function pick(pose) { if (G.setPose(pose) && amtPose && amtPose[0] === pose) G.setPoseAmount(amtPose[1]); closeWheel(); }

  function closeWheel(){
    hover=amtPose=null;
    show(els.pw2,false);show(E.pw,false);
  }
  function clearPanels(){
    closeWheel();stopTurn();
    if(els.bp)show(els.bp,false);
  }
  let turnTimer;
  function stopTurn(){clearInterval(turnTimer);}
  function poseBar(){
    const m=G.me;
    const on=G.mode==='play'&&!G.lobby&&G.state?.phase!=='reveal'&&m?.team==='cat'&&!m.out&&
      !G.paint.on&&!G.fly&&m.c.pose!=='stand'&&m.c.pose!=='crouch';
    show(els.poseBar,on);hud.classList.toggle('posed',!!on);
    if(!on)stopTurn();
  }
  function buildPoseBar(){
    const bar=els.poseBar=h('div','pose-bar hide','',hud);
    function draw(){
      stopTurn();bar.replaceChildren();
      for(const [act,label,dir] of [['left','↺',1],['stand','🧍 '+t('restoreStand'),0],['right','↻',-1]]){
        const b=h('button','',label,bar);b.dataset.poseAct=act;
        if(!dir){b.onclick=()=>pick('stand');continue;}
        b.setAttribute('aria-label',t(dir>0?'turnLeft':'turnRight'));
        b.onpointerdown=e=>{
          e.preventDefault();b.setPointerCapture(e.pointerId);stopTurn();
          G.rotateCatPose(dir);turnTimer=setInterval(()=>G.rotateCatPose(dir),65);
        };
        b.onpointerup=b.onpointercancel=b.onlostpointercapture=stopTurn;
      }
    }
    draw();window.addEventListener('blur',stopTurn);
    document.addEventListener('visibilitychange',stopTurn);
    SG.i18n.onChange(()=>{draw();drawWheel();});
    for(const ev of ['pose','paintmode','phase','role','mode','spectate','respawn'])bus.on(ev,poseBar);
  }

  /* ------------------------------------------------------------------ lobby HUD + body picker */
  function lobbyHud() {
    const L=G.lobby,el=els.lobby,session=G.net;
    hud.classList.toggle('inlobby',!!L);show(el,!!L);
    if(!L){
      G.hall?.dispose();G.hall=null;el.replaceChildren();delete el.dataset.built;
      if(els.bp)show(els.bp,false);
      return;
    }
    const host=!session||session.host,m=L.roster;
    const roster=m?m.actors:G.ents.map(e=>({id:e.id,name:e.bot?e.name:platform.getIdentity().nickname,bot:e.bot}));
    const owner=host?'you':m?.host;
    const actors=roster.map((a,i)=>({
      id:a.id,name:a.bot?a.name.replace(/\s*\d+$/,'').slice(0,2):a.name,team:a.mat||a.id==='you'&&L.on?'dog':'cat',jump:-1,
      outfit:a.id==='you'?party.outfit():{cat:a.breed||['soda','bowCat','sprout','detective'][i%4],dog:a.dog||'shiba'},
      ready:a.bot||!!a.ready||a.id==='you'&&host&&!!L.ready
    }));
    for(const a of actors)if(a.team==='dog'&&!a.outfit.head&&(!a.outfit.dog||a.outfit.dog==='shiba'))a.outfit.head='cap';
    const count=actors.filter(a=>a.ready).length,ready=actors.find(a=>a.id==='you')?.ready;
    const all=count===actors.length&&(count>1||!session||m?.settings.bots);
    G.checkReady(host&&all);
    const visible=!L.walk&&!G.paint.on;
    hud.classList.toggle('assembled',visible);
    const stamp=JSON.stringify([G.opts.lang,owner,L.max,L.revision,L.walk,L.on,actors,session?.code,party.data.wish]);
    if(el.dataset.built!==stamp){
      el.dataset.built=stamp;el.className='hall107'+(actors.length>4?' crowd107':'');el.replaceChildren();
      G.hall?.dispose();G.hall=null;
      const bar=h('div','hallBar glass107','',el);
      if(session){
        h('span','','',bar).textContent=t('roomID')+' ';
        h('b','','',bar).textContent=session.code;
        const b=action(bar,'⧉ '+t('copy'),()=>copy(session.code,b),'code');
        action(bar,'💚  '+t('callTap'),()=>share(session.code,session.url,!!session.lan),'share');
      }else h('b','','',bar).textContent=t('aiParty')+' · '+t(SG.room.map);
      h('span','','👥  '+actors.length+'/'+(L.max||L.n),bar);
      action(bar,'⚙ '+t('rules'),()=>{
        if(host)return openHost();
        badges(dialog(t('rules')),m.summary);
      },'solo-rules');
      action(bar,'✕',()=>G.toTitle(),'leave107').title=t('leave');
      const side=h('aside','','',el);
      h('small','glass107',t('lotHint'),side);
      action(side,'🛍️ '+t('wardrobe'),()=>shop(),'pill107');
      const start=h('div','room-start','',el);
      if(host)action(start,'🚀  '+t('start')+'  ('+count+'/'+actors.length+' '+t('readyYes')+')',G.launchParty,'cat jelly107');
      action(start,'✓  '+t(ready?'unready':'readyMe'),G.toggleReady,'dog '+(host?'pill107':'jelly107 green107'));
      h('small','count107 glass107','',el);
      if(!L.walk){
        for(const a of actors){
          const b=a.tag=h('button','badge107','',el);
          b.textContent=(a.id===owner?'👑 ':a.team==='dog'?'🐶 ':a.ready?'✅ ':'⌛ ')+a.name+' · ';
          h('b',a.ready?'greenText':'',t(a.team==='dog'?'enlist':a.ready?'readyYes':'notYet'),b);
          b.onclick=()=>{a.jump=G.time;SG.audio.play('click');};
        }
        G.hall=SG.studio.hall(actors);
      }
      const extras=h('div','extra107','',el);
      action(extras,L.walk?'↩ '+t('back'):'🐾 '+t('bodyShort'),()=>{L.walk=!L.walk;delete el.dataset.built;lobbyHud();},'walk107');
      if(L.walk){
        action(extras,'🐱 '+t('bodyShort'),bodyPicker,'bodyb').dataset.act='body';
        if(party.supportsWish())wishButton(extras);
        if(host&&session)for(const a of actors)if(a.id!=='you')action(extras,t('kick')+' '+a.name,()=>SG.net.send({type:'kick',id:a.id}));
      }
      if(G.settings.mode!=='double')action(el,'🐶 '+t(L.on?'withdraw107':'enlist'),G.toggleMat,'enroll107 pill107');
    }
    const hint=L.autoAt==null?t('runningSoon'):'🚀 '+Math.max(1,Math.ceil(L.autoAt-G.simT))+' s';
    if(el.lastHint!==hint||!el.querySelector('.count107').textContent){el.querySelector('.count107').textContent=hint;el.lastHint=hint;}
  }
  function bodyPicker() {
    G.unlockPointer();G.stopInput();
    if(!els.bp){
      const p=els.bp=h('div','bp panel hide','<h3>'+t('body')+'</h3><div class="grid"></div>',hud);
      const grid=p.lastChild;
      for(const [id,spec] of Object.entries(SG.CATS)){
        const row=h('div','breed','',grid);
        row.append(SG.poseIcon('stand',{size:64,spec,ears:'up',yaw:.32,pitch:.16}));
        h('b','','',row).textContent=SG.i18n.label(spec.name);
        h('small','','',row).textContent=SG.i18n.label(spec.tag);
        for(const size of SG.RULES.cat.sizes){
          const b=h('button','','× '+size.toFixed(1),row);
          b.dataset.body=id+':'+size;
          b.setAttribute('aria-label',SG.i18n.label(spec.name)+' × '+size.toFixed(1));
          b.onclick=()=>{G.setBody(id,size);mark();b.blur();};
        }
      }
      h('button','btn',t('back'),p).onclick=()=>show(p,false);
    }
    function mark(){
      for(const row of els.bp.querySelectorAll('.breed'))row.classList.remove('selected');
      for(const b of els.bp.querySelectorAll('[data-body]')){
        const on=b.dataset.body===G.pick.cat.breed+':'+(G.pick.cat.size||1);
        b.classList.toggle('on',on);
        if(on)b.parentNode.classList.add('selected');
        b.setAttribute('aria-pressed',on);
      }
    }
    mark(); show(els.bp, els.bp.classList.contains('hide'));
  }

  function resume(){
    if(!G.menuOpen)return;
    G.menuOpen=false;G.paused=els.prePause;
    show(E.modal,false);els.pause.remove();els.pause=null;
    G.stopInput();
  }
  function pauseMenu(){
    if(G.mode!=='play')return;
    if(G.menuOpen){resume();return;}
    G.unlockPointer();G.stopInput();held.clear();
    show(els.pw2,false);show(E.pw,false);
    if(E.chat)show(E.chat,false);
    if(els.bp)show(els.bp,false);
    els.prePause=!!G.paused;
    if(!G.net)G.paused=true;
    G.menuOpen=true;
    const O=G.opts,A=SG.audio;
    const overlay=els.pause=h('div','pause-screen','',root);
    const panel=h('div','panel pause-panel','',overlay);
    panel.setAttribute('role','dialog');panel.setAttribute('aria-modal','true');
    panel.setAttribute('aria-label',t('pause'));
    const left=h('div','pause-actions','',panel);
    h('h2','',t('pause'),left);
    h('p','',t(SG.room.map)+'　·　'+t(G.settings.mode),left);
    const action=(name,caption,fn)=>{
      const b=h('button','btn',caption,left);b.dataset.act=name;b.onclick=fn;return b;
    };
    const go=action('resume',t('resume')+' (Esc)',resume);
    go.classList.add('cat');
    if(!G.me?.out&&!G.fly&&G.state?.phase!=='reveal'){
      action('unstuck','📍 '+t('unstuckAction'),()=>{
        resume();if(G.paint.on)G.setPaintMode(false);G.unstuckToSpawn();
      });
    }
    const back=action('lobby',t('toLobby')+(G.net?.host?' · '+t('bringAll'):''),()=>{
      resume();
      if(G.net){if(!G.lobby)SG.net.send({type:'lobby'});}
      else Promise.resolve(G.enterLobby()).catch(err=>{if(err.name!=='AbortError')throw err;});
    });
    back.disabled=!!G.net&&!G.net.host&&!G.lobby;
    action('help',t('controls'),()=>ui.openModal('help'));
    action('leave',t('leaveRoom'),()=>{resume();G.toTitle();});
    if(G.net)h('small','',t('live'),left);
    const pane=h('div','quick-options','',panel);
    h('h3','',t('quick'),pane);
    const range=(k,label,min,max,val,update)=>{
      const row=h('label','',t(label),pane);
      const input=h('input',''),value=h('output','','',row);
      Object.assign(input,{type:'range',min,max,value:Math.round(val*100)});
      row.insertBefore(input,value);input.dataset.s=k;
      value.textContent=input.value+'%';
      input.oninput=()=>{value.textContent=input.value+'%';update(+input.value/100);};
    };
    const toggle=(k,label=k)=>{
      const row=h('label','',t(label),pane),input=h('input','');
      input.type='checkbox';row.appendChild(input);input.checked=O[k];input.dataset.k=k;
      input.onchange=()=>{O[k]=input.checked;G.applyOpts();};
    };
    range('sens','sens',30,300,O.sens,v=>O.sens=v);toggle('invertY','invert');
    const select=h('select','','',h('label','',t('quality'),pane));
    for(const v of ['low','high'])select.add(new Option(t(v),v));
    select.value=O.quality;select.onchange=()=>{O.quality=select.value;G.applyOpts();};
    range('res','res',50,150,O.res,v=>{O.res=v;G.applyOpts();});
    toggle('touch','touchHud');toggle('vibration');
    toggle('shadows');toggle('post');toggle('showFps','fpsOn');
    range('master','master',0,100,A.volume,v=>A.setVolume(O.master=v));
    range('sfx','sfx',0,100,O.sfx,v=>A.setLevel('sfx',O.sfx=v));
    range('music','music',0,100,O.music,v=>{
      O.music=A.levels.mus=v;if(A.mus?.gainNode)A.mus.gainNode.gain.value=v;
    });
    go.focus();
  }

  SG.ui2 = {
    prepareMap,dialog,shop,qrSVG,sendKey,
    async invite(params){
      if(!SG.net.canOnline())return;
      if(!params.has('room')&&!params.has('lan'))return;
      const native=SG.net.isTapBattle(),raw=params.get('room');
      const code=native?raw:raw?.toUpperCase();
      if(native&&(!code||code.length>32||G.net?.roomId===code))return;
      if(!native&&code&&!/^[A-HJ-NP-Z2-9]{5}$/.test(code))return;
      if(G.net?.code===code&&code&&(!params.has('region')||G.net.region===params.get('region'))&&!!G.net.lan===params.has('lan'))return;
      if(platform.isTapBuild && !await account())return;
      els.closeFind?.();els.hs?.remove();els.hs=null;els.op?.remove();els.op=null;
      document.querySelectorAll('dialog[open]').forEach(d=>d.close());
      if(G.mode==='play')G.toTitle();
      openFind({direct:native&&(params.has('code')||!/^([A-HJ-NP-Z2-9]){5}$/i.test(code)),lan:!native&&params.has('lan'),code,region:params.get('region')});
    },
    t: t, openHost: openHost, openOptions: openOptions,
    init: function () {
      G = SG.game; bus = SG.bus; ui = SG.ui; E = ui.els; h = ui.h; hud = E.hud; root = hud.parentNode;
      bus.on('tapProfile',()=>profile(E.title));
      els.keycol = h('div', 'keycol', '', hud); els.cbar = h('div', 'cbar', '', hud); els.pw2 = h('div', 'pw2 hide', '', hud); els.lobby = h('div', 'lobbyhud hide', '', hud);
      show=(el,on)=>{
        ui.show(el,on);
        if(el===els.pw2)root.classList.toggle('wheel-open',!!on);
        if(el===els.bp)hud.classList.toggle('picker-open',!!on);
        if(el===els.fps)root.classList.toggle('with-fps',!!on);

      };
      els.cbar.onmouseenter=()=>root.classList.add('bar-hover');
      els.cbar.onmouseleave=()=>root.classList.remove('bar-hover');
      // Overlays have multiple dismissal paths. Observe direct children only.
      new MutationObserver(()=>{
        root.classList.toggle('overlay-open',!!root.querySelector('.ov2'));
        root.classList.toggle('paused',!!els.pause);
      }).observe(root,{childList:true});
      buildMenu(); drawWheel(); buildPoseBar(); multiplayerHUD();
      SG.i18n.onChange(()=>{
        buildMenu();drawWheel();keycol();cbar();
        delete els.lobby.dataset.built;lobbyHud();
        if(els.op)openOptions(els.op.querySelector('[data-tab].on').dataset.tab);
        if(els.bp){const visible=!els.bp.classList.contains('hide');els.bp.remove();els.bp=null;if(visible)bodyPicker();}
        if(els.hs){
          const old=els.hs,fields=[...old.querySelectorAll('input,select')];
          openHost();
          els.hs.querySelector('[data-host].dog')?.classList.remove('dog');
          els.hs.querySelector('[data-host="'+old.querySelector('[data-host].dog')?.dataset.host+'"]')?.click();
          els.hs.querySelectorAll('input,select').forEach((el,i)=>{
            const field=fields[i];
            if(!field)return;
            if(el.classList.contains('room-name')){
              if(isTap){el.selectedIndex=field.selectedIndex;return;}
              if(field.defaultValue===field.value)return;
            }
            el.value=field.value;el.checked=field.checked;
          });
        }
        els.refreshFind?.();
      });
      bus.on('menu',pauseMenu);
      bus.on('mode',()=>{if(G.menuOpen)resume();});
      bus.on('wheel',d=>{if(d.open)G.unlockPointer();});
      bus.on('inspect',markView);
      bindBar(els.cbar); bindBar(els.keycol);
      window.addEventListener('keydown',e=>{
        if (e.repeat || e.target.matches?.('input,textarea') || G.mode!=='play') return;
        if (e.key.toLowerCase()==='k' && !G.lobby && !G.paint.on) {
          folded=!folded; keycol();
        }
        highlight();
      });
      for (const event of ['keyup','mousedown','mouseup']) window.addEventListener(event,highlight);
      window.addEventListener('blur',()=>{held.clear();highlight();});
      ['mode', 'phase', 'viewlock', 'third', 'tags', 'seethrough', 'paintmode', 'cling', 'spectate', 'follow', 'respawn', 'decoy', 'infected', 'role', 'pose'].forEach(function (ev) { bus.on(ev, function () { setTimeout(function () { keycol(); cbar(); }, 0); }); });
      bus.on('role',()=>{held.clear();hover=amtPose=null;show(els.pw2,false);});
      bus.on('clearPanels',clearPanels);
      bus.on('phase',clearPanels);
      bus.on('mode', function (d) { page = 0; if (d.mode === 'title') buildMenu(); show(els.pw2, false); lobbyHud(); });
      var n = 0; bus.on('frame', function () { poseBar(); if (G.lobby || !els.lobby.classList.contains('hide')) lobbyHud(); if (++n % 12 === 0) slotTimers(); });
      bus.on('wheel', function (d) { var ok = G.me && G.me.team === 'cat' && !G.me.out && G.state && G.state.phase !== 'reveal'; if (d.open && ok) { vx=vy=0; hover = amtPose = null; drawWheel(); show(els.pw2, true); } else if (!d.open && !els.pw2.classList.contains('hide')) { if (hover) pick(hover); else show(els.pw2, false); } });
      var vx = 0, vy = 0; window.addEventListener('mousemove', function (e) { if (els.pw2.classList.contains('hide') || !(e.movementX || e.movementY)) return; if (document.pointerLockElement == null && !e.buttons && e.target && e.target.closest && e.target.closest('.pw2')) return; vx = Math.max(-160, Math.min(160, vx + e.movementX)); vy = Math.max(-160, Math.min(160, vy + e.movementY)); if (Math.hypot(vx, vy) < 45) return; var a = Math.atan2(vy, vx), best = null, bd = 9; els.pw2.querySelectorAll('.seg').forEach(function (b) { var ba = Math.atan2(parseFloat(b.style.top), parseFloat(b.style.left)), dd = Math.abs(Math.atan2(Math.sin(a - ba), Math.cos(a - ba))); if (dd < bd) { bd = dd; best = b; } }); if (best && best.dataset.pose !== hover) setHover(best); });
      // Under pointer lock the cursor cannot click the ear button.
      window.addEventListener('keydown', function (e) {
        if (els.pw2.classList.contains('hide') || !/^e$/i.test(e.key) || e.ctrlKey || e.metaKey) return;
        e.preventDefault(); e.stopImmediatePropagation();
        if (!e.repeat) els.pw2.querySelector('[data-act=ears]').click();
      }, true);
      function outsideWheel(e){
        if(els.pw2.classList.contains('hide')||e.target.closest?.('.pw2 .seg,.pw2 .hub,.pw2-close'))return;
        closeWheel();
      }
      window.addEventListener('pointerdown',outsideWheel,true);
      window.addEventListener('mousedown',outsideWheel,true);
      window.addEventListener('wheel', function (e) { if (els.pw2.classList.contains('hide')) return; e.preventDefault(); e.stopPropagation(); scrollAmount(e.deltaY < 0 ? 1 : -1); }, { passive: false, capture: true }); // hold R + scroll: how far the pose goes
      window.addEventListener('keydown',e=>{
        const esc=e.key==='Escape',k=e.key.toLowerCase();
        const eat=()=>{e.stopImmediatePropagation();e.preventDefault();};
        if(document.querySelector('dialog[open]'))return;
        if(esc && e.repeat){eat();return;}
        if(esc && els.closeFind){els.closeFind();eat();return;}
        if(G.menuOpen){
          if(esc){
            if(!E.modal.classList.contains('hide'))show(E.modal,false);
            else resume();
            eat();
          }else e.stopImmediatePropagation();
          return;
        }
        if(esc && els.bp && !els.bp.classList.contains('hide')){show(els.bp,false);eat();return;}
        if(els.hs||els.op){
          if(esc){SG.net.cancel();(els.hs||els.op).remove();els.hs=els.op=null;eat();}
          else e.stopImmediatePropagation();
          return;
        }
        if(e.target.matches?.('input,textarea,select'))return;
        if(e.key==='F3'){eat();G.opts.showFps=!G.opts.showFps;return;}
        if(G.mode!=='play')return;
        if(!G.paint.on&&(G.net?k==='j':k==='b')&&!e.repeat&&(G.lobby||G.me?.team==='cat'&&G.state.phase==='prep')){
          bodyPicker();eat();return;
        }
        if(els.bp&&!els.bp.classList.contains('hide')){e.stopImmediatePropagation();return;}
        if(k==='e'&&!G.paint.on&&(!G.net||G.net.host)&&G.lobby&&!els.hs){openHost();eat();}
      },true);
      els.fps = h('div', 'fps hide', '', root); setInterval(function () { show(els.fps, !!G.opts.showFps); if (G.opts.showFps && G.ft) els.fps.textContent = Math.round(1 / G.ft) + ' fps　' + (G.ft * 1000).toFixed(1) + ' ms　CPU ' + (G.avgWork || 0).toFixed(1) + ' ms　' + (SG.post.sceneCalls || 0) + ' draw'; }, 250);
    }
  };
})();
