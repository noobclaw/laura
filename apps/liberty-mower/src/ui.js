// ================= 介面與流程（照原版：三選一、16 格寶箱、復活一次、結算）＋ anime.js 動效 =================
import { animate, stagger, createTimeline } from 'animejs';
import { renderFrame, updVisual, initPhysics, resize as doResize, resetVisual, requestShot, updateView, onHitFx, warm } from './render.js';
window.HITFX = onHitFx;
const KEYS = new Set();
addEventListener('keydown', e => { KEYS.add(e.code); if (e.code === 'Escape' || e.code === 'KeyP') { G.state === 'play' ? pauseGame() : G.state === 'pause' && resumeGame(); } });
addEventListener('keyup', e => KEYS.delete(e.code));
addEventListener('blur', () => { KEYS.clear(); if (G.state === 'play') pauseGame(); });
document.addEventListener('visibilitychange', () => { if (document.hidden && G.state === 'play') pauseGame(); });
const STICK = { on: false, id: -1, ox: 0, oy: 0, x: 0, y: 0 }, stickEl = $('#stick'), knob = stickEl.querySelector('i');
const glc = $('#gl');
glc.addEventListener('pointerdown', e => { if (G.state !== 'play') return; STICK.on = true; STICK.id = e.pointerId; STICK.ox = e.clientX; STICK.oy = e.clientY; STICK.x = STICK.y = 0; stickEl.style.display = 'block'; stickEl.style.left = e.clientX + 'px'; stickEl.style.top = e.clientY + 'px'; knob.style.transform = ''; try { glc.setPointerCapture(e.pointerId); } catch (_) { } AU.init(); });
glc.addEventListener('pointermove', e => { if (!STICK.on || e.pointerId !== STICK.id) return; let dx = e.clientX - STICK.ox, dy = e.clientY - STICK.oy; const l = Math.hypot(dx, dy), m = 50; if (l > m) { dx *= m / l; dy *= m / l; } STICK.x = dx / m; STICK.y = -dy / m; knob.style.transform = `translate(${dx}px,${dy}px)`; });
const endStick = e => { if (e.pointerId !== STICK.id) return; STICK.on = false; STICK.x = STICK.y = 0; stickEl.style.display = 'none'; };
glc.addEventListener('pointerup', endStick); glc.addEventListener('pointercancel', endStick);
function readInput() {
  let ix = 0, iy = 0;
  if (KEYS.has('KeyA') || KEYS.has('ArrowLeft')) ix -= 1; if (KEYS.has('KeyD') || KEYS.has('ArrowRight')) ix += 1;
  if (KEYS.has('KeyW') || KEYS.has('ArrowUp')) iy += 1; if (KEYS.has('KeyS') || KEYS.has('ArrowDown')) iy -= 1;
  if (STICK.on && Math.hypot(STICK.x, STICK.y) > .15) { ix = STICK.x; iy = STICK.y; }
  INPUT.x = ix; INPUT.y = iy;
}
function show(id, on) { $(id).classList.toggle('hidden', !on); }
function mmss(t) { t = Math.max(0, Math.floor(t)); return String(Math.floor(t / 60)).padStart(2, '0') + ':' + String(t % 60).padStart(2, '0'); }
function stars(n, max) { let s = '<div class="stars">'; for (let i = 0; i < (max || 5); i++) s += `<i class="${i < n ? 'on' : ''}"></i>`; return s + '</div>'; }
// ---------- title ----------
function refreshTitle() {
  const s = STORE.stats || {};
  $('#bestT').textContent = (s.bestT ? `最佳：撐過 ${mmss(s.bestT)} · LV ${s.bestLv}` : '') + ` · 金幣 ${STORE.coins || 0} · 星星徽章 ${STORE.stars || 0}`;
  $('#optSnd').textContent = '聲音：' + (AU.on ? '開' : '關'); $('#optFx').textContent = '特效：' + (STORE.fx === 'lite' ? '精簡' : '全開');
}
$('#optSnd').onclick = () => { AU.on = !AU.on; refreshTitle(); };
$('#optFx').onclick = () => { STORE.fx = STORE.fx === 'lite' ? 'full' : 'lite'; saveStore(); doResize(); refreshTitle(); };
$('#btnStart').onclick = () => startRun();
$('#btnAgain').onclick = () => startRun();
$('#btnMenu').onclick = () => toTitle();
function toTitle() { G.state = 'title'; ['#hud', '#result', '#pause', '#levelup', '#boxov', '#reviveov'].forEach(s => show(s, false)); show('#title', true); refreshTitle(); AU.music(false); }
function startRun() {
  AU.init(); AU.music(true);
  ['#title', '#result', '#pause', '#levelup', '#boxov', '#reviveov'].forEach(s => show(s, false)); show('#hud', true);
  resetVisual();
  hudLv = 0; hudCoin = -1; newRun(); G.state = 'play'; G.won = false; G.cam = [P.x, P.y]; updateView(); slotsDirty = true;
  if (G.potInit !== false) for (let e = 0; e < OG.Pot_initCount; e++) putPotOnScreen();
  // GamingUI.onStartGame：開局 14 個掉落圍成一圈（13 顆經驗 + 1 個二級寶箱）
  const t = [1, 1, 1, 1, 1, 1, DT.Box2, 1, 1, 1, 1, 1, 1, 1], o = t.length;
  for (let n = 0; n < o; n++) { const i = r100(400, 500), a = n * (360 / o) * r100(80, 120) * .01 * Math.PI / 180; dropItem(P.x + i * Math.cos(a), P.y + i * Math.sin(a), t[n]); }
}
function pauseGame() { if (G.state !== 'play') return; G.state = 'pause'; show('#pause', true); renderSlots($('#pslots')); AU.music(false); }
function resumeGame() { if (G.state !== 'pause') return; G.state = 'play'; show('#pause', false); AU.music(true); }
$('#pauseBtn').onclick = pauseGame; $('#btnResume').onclick = resumeGame;
$('#btnQuit').onclick = () => { show('#pause', false); G.won = false; G.state = 'result'; showResult(); };
// ---------- HUD ----------
let slotsDirty = true;
function renderSlots(el) {
  let h = ''; for (const id of P.weps) h += `<div class="slot w">${ICON[OSK[id].ic]}<b>${skillLv(id)}</b></div>`;
  for (const id of P.pas) h += `<div class="slot">${ICON[OSK[id].ic]}<b>${skillLv(id)}</b></div>`; el.innerHTML = h;
}
let lastHud = '', hudLv = 0, hudCoin = -1;
function hud() {
  if (!P) return;
  const k = `${Math.floor(G.t)}|${P.coins}|${P.pellets}|${P.lv}|${Math.round(P.exp / P.need * 200)}`;
  if (k !== lastHud) {
    lastHud = k; $('#timer').textContent = mmss(G.t);
    $('#cStar').innerHTML = ICON.star + P.pellets; $('#cCoin').innerHTML = ICON.coin + P.coins;
    if (hudLv !== P.lv) { if (hudLv) animate('#lvl', { scale: [{ to: 1.6, duration: 140 }, { to: 1, duration: 520, ease: 'outElastic(1,.4)' }] }); hudLv = P.lv; }
    if (hudCoin !== P.coins) { if (hudCoin >= 0) animate('#cCoin', { scale: [{ to: 1.25, duration: 80 }, { to: 1, duration: 300, ease: 'outBack(2)' }] }); hudCoin = P.coins; }
    $('#lvl').textContent = 'LV ' + P.lv; $('#xpFill').style.transform = `scaleX(${clamp(P.exp / P.need, 0, 1)})`;
  }
  if (slotsDirty) { slotsDirty = false; renderSlots($('#slots')); }
}
// ---------- level-up（1 武器 + 2 技能，洗牌） ----------
function cardFor(id) {
  if (id >= 100) { const S = OSK[id], h = skillLv(id); return { t: id < 200 ? 't1' : 't2', ic: ICON[S.ic], n: S.n, d: S.d[h >= 5 ? 4 : h], st: h + 1, nw: h === 0 }; }
  if (id === DT.Chicken) return { t: 't3', ic: ICON.turkey, n: '烤火雞', d: '恢復50%生命值', st: 0 };
  if (id === DT.Coin3) return { t: 't3', ic: ICON.coin, n: '金幣', d: '獲得隨機數量的金幣', st: 0 };
  return { t: 't3', ic: ICON.star, n: '星星徽章', d: '獲得1個星星徽章', st: 0 };
}
function openLevelUp() {
  const box = $('#cards'); box.innerHTML = ''; $('#lvsub').textContent = `LV ${P.lv} → ${P.lv + 1} · 三選一`;
  for (const id of G.choices) {
    const c = cardFor(id), b = document.createElement('button'); b.className = 'card ' + c.t;
    b.innerHTML = `${c.nw ? '<span class="new">NEW</span>' : ''}<div class="ic">${c.ic}</div><h3>${c.n}</h3><p>${c.d}</p>${c.st ? stars(c.st) : ''}`;
    b.onclick = () => { if (G.state !== 'level') return; AU.S.click(); selectSkill(id); slotsDirty = true; show('#levelup', false); levelUpEnd(); };
    box.appendChild(b);
  }
  show('#levelup', true);
  animate('#levelup .lvtitle', { scale: { from: 2.4, to: 1 }, opacity: { from: 0, to: 1 }, duration: 520, ease: 'outBack(2)' });
  animate('#cards .card', { y: { from: 90, to: 0 }, opacity: { from: 0, to: 1 }, scale: { from: .7, to: 1 }, rotate: { from: () => rnd(-8, 8), to: 0 }, delay: stagger(90, { start: 160 }), duration: 560, ease: 'outBack(1.6)' });
}
// ---------- 16 格寶箱 ----------
const BOX = { iv: null };
function cellHTML(it) { const ic = it.id >= 100 ? ICON[OSK[it.id].ic] : ICON[DTIC[it.id]]; const n = it.id >= 100 ? '' : (it.id === DT.Pellet ? '×' + it.c : it.c); return `${ic}<b>${n}</b>`; }
const PERIM = [0, 1, 2, 3, 4, 9, 14, 19, 24, 23, 22, 21, 20, 15, 10, 5]; // 5×5 外圈順時針
function openBox() {
  const data = boxReward(G.boxLv); BOX.data = data; BOX.ri = 0; BOX.ci = -1; BOX.done = false; BOX.last = 0;
  const g = $('#bgrid'); g.innerHTML = ''; const cells = [];
  for (let k = 0; k < 25; k++) { if (k === 6) { const m = document.createElement('div'); m.className = 'bmid'; m.innerHTML = `<div class="bt">國慶禮盒</div><small>${G.boxLv === 3 ? '金盒：開出 5 件' : G.boxLv === 2 ? '銀盒：開出 3 件' : '銅盒：開出 1 件'}</small><button class="big gold" id="boxOpen" style="min-height:48px;padding:0 26px">開啟</button>`; g.appendChild(m); }
    if ([6, 7, 8, 11, 12, 13, 16, 17, 18].includes(k)) continue; const d = document.createElement('div'); d.className = 'bc'; d.dataset.k = k; g.appendChild(d); }
  const byK = {}; for (const d of g.querySelectorAll('.bc')) byK[d.dataset.k] = d;
  for (let i = 0; i < 16; i++) { const d = byK[PERIM[i]]; d.innerHTML = cellHTML(data.items[i]); cells.push(d); d.classList.add('in'); }
  animate(cells, { scale: { from: 0, to: 1 }, rotate: { from: -90, to: 0 }, delay: stagger(35, { start: 120 }), duration: 420, ease: 'outBack(1.8)' });
  animate('#bgrid', { scale: { from: .6, to: 1 }, opacity: { from: 0, to: 1 }, duration: 380, ease: 'outBack(1.5)' });
  BOX.cells = cells; show('#rwlist', false); show('#rwOk', false); $('#skipTip').textContent = ''; show('#bgrid', true);
  show('#boxov', true); AU.S.chest();
  $('#boxOpen').onclick = () => { $('#boxOpen').style.visibility = 'hidden'; drawAni(); };
}
function drawAni() {
  $('#skipTip').textContent = '連點兩下跳過';
  let t = 16, o = 0; const C = BOX.cells, idx = BOX.data.idx;
  const paint = () => { C.forEach(c => c.classList.remove('lit')); const n = o < 20 ? 3 : 6; for (let i = 0; i < n; i++) { const c = C[((t - i * (o < 20 ? 5 : 1)) % 16 + 16) % 16]; c.classList.add('lit'); c.style.opacity = ''; } };
  BOX.iv = setInterval(() => {
    if (BOX.wait) return;
    o++;
    if (o > 100 + 50 * BOX.ri && idx[BOX.ri] === t % 16) {
      if (BOX.ci === BOX.ri) return; BOX.ci = BOX.ri; const cell = C[idx[BOX.ri]]; BOX.wait = true; C.forEach(c => c.classList.remove('lit'));
      setTimeout(() => { AU.S.level(); cell.classList.add('sel'); animate(cell, { scale: [{ to: .82, duration: 90 }, { to: 1.25, duration: 160, ease: 'outBack(3)' }, { to: 1, duration: 260, ease: 'outElastic(1,.5)' }], rotate: [{ to: -8, duration: 120 }, { to: 0, duration: 300, ease: 'outElastic(1,.5)' }] }); setTimeout(() => { BOX.ri++; BOX.wait = false; if (BOX.ri >= idx.length) { clearInterval(BOX.iv); showReward(); } }, 600); }, 500);
      return;
    }
    AU.S.pickup(); t++; paint();
  }, 40);
  $('#boxov').onpointerdown = () => { const n = performance.now(); if (n - BOX.last < 750 && !BOX.done) { clearInterval(BOX.iv); BOX.wait = false; for (const i of idx) C[i].classList.add('sel'); C.forEach(c => c.classList.remove('lit')); AU.S.level(); setTimeout(showReward, 750); BOX.done = true; } else BOX.last = n; };
}
function showReward() {
  if (BOX.shown) return; BOX.shown = true; BOX.done = true; $('#boxov').onpointerdown = null; $('#skipTip').textContent = '';
  const idx = BOX.data.idx.slice().sort((a, b) => a - b), L = $('#rwlist'); L.innerHTML = '';
  for (const i of idx) {
    const it = BOX.data.items[i]; selectSkill(it.id, it.c);
    let n, d, st;
    if (it.id > 100) { const S = OSK[it.id], h = skillLv(it.id) - 1; n = S.n; d = S.d[h]; st = h + 1; }
    else if (it.id === DT.Pellet) { n = '星星徽章'; d = `獲得 ${it.c} 個星星徽章`; st = it.c; }
    else { n = '金幣'; d = `獲得 ${it.c} 個金幣`; st = it.id === DT.Coin1 ? 1 : it.id === DT.Coin2 ? 3 : 5; }
    const row = document.createElement('div'); row.className = 'rwi'; row.innerHTML = `${it.id > 100 ? ICON[OSK[it.id].ic] : ICON[DTIC[it.id]]}<div><b>${n}</b><p>${d}</p>${stars(st)}</div>`; L.appendChild(row);
  }
  slotsDirty = true; show('#bgrid', false); show('#rwlist', true); show('#rwOk', true);
  animate('#rwlist .rwi', { x: { from: -120, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(110), duration: 460, ease: 'outBack(1.5)' });
  animate('#rwOk', { scale: { from: 0, to: 1 }, delay: 400, duration: 500, ease: 'outElastic(1,.5)' });
  if (idx.length >= 3) AU.S.evolve();
}
$('#rwOk').onclick = () => { show('#boxov', false); BOX.shown = false; G.state = 'play'; };
// ---------- revive / result ----------
$('#btnRevive').onclick = () => { show('#reviveov', false); revive(); AU.S.level(); };
$('#btnGiveup').onclick = () => { show('#reviveov', false); G.state = 'result'; G.won = false; showResult(); };
function showResult() {
  AU.music(false); show('#hud', false);
  const l = G.t, s = (l >= 30 ? 2 * Math.floor(l / 60) + Math.floor(P.kills / 100) : 0) + P.pellets; // 原版結算公式
  STORE.coins = (STORE.coins || 0) + P.coins; STORE.stars = (STORE.stars || 0) + s;
  const st = STORE.stats || (STORE.stats = {}); if (!st.bestT || l > st.bestT) { st.bestT = l; st.bestLv = P.lv; } st.runs = (st.runs || 0) + 1; saveStore();
  G.res = { stars: s };
  $('#resT').textContent = G.won ? '撐到天亮！' : 'GAME OVER'; $('#resT').style.color = G.won ? '#ffd24a' : '#ff3b4e';
  const fun = [`割掉 ${P.kills} 株外星雜草，夠鋪 ${Math.max(1, Math.round(P.kills / 40))} 個後院草坪`, `老爸的割草機跑了 ${mmss(G.t)}，鄰居還在睡`, `撿了 ${P.coins} 枚金幣，夠買 ${Math.max(1, Math.floor(P.coins / 8))} 份熱狗`];
  $('#resFun').textContent = pick(fun);
  $('#resStats').innerHTML = [['存活', mmss(G.t)], ['等級', 'LV ' + P.lv], ['擊殺', P.kills], ['金幣', P.coins], ['星星徽章', '×' + s], ['刀片', W.knife ? W.knife.arr.length : 0]].map(([a, b]) => `<div class="st"><small>${a}</small><b>${b}</b></div>`).join('');
  const tot = Object.values(P.dmgBy).reduce((a, b) => a + b, 0) || 1, nm = { 201: '割草刀片', 202: '捕蚊燈閃電', 203: '煙火光束', 204: '飛天球桿', 205: '白頭鷹', fk: '彈飛的荊棘' }, col = { 201: '#d9e2f2', 202: '#ffe14d', 203: '#ff3b4e', 204: '#7ee3ff', 205: '#c79a6a', fk: '#c78bff' };
  $('#resDmg').innerHTML = Object.entries(P.dmgBy).sort((a, b) => b[1] - a[1]).map(([k, v]) => `<div class="dl" style="--c:${col[k]}"><span>${nm[k]}</span><i style="width:${Math.max(2, v / tot * 100)}%"></i><span>${Math.round(v / tot * 100)}%</span></div>`).join('');
  show('#result', true);
  animate('#resT', { scale: { from: 3, to: 1 }, opacity: { from: 0, to: 1 }, duration: 600, ease: 'outBack(2)' });
  animate('#resStats .st', { y: { from: 40, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(70, { start: 250 }), duration: 420, ease: 'outCubic' });
  animate('#result .menu .big', { y: { from: 30, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(80, { start: 700 }), duration: 380, ease: 'outBack(1.4)' });
  document.querySelectorAll('#resDmg .dl i').forEach((el, i) => { const w = el.style.width; animate(el, { width: { from: '0%', to: w }, delay: 600 + i * 80, duration: 700, ease: 'outCubic' }); });
}
// ---------- 分享 ----------
$('#btnShare').onclick = () => shareShot();
function shareShot() {
  requestShot((src) => {
    const W2 = 1080, H2 = 1350, c = document.createElement('canvas'); c.width = W2; c.height = H2; const x = c.getContext('2d');
    const sw = src.width, sh = src.height, k = Math.max(W2 / sw, 900 / sh); x.fillStyle = '#04050c'; x.fillRect(0, 0, W2, H2);
    x.drawImage(src, (W2 - sw * k) / 2, 0, sw * k, sh * k);
    const g = x.createLinearGradient(0, 700, 0, H2); g.addColorStop(0, 'rgba(4,5,12,0)'); g.addColorStop(.35, 'rgba(4,5,12,.92)'); x.fillStyle = g; x.fillRect(0, 700, W2, H2 - 700);
    x.textAlign = 'center'; x.fillStyle = '#ffd24a'; x.font = '900 64px Anton, Impact, sans-serif'; x.fillText(G.won ? '撐到天亮！' : `撐了 ${mmss(G.t)}`, W2 / 2, 990);
    x.fillStyle = '#fff'; x.font = '700 40px "Noto Sans TC", sans-serif'; x.fillText(`LV ${P.lv} · 割掉 ${P.kills} 株外星雜草 · ${W.knife ? W.knife.arr.length : 0} 片刀`, W2 / 2, 1070);
    x.fillStyle = '#9fb4ff'; x.font = '700 34px "Noto Sans TC", sans-serif'; x.fillText($('#resFun').textContent, W2 / 2, 1140);
    x.fillStyle = '#ff3b4e'; x.font = '900 54px Anton, Impact, sans-serif'; x.fillText('LIBERTY MOWER 自由割草機', W2 / 2, 1260);
    c.toBlob(async b => {
      const f = new File([b], 'liberty-mower.png', { type: 'image/png' });
      try { if (navigator.canShare && navigator.canShare({ files: [f] })) { await navigator.share({ files: [f], title: '自由割草機', text: `我撐了 ${mmss(G.t)}，割掉 ${P.kills} 株外星雜草！` }); return; } } catch (e) { }
      try { if (window.claude && claude.use) { const d = await claude.use('downloads'); await d.save({ filename: 'liberty-mower.png', data: b }); return; } } catch (e) { }
      const a = document.createElement('a'); a.href = URL.createObjectURL(b); a.download = 'liberty-mower.png'; document.body.appendChild(a); a.click(); a.remove();
    }, 'image/png');
  });
}
// ---------- loop ----------
addEventListener('resize', doResize);
let lastNow = 0, frameT = 0;
function frameStep(dt) {
  readInput();
  const prev = G.state;
  update(dt);
  updVisual(dt);
  if (G.state !== prev) {
    if (G.state === 'level') openLevelUp();
    if (G.state === 'box') openBox();
    if (G.state === 'revive') { show('#reviveov', true); animate('#reviveov .rv', { scale: { from: .3, to: 1 }, rotate: { from: -12, to: 0 }, duration: 700, ease: 'outElastic(1,.45)' }); }
    if (G.state === 'result') showResult();
  }
  hud();
}
function loop(now) {
  requestAnimationFrame(loop);
  let dt = (now - lastNow) / 1000; lastNow = now; dt = clamp(dt, 0, .05); frameT += dt;
  try { frameStep(dt); if (!window.NORENDER) renderFrame(frameT, dt); } catch (e) { console.error(e); const el = $('#err') || Object.assign(document.body.appendChild(document.createElement('div')), { id: 'err' }); el.textContent = String(e && e.stack || e).slice(0, 400); }
}
doResize(); refreshTitle();
$('#btnStart').disabled = true; $('#btnStart').textContent = '載入中…';
initPhysics().then(ok => { $('#btnStart').disabled = false; $('#btnStart').textContent = '開始割草'; if (!ok) console.warn('physics off'); updateView(); try { warm(); } catch (e) { } });
requestAnimationFrame(t => { lastNow = t; loop(t); });
titleFx();

function titleFx() {
  animate('#title .logo .a', { y: { from: -60, to: 0 }, opacity: { from: 0, to: 1 }, duration: 700, ease: 'outBack(1.6)' });
  animate('#title .logo .b', { y: { from: 60, to: 0 }, opacity: { from: 0, to: 1 }, delay: 120, duration: 700, ease: 'outBack(1.6)' });
  animate('#title .logo', { y: [{ to: -6, duration: 1600, ease: 'inOutSine' }, { to: 0, duration: 1600, ease: 'inOutSine' }], loop: true, delay: 900 });
  animate('#btnStart', { scale: [{ to: 1.05, duration: 700, ease: 'inOutSine' }, { to: 1, duration: 700, ease: 'inOutSine' }], loop: true });
}

Object.assign(window, { startRun, show, openLevelUp, openBox, showResult, toTitle });
