/* 貓躲狗找 — HTML/CSS interface: title, HUD, paint panel, pose wheel, reveal. Listens to SG.bus, calls SG.game actions. */
(function () {
  'use strict';
  var SG = (window.SG = window.SG || {});
  var root, G, RULES, bus, els = {};
  function h(tag, cls, html, parent) { var e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; if (parent) parent.appendChild(e); return e; }
  function show(e, on) { e.classList.toggle('hide', !on); }
  var IC = {
    cat: '<svg class="ic cathead" viewBox="0 0 24 24" aria-hidden="true"><path fill-rule="evenodd" d="M2 11 2.4 3Q2.5 1 4.2 2L9 5.3Q12 4.6 15 5.3L19.8 2Q21.5 1 21.6 3L22 11Q25 21.6 12 22Q-1 21.6 2 11ZM6 12a1.4 1.8 0 1 0 2.8 0 1.4 1.8 0 1 0-2.8 0m9.2 0a1.4 1.8 0 1 0 2.8 0 1.4 1.8 0 1 0-2.8 0M10 15l2 2 2-2z"/></svg>',
    dog: '<svg class="ic doghead" viewBox="0 0 24 24" aria-hidden="true"><path fill-rule="evenodd" d="M5 8C2 21-2 13 1 7Q3 2 8 4Q12 2 16 4Q21 2 23 7C26 13 22 21 19 8L20 15Q20 22 12 22Q4 22 4 15ZM7 11a1.3 1.6 0 1 0 2.6 0 1.3 1.6 0 1 0-2.6 0m7.4 0a1.3 1.6 0 1 0 2.6 0 1.3 1.6 0 1 0-2.6 0M9 16Q9 14 12 14T15 16Q12 21 9 16Z"/></svg>',
    hourglass: '<svg class="ic hourglass" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4 2h16M4 22h16M6 2c0 8 5 8 5 10s-5 2-5 10M18 2c0 8-5 8-5 10s5 2 5 10"/><path d="M8 7h8l-4 5ZM7 21l5-5 5 5Z"/></svg>',
    brush: '<svg class="ic" viewBox="0 0 24 24"><path d="M20.7 3.3a2 2 0 0 0-2.8 0l-8.2 8.2 2.8 2.8 8.2-8.2a2 2 0 0 0 0-2.8zM8.5 12.9c-2.3.2-3.5 1.6-3.8 3.6-.2 1.4-.8 2.3-2 2.9 2.6 1.2 7.300 0.600 8.200-3.300z"/></svg>',
    drop: '<svg class="ic" viewBox="0 0 24 24"><path d="M19.8 4.2a3 3 0 0 0-4.2 0l-2.300 2.300-1.100-1.100-1.800 1.800 1.100 1.100-7.300 7.300L3.500 20.500l4.900-.7 7.300-7.300 1.100 1.100 1.800-1.800-1.100-1.100 2.300-2.300a3 3 0 0 0 0-4.200zM7.400 17.900l-1.600.2.2-1.600 6.700-6.700 1.400 1.400z"/></svg>',
    fill: '<svg class="ic" viewBox="0 0 24 24"><path d="M10.2 2.600 8.800 4l2.200 2.200-6.300 6.300a1.800 1.800 0 0 0 0 2.500l5 5a1.800 1.800 0 0 0 2.500 0l7.200-7.200zM6.300 13.500l5.900-5.900 5.900 5.900zM19.500 15s-2.300 2.700-2.300 4.300a2.300 2.300 0 0 0 4.600 0c0-1.600-2.300-4.300-2.300-4.300z"/></svg>',
    undo: '<svg class="ic" viewBox="0 0 24 24"><path d="M8.500 4 3 9.500 8.500 15v-3.700h5.700a3.300 3.300 0 0 1 0 6.600H9v2.700h5.200a6 6 0 0 0 0-12H8.500z"/></svg>',
    soft: '<svg class="ic" viewBox="0 0 24 24"><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="9" opacity=".3"/></svg>',
    pat: '<svg class="ic" viewBox="0 0 24 24"><path d="M3 3h6v6H3zM15 3h6v6h-6zM9 9h6v6H9zM3 15h6v6H3zM15 15h6v6h-6z"/></svg>',
    eye: '<svg class="ic" viewBox="0 0 24 24"><path d="M12 5C6.500 5 2.500 9.500 1.500 12c1 2.500 5 7 10.500 7s9.500-4.500 10.500-7C21.500 9.500 17.500 5 12 5zm0 11.200a4.200 4.200 0 1 1 0-8.400 4.200 4.200 0 0 1 0 8.400zm0-6.400a2.200 2.200 0 1 0 0 4.400 2.200 2.200 0 0 0 0-4.400z"/></svg>'
  };
  var PHASE = { prep: '躲藏準備', seek: '搜索中', reveal: '揭曉', lobby: '大廳' };
  var GUIDE = ['用 <span class="key">W</span><span class="key">A</span><span class="key">S</span><span class="key">D</span> 走動，<span class="key">空白</span> 跳上家具，找個好位置', '按住 <span class="key">R</span>，移到姿勢上再放開', '按 <span class="key">F</span> 打開塗色', '按住 <span class="key">空白</span> 預覽，放開吸色，或點色票', '在自己身上按住左鍵塗色，中鍵拖曳可以轉視角', '很好！繼續塗到看不出來，準備好了按 <span class="key">Enter</span>'];

  /* ---------- colour helpers ---------- */
  function hsv2rgb(h, s, v) { var f = function (n) { var k = (n + h / 60) % 6; return Math.round(255 * (v - v * s * Math.max(0, Math.min(k, 4 - k, 1)))); }; return [f(5), f(3), f(1)]; }
  function rgb2hsv(r, g, b) { r /= 255; g /= 255; b /= 255; var mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn, hh = 0; if (d) { if (mx === r) hh = ((g - b) / d) % 6; else if (mx === g) hh = (b - r) / d + 2; else hh = (r - g) / d + 4; hh *= 60; if (hh < 0) hh += 360; } return [hh, mx ? d / mx : 0, mx]; }
  function hex(c) { return '#' + c.map(function (x) { return ('0' + Math.round(x).toString(16)).slice(-2); }).join(''); }
  function css(c) { return 'rgb(' + c[0] + ',' + c[1] + ',' + c[2] + ')'; }

  /* own slider (no browser default look) */
  function slider(parent, label, o) {
    var row = h('div', 'sl' + (o.wide ? ' wide' : ''), '<span>' + label + '</span><div class="tr hit"><div class="th"></div></div><span class="v"></span>', parent);
    var tr = row.children[1], th = tr.firstChild, vv = row.children[2], val = o.value;
    function set(v, silent) { val = Math.max(o.min, Math.min(o.max, v)); th.style.left = ((val - o.min) / (o.max - o.min) * 100) + '%'; vv.textContent = o.fmt ? o.fmt(val) : Math.round(val); if (!silent && o.on) o.on(val); }
    function fromEv(e) { var r = tr.getBoundingClientRect(); set(o.min + (e.clientX - r.left) / r.width * (o.max - o.min)); }
    tr.addEventListener('pointerdown', function (e) { tr.setPointerCapture(e.pointerId); fromEv(e); tr.onpointermove = fromEv; e.preventDefault(); });
    tr.addEventListener('pointerup', function () { tr.onpointermove = null; });
    set(val, true);
    return { set: function (v) { set(v, true); }, get: function () { return val; }, track: tr, row: row, label: row.firstChild };
  }

  var ui = (SG.ui = {
    init: function () {
      root = document.getElementById('ui'); G = SG.game; RULES = SG.RULES; bus = SG.bus;
      buildTitle(); buildHud(); buildPaint(); buildModals();
      bus.on('mode', onMode); bus.on('phase', onPhase); bus.on('frame', onFrame);bus.on('frame',updateSuggestions);
      bus.on('answer', function () { show(els.answer, true); });
      bus.on('guide', function (d) { setGuide(d.step); });
      bus.on('pose', function (d) { markPose(d.pose); show(els.pw, false); });
      bus.on('paintmode', function (d) {
        if (G.state) hints(ui.role, G.state.phase);
        if (d.on) G.unlockPointer();
        paintUI(d.on);
        els.bPaint.classList.toggle('act', d.on);
        show(els.wl,G.me?.team!=='dog');
        if(d.on){refreshSug();markTool();P.size.set(G.paint.size*100);}
        if (G.state && G.state.phase === 'prep') setGuide(G.guide);
      });
      bus.on('picked', function (d) { G.paint.luminous = false; markTool(); P.setRGB(d.rgb); P.rough.set(d.rough); P.metal.set(d.metal); addRecent(d.rgb); });
      bus.on('wheel', function (d) { if (!(G.me && G.me.team === 'cat' && G.state.phase !== 'reveal')) return; if (!d.open && ui.hoverPose && !els.pw.classList.contains('hide')) G.setPose(ui.hoverPose); if (d.open) ui.hoverPose = null; show(els.pw, d.open); });
      bus.on('brush', function (d) { var v = Math.max(RULES.paint.brushMinCm, Math.min(RULES.paint.brushMaxCm, G.paint.size * 100 + d.d * 100)); G.paint.size = v / 100; P.size.set(v); });
      bus.on('tool', function () { markTool(); });
      bus.on('hit', function (d) { if (d.dog === 'you' && !RULES.dog.unlimited) { var ar = els.ammo.getBoundingClientRect(); pop('+1', ar.right + 4, ar.top, 'am'); }
        if (d.dog !== 'you') toast(d.cat === 'you' ? (G.net?'被找到了！':'被找到了…按 Enter 看結果') : nameOf(d.cat) + ' 被找到了'); balls(); });
      bus.on('miss', function (d) { if (d.dog === 'you' && !d.free && !SG.RULES.dog.unlimited) { var ar = els.ammo.getBoundingClientRect(); pop('−1', ar.right + 4, ar.top, 'am bad'); }
        if (d.dog === 'you') {
          if(d.overheated){
            toast('連續打空 3 槍！彩彈槍冷卻 2.5 秒');
            bus.emit('dryfire');
          }else if(d.free)toast(G.simT-G.splashAt<.5?'隊友上色！不扣彈藥':'沒打中（逃跑中的躲藏者不扣彈藥）');
          else toast(RULES.dog.unlimited?'連續打空 '+G.state.players.you.missStreak+' / 3':'打空了，少一發');
          els.ammo.classList.remove('shake'); void els.ammo.offsetWidth; els.ammo.classList.add('shake'); } balls(); });
      bus.on('exhausted', () => toast('⚡ 體力耗盡！放開快跑恢復體力'));
      bus.on('lowAmmo', function (d) { if (d.dog === 'you'&&!ui.syncAmmo) toast('只剩最後一發！'); });
      bus.on('alert', function (d) { if (d.cat === 'you' || G.decoys.some(function (x) { return x.id === d.cat; })) toast('鬼盯上你了！'); });
      bus.on('suspicion', function (d) { els.susBar.style.width = Math.min(100, d.v * 100) + '%'; els.sus.classList.toggle('seen', d.seen); els.susTx.textContent = d.seen ? '鬼正看著這邊' : '鬼沒看到你'; });
      bus.on('end', function (d) { ui.lastEnd = d; });
      bus.on('spectate', function () { ui.spect = true; hints(G.side, G.state.phase); show(els.poses, false); show(els.acts, false); });
      bus.on('mode', function () { ui.spect = false; ovN = ovSum = 0; ovLast = -9; gain = 0; });
      bus.on('respawn',()=>{
        els.mini.px=els.mini.pz=null;
        toast(SG.ui2.t('arrived'));
      });
      bus.on('clonePopped',({dog,cat})=>{
        if(dog==='you'){
          toast(SG.ui2.t('popped'));
          if(G.net)ui.syncAmmo=true;else balls();
        }else if(cat==='you')toast(SG.ui2.t('saved'));
      });
      bus.on('room',()=>{if(ui.syncAmmo){ui.syncAmmo=false;balls();}});
      bus.on('decoy', function (d) { toast(d.n ? SG.ui2.t('cloneRule') : '分身收回'); });
      bus.on('cloneEmbed', function () { toast('⚠ 分身卡進物體裡了'); els.toast.classList.add('red'); setTimeout(function () { els.toast.classList.remove('red'); }, 2300); });
      bus.on('denied', function () { toast(G.decoyCd > 0 ? '分身冷卻中 ' + Math.ceil(G.decoyCd) + ' 秒' : '分身已達上限'); });
      bus.on('cling', function (d) { ui.cling = d.on; if (ui.hints) ui.hints(); if (d.on) toast('黏住了：空白 跳開、WASD 爬牆、Shift 放開'); });
      bus.on('praise', function (d) { var e = els.praise || (els.praise = h('div', 'praise', '', els.toast.parentNode)); e.className = 'praise'; void e.offsetWidth; e.innerHTML = '<b>' + d.word + '</b><small>已塗 ' + d.painted + '%</small>'; e.className = 'praise on lv' + d.level; clearTimeout(e._t); e._t = setTimeout(function () { e.className = 'praise'; }, d.level >= 5 ? 2200 : 1400); });
      bus.on('whiteLeft', function (d) { if (els.wl && els.wl._pct != null && els.wl._pct - d.pct >= 1) { var w = els.wl; w.classList.remove('bump'); void w.offsetWidth; w.classList.add('bump'); } if (els.wl) els.wl._pct = d.pct; });
      bus.on('whiteLeft', function (d) { if (!els.wl) return; els.wl.querySelector('u').style.width = d.pct + '%'; els.wl.querySelector('span').textContent = d.pct + '%'; els.wl.classList.toggle('done', d.pct <= 2); });
      bus.on('paintView', function () { // one read per displayed frame, after post-processing
        const on = G.paint.on && G.me && (G.keys[' '] || G.paint.tool === 'pick');
        show(els.loupe, !!on); if (!on) return;
        els.loupe.style.left = Math.max(8, Math.min(G.vw - 164, G.mouse.x + 18)) + 'px';
        els.loupe.style.top = Math.max(128, Math.min(G.vh - 250, G.mouse.y - 150)) + 'px';
        var px = G.loupeAt(G.mouse.x, G.mouse.y), cv = els.loupe.firstChild, x = cv.getContext('2d'), N = 11, c = 12;
        for (var j = 0; j < N; j++) for (var i = 0; i < N; i++) { var o = ((N - 1 - j) * N + i) * 4; x.fillStyle = 'rgb(' + px[o] + ',' + px[o + 1] + ',' + px[o + 2] + ')'; x.fillRect(i * c, j * c, c, c); }
        var m = (5 * N + 5) * 4, col = 'rgb(' + px[m] + ',' + px[m + 1] + ',' + px[m + 2] + ')'; x.strokeStyle = '#000'; x.lineWidth = 3; x.strokeRect(5 * c - 0.5, 5 * c - 0.5, c + 1, c + 1); x.strokeStyle = '#fff'; x.lineWidth = 1.5; x.strokeRect(5 * c - 0.5, 5 * c - 0.5, c + 1, c + 1);
        els.loupe.style.borderColor = col; els.loupe.lastChild.textContent = '#' + [px[m], px[m + 1], px[m + 2]].map(function (v) { return ('0' + v.toString(16)).slice(-2); }).join('').toUpperCase(); });
      bus.on('blocked', function () { toast('被東西擋住了：按 3 開啟「穿透描繪」就能隔著畫'); });
      bus.on('shading', function (d) { toast(d.on ? '陰影：開' : '陰影：關（只看顏色）'); });

      bus.on('say', function (d) { bubble(G.ent(d.id), d.text, d.ms || 2200); });
      bus.on('like', function (d) { if(G.net){const b=els.result.querySelector('[data-like="'+d.id+'"]');if(b)b.textContent='👍 '+d.n;}  bubble(G.ent(d.id), '👍 +1', 1500); (ui.tagEls || []).forEach(function (p) { if (p[0].id === d.id) { var u = p[1].querySelector('.lk'); if (u) u.textContent = '👍 ' + d.n; } }); });
      bus.on('sidepanel', function () { els.result.classList.toggle('mini'); });
      bus.on('chat', function () { show(els.chat, true); els.chat.focus(); G.unlockPointer(); });
      bus.on('danger', function (d) { els.vig.style.opacity = Math.max(0, d.v - 0.2) * 0.9; els.vig.classList.toggle('aim', !!d.aim); });
      bus.on('escaped', function () { banner('險些被識破！騙過獵犬了！'); });
      bus.on('nearmiss', function (d) { banner(d.kind === 'dog' ? '鬼從你旁邊走過！' : '子彈擦過耳朵！'); });
      // Fold simultaneous ticks (including the two boosted dispatches) into one jump.
      var ovN=0, ovSum=0, ovLast=-9, rankT=0, gain=0;
      bus.on('score', function (d) {
        rankT = 0; if (!G.me || d.add <= 0 || d.cat !== G.me.pid || (ui.role !== 'cat' && G.state.mode !== 'double')) return;
        if (G.simT - ovLast > SG.RULES.overlooked.streakGapSec) { ovN = 0; ovSum = 0; } ovLast = G.simT; ovN++; ovSum += d.add;
        els.myScore.lastChild.textContent = d.score;
        gain+=d.add;
        bus.emit('ovltick',{n:ovN,add:d.add});
      });
      bus.on('frame', function () {
        if(gain){
          const up=els.myScore.querySelector('i');
          up.textContent='+'+gain;gain=0;
          els.myScore.classList.remove('gain');void up.offsetWidth;els.myScore.classList.add('gain');
        }
        if(ovN && G.simT-ovLast>SG.RULES.overlooked.streakGapSec){
          els.rank.classList.add('flash');
          setTimeout(()=>els.rank.classList.remove('flash'),450);
          bus.emit('banked',{sum:ovSum,n:ovN});
          ovN=0;rankT=0;
        }
        rankT -= 1; if (rankT > 0 || !G.state) return; rankT = 20;
        if (ui.role !== 'cat' && !els.rank.classList.contains('hide') && els.rank.innerHTML && G.simT - (ui.rankAt || -99) < G.settings.boardEvery) return; ui.rankAt = G.simT; // hunters get the ranking only every 30 s (host setting), as in the original
        var on = G.state.phase === 'seek' && (ui.role === 'cat' || G.settings.board); show(els.rank, on); if (!on) return;
        var P = G.state.players, ids = Object.keys(P).filter(function (id) { return P[id].team === 'cat' || P[id].score > 0 || G.state.mode === 'double'; }).sort(function (a, b) { return P[b].score - P[a].score; }).slice(0, 7);
        els.rank.innerHTML = '<h4>遺漏排行</h4>' + ids.map(function (id, i) { return '<div class="' + (id === G.me.pid ? 'me' : '') + '"><u>' + (i + 1) + '</u><span>' + nameOf(id) + '</span><b>' + P[id].score + '</b></div>'; }).join('');
      });
      bus.on('blast', function (d) { if (d.me) { els.cross.classList.remove('fire'); void els.cross.offsetWidth; els.cross.classList.add('fire'); } });
      bus.on('tags', function (d) { if(G.state.phase==='reveal'){els.tags.style.visibility=d.on?'':'hidden';return;} liveLabels(G.state.phase);toast(d.on ? '名牌：顯示' : '名牌：隱藏'); });
      bus.on('viewlock', function (d) { toast(d.on ? '視角鎖定：身體不再跟著鏡頭轉' : '視角鎖定解除'); });
      bus.on('seethrough', function (d) { toast(d.on ? '透視自己：開' : '透視自己：關'); });
      bus.on('follow', function (d) { toast(d.name ? '跟著 ' + d.name : '自由鏡頭'); });
      bus.on('ctrlwarn', function () { toast('提醒：在瀏覽器分頁裡 Ctrl+W 會關掉分頁，壓低可以改用 C，或先按 F11 全螢幕'); });
      bus.on('role', function (d) { setRole(d.team); toast(G.state.mode === 'infection' ? '你被找到了，現在你也是鬼！' : '換你當鬼去找別人'); });
      bus.on('infected', function (d) { if (d.cat !== 'you' && G.me.team !== 'dog') toast(nameOf(d.cat) + ' 變成鬼了'); teamIcons(); });
      bus.on('out', function () { teamIcons(); });
      bus.on('found', function (d) { teamIcons(); if (!G.me || G.me.team !== 'dog') return; var me = G.me.pid || G.me.id; banner(d.by === me ? '找到 ' + d.name + ' 了！' : (d.by ? nameOf(d.by) + ' 找到了 ' + d.name : d.name + ' 被找到了')); });
      /* (the 30 s board event is superseded by the live ranking panel on the left) */
      bus.on('heard',d=>{
        ui.heard=d;ui.heardT=2.6;
        updateHeard();show(els.heard,true);
      });
      bus.on('meow', function (d) { if (d.forced && d.me) toast('強制口哨叫！'); });
      bus.on('embed', function (d) { toast(d.state === 'warn' ? '身體嵌進去超過 1/3，這樣不允許！再不出來會被看見' : d.state === 'exposed' ? '你露出來了！鬼看得到你' : '好了，出來了'); });
      bus.on('votes', function (d) { if (d.have < d.need) toast('跳過投票 ' + d.have + ' / ' + d.need); });
      bus.on('lineup', lineup);
      bus.on('mirror',markTool);
      bus.on('undo', function () { toast('復原一步'); });
      root.addEventListener('mousemove', function (e) { ui.mx = e.clientX; ui.my = e.clientY; }, true);
      bus.on('foldPaint',()=>{if(G.paint.on)paintUI(true,!els.pp.classList.contains('off'));});
    }
  });
  var bubs = [];
  function bubble(en, text, ms) { if (!en) return; bubs = bubs.filter(function (b) { if (b.en === en) { b.el.remove(); return false; } return true; }); var el = h('div', 'bub', '', els.bubbles);el.textContent=text; bubs.push({ en: en, el: el, t: (ms || 2200) / 1000 }); }
  function pop(text, x, y, cls) { var el = h('div', 'pop ' + (cls || ''), text, els.hud); el.style.left = x + 'px'; el.style.top = y + 'px'; setTimeout(function () { el.remove(); }, 900); }
  function banner(text) { var el = h('div', G.me && G.me.team === 'dog' ? 'banner found' : 'banner', text, els.hud); setTimeout(function () { el.remove(); }, 1900); }
  ui.bubble = bubble;
  function nameOf(id) { var e = G.ent(id); return e ? e.name : id; }
  var toastT;
  function toast(t) { els.toast.textContent = t; els.toast.classList.add('on'); clearTimeout(toastT); toastT = setTimeout(function () { els.toast.classList.remove('on'); }, 2200); }
  ui.toast = toast;

  /* ---------- title ---------- */
  function buildTitle() {
    var t = els.title = h('div', '', '', root); t.id = 'title';
    var logo = h('div', 'logo', '', t);
    logo.setAttribute('role', 'img'); logo.setAttribute('aria-label', '貓躲狗找');
    var ears = [
      '<path fill="#ffab52" d="M5 44 7 6Q8 -1 15 3L39 23H61L85 3Q92 -1 93 6L95 44Z"/><path fill="#ffe2b9" d="M14 14 30 27H14ZM86 14 70 27H86Z"/>',
      '<path fill="#236acf" d="M30 28Q7 3-7 33C-32 85 6 95 16 52H84C94 95 132 85 107 33Q93 3 70 28Z"/>'
    ];
    Array.from('貓躲狗找').forEach(function (ch, i) {
      var tile = h('span', 'tile t' + (i + 1), '', logo);
      if (i % 2 === 0) tile.innerHTML = '<svg class="ear" viewBox="0 0 100 120">' + ears[i / 2] + '</svg>';
      h('b', '', ch, tile);
    });
    h('div', 'sub', 'Cats Hide <svg viewBox="0 0 26 22"><ellipse cx="4" cy="10" rx="2.7" ry="3.6"/><ellipse cx="10" cy="5" rx="2.7" ry="3.6"/><ellipse cx="17" cy="5" rx="2.7" ry="3.6"/><ellipse cx="23" cy="10" rx="2.7" ry="3.6"/><path d="M6 16Q13 3 20 16Q23 23 13 20Q3 23 6 16"/></svg> Dogs Seek', t);
  }

  /* ---------- HUD ---------- */
  function buildHud() {
    var H = els.hud = h('div', 'hide', '', root); H.id = 'hud';
    els.stamina = h('div', 'stamina hide', '<span></span><div><i></i></div>', H);
    els.staminaFill = els.stamina.querySelector('i');
    var top = h('div', 'top', '', H);
    els.tCats = h('div', 'team c', '', top);
    var pl = h('div', 'plaque', '<span class="ph"></span><span class="sep"></span>' + IC.hourglass + '<span class="tm"></span>', top); els.ph = pl.children[0]; els.tm = pl.lastChild;
    els.tDogs = h('div', 'team d', '', top);
    els.tCats.title = '貓咪（躲藏者）'; els.tDogs.title = '獵犬（鬼）';
    els.actions=h('div','game-actions','',H);
    els.vote = h('button', 'btn vote', '跳過 <span class="key">Enter</span>', els.actions); els.vote.dataset.act = 'vote'; els.vote.onclick = function () { G.skip(); els.vote.blur(); };
    els.menu=h('button','btn menu-button','',els.actions);
    els.menu.dataset.act='pause';
    els.menu.onclick=()=>bus.emit('menu');
    els.night = h('div', 'team nightb hide', '夜晚模式', H);
    els.guide = h('div', 'guide panel', '<div class="steps"></div><div class="tx"></div><button aria-label="關閉提示">×</button>', H);
    els.guide.lastChild.onclick=e=>{ e.preventDefault(); e.stopPropagation(); els.guide.classList.add('faded'); };
    for (var i = 0; i < 5; i++) h('b', '', String(i + 1), els.guide.firstChild);
    els.sus = h('div', 'sus hide', IC.eye + '<span></span><div class="bar"><i></i></div>', H); els.susTx = els.sus.children[1]; els.susBar = els.sus.querySelector('i');
    els.hints = h('div', 'hints', '', H);
    els.poses = h('div', 'poses panel', '<h4>' + IC.cat + '姿勢 <span class="key">R</span></h4>', H);
    SG.POSE_LIST.forEach(function (p) { var b = h('button', '', p[1], els.poses); b.dataset.pose = p[0]; b.onclick = function () { G.setPose(p[0]); b.blur(); }; });
    var a = els.acts = h('div', 'acts', '', H);
    els.bPaint = h('button', 'btn', IC.brush + ' 塗色 <span class="key">F</span>', a); els.bPaint.dataset.act = 'paint'; els.bPaint.onclick = function () { G.setPaintMode(!G.paint.on); els.bPaint.blur(); };
    els.bMeow = h('button', 'btn', '口哨 <span class="key">1</span>', a); els.bMeow.onclick = function () { G.meow(); els.bMeow.blur(); };
    els.bDecoy = h('button', 'btn', '分身 <span class="key">Q</span><span class="cd"></span>', a); els.bDecoy.onclick = function () { G.decoy(); els.bDecoy.blur(); };
    els.cross = h('div', 'cross hide', '', H);
    els.ammo = h('div', 'ammo panel hide', '<em>彈藥</em><span class="n"></span><div class="balls"></div>', H);
    els.tags = h('div', 'tags', '', H);
    els.board = h('div', 'board panel hide', '', H);
    els.vig = h('div', 'vig', '', H); els.bubbles = h('div', 'tags', '', H); els.myScore = h('div', 'myscore hide', '<em>眼皮底下</em><strong hidden></strong><i></i><b>0</b>', H); els.modecap = h('div', 'modecap', '', H); els.rank = h('div', 'rank panel hide', '', H);
    els.chat = h('input', 'chat hide', '', H); els.chat.maxLength = 40; els.chat.placeholder = '說點什麼…（Enter 送出）';
    els.chat.addEventListener('keydown', function (e) { e.stopPropagation(); if (e.key === 'Enter') { if (els.chat.value.trim()) {if(G.net)SG.net.send({type:'chat',text:els.chat.value.trim()});else bubble(G.me, els.chat.value.trim(), 3500);} els.chat.value = ''; show(els.chat, false); els.chat.blur(); } if (e.key === 'Escape') { show(els.chat, false); els.chat.blur(); } });
    els.heard=h('div','heard hide',`
      <svg viewBox="-180 -180 360 360" fill="none" stroke-linecap="round" aria-hidden="true">
        <path d="M-89 -137 A163 163 0 0 1 89 -137" stroke="#fc700e" stroke-width="12"/>
        <path d="M-89 -137 A163 163 0 0 1 89 -137" stroke="#ffe782" stroke-width="6"/>
        <path d="M-62 -133 A147 147 0 0 1 62 -133 M-37 -127 A132 132 0 0 1 37 -127" stroke="#ffc04a" stroke-width="4"/>
        <path d="M0 -179 L16 -154 L0 -159 L-16 -154Z" fill="#fff4ae" stroke="#ed6a0a" stroke-width="3"/>
      </svg><b></b>`,H);
    els.cap = h('div', 'cap hide', '', root);
    els.toast = h('div', 'toast', '', root);
    els.warm=h('div','warm hide','躲藏準備中 <b></b> · 按 F 可給自己畫鬼臉整活，或左鍵試槍熱身',H);
    const stack=h('aside','corner','',H);
    els.battle=h('div','battle panel hide','',stack);
    stack.append(els.rank);
    var poster=h('section','wanted hide','',H), strip=h('aside','clues hide','',stack);
    stack.append(els.night);
    els.mini=h('div','minimap panel hide','<img><i></i><span></span>',stack);
    function resetWanted(){
      poster.replaceChildren(); strip.replaceChildren(); show(poster,false); show(strip,false);
      H.classList.remove('briefing');
    }
    bus.on('mode',resetWanted);
    bus.on('phase',function(d){if(d.phase!=='seek') resetWanted();});
    bus.on('wanted',function(list){
      resetWanted();
      var t=SG.ui2.t;
      var paper=h('div','bounty','',poster);
      h('div','edition','★　'+t('reverse')+'　 /　90 s　★',paper);
      h('h1','',t('wanted'),paper);
      var cards=h('div','portraits','',paper);
      h('header','',t('clues')+'　 TAB',strip);
      list.forEach(function(c,i){
        var card=h('figure','', '',cards), thumb=h('figure','','',strip);
        card.appendChild(c.photo);
        h('figcaption','','<b>0'+(i+1)+'</b>'+c.name,card);
        var copy=document.createElement('canvas'); copy.width=copy.height=180;
        copy.getContext('2d').drawImage(c.photo,0,0,180,180);
        thumb.dataset.cat=c.id; thumb.appendChild(copy);
        h('strong','',t('caught'),thumb);
      });
      h('footer','',t('skipPoster'),paper);
      h('div','posterClock','',paper);
      H.classList.add('briefing'); show(poster,true);
    });
    bus.on('clues',function(d){
      H.classList.remove('briefing'); show(poster,false); show(strip,true);
      strip.classList.toggle('folded',!d.open);
    });
    bus.on('found',function(d){
      var card=strip.querySelector('[data-cat="'+d.cat+'"]');
      if(card) card.classList.add('caught');
    });
    els.mvp=h('div','mvp hide','',H);
    els.answer = h('div', 'answerbar hide', '<b>對答案</b><span class="safe">沒被找到</span><span class="found">被找到</span><span class="key">G</span>按讚 <span class="key">5</span>自由鏡頭', H);
    els.result = h('div', 'result panel hide', '', H);
    // pose wheel
    els.pw = h('div', 'pw hide', '', H);
    SG.POSE_LIST.forEach(function (p, i) {
      var b = h('button', '', p[1], els.pw); b.dataset.pose = p[0];
      if (i === 0) { b.style.left = '0'; b.style.top = '0'; } else { var a2 = (i - 1) / (SG.POSE_LIST.length - 1) * Math.PI * 2 - Math.PI / 2; b.style.left = Math.cos(a2) * 196 + 'px'; b.style.top = Math.sin(a2) * 168 + 'px'; }
      b.onmouseenter = function () { ui.hoverPose = p[0]; }; b.onclick = function () { G.setPose(p[0]); };
    });
    els.brush=h('div','brush-tip hide',
      '<svg viewBox="0 0 36 36" stroke="#182338" stroke-width="1.6" stroke-linejoin="round">'+
      '<path fill="#f9b652" d="M14 18Q27 0 33 2Q37 6 18 22Z"/>'+
      '<path fill="#e3f5ff" d="M9 22L15 14L22 21L14 27Z"/>'+
      '<path fill="currentColor" d="M1 35C6 30 2 22 10 21Q16 21 16 27Q15 34 1 35Z"/>'+
      '<path stroke="#fff" d="M6 30Q6 25 10 24" fill="none"/></svg>',root);
    els.ring=h('div','size-ring','<b></b>',root);
    els.loupe = h('div', 'loupe hide', '<canvas width="132" height="132"></canvas><b></b>', root);
  }
  function teamIcons() {
    var st = G.state; if (!st) return;
    if (st.mode === 'double') { var me2 = st.players.you; els.tCats.innerHTML = IC.cat + '<em>你找到</em> ' + me2.found.length + ' / ' + (st.order.length - 1); els.tDogs.innerHTML = IC.dog + '<em>你的彈藥</em> ' + (SG.RULES.dog.unlimited ? '∞' : me2.ammo); return; }
    var c = '', d = '', n = 0;
    SGCore.list(st, 'cat').forEach(function (p) {
      c += p.out ? IC.cat.replace('ic cathead', 'ic cathead off') : IC.cat;
    });
    SGCore.hunters(st).forEach(function (p) {
      n += p.ammo;
      d += p.id === 'you' ? IC.dog.replace('ic doghead', 'ic doghead me') : IC.dog;
    });
    d += '<span class="num">' + (SG.RULES.dog.unlimited ? '∞' : '彈 ' + n) + '</span>';
    els.tCats.innerHTML = c; els.tDogs.innerHTML = d;
  }
  function balls() {
    teamIcons(); var p = G.state.players.you; if (!p || !p.hunter) return;
    var s = '', slots = Math.max(p.ammo, RULES.dog.startAmmo);
    // Keep the exact number for large reserves without stretching into other controls.
    if (RULES.dog.unlimited || slots > 10) slots = 0;
    for (var i = 0; i < slots; i++) s += '<i class="ball' + (i < p.ammo ? '' : ' off') + '"></i>';
    els.ammo.children[1].textContent = SG.RULES.dog.unlimited ? '∞' : p.ammo; els.ammo.children[2].innerHTML = s; els.ammo.classList.toggle('low', p.ammo <= RULES.dog.lowAmmoWarn);
  }
  function setGuide(n) {
    if (G.paint.on && n < 3) n = 3;
    if (!G.paint.on && (n === 3 || n === 4)) n = 2;
    var bs = els.guide.firstChild.children; for (var i = 0; i < bs.length; i++) bs[i].className = i < n ? 'done' : i === n ? 'on' : '';
    els.guide.classList.remove('faded');
    clearTimeout(ui.guideTimer);
    ui.guideTimer=setTimeout(()=>els.guide.classList.add('faded'),6000);
    els.guide.querySelector('.tx').innerHTML = GUIDE[Math.min(n, GUIDE.length - 1)];
  }
  function markPose(p) { [].forEach.call(els.poses.querySelectorAll('button'), function (b) { b.classList.toggle('on', b.dataset.pose === p); }); }
  function hints(side, phase) {
    var k = function (a, b) { return '<span><span class="key">' + a + '</span> ' + b + '</span>'; };
    els.hints.innerHTML = phase === 'reveal' || ui.spect ? k('WASD', '飛行') + k('空白／C', '升降') + k('拖曳', '轉頭') + k('Enter', phase === 'reveal' ? '回標題' : '看結果') : side === 'cat'
      ? (G.paint.on ? k('左鍵', '塗') + k('空白', '放開吸色') + k('右鍵拖曳', '筆刷大小') + k('中鍵拖曳', '轉鏡頭') + k('滾輪', '遠近') : k('WASD', '移動') + k(SG.ui2.t('doubleW'),SG.ui2.t('k_run')) + k('空白', '跳') + k('Ctrl', '壓低') + k('R', '姿勢') + k('F', '塗色') + k('右鍵', '鎖定視角') + k('1', '口哨') + k('2', '名牌') + k('3', '透視')) + (phase === 'prep' ? k('Enter', '好了') : '')
      : k('WASD', '移動') + k(SG.ui2.t('doubleW'),SG.ui2.t('k_run')) + k('滑鼠', '看') + k('左鍵', '開火') + k('右鍵', '第三人稱') + k('空白', '跳') + k('Ctrl', '蹲') + k('Esc', '選單');
  }
  function setRole(team) { // HUD layout for the side the player is on right now (changes mid-round in infection / double)
    var cat = team === 'cat', ph = G.state ? G.state.phase : 'prep'; ui.role = team;
    els.vote.textContent = G.lobby&&!G.net ? SG.ui2.t('instant')+' (Enter)' : ph === 'prep' && cat ? SG.ui2.t('readyHunt') : SG.ui2.t('skip') + ' (Enter)';
    show(els.poses,false); show(els.acts,false);show(els.hints,false); show(els.guide, cat && ph === 'prep'); show(els.sus, cat && ph === 'seek');
    clearLabels();
    show(els.cross,!cat&&ph!=='reveal');show(els.ammo,!cat&&ph==='seek');
    show(els.warm,!cat&&ph==='prep');
    if(ph==='reveal'&&G.state.battle?.half===1)els.vote.textContent='換邊 Enter';
    if(!cat&&ph==='prep')els.vote.textContent=G.net?'投票跳過 Y':'直接開找 Enter';
    if (!cat) { ui.spect=false; els.pp.classList.add('off'); paintUI(false); show(els.pw, false); balls(); }
    hints(team, ph); show(els.myScore, cat && ph === 'seek'); show(els.vig,cat); if (!cat) { els.vig.style.opacity = 0; els.vig.classList.remove('aim'); }
    var gm = G.state?.battle?'team':G.reverse ? 'reverse' : G.state ? G.state.mode : 'basic'; els.modecap.innerHTML = '<b>' + SG.ui2.t(gm) + '</b>' + SG.ui2.t(gm + 'D');
    var aids = !!G.settings.paintAids; els.tools.style.setProperty('grid-template-columns', 'repeat(' + (aids ? 8 : 7) + ',1fr)', 'important'); var pb = els.tools.querySelector('[data-tool=pattern]'); if (pb) show(pb, aids); if (!aids) G.paint.pattern = '';
  }
  function onMode(d) {
    // Position after the action bar so it can serve as our CSS anchor.
    els.hud.append(els.stamina);
    show(els.stamina, false);
    ui.staminaUntil = 0;
    show(els.mvp,false); show(els.answer, false); show(els.rank, false); show(els.chat, false);
    lastSec = -1; els.toast.classList.remove('on'); els.hud.classList.remove('revealing');
    show(els.title, d.mode === 'title'); show(els.hud, d.mode === 'play'); show(els.cap, false); ui.spect = false;
    els.pp.classList.add('off'); paintUI(false); show(els.result, false); els.tags.innerHTML = ''; show(els.board, false); show(els.heard, false); ui.heardT=0; els.vig.style.opacity = 0; els.myScore.lastChild.textContent = '0'; bubs.forEach(function (b) { b.el.remove(); }); bubs = [];
    els.mini.px=els.mini.pz=null;ui.syncAmmo=false;
    clearLabels();show(els.mini,false);show(els.battle,false);ui.tagEls=null;
    if(d.mode==='play'){
      els.menu.textContent='☰ '+SG.ui2.t('menu')+' (Esc)';
      ui.prepAt=G.state.phase==='prep'?G.simT:-Infinity;
      show(els.modecap,G.state.phase==='prep');
      ui.lastEnd=null;
      if(G.state.battle?.half===2)banner('換邊！第 2/2 局 · B 隊躲，A 隊找');
    }
    if (d.mode === 'play') { els.ph.textContent = PHASE[G.state.phase] || ''; show(els.vote,G.state.phase==='prep'||(!!G.lobby&&!G.net)); markPose('stand'); setGuide(0); teamIcons(); show(els.night, G.settings.night); setRole(d.side); }
  }
  function onPhase(d) {
    if (!G.state || G.mode !== 'play') return;
    var cat = ui.role === 'cat', dbl = G.state.mode === 'double';
    els.ph.textContent = dbl && d.phase === 'seek' ? '大家找大家' : PHASE[d.phase] || ''; teamIcons(); setRole(ui.role);
    show(els.rank,false);show(els.vote, d.phase === 'prep' || d.phase === 'reveal');
    if (d.phase === 'seek' && !G.reverse) toast(dbl ? '換你去找別人了！你的身體留在原地' : cat ? '鬼進屋了，別動！' : '開始找！' + (SG.RULES.dog.unlimited ? '彈藥不限' : ' 彈藥只有 ' + RULES.dog.startAmmo + ' 發'));
    if (d.phase === 'reveal') { show(els.heard, false); ui.heardT = 0; els.hud.classList.add('revealing'); els.toast.classList.remove('on'); show(els.poses, false); show(els.acts, false); show(els.pw, false); els.pp.classList.add('off'); paintUI(false); show(els.cross, false); show(els.ammo, false); show(els.sus, false); result(); }
  }
  function result() {
    var st = G.state, e = ui.lastEnd || { winner: st.winner, reason: st.reason }, dbl = st.mode === 'double';
    var why = { time: dbl ? '時間到，找到最多的人贏' : '時間到，還有躲藏者沒被找到', 'all-found': '所有躲藏者都被找到了', 'no-ammo': '彈藥用完了', 'double-all': '有人找到了全員' }[e.reason] || '';
    var mine = st.players.you, title, cls, won;
    if (dbl) { won = e.winner === 'you'; title = nameOf(e.winner) + ' 獲勝'; cls = won ? 'cats' : 'dogs'; }
    else { won = (mine.team === 'cat' && !mine.hunter) === (e.winner === 'cats'); if (st.mode === 'infection' && mine.hunter && G.side === 'cat') won = false; title = e.winner === 'cats' ? '貓咪獲勝' : '獵犬獲勝'; cls = e.winner; }
    var rows = st.order.filter(id=>G.ent(id)?.team==='cat').map(function (id) {
      var p = st.players[id]; if (dbl) return '<tr><td>' + nameOf(id)+'　👁 '+(p.overlooks||0)+'</td><td>找到 ' + p.found.length + ' 個</td><td class="n">眼皮底下 ' + p.score + ' 分</td></tr>';
      return '<tr><td>' + nameOf(id)+'　👁 '+(p.overlooks||0) + (st.lastCat === id && st.mode === 'infection' ? '（撐最久）' : '') + '</td><td>' + (p.out ? '✕ 被找到' : '○ 沒被找到') + '</td><td class="n">眼皮底下 ' + p.score + ' 分</td></tr>'; }).join('');
    if(G.net)rows=st.order.map(id=>{
      const p=st.players[id],c=G.ent(id);
      const result=dbl?'找到 '+p.found.length:c?.team==='dog'?'命中 '+p.hits:p.out?'被找到':'未被找到';
      return '<tr><td>'+nameOf(id)+(c?.team==='cat'?'　👁 '+(p.overlooks||0):'')+'</td><td>'+result+'</td><td>'+p.score+' 分</td><td><button class="btn" data-like="'+id+'">👍 '+(G.likes[id]||0)+'</button></td></tr>';
    }).join('');
    const b=st.battle;
    if(b){
      title=b.half===1?'半場結束 · 即將換邊':b.winner?b.winner+' 隊獲勝':'平手';
      why='A 隊 '+b.total.A+'　vs　'+b.total.B+' B 隊';
      cls=b.winner==='A'?'cats':'dogs';
      rows=st.order.slice().sort((a,c)=>b.points[c]-b.points[a]).map(id=>{
        const p=st.players[id];
        return '<tr><td>'+b.sides[id]+' · '+nameOf(id)+'</td><td>'+(p.team==='cat'?'👁 '+(p.overlooks||0)+(p.out?' 被找到':' 生還'):'抓獲 '+p.hits)+'</td><td>'+b.points[id]+' 分</td>'+(G.net?'<td><button class="btn" data-like="'+id+'">👍 '+(G.likes[id]||0)+'</button></td>':'')+'</tr>';
      }).join('');
    }
    els.result.innerHTML = '<h2 class="' + cls + '">' + title + '</h2><p>' + why + '・' + (b?(b.half===1?'下半場 B 隊躲':'全場 MVP '+nameOf(b.mvp)):dbl ? (won ? '你贏了' : '你沒贏') : (won ? '你這隊贏了' : '你這隊輸了')) + '</p><table>' + rows + '</table><div class="row"></div>';
    const ids=b?st.order.slice().sort((x,y)=>b.points[y]-b.points[x]):st.order.filter(id=>G.net||G.ent(id)?.team==='cat');
    els.result.querySelectorAll('tr').forEach((row,i)=>{
      const id=ids[i];
      if(G.ent(id)?.team!=='cat')return;
      const btn=h('button','btn watch','👁 看躲點',h('td','','',row));
      btn.dataset.watch=id;btn.onclick=()=>{G.focusRevealCat(id);btn.blur();};
    });
    els.result.querySelectorAll('[data-like]').forEach(b=>{b.disabled=b.dataset.like==='you';b.onclick=()=>SG.net.like(b.dataset.like);});
    var r = els.result.lastChild; h('button', 'btn ' + (G.side === 'cat' ? 'cat' : 'dog'), b?.half===1?'換邊開戰':G.net?'投票回大廳':'再來一局', r).onclick = function () { if(G.net||b?.half===1)G.skip();else G.start(G.side); }; h('button', 'btn', '回標題', r).onclick = function () { G.toTitle(); };
    show(els.result, true);
    els.tags.innerHTML = ''; ui.tagEls = [];
    els.result.classList.remove('mini'); if (!els.result.querySelector('.tabhint')) h('div', 'tabhint', '<span class="key">Tab</span> 收合', els.result);
    // name tags: name, 眼皮底下 score, 👍 count; for the hunters also how far away and, off screen, which way
    G.ents.forEach(function (en) { if (!en.c.root.visible) return; var pl = st.players[en.id] || st.players[en.pid] || {}, dogT = en.team === 'dog';
      var t = h('div', 'tag ' + (dogT ? 'dogt' : en.found ? 'found' : 'safe'), '<i class="arr">➤</i><b>' + (dogT ? '鬼 ' : en.found ? '✕ ' : '○ ') + en.name + '</b>' + (dogT ? '' : '<small><span class="sc">' + (pl.score || 0) + ' 分　👁 '+(pl.overlooks||0)+'</span><span class="lk">👍 ' + ((G.likes || {})[en.id] || 0) + '</span><span class="ds"></span></small>'), els.tags); ui.tagEls.push([en, t]); });
  }
  // Keep labels in the open part of the playfield. Off-screen cats still get
  // a direction marker for seekers. Give projected labels priority over arrows.
  function layoutAnswerTags() {
    var hunter = G.side === 'dog' || (G.me && G.me.team === 'dog');
    var right = els.result.getBoundingClientRect().left - 10, top = els.answer.getBoundingClientRect().bottom + 10;
    var bottom = G.vh - 12, used = [], tags = [];
    ui.tagEls.forEach(function (pair) {
      var en = pair[0], el = pair[1], q = G.project(en), track = hunter && en.team === 'cat';
      var edge = !q.vis || q.x < 56 || q.x > right - 56 || q.y < top + 54 || q.y > bottom;
      el.style.display = edge && !track ? 'none' : '';
      if (edge && !track) return;
      el.classList.toggle('edge', edge);
      if (track) {
        var ds = el.querySelector('.ds'), value = Math.round(q.dist) + ' m';
        if (ds.textContent !== value) ds.textContent = value;
      }
      var x = q.x, y = q.y - 28 - Math.min(56, G.vh * .16 / Math.max(1, q.dist));
      if (edge) {
        var dx = q.vx, dy = -q.vy;
        var k = Math.min((right / 2 - 72) / Math.max(.001, Math.abs(dx)), ((bottom - top) / 2 - 32) / Math.max(.001, Math.abs(dy)));
        x = right / 2 + dx * k; y = (top + bottom) / 2 + dy * k;
        el.firstChild.style.transform = 'rotate(' + Math.atan2(dy, dx) + 'rad)';
      }
      tags.push({el: el, edge: edge, x: x, y: y});
    });
    tags.sort(function (a, b) { return a.edge - b.edge; });
    tags.forEach(function (t) {
      var w = t.el.offsetWidth / 2, h = t.el.offsetHeight / 2;
      var x = Math.max(w + 12, Math.min(t.x, right - w)), y = Math.max(h + top, Math.min(t.y, bottom - h));
      for (var i = 0; i <= tags.length * 2; i++) {
        var cy = y + Math.ceil(i / 2) * (i % 2 ? -1 : 1) * (2 * h + 8);
        if (cy - h < top || cy + h > bottom) continue;
        if (used.some(function (r) { return Math.abs(x - r.x) < w + r.w + 6 && Math.abs(cy - r.y) < h + r.h + 6; })) continue;
        used.push({x: x, y: cy, w: w, h: h});
        t.el.style.left = x + 'px'; t.el.style.top = cy + 'px'; return;
      }
      t.el.style.display = 'none';
    });
  }
  var lastSec = -1;
  function clearLabels(){
    Object.values(ui.liveTags||{}).forEach(t=>t.remove());
    ui.liveTags={};
  }
  function liveLabels(phase){
    if(!G.tags||phase==='reveal'||!G.me||!G.state||G.state.mode==='double'){
      if(ui.liveTags)clearLabels();
      ui.liveTags=null;
      return;
    }
    const labels=ui.liveTags||(ui.liveTags={}), keep=new Set(),m=G.me,st=G.state;
    const hunter=m.team==='dog'||st.players[m.pid]?.hunter;
    const a=m.c.center(new THREE.Vector3()), cam=SG.camera.position;
    const edge=document.querySelector('.keycol')?.getBoundingClientRect().left||G.vw;
    for(const e of G.ents){
      if(e===m||e.fp||!e.c.root.visible||e.gone)continue;
      if(phase!=='lobby'){
        if(hunter?e.team!=='dog':phase!=='seek'||e.team!=='cat'||e.out||m.out)continue;
        const b=e.c.center(new THREE.Vector3());
        if(!hunter&&a.distanceTo(b)>12)continue;
        if([a,cam].some(o=>SG.room.segWalls(o.x,o.y,o.z,b.x,b.y,b.z,true)!==1))continue;
      }
      const q=G.project(e);
      if(!q.vis||q.y<36||q.y>G.vh||q.x<48||q.x>edge-65)continue;
      const t=labels[e.id]||(labels[e.id]=h('div','tag '+(e.team==='dog'?'dogt':'safe'),e.name,els.bubbles));
      t.style.left=q.x+'px';t.style.top=q.y+'px';
      if(t.getBoundingClientRect().right<edge-4)keep.add(e.id);
    }
    for(const id in labels)if(!keep.has(id)){labels[id].remove();delete labels[id];}
  }
  const heardDir=new THREE.Vector3();
  function updateHeard(){
    const f=SG.camera.getWorldDirection(heardDir),m=G.me,v=ui.heard;
    const x=v.x-m.x,z=v.z-m.z;
    // Both dots have the same horizontal scale, which cancels in atan2.
    const angle=Math.atan2(-x*f.z+z*f.x,x*f.x+z*f.z);
    els.heard.firstElementChild.style.transform='rotate('+angle+'rad)';
    const t=SG.ui2.t,dir=t('bearings')[(Math.round(angle*4/Math.PI)+8)%8];
    const text='🔊 '+t(v.forced?'forcedCall':'taunting')+' · '+dir+(v.y-m.y>1.35?' · '+t('above'):'');
    if(els.heard.lastChild.textContent!==text)els.heard.lastChild.textContent=text;
  }
  function updateStamina(phase) {
    const me = G.me, bar = els.stamina;
    if (ui.role !== 'cat' || me?.team !== 'cat' || me.out || G.state.players.you.hunter ||
        phase === 'reveal' || G.fly || G.cam.free || G.paint.on) {
      show(bar, false);
      ui.staminaUntil = 0;
      return;
    }
    if (me.stamina < 1) ui.staminaUntil = Infinity;
    else if (ui.staminaUntil === Infinity) ui.staminaUntil = G.simT + .8;
    const active = G.simT < ui.staminaUntil;
    bar.classList.toggle('on', active);
    if (!active) return;
    show(bar, true);
    bar.classList.toggle('exhausted', me.exhausted);
    const label = me.exhausted ? '⚡ 氣喘恢復中…' : '⚡ 衝刺體力';
    if (bar.firstChild.textContent !== label) bar.firstChild.textContent = label;
    els.staminaFill.style.transform = 'scaleX(' + me.stamina + ')';
  }
  function onFrame(d) {
    updateStamina(d.phase);
    const mini=els.mini, room=SG.room;
    if(d.phase==='seek'&&ui.role==='cat'){
      const me=G.state.players.you,fire=els.myScore.querySelector('strong');
      const left=Math.ceil((me.tauntBoostUntil||0)-G.state.seekElapsed);
      fire.hidden=left<=0;
      if(left>0)fire.textContent='🔥 挑釁雙倍 ×2 ('+left+'s)';
      if(+els.myScore.lastChild.textContent<me.score)els.myScore.lastChild.textContent=me.score;
    }
    const age=G.simT-ui.prepAt;
    show(els.modecap,d.phase==='prep'&&age<4);
    if(age<4)els.modecap.style.opacity=String(Math.min(1,(4-age)*3));
    show(mini,d.phase==='seek'&&!G.paint.on);
    if(d.phase==='seek'&&G.me){
      if(mini.map!==room.map||mini.version!==room.layoutVersion){
        mini.firstChild.src=G.mapImage(room.map);mini.lastChild.textContent=SG.ui2.t(room.map);
        mini.map=room.map;mini.version=room.layoutVersion;mini.px=mini.pz=null;
      }
      const dot=mini.children[1].style;
      const {x0,x1,z0,z1}=room.bounds;
      const x=100*(G.me.x-x0)/(x1-x0),z=100*(G.me.z-z0)/(z1-z0);
      if(mini.px==null||Math.abs(x-mini.px)>=.1)dot.left=(mini.px=x)+'%';
      if(mini.pz==null||Math.abs(z-mini.pz)>=.1)dot.top=(mini.pz=z)+'%';
    }
    const b=G.state?.battle;
    show(els.battle,!!b&&d.phase!=='reveal');
    if(b){
      const order=b.half===1?'A 隊躲 · B 隊找':'B 隊躲 · A 隊找';
      const text='<strong>A 隊　'+b.total.A+'　vs　'+b.total.B+'　B 隊</strong><br>第 '+b.half+'/2 局　'+order;
      if(els.battle.innerHTML!==text)els.battle.innerHTML=text;
    }
    var s = Math.max(0, Math.ceil(G.lobby?.t??d.left)); if (s !== lastSec) { lastSec = s; els.tm.textContent = Math.floor(s / 60) + ':' + ('0' + s % 60).slice(-2); els.tm.classList.toggle('warn', s <= 10 && d.phase !== 'reveal'); els.warm.firstChild.nextSibling.textContent=els.tm.textContent; }
    if (d.phase === 'reveal' && ui.tagEls) {
      var mvp=G.fly && G.fly.mvp;
      show(els.mvp,!!mvp&&!mvp.from);
      if(mvp) els.mvp.textContent='🏆 本局眼皮底下 MVP：'+mvp.name;
      els.tags.style.visibility=G.tags?'':'hidden';
      if(G.tags) layoutAnswerTags();
    } else els.tags.style.visibility='';
    if (ui.role === 'cat') {
      const cd=G.decoyCd>0?Math.ceil(G.decoyCd)+'s':'';
      if(els.bDecoy.lastChild.textContent!==cd)els.bDecoy.lastChild.textContent=cd;
    }
    if(G.paint.on){
      const Pnt=G.paint,cm=Math.round(Pnt.size*100)+' cm';
      show(els.brush,!G.keys[' ']&&Pnt.tool!=='pick');
      for(const node of [els.brush,els.ring]){
        node.style.left=G.mouse.x+'px';node.style.top=G.mouse.y+'px';
      }
      els.brush.style.color=els.chip.style.background=css(Pnt.rgb);
      els.dock.querySelector('small').textContent=cm;
      els.ring.classList.toggle('sizing',!!G.sizing);
      if(G.sizing){
        els.ring.style.width=els.ring.style.height=Pnt.diameter+'px';
        els.ring.firstChild.textContent=cm;
      }
      if(+P.opacity.value!==Math.round(Pnt.opacity*100)){
        P.opacity.value=Math.round(Pnt.opacity*100);
        P.opacity.title='A · 不透明度 '+P.opacity.value+'%';
      }
    }
    if(ui.role==='dog'){
      const p=G.state.players.you, now=G.net?G.state.seekElapsed:G.simT;
      const heat=d.phase==='seek' ? (p.overheatUntil||0)-now : 0;
      els.cross.classList.toggle('cd',d.phase==='seek'&&now-p.lastShot<RULES.dog.shotIntervalSec);
      els.cross.classList.toggle('hot',heat>0);
      if(heat>0)els.cross.dataset.heat='過熱冷卻 '+(Math.ceil(heat*10)/10).toFixed(1)+' s';
    }
    bubs = bubs.filter(function (b) { b.t -= d.dt; if (b.t <= 0 || !b.en.c.root.visible) { b.el.remove(); return false; } if(G.state.phase!=='reveal'&&G.state.phase!=='lobby'&&b.en!==G.me){b.el.remove();return false;} var q = G.project(b.en); b.el.style.left = q.x + 'px'; b.el.style.top = (q.y - 26) + 'px'; b.el.style.display = q.vis ? '' : 'none'; return true; });
    liveLabels(d.phase);
    if (ui.heardT > 0) { ui.heardT -= d.dt; if (ui.heardT <= 0) show(els.heard, false); else updateHeard(); }
  }
  function lineup(d) {
    var names = { stand: '站立（跑步中）', crouch: '壓低' }; SG.POSE_LIST.forEach(function (p) { names[p[0]] = p[1]; });
    var list = d.kind === 'cat' ? SG.CATS : d.kind === 'dog' ? SG.DOGS : null, s = '', keys = list ? Object.keys(list) : d.kind === 'pose3' ? [[0, names[d.pose] + '・正面'], [0, '側面'], [0, '背面']] : SG.POSE_LIST.slice(d.row * 3, d.row * 3 + 3);
    keys.forEach(function (k) { s += '<div style="position:absolute;transform:translateX(-50%)">' + (list ? '<b>' + list[k].name + '</b><small>' + list[k].tag + '</small>' : '<b>' + k[1] + '</b>') + '</div>'; });
    els.cap.innerHTML = s; show(els.cap, true); show(els.title, false);
    function posn() { SG.camera.updateMatrixWorld(true); [].forEach.call(els.cap.children, function (c, i) { var e = G.ents[i]; if (e) c.style.left = G.project(e).x + 'px'; }); }
    setTimeout(posn, 300); setTimeout(posn, 1500);
  }

  /* ---------- paint panel ---------- */
  var P={},recent=[],PRESET=[
    0xffffff,0xffd54e,0xff943d,0xff5440,0xff4190,0xc25aff,0x605cff,0x3089ff,0x24dcdf,0x39d77e,
    0xcfd8e6,0xffef9b,0xffbe85,0xff8783,0xffacd9,0xe0afff,0xb0afff,0x8ccaff,0x7cfff0,0xb9e769,
    0x141628,0x85523b,0xbf5b29,0xb72137,0x981766,0x62278f,0x323287,0x174d99,0x007b91,0x147b52
  ].map(v=>[v>>16,v>>8&255,v&255]);
  function paintUI(on,folded=false){
    els.hud.classList.toggle('painting',on);
    els.pp.classList.toggle('off',!on||folded);
    show(els.dock,on);
    els.dock.firstChild.setAttribute('aria-expanded',String(on&&!folded));
    if(!on){show(els.brush,false);els.ring.classList.remove('sizing');}
  }
  function buildPaint() {
    const dock=els.dock=h('div','paint-dock hide',
      '<button data-act="fold-paint" title="Tab · 調色盤">🎨</button><button title="目前筆刷">🖌️<i></i><small></small></button>',root);
    els.chip=dock.querySelector('i');
    dock.firstChild.onclick=dock.lastChild.onclick=e=>{bus.emit('foldPaint');e.currentTarget.blur();};
    var pp = els.pp = h('div', 'pp panel off', '', root);
    els.sugTitle=h('strong','sug-title','',pp);
    els.sug=h('div','sug','',pp);
    for(let i=0;i<6;i++){
      const chip=h('button','hit','<i></i><span></span>',els.sug);
      chip.onclick=()=>{
        if(!chip.rgb)return;
        P.setRGB(chip.rgb);addRecent(chip.rgb);chip.blur();
      };
    }
    var wr = h('div', 'wheelrow', '', pp), wh = h('div', 'wheel hit', '<canvas width="132" height="132"></canvas><div class="dot"></div>', wr), cv = wh.firstChild, cx = cv.getContext('2d'), dot = wh.lastChild;
    var vb = h('div', 'vbar hit', '<div class="dot"></div>', wr), vdot = vb.firstChild, pv = h('div', 'prev', '<div class="sw"><button title="切回上一色"></button></div><input maxlength="7" spellcheck="false">', wr), sw = pv.firstChild, hexIn = pv.lastChild;
    const alpha=P.opacity=h('input','abar','',wr);
    alpha.type='range';alpha.min=10;alpha.max=100;alpha.value=G.paint.opacity*100;
    alpha.dataset.s='opacity';alpha.setAttribute('aria-label','不透明度');
    alpha.oninput=()=>{G.paint.opacity=+alpha.value/100;alpha.title='A · 不透明度 '+alpha.value+'%';};
    alpha.onpointerup=alpha.onchange=()=>alpha.blur();
    vb.title='V · 明度';wr.insertBefore(alpha,pv);
    for(const [el,label] of [[vb,'V'],[alpha,'A']]){
      const bar=h('div','vertical-channel','<b>'+label+'</b>',null);
      wr.insertBefore(bar,el);bar.appendChild(el);
    }
    let previous=[255,255,255];
    sw.firstChild.onclick=()=>P.setRGB(previous);
    function remember(){previous=P.getRGB();G.paint.rgb2=previous;}
    var hsv=rgb2hsv(...G.paint.rgb);
    function drawWheel() {
      var img = cx.createImageData(132, 132), d = img.data, v = Math.max(0.25, hsv[2]);
      for (var y = 0; y < 132; y++) for (var x = 0; x < 132; x++) { var dx = x - 65.5, dy = y - 65.5, r = Math.hypot(dx, dy) / 66; if (r > 1) continue; var a = Math.atan2(dy, dx) * 180 / Math.PI; if (a < 0) a += 360; var c = hsv2rgb(a, r, v), o = (y * 132 + x) * 4; d[o] = c[0]; d[o + 1] = c[1]; d[o + 2] = c[2]; d[o + 3] = 255; }
      cx.putImageData(img, 0, 0);
    }
    var lastV = -1;
    function sync(from) {
      var rgb = hsv2rgb(hsv[0], hsv[1], hsv[2]);
      if (Math.abs(lastV - hsv[2]) > 0.02) { lastV = hsv[2]; drawWheel(); }
      var a = hsv[0] * Math.PI / 180; dot.style.left = (66 + Math.cos(a) * hsv[1] * 66) + 'px'; dot.style.top = (66 + Math.sin(a) * hsv[1] * 66) + 'px'; dot.style.background = css(rgb);
      vb.style.background = 'linear-gradient(180deg,' + css(hsv2rgb(hsv[0], hsv[1], 1)) + ',#000)'; vdot.style.top = ((1 - hsv[2]) * 100) + '%'; vdot.style.background = css(rgb);
      sw.firstChild.style.background=css(previous);sw.style.background=css(rgb);
      alpha.style.setProperty('--pigment',css(rgb));alpha.title='A · 不透明度 '+alpha.value+'%'; if (from !== 'hex') hexIn.value = hex(rgb).toUpperCase();
      [...rgb,hsv[0],hsv[1]*100,hsv[2]*100].forEach((v,i)=>P.s[i].set(v));
      tint(rgb);
      G.setColor(rgb);
    }
    function tint(rgb) {
      var g = function (a, b) { return 'linear-gradient(90deg,' + css(a) + ',' + css(b) + ')'; };
      { P.s[0].track.style.background = g([0, rgb[1], rgb[2]], [255, rgb[1], rgb[2]]); P.s[1].track.style.background = g([rgb[0], 0, rgb[2]], [rgb[0], 255, rgb[2]]); P.s[2].track.style.background = g([rgb[0], rgb[1], 0], [rgb[0], rgb[1], 255]); }
      { P.s[3].track.style.background = 'linear-gradient(90deg,#f00,#ff0,#0f0,#0ff,#00f,#f0f,#f00)'; P.s[4].track.style.background = g(hsv2rgb(hsv[0], 0, hsv[2]), hsv2rgb(hsv[0], 1, hsv[2])); P.s[5].track.style.background = g([0, 0, 0], hsv2rgb(hsv[0], hsv[1], 1)); }
    }
    P.setRGB=function(rgb){
      remember();
      const next=rgb2hsv(...rgb);
      if(!next[1])next[0]=hsv[0];
      hsv=next;sync();
    };
    for(const node of [wh,vb])node.addEventListener('pointerdown',remember);
    hexIn.onfocus=remember;
    P.getRGB = function () { return hsv2rgb(hsv[0], hsv[1], hsv[2]); };
    function wheelEv(e) { var r = cv.getBoundingClientRect(), dx = e.clientX - r.left - 66, dy = e.clientY - r.top - 66, a = Math.atan2(dy, dx) * 180 / Math.PI; hsv[0] = a < 0 ? a + 360 : a; hsv[1] = Math.min(1, Math.hypot(dx, dy) / 66); sync(); }
    wh.addEventListener('pointerdown', function (e) { wh.setPointerCapture(e.pointerId); wheelEv(e); wh.onpointermove = wheelEv; e.preventDefault(); }); wh.addEventListener('pointerup', function () { wh.onpointermove = null; addRecent(P.getRGB()); });
    function vEv(e) { var r = vb.getBoundingClientRect(); hsv[2] = 1 - Math.max(0, Math.min(1, (e.clientY - r.top) / r.height)); sync(); }
    vb.addEventListener('pointerdown', function (e) { vb.setPointerCapture(e.pointerId); vEv(e); vb.onpointermove = vEv; e.preventDefault(); }); vb.addEventListener('pointerup', function () { vb.onpointermove = null; addRecent(P.getRGB()); });
    hexIn.addEventListener('input', function () { var m = /^#?([0-9a-f]{6})$/i.exec(hexIn.value.trim()); if (m) { var n = parseInt(m[1], 16); var rgb = [(n >> 16) & 255, (n >> 8) & 255, n & 255]; hsv = rgb2hsv(rgb[0], rgb[1], rgb[2]); sync('hex'); addRecent(rgb); } });
    hexIn.addEventListener('keydown', function (e) { e.stopPropagation(); if (e.key === 'Enter'||e.key==='Escape') hexIn.blur(); });
    const channels=h('div','channels','',pp);
    P.s=[];
    for(const group of ['RGB','HSV']){
      const col=h('div','','',channels);
      [...group].forEach((name,i)=>{
        const rgb=group==='RGB';
        const bar=slider(col,name,{min:0,max:rgb?255:i?100:360,value:0,on:v=>{
          if(rgb){
            const c=P.getRGB();c[i]=Math.round(v);
            const next=rgb2hsv(...c);if(!next[1])next[0]=hsv[0];hsv=next;
          }else hsv[i]=i?v/100:v;
          sync();
        }});
        bar.track.addEventListener('pointerdown',remember,true);
        P.s.push(bar);
      });
    }
    els.sws = h('div', 'swatches', '', pp); drawSwatches();
    var mb=h('div','materials','',pp);
    P.metal = slider(mb, '金屬度', { wide: true, min: 0, max: 1, value: 0, fmt: function (v) { return v.toFixed(2); }, on: function (v) { G.paint.metal = v; } });
    P.rough = slider(mb, '粗糙度', { wide: true, min: 0, max: 1, value: G.paint.rough, fmt: function (v) { return v.toFixed(2); }, on: function (v) { G.paint.rough = v; } });
    P.size = slider(mb, '筆刷', { wide: true, min: RULES.paint.brushMinCm, max: RULES.paint.brushMaxCm, value: RULES.paint.brushDefaultCm, fmt: function (v) { return Math.round(v) + ' cm'; }, on: function (v) { G.paint.size = v / 100; } });
    P.metal.track.style.background = 'linear-gradient(90deg,#cad7e9,#8a8f96 60%,#f4f6f8)'; P.rough.track.style.background = 'linear-gradient(90deg,#fff,#cad7e9 30%,#6382a1)'; P.size.track.style.background = 'linear-gradient(90deg,#39506b,#82c7ff)';
    P.metal.row.dataset.s = 'metal'; P.rough.row.dataset.s = 'rough'; P.size.row.dataset.s = 'size';
    var tl = els.tools = h('div', 'tools', '', pp);
    var PATS = [['', '花紋'], ['stripe', '條紋'], ['check', '格子'], ['wood', '木紋'], ['dots', '圓點']];
    [['brush', '筆', IC.brush], ['pattern', '花紋', IC.pat], ['pick', '吸色', IC.drop], ['fill', '填滿', IC.fill], ['hard', '硬邊', IC.soft], ['glow', '夜光', '<svg width="18" height="18" viewBox="0 0 24 24"><path fill="currentColor" d="M12 1L15 9 23 12 15 15 12 23 9 15 1 12 9 9Z"/></svg>'], ['mirror','對稱 M','<svg class="ic" viewBox="0 0 24 24"><path d="M11 1h2v22h-2zM9 4v16H1zM15 4v16h8z"/></svg>'], ['undo', '復原', IC.undo]].forEach(function (t) {
      var b = h('button', '', t[2] + t[1], tl); b.dataset.tool = t[0];
      b.onclick = function () { if(t[0]==='pick')toast('點選場景吸取材質本色，或按住 Space 預覽'); if (['pick','brush','pattern'].includes(t[0])) G.paint.stamp = null; if (t[0] === 'mirror') G.toggleMirror(); else if (t[0] === 'glow') G.paint.luminous = !G.paint.luminous; else if (t[0] === 'pattern') { var ix = 0; PATS.forEach(function (q, k) { if (q[0] === (G.paint.pattern || '')) ix = k; }); var nx = PATS[(ix + 1) % PATS.length]; G.paint.pattern = nx[0]; b.lastChild.textContent = nx[1]; b.dataset.pat = nx[0]; G.paint.tool = 'brush'; } else if (t[0] === 'fill') G.fillAll(); else if (t[0] === 'undo') G.undo(); else if (t[0] === 'hard') { G.paint.hard = !G.paint.hard; b.lastChild.textContent = G.paint.hard ? '硬邊' : '軟邊'; } else {G.paint.tool=t[0];if(t[0]==='brush')G.paint.pattern='';} markTool(); b.blur(); };
    });
    var row = els.stamps = h('div','stamps','<b></b>',pp);
    ['eyes','shock','catmouth','shades','blush','question'].forEach(function (id) {
      var b = h('button','', '',row);
      b.dataset.stamp = id; b.appendChild(SG.stampIcon(id));
      b.onclick = function () {
        var p = G.paint;
        p.stamp = p.stamp === id ? null : id;
        p.tool = 'brush'; p.pattern = '';
        var pat = tl.querySelector('[data-tool=pattern]');
        pat.dataset.pat = ''; pat.lastChild.textContent = PATS[0][1];
        markTool(); b.blur();
      };
    });
    els.wl = h('div', 'wl', '<b>白色剩餘</b><i><u></u></i><span>100%</span><em><span class="key">H</span> 按住顯示還沒塗到的地方</em>', pp);
    markTool(); sync();
  }
  function markTool() {
    P.opacity.setAttribute('aria-label',SG.ui2.t('opacity'));
    if(!G.paint.pattern)els.tools.querySelector('[data-tool=pattern]').lastChild.textContent='花紋';
    els.stamps.firstChild.textContent = SG.ui2.t('stamps');
    els.stamps.querySelectorAll('button').forEach(function (b) {
      b.title = SG.ui2.t(b.dataset.stamp); b.setAttribute('aria-label', b.title);
      b.setAttribute('aria-pressed', String(b.dataset.stamp === G.paint.stamp));
    });
    [].forEach.call(els.tools.children, function (b) { var t = b.dataset.tool; if(t==='mirror') { b.lastChild.textContent=SG.ui2.t('mirror'); b.setAttribute('aria-pressed',String(G.paint.mirror)); b.classList.toggle('on',G.paint.mirror); return; } if (t === 'glow') b.setAttribute('aria-pressed', String(G.paint.luminous)); b.classList.toggle('on', (t === 'glow' && G.paint.luminous) || (t === G.paint.tool && !G.paint.stamp) || (t === 'hard' && G.paint.hard) || (t === 'pattern' && !!G.paint.pattern)); }); }
  function drawSwatches() {
    els.sws.innerHTML = '';
    PRESET.forEach(function (c) { sw1(c); }); for (var i = 0; i < 20; i++) sw1(recent[i], i === 0 && recent.pop1);
    recent.pop1 = false;
    function sw1(c, pop) { var e = h('i', c ? 'hit' + (pop ? ' pop' : '') : 'empty', '', els.sws); if (c) { e.style.background = css(c); e.dataset.rgb = c.join(','); e.onclick = function () { P.setRGB(c); }; } }
  }
  function addRecent(c) { if (recent[0] && recent[0].join() === c.join()) return; recent = [c].concat(recent.filter(function (r) { return r.join() !== c.join(); })).slice(0, 20); recent.pop1 = true; drawSwatches(); }
  let lastSuggestion,lastYaw,lastTime;
  function refreshSug(){
    if(!G.paint.on||!G.me)return;
    lastSuggestion=G.me.c.center(new THREE.Vector3());
    lastYaw=G.me.yaw;lastTime=G.simT;
    const labels=({en:['Floor','Back','Left','Right','Front','Nearby colours'],
      ja:['足元','後ろ','左','右','前','周囲のおすすめ色']})[G.opts.lang]||
      ['腳下','背後','左邊','右邊','前方','附近顏色推薦'];
    els.sugTitle.textContent=labels[5];
    const colors=G.suggest();
    Array.from(els.sug.children).forEach((chip,i)=>{
      const rgb=chip.rgb=colors[i];show(chip,!!rgb);
      if(!rgb)return;
      chip.firstChild.style.background=css(rgb);
      chip.lastChild.textContent=labels[G.suggestionLabels[i]];
      chip.title=hex(rgb).toUpperCase();
    });
  }
  function updateSuggestions(){
    if(G.paint.on&&G.me&&(!lastSuggestion||G.simT-lastTime>.18&&
      (lastSuggestion.distanceToSquared(G.me.c.center())>.01||Math.abs(lastYaw-G.me.yaw)>.12)))refreshSug();
  }
  ui.P = P; ui.refreshSug = refreshSug;

  /* ---------- modals ---------- */
  function buildModals() {
    var m = els.modal = h('div', 'modal hide', '<div class="panel"></div>', root);
    m.addEventListener('mousedown', function (e) { if (e.target === m) show(m, false); });
  }
  function openModal(kind) {
    var p = els.modal.firstChild, K = function (k) { return '<span class="key">' + k + '</span>'; };
    if (kind === 'help') p.innerHTML = '<h3>'+SG.ui2.t('controls')+'</h3><p>'+K(SG.ui2.t('doubleW'))+' '+SG.ui2.t('runHint')+'</p><p>'+K('H')+' '+SG.ui2.t('spawn')+' · '+K('Q')+' '+SG.ui2.t('cloneRule')+'</p><h5 class="c">' + IC.cat + ' 貓咪（躲藏者）</h5><table>' +
      '<tr><td>' + K('W') + K('A') + K('S') + K('D') + '</td><td>移動（以鏡頭方向為準）</td></tr><tr><td>' + K('空白') + '</td><td>跳。朝牆跳會貼在牆上，' + K('空白') + ' 跳開、'+K('WASD')+' 爬牆、' + K('Shift') + ' 放開</td></tr>' +
      '<tr><td>' + K('R') + '</td><td>按住開姿勢輪，放開選定</td></tr><tr><td>' + K('C') + '</td><td>按住壓低（慢慢走，不算逃跑）</td></tr><tr><td>' + K('F') + '</td><td>開關塗色；左鍵在身上塗，' + K('空白') + ' 放開吸取準星中心原色，右鍵拖曳調筆刷，中鍵或 Alt + 左鍵轉視角，Alt + 右鍵或滾輪縮放</td></tr>' +
      '<tr><td>' + K('Ctrl') + '+' + K('Z') + '</td><td>復原</td></tr><tr><td>' + K('1') + ' ' + K('Q') + ' ' + K('X') + '</td><td>口哨叫／放分身／收回分身</td></tr><tr><td>右鍵</td><td>鎖定／解鎖身體朝向</td></tr></table>' +
      '<h5 class="d">' + IC.dog + ' 獵犬（鬼）</h5><table><tr><td>' + K('W') + K('A') + K('S') + K('D') + '</td><td>移動</td></tr><tr><td>滑鼠／← →</td><td>看四周</td></tr><tr><td>左鍵</td><td>漆彈槍開火：限彈時打空或打分身少一發，打中本體多一發，每 ' + RULES.dog.shotIntervalSec + ' 秒一發</td></tr><tr><td>右鍵</td><td>第一／第三人稱</td></tr><tr><td>' + K('空白') + ' ' + K('Ctrl') + '</td><td>跳／蹲</td></tr></table><div class="row"></div>';
    else {
      p.innerHTML = '<h3>房主設定</h3><div class="set"></div><div class="row"></div>';
      var b = p.querySelector('.set'), S = G.settings, R0 = window.SG_RULES;
      function sl(label, key, min, max, fmt, on) { var x = slider(b, label, { wide: true, min: min, max: max, value: S[key], fmt: fmt || function (v) { return Math.round(v) + ' 秒'; }, on: function (v) { S[key] = Math.round(v); if (on) on(v); } }); x.row.dataset.s = key; return x; }
      function tg(label, key, on) { var r = h('div', 'tgrow', '<span>' + label + '</span><div class="tg hit' + (S[key] ? ' on' : '') + '"><i></i></div>', b), t = r.lastChild; t.dataset.t = key; t.onclick = function () { S[key] = !S[key]; t.classList.toggle('on', S[key]); if (on) on(S[key]); if (SG.audio) SG.audio.play('click'); }; return r; }
      h('h5', '', '回合', b);
      sl('準備時間', 'prep', 30, 300); sl('搜索時間', 'seek', 60, 600); sl('揭曉時間', 'reveal', 10, 60);
      sl('鬼的數量', 'dogs', 0, 3, function (v) { return Math.round(v) ? Math.round(v) + ' 隻' : '自動'; }); sl('彈藥數', 'ammo', 1, 30, function (v) { return Math.round(v) + ' 發'; });
      tg('彈藥不限量', 'unlimited'); tg('強制口哨叫', 'forcedMeow'); sl('口哨叫間隔', 'meowEvery', R0.cat.forcedMeowMinSec, 120);
      tg('鬼看得到「眼皮底下」排行', 'board');
      h('h5', '', '自訂規則（我們自己加的，預設全關）', b);
      tg('夜晚模式（關燈，鬼有手電筒）', 'night'); tg('犬種有不同的視角高度', 'breedEyes'); tg('塗色輔助：花紋筆', 'paintAids'); tg('撞倒東西的聲音會引來鬼', 'knockNoise');
      h('div', 'note', '聞一聞、嘲諷加分、換位加分：還沒做。', b);
      h('h5', '', '畫面與聲音', b);
      slider(b, '音量', { wide: true, min: 0, max: 100, value: SG.audio ? SG.audio.volume * 100 : 70, on: function (v) { if (SG.audio) SG.audio.setVolume(v / 100); } });
      slider(b, '泛光', { wide: true, min: 0, max: 100, value: SG.post.final.uBloom.value * 100, on: function (v) { SG.post.final.uBloom.value = v / 100; } });
      slider(b, '陰影感', { wide: true, min: 0, max: 100, value: SG.post.final.uAO.value * 100, on: function (v) { SG.post.final.uAO.value = v / 100; } });
    }
    h('button', 'btn cat', '知道了', p.lastChild).onclick = function () { show(els.modal, false); };
    show(els.modal, true);
  }
  ui.openModal = openModal; ui.els = els; ui.h = h; ui.show = show; ui.toast = toast; ui.slider = slider; ui.IC = IC;
})();
