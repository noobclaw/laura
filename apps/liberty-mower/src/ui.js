// ================= 介面與流程（照原版：三選一、16 格寶箱、復活一次、結算）＋ anime.js 動效 =================
import { animate, stagger, createTimeline } from 'animejs';
import { renderFrame, updVisual, initPhysics, resize as doResize, resetVisual, requestShot, updateView, onHitFx, warm, ctxLostFor, renderInfo } from './render.js';
window.HITFX = onHitFx;
const KEYS = new Set();
addEventListener('keydown', e => { KEYS.add(e.code); if (e.code === 'Space') { e.preventDefault(); doHonk(); } if (e.code === 'KeyQ') doSkill(0); if (e.code === 'KeyR') doSkill(1); if (e.code === 'KeyC') doSkill(2); if (e.code === 'ShiftLeft' || e.code === 'ShiftRight' || e.code === 'KeyE') { e.preventDefault(); doBlink(); } if (/^Digit[1-4]$/.test(e.code)) doItem(+e.code[5] - 1); if (e.code === 'Tab' || e.code === 'KeyF') { e.preventDefault(); doSwap(-1); } if (e.code === 'Escape' || e.code === 'KeyP') { G.state === 'play' ? pauseGame() : G.state === 'pause' && resumeGame(); } });
addEventListener('keyup', e => KEYS.delete(e.code));
addEventListener('blur', () => { KEYS.clear(); if (G.state === 'play') pauseGame(); });
document.addEventListener('visibilitychange', () => { if (document.hidden && G.state === 'play') pauseGame(); if (!document.hidden) { try { doResize(); } catch (e) { } } });
const STICK = { on: false, id: -1, ox: 0, oy: 0, x: 0, y: 0 }, stickEl = $('#stick'), knob = stickEl.querySelector('i');
const glc = $('#gl');
glc.addEventListener('pointerdown', e => { if (G.state !== 'play') return; STICK.on = true; STICK.id = e.pointerId; STICK.ox = e.clientX; STICK.oy = e.clientY; STICK.x = STICK.y = 0; stickEl.classList.remove('idle'); stickEl.style.display = 'block'; stickEl.style.left = e.clientX + 'px'; stickEl.style.top = e.clientY + 'px'; knob.style.transform = ''; try { glc.setPointerCapture(e.pointerId); } catch (_) { } AU.init(); });
glc.addEventListener('pointermove', e => { if (!STICK.on || e.pointerId !== STICK.id) return; if (e.pointerType === 'mouse' && e.buttons === 0) { dropStick(); return; } let dx = e.clientX - STICK.ox, dy = e.clientY - STICK.oy; const l = Math.hypot(dx, dy), m = 50; if (l > m) { dx *= m / l; dy *= m / l; } STICK.x = dx / m; STICK.y = -dy / m; knob.style.transform = `translate(${dx}px,${dy}px)`; });
const dropStick = () => { STICK.on = false; STICK.id = -1; STICK.x = STICK.y = 0; stickIdle(); };
function stickIdle() { if (G.state !== 'play') { stickEl.classList.remove('idle'); stickEl.style.display = 'none'; return; } stickEl.classList.add('idle'); stickEl.style.display = 'block'; stickEl.style.left = Math.round(Math.max(110, innerWidth * .13)) + 'px'; stickEl.style.top = Math.round(innerHeight - 78 - (parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--sb')) || 0)) + 'px'; knob.style.transform = ''; }
const endStick = e => { if (e.pointerId !== STICK.id) return; dropStick(); };
for (const ev of ['pointerup', 'pointercancel']) { glc.addEventListener(ev, endStick); addEventListener(ev, endStick, true); }
glc.addEventListener('lostpointercapture', endStick);
addEventListener('keydown', e => { if (e.key === 'Meta' || e.key === 'Alt' || e.key === 'Control') KEYS.clear(); }); addEventListener('keyup', e => { if (e.key === 'Meta' || e.key === 'Alt' || e.key === 'Control') KEYS.clear(); }); // Mac 按住 ⌘ 時其他鍵收不到放開事件
function readInput() {
  if (window.__INPUT) { INPUT.x = window.__INPUT[0]; INPUT.y = window.__INPUT[1]; return; } // 驗收腳本用：讓腳本代替搖桿，其餘流程照常
  let ix = 0, iy = 0;
  if (KEYS.has('KeyA') || KEYS.has('ArrowLeft')) ix -= 1; if (KEYS.has('KeyD') || KEYS.has('ArrowRight')) ix += 1;
  if (KEYS.has('KeyW') || KEYS.has('ArrowUp')) iy += 1; if (KEYS.has('KeyS') || KEYS.has('ArrowDown')) iy -= 1;
  if (STICK.on && G.state !== 'play') dropStick(); // 升級、開箱等畫面跳出來時放開搖桿，不然回來會一直往同一邊走
  if (STICK.on && !ix && !iy && Math.hypot(STICK.x, STICK.y) > .15) { ix = STICK.x; iy = STICK.y; } // 有按鍵盤就以鍵盤為準
  INPUT.x = ix; INPUT.y = iy;
}
function doHonk() { if (honk()) { animate('#horn', { scale: [{ to: .8, duration: 70 }, { to: 1.18, duration: 130, ease: 'outBack(3)' }, { to: 1, duration: 260, ease: 'outElastic(1,.5)' }] }); if (navigator.vibrate) try { navigator.vibrate(40); } catch (_) { } } }
const SKID = ['#sk2', '#sk3', '#sk4'];
function doSkill(i) { if (heroSkill(i)) { const S = HSK[V2.hero.id].sk[i]; if (i === 1) { AU.S.evolve(); callout(S.n + '！', 4, S.d); } else { AU.S.streak(1); callout(S.n + '！', 1); } if (navigator.vibrate) try { navigator.vibrate(i === 1 ? [40, 30, 90] : 30); } catch (_) { } const id = SKID[i]; animate(id, { scale: [{ to: .8, duration: 60 }, { to: 1.2, duration: 130, ease: 'outBack(3)' }, { to: 1, duration: 220 }] }); } }
SKID.forEach((id, i) => $(id).addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); AU.init(); doSkill(i); }));
function doBlink() { if (blink()) { AU.S.streak(1); animate('#blink', { scale: [{ to: .8, duration: 60 }, { to: 1.15, duration: 120, ease: 'outBack(3)' }, { to: 1, duration: 200 }] }); } }
$('#shopBtn').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); openRShop(true); });
$('#blink').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); AU.init(); doBlink(); });
$('#horn').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); AU.init(); doHonk(); });
// ---------- 提示 ----------
function toast(t) { const el = $('#toast'); if (!t) return; el.textContent = t; el.classList.remove('go'); void el.offsetWidth; el.classList.add('go'); }
for (const id of ['#shMsg', '#heroMsg', '#rvMsg']) new MutationObserver(() => toast($(id).textContent)).observe($(id), { childList: true, characterData: true, subtree: true });
// 瀏海只在一邊：有瀏海的那邊留滿安全距離，另一邊只留 14px，右邊的選單和技能鍵才會貼近螢幕邊
function setSafe() { const t = (screen.orientation && screen.orientation.type) || '', o = window.orientation, land = innerWidth > innerHeight, R = document.documentElement.style; let notchLeft = null; if (t.startsWith('landscape')) notchLeft = t === 'landscape-primary'; else if (o === 90 || o === -90) notchLeft = o === 90;
  if (!land || notchLeft === null) { R.removeProperty('--sl'); R.removeProperty('--sr'); return; } R.setProperty('--sl', notchLeft ? 'env(safe-area-inset-left,0px)' : 'min(env(safe-area-inset-left,0px),14px)'); R.setProperty('--sr', notchLeft ? 'min(env(safe-area-inset-right,0px),14px)' : 'env(safe-area-inset-right,0px)'); }
addEventListener('resize', setSafe); addEventListener('orientationchange', setSafe); if (screen.orientation && screen.orientation.addEventListener) screen.orientation.addEventListener('change', () => { setSafe(); doResize(); });
// ---------- 內購（只在 App 殼裡才有；網頁版沒有任何付費入口，也不模擬購買） ----------
const NAT = __TAP__ ? null : window.SpinNative, IAPP = {}, natWait = {}; let natN = 0, iapBusy = false;
function nat(action, extra) { return new Promise(res => { if (!NAT) return res({ ok: false, code: 'noShell' }); const id = 'r' + (++natN) + Date.now().toString(36); natWait[id] = res; try { NAT.postMessage(JSON.stringify(Object.assign({ id, action }, extra || {}))); } catch (e) { delete natWait[id]; res({ ok: false, code: 'failed' }); } }); }
addEventListener('spin-native-result', e => { const d = e.detail || {}, f = natWait[d.id]; if (f) { delete natWait[d.id]; f(d); } });
addEventListener('spin-native-purchase', e => { const d = e.detail || {}; if (iapGrant(d.productId, d.transactionId)) { nat('finish', { transactionId: d.transactionId }); onPaid(d.productId); } });
window.IAPOK = pid => !!IAPP[pid];
let iapState = NAT ? '…' : 'web', iapT = 0;
function iapLoad() { if (!NAT) return; iapT = Date.now(); iapState = '…'; nat('products').then(r => { if (r.ok && Array.isArray(r.data)) { for (const p of r.data) IAPP[p.id] = p.price; iapState = String(r.data.length); } else iapState = r.code || 'failed'; refreshTitle(); try { if (!$('#rshopov').classList.contains('hidden')) renderPause(); if (!$('#shopov').classList.contains('hidden')) renderShop(); } catch (e) { } }); }
// v2.37：商品沒載到就在打開商店時再試一次（最多 10 秒一次），不讓付費入口整個消失
function iapEnsure() { if (NAT && !Object.keys(IAPP).length && Date.now() - iapT > 10000) iapLoad(); }
// 局內商店與首頁商店共用的「真金購買」區塊；商品還沒載到時顯示重試，而不是整塊藏起來
function payBlock(list) { if (__TAP__ || !NAT) return ''; const P3 = list.filter(p => !(PROD[p].once && STORE[PROD[p].once])); const ok = P3.filter(p => IAPP[p]);
  if (!ok.length) return `<div class="sect">特惠（App Store 付款）</div><button class="shi pay iapretry"><div><b>連不到 App Store</b><p>點這裡重試（${iapState}）</p></div></button>`;
  return `<div class="sect">特惠（App Store 付款）</div>` + ok.map(p => `<button class="shi pay" data-p="${p}"><div><b>${PROD[p].n}${PROD[p].once ? '<em>限買一次</em>' : ''}</b><p>${rewardText(PROD[p])}</p></div><span>${IAPP[p]}</span></button>`).join(''); }
function payWire(root) { root.querySelectorAll('.shi.pay[data-p]').forEach(b => b.onclick = async () => { await iapBuy(b.dataset.p); slotsDirty = true; hudCoin = -1; renderPause(); }); root.querySelectorAll('.iapretry').forEach(b => b.onclick = () => { iapT = 0; iapEnsure(); b.querySelector('p').textContent = '連線中…'; }); }
function payMsg(t) { for (const id of ['#shMsg', '#heroMsg', '#rvMsg']) { const el = $(id); if (el) el.textContent = t; } }
async function iapBuy(pid) { if (__TAP__ || iapBusy || !IAPP[pid]) return false; iapBusy = true; payMsg('連到 App Store…'); const r = await nat('buy', { productId: pid }); iapBusy = false; payMsg(r.ok ? `買到「${PROD[pid].n}」：${rewardText(PROD[pid])}` : r.code === 'cancelled' ? '已取消' : r.code === 'pending' ? '等待付款確認，完成後會自動到帳' : '購買沒有完成'); return !!r.ok; }
function onPaid(pid) { AU.S.evolve(); renderGarage(); if (G.state === 'path' && P) { let joined = ''; for (const id of (PROD[pid] && PROD[pid].heroes) || []) if (teamJoin(id)) joined = HERO.find(h => h.id === id).n; if (joined) { uiTeam = ''; toast(`「${joined}」加入這一局的隊伍了`); } if (pathSel >= 0) { pathPrep(); } else openPathNext(); } if (!$('#heroov').classList.contains('hidden')) renderHeroes(); if (!$('#shopov').classList.contains('hidden')) renderShop(); if (G.state === 'revive') setRevive(); }
function setRevive() { const pay = cardN() <= 0 && IAPP[PID + 'revive5']; $('#btnRevive').innerHTML = pay ? `買 5 張復活卡 ${IAPP[PID + 'revive5']}<small>復活卡用完了 · 買完就能原地復活</small>` : `用 1 張復活卡<small>你有 ${cardN()} 張 · 這一局還能用 ${reviveLeft()} 次</small>`; if (__TAP__) tapRevive(); }
// ---------- TapTap 小遊戲：激勵視頻（只在 TapTap 包裡有；網頁版和 iOS 版建置時 __TAP__ = false，整段被移除） ----------
// 三個點位：倒下時看視頻復活（每局 1 次）、結算看視頻金幣翻倍（每次結算 1 次）、商店看視頻領金幣／經驗書／技能書／復活卡。
// 只在視頻看完（isEnded）才發獎；次數上限和防重複憑據在 src/platform/tap-rewards.js。沒有廣告位 ID 時，所有看視頻按鈕都不出現。
const tapAdMsg = __TAP__ && (r => r.code === 'limit' ? '今天的次數用完了，明天再來' : r.code === 'closed' ? '沒看完，這次沒有獎勵' : r.code === 'busy' ? '' : '暫時沒有視頻，晚點再試');
const tapRevive = __TAP__ && function () {
  let b = $('#btnRvAd'); if (!b) { b = document.createElement('button'); b.id = 'btnRvAd'; b.className = 'big gold'; $('#btnRevive').after(b); b.onclick = () => tapReviveGo(); }
  const ok = SpinTap.ads() && !SpinTap.revived && SpinTap.left('revive') > 0; show('#btnRvAd', ok); b.disabled = false;
  if (ok) b.innerHTML = `看視頻復活<small>不用復活卡 · 每局 1 次</small>`;
};
const tapReviveGo = __TAP__ && async function () {
  const b = $('#btnRvAd'); if (b.disabled) return; b.disabled = true;
  const r = await SpinTap.watch('revive', null);
  if (r.code !== 'ok' || (G.state !== 'revive' && G.state !== 'herodown')) { $('#rvMsg').textContent = tapAdMsg(r); tapRevive(); return; }
  SpinTap.revived = true;
  if (G.state === 'herodown') { G.state = 'play'; P.hp = P.maxHp; P.inv = 3; } else revive();
  show('#reviveov', false); AU.S.level(); hudCoin = -1;
};
const tapDouble = __TAP__ && function (cm) {
  const menu = $('#result .menu'); let b = $('#btnTapDbl');
  if (!b) { b = document.createElement('button'); b.id = 'btnTapDbl'; b.className = 'big gold'; menu.insertBefore(b, menu.firstChild); }
  const ok = SpinTap.ads() && cm > 0 && SpinTap.left('double') > 0; show('#btnTapDbl', ok); b.disabled = false; if (!ok) return;
  b.innerHTML = `看視頻 金幣翻倍<small>再拿 ${cm} 金幣</small>`;
  b.onclick = async () => { if (b.disabled) return; b.disabled = true; const r = await SpinTap.watch('double', SpinTap.doubleGift(cm));
    if (r.code === 'ok') { AU.S.chest(); b.innerHTML = `金幣翻倍了<small>+${cm} 金幣</small>`; refreshTitle(); } else { b.disabled = false; toast(tapAdMsg(r)); } };
};
const TAP_OFFER = __TAP__ && { coins: ['看視頻領金幣', 'coin'], xbooks: ['看視頻領經驗書', 'star'], books: ['看視頻領技能書', 'chest'], card: ['看視頻領復活卡', 'shield'] };
const tapShop = __TAP__ && function () {
  const on = SpinTap.ads() && !shopRun; show('#shSeg [data-t="0"]', on); if (!on && shTab === 0) shTab = 2; setTimeout(() => setShTab(shTab));
  const box = $('#shAds'); if (!box) return;
  box.innerHTML = !on ? '' : `<div class="sect">${'看完視頻就領，每天有次數'}</div>` + SpinTap.shopKeys.map(k => { const g = SpinTap.shopGift(k, STORE.best || 0), n = SpinTap.left(k), cap = SpinTap.rules[k].daily;
    return `<button class="shi${n ? '' : ' no'}" data-ad="${k}">${ICON[TAP_OFFER[k][1]] || ''}<div><b>${TAP_OFFER[k][0]}</b><p>${rewardText(g)}</p></div><span>${n ? `${n}/${cap}` : '明天再來'}</span></button>`; }).join('');
  box.querySelectorAll('[data-ad]').forEach(b => b.onclick = async () => { if (b.disabled) return; b.disabled = true; const k = b.dataset.ad;
    const r = await SpinTap.watch(k, () => SpinTap.shopGift(k, STORE.best || 0));
    if (r.code === 'ok') { AU.S.chest(); $('#shMsg').textContent = '拿到' + '：' + rewardText(r.R); hudCoin = -1; } else $('#shMsg').textContent = tapAdMsg(r);
    renderShop(); });
};
// ---------- 每日簽到 ----------
function renderDaily() { const s = dailyState(); $('#dailyRow').innerHTML = DAILY.map((R, i) => `<div class="dc${i < s.i || (i === s.i && !s.can) ? ' got' : i === s.i ? ' now' : ''}"><u>第 ${i + 1} 天</u><b>${rewardText(R)}</b></div>`).join(''); const b = $('#dailyGet'); b.disabled = !s.can; b.textContent = s.can ? '領今天的獎勵' : '今天領過了，明天再來'; }
function openDaily() { $('#dailyMsg').textContent = ''; renderDaily(); show('#dailySheet', true); }
// ---------- 隊伍：點頭像換人 ----------
let uiTeam = '', uiDown = 0;
function renderTeam() { const T = V2.team || []; $('#team').innerHTML = T.length < 2 ? '' : T.map((t, j) => `<button class="tm${j === V2.cur ? ' on' : ''}${t.dead ? ' dead' : ''}" data-j="${j}" style="background-image:url(${PORTRAIT[t.H.id]})" aria-label="${t.H.n}"><i></i><b>Lv ${mowRaw('h_' + t.H.id)}</b><u></u></button>`).join(''); }
function doSwap(j) { if (!V2.team || G.state !== 'play') return; const ok = j < 0 ? swapNext() : swapHero(j); if (ok) { AU.S.evolve(); const H = V2.hero, K = HSK[H.id]; callout(H.n + ' 上場', 2, `${K.s1} · ${K.sk[0].n} · ${K.sk[1].n}`); uiTeam = ''; } else { AU.S.hurt(); const t = j >= 0 && V2.team[j]; if (t && t.dead) callout('已經倒下', 1, '用復活卡可以把隊友救回來'); else if (V2.swapCd > 0 && !(j === V2.cur)) callout('換人冷卻中', 1, `還要 ${Math.ceil(V2.swapCd)} 秒`); } }
$('#team').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); AU.init(); const b = e.target.closest('.tm'); if (b) doSwap(+b.dataset.j); });
// ---------- 物品格 ----------
let uiItems = '', uiGift = 0, uiCard = 0, uiHp = '';
function renderItems() { const key = matchMedia('(hover:hover) and (pointer:fine)').matches; $('#items').innerHTML = ITEM.slice(0, QUICK).map((it, i) => `<button class="itm${itemN(i) ? '' : ' zero'}" data-i="${i}" aria-label="${it.n}">${ICON[it.ic]}${key ? `<u>${i + 1}</u>` : ''}<b>${itemN(i)}</b><i></i></button>`).join('') + `<button class="itm bagb" data-bag="1" aria-label="背包"><svg viewBox="0 0 24 24"><path d="M9 3h6a1 1 0 0 1 1 1v2h.5A3.5 3.5 0 0 1 20 9.5V19a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V9.5A3.5 3.5 0 0 1 7.5 6H8V4a1 1 0 0 1 1-1zm1 3h4V5h-4zM8 12v4h8v-4z" fill="#ffd84a"/></svg><b>${bagTotal()}</b></button>`; if (!$('#bagPop').classList.contains('hidden')) renderBag(); }
function bagTotal() { let n = 0; for (let i = QUICK; i < ITEM.length; i++) n += itemN(i); return n; }
function renderBag() { $('#bagPop').innerHTML = `<div class="bgh">背包 <small>點一下就用</small></div><div class="bgl">` + ITEM.map((it, i) => `<button class="bgi${itemN(i) ? '' : ' zero'}" data-i="${i}">${ICON[it.ic]}<span><b>${it.n}</b><small>${it.d}</small></span><em>×${itemN(i)}</em></button>`).join('') + '</div>'; }
$('#bagPop').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); const b = e.target.closest('.bgi'); if (b) { doItem(+b.dataset.i); uiItems = ''; renderBag(); } });
document.addEventListener('pointerdown', e => { if (!e.target.closest('#bagPop,.bagb')) show('#bagPop', false); }, true);
function doItem(i) { const it = ITEM[i]; if (!it || G.state !== 'play') return; if (itemUse(i)) { AU.S.chest(); callout(it.n + '！', 1, it.d); uiItems = ''; } else { AU.S.hurt(); callout(itemN(i) <= 0 ? `沒有${it.n}了` : V2.itCd[i] > 0 ? '還在冷卻' : '生命是滿的', 1, itemN(i) <= 0 ? '回首頁的商店可以買' : ''); } }
$('#items').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); AU.init(); const b = e.target.closest('.itm'); if (!b) return; if (b.dataset.bag) { const op = $('#bagPop').classList.contains('hidden'); if (op) renderBag(); show('#bagPop', op); return; } doItem(+b.dataset.i); });
function callout(txt, tier, sub) {
  const el = $('#callout'); el.innerHTML = ''; el.append(txt); if (sub) { const s = document.createElement('small'); s.textContent = sub; el.append(s); } el.style.fontSize = `min(${11 + tier * 1.2}vw,${50 + tier * 8}px)`;
  el.style.setProperty('--r', rnd(-8, 8) + 'deg'); el.style.setProperty('--d', sub ? '2.4s' : '1.25s'); el.classList.remove('go'); void el.offsetWidth; el.classList.add('go');
}
function show(id, on) { const e = $(id); e.classList.toggle('hidden', !on); if (e.classList.contains('sheet')) { let s = e.previousElementSibling; if (!s || !s.classList.contains('shade')) { s = document.createElement('div'); s.className = 'shade hidden'; e.parentNode.insertBefore(s, e); } s.classList.toggle('hidden', !on); } } // 小視窗打開時，後面墊一層擋點擊的底，不然視窗外的按鈕還點得到
function mmss(t) { t = Math.max(0, Math.floor(t)); return String(Math.floor(t / 60)).padStart(2, '0') + ':' + String(t % 60).padStart(2, '0'); }
function stars(n, max) { let s = '<div class="stars">'; for (let i = 0; i < (max || 5); i++) s += `<i class="${i < n ? 'on' : ''}"></i>`; return s + '</div>'; }
// ---------- title ----------
function refreshTitle() {
  const s = STORE.stats || {};
  $('#bestT').textContent = s.bestT ? `最佳：撐過 ${mmss(s.bestT)} · 最高 ${s.bestStar || 0} 星` : '';
  renderGarage();
  refreshSet();
}
function refreshSet() { const t = (id, txt, on) => { const b = $(id); b.textContent = txt; b.classList.toggle('off', !on); }; t('#optSnd', '聲音：' + (AU.on ? '開' : '關'), AU.on); t('#optMus', '音樂：' + (AU.mus ? '開' : '關'), AU.mus); t('#optFx', '特效：' + (STORE.fx === 'lite' ? '精簡' : '全開'), STORE.fx !== 'lite'); t('#optQ', '畫質：' + (STORE.q === 'eco' ? '省電' : STORE.q === 'std' ? '標準' : '高清'), STORE.q !== 'eco'); const I = renderInfo(); $('#setInfo').textContent = `目前畫面 ${I.w}×${I.h}（${I.pr} 倍，螢幕是 ${I.dpr} 倍）` + (I.step ? '：因為掉幀自動降了 ' + I.step + ' 階' : '') + (!__TAP__ && NAT ? ' · App Store ' + iapState : ''); iapEnsure(); }
document.body.appendChild($('#setSheet')); // 設定面板首頁和局內暫停都要用，搬到最外層
function renderGarage() {
  const m = meta(), st = metaStats(), need = OMETA.exp[m.lv] || 1;
  $('#gLv').textContent = 'LV ' + m.lv; $('#gXp').style.transform = `scaleX(${m.lv >= 99 ? 1 : clamp(m.exp / need, 0, 1)})`; $('#gXpT').textContent = m.lv >= 99 ? 'MAX' : `${m.exp}/${need}`;
  { const gc = $('#gCard'); if (gc) gc.textContent = cardN(); } show('#dDot', dailyState().can); show('#btnPack', !!IAPP[PID + 'starter'] && !STORE.starter); if (IAPP[PID + 'starter']) $('#packP').textContent = IAPP[PID + 'starter']; if (homeView < 0 || homeView >= HERO.length || homeHid !== hero().id) homeView = HERO.indexOf(hero()); if (heroOpen(homeView) && HERO[homeView].id !== hero().id && G.state === 'title') { STORE.heroId = HERO[homeView].id; saveStore(); } homeHid = hero().id; { const hs = heroStats(homeView); $('#gPow').textContent = heroPower(homeView); $('#gHp').textContent = hs.hp; $('#gDmg').textContent = hs.dmg; $('#gAr').textContent = hs.armor; }
  $('#parts').innerHTML = PART_N.map((n, i) => `<div class="pt" style="${m.pq[i] >= 0 ? '--q:' + QUAL_C[m.pq[i]] : ''}"><span>${n}</span><b>${m.parts[i] ? '+' + m.parts[i] : '—'}</b></div>`).join('');
  { const H = HERO[homeView], open = heroOpen(homeView), pid = PID + 'hero.' + H.id, lockN = HERO.filter((h, i) => !heroOpen(i)).length;
    $('#homeHero').src = PORTRAIT[H.id]; $('#homeHeroN').innerHTML = H.n + (open ? ` <small class="hlvt">Lv ${1 + mowRaw('h_' + H.id)}</small><small class="hcap">${ICON.disc || ''}${'刀片上限'} <b>${bladeCapOf(1 + mowRaw('h_' + H.id))}</b>${mowRaw('h_' + H.id) < 29 ? ` · ${'升級英雄 +15'}` : ''}</small>` : ''); $('#hcard').classList.toggle('locked', !open); $('#homeLock').innerHTML = LOCK_SVG;
    $('#homeTag').innerHTML = open ? H.d.split('。')[0] : `還沒解鎖 · <b>${H.price}</b> 金幣${H.stage ? `，或單局打過第 <b>${H.stage}</b> 關免費解鎖` : ''}`;
    $('#homeDots').innerHTML = HERO.map((h, i) => `<i class="${i === homeView ? 'on' : ''}${heroOpen(i) ? '' : ' lk'}"></i>`).join('');
    const R = STORE.run; show('#btnStart', open); show('#btnNew', false); show('#homeBuy', !open); show('#homePay', !open && !!IAPP[pid]); show('#homePayAll', !open && lockN >= 2 && !!IAPP[PID + 'hero.all']);
    if (!open) { const no = (STORE.coins || 0) < H.price; $('#homeBuy').innerHTML = `<span>${ICON.coin}${H.price} 解鎖</span><small>${no ? `還差 ${H.price - (STORE.coins || 0)} 金幣` : `你有 ${STORE.coins || 0} 金幣`}</small>`; $('#homeBuy').classList.toggle('blue', no); $('#homeBuy').classList.toggle('cta', !no); if (IAPP[pid]) { $('#homePay').innerHTML = `<span>直接解鎖 ${IAPP[pid]}</span><small>馬上可以出戰</small>`; $('#homePay').dataset.p = pid; } if (IAPP[PID + 'hero.all']) { $('#homePayAll').innerHTML = `<span>三個英雄 ${IAPP[PID + 'hero.all']}</span><small>寶寶、厄爾爺爺、聖誕老人</small>`; $('#homePayAll').dataset.p = PID + 'hero.all'; } } }
  $('#gCoin').textContent = STORE.coins || 0; { const n = QUEST.filter(Q => qs(Q.k).n >= questNeed(Q)).length; $('#qDot').textContent = n; show('#qDot', n > 0); } { const bo = STORE.boost || {}, on = SHOP.filter(i => i.boost && bo[i.boost]).map(i => i.n); $('#gBoost').textContent = on.length ? '下一局：' + on.join('、') : ''; }
  { const ss = $('#startSub'), n = saveList().length, sp = $('#btnStart span'); if (ss) ss.textContent = n ? `${n} ${'個存檔'}` : '第 1 關 · ' + STAGE[0].n; if (sp) sp.textContent = n ? '繼續 / 新的一局' : '開始割草'; }
  show('#btnParts', false); /* v2.38：拿掉零件箱（已裝上的零件加成保留） */
}
let heroView = -1, heroSeg = 0, homeView = -1, homeHid = '';
const LOCK_SVG = '<svg viewBox="0 0 24 24"><rect x="4.5" y="10.5" width="15" height="10.5" rx="2.5" fill="#fff"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5" fill="none" stroke="#fff" stroke-width="2.6"/><circle cx="12" cy="15.5" r="1.8" fill="#34429c"/></svg>';
// 首頁英雄左右切換：沒解鎖的也看得到；切到已解鎖的就設成出戰英雄
function homeTurn(d) { homeView = (homeView + d + HERO.length) % HERO.length; if (heroOpen(homeView)) { STORE.heroId = HERO[homeView].id; saveStore(); } AU.S.streak(0); renderGarage(); animate('#hcard', { scale: [{ to: .88, duration: 70 }, { to: 1, duration: 300, ease: 'outBack(2.2)' }], x: [{ from: d * 46, to: 0, duration: 260, ease: 'outCubic' }] }); }
$('#carL').onclick = () => homeTurn(-1); $('#carR').onclick = () => homeTurn(1);
{ const c = $('#hcard'); let sx = null, moved = false; c.addEventListener('pointerdown', e => { sx = e.clientX; moved = false; }); c.addEventListener('pointerup', e => { if (sx === null) return; const dx = e.clientX - sx; sx = null; if (Math.abs(dx) > 36) { moved = true; homeTurn(dx < 0 ? 1 : -1); } }); c.addEventListener('pointercancel', () => { sx = null; }); c.addEventListener('click', e => { if (moved) { moved = false; e.preventDefault(); return; } openHero(0, homeView); }); }
$('#homeBuy').onclick = () => { const H = HERO[homeView]; if (heroBuy(homeView)) { AU.S.evolve(); toast(`解鎖了「${H.n}」`); } else { AU.S.hurt(); toast(`金幣不夠，還差 ${H.price - (STORE.coins || 0)}`); } renderGarage(); };
$('#homePay').onclick = () => iapBuy($('#homePay').dataset.p); $('#homePayAll').onclick = () => iapBuy($('#homePayAll').dataset.p);
const UPG = [['英雄', k => k.startsWith('h_') || k.startsWith('s_')], ['英雄技能', k => /^k\d_/.test(k)], ['割草機', k => ['eng', 'tank', 'armor', 'deck'].includes(k)], ['刀片', k => ['edge', 'rack'].includes(k)], ['身法', k => k === 'blink']];
function upLine(m, mx) { const i = HERO.indexOf(hero()), a = heroStats(i), b = mx ? a : heroStats(i, 1, m.k), ar = (x, y) => mx || x === y ? `<b>${x}</b>` : `<b>${x}</b> → <b class="up">${y}</b>`;
  if (m.k.startsWith('h_')) { const l = mowRaw(m.k), nx = [3, 5, 7, 10].find(x => x > l); return `生命 ${ar(a.hp, b.hp)} · 傷害 ${ar(a.dmg, b.dmg)}` + (nx ? `<br><i class="ms">${nx} 級里程碑：${HERO_MS[nx]}</i>` : ''); } if (m.k === 'tank') return `生命 ${ar(a.hp, b.hp)}`; if (m.k === 'eng') return `傷害 ${ar(a.dmg, b.dmg)}`; if (m.k === 'armor') return `護甲 ${ar(a.armor, b.armor)}（每次受傷少扣這麼多）`; return '每級 ' + m.d; }
function setSeg(n) { heroSeg = n; $('#heroSeg').querySelectorAll('button').forEach((b, i) => b.classList.toggle('on', i === n)); show('#segHero', n === 0); show('#segBlade', n === 1); show('#segUp', n === 2); show('#segQuest', n === 3); }
function renderHeroes() {
  const cur = HERO.indexOf(hero()); if (heroView < 0) heroView = cur; const h = HERO[heroView], HS = heroStats(heroView), open = heroOpen(heroView);
  $('#heroCoin').textContent = STORE.coins || 0;
  const pays = [['xbooks5', 'x'], ['xbooks20', 'x'], ['books3', 's'], ['books10', 's']].filter(([p]) => IAPP[PID + p]);
  const bk = `<div class="bkrow"><span class="bkp x">經驗書 <b>${xbookN()}</b></span><span class="bkp s">技能書 <b>${bookN()}</b></span>${pays.map(([p]) => `<button class="bkbuy" data-p="${PID + p}">${PROD[PID + p].n} ${IAPP[PID + p]}</button>`).join('')}</div>`;
  const sel = `<div class="hsel">${HERO.map((x, i) => `<button class="${i === heroView ? 'on' : ''}${heroOpen(i) ? '' : ' lock'}" data-i="${i}" style="background-image:url(${PORTRAIT[x.id]})" aria-label="${x.n}"></button>`).join('')}</div>`;
  const hk = 'h_' + h.id, hl = mowRaw(hk), hmx = hl >= mowMax(hk), nx = hmx ? HS : heroStats(heroView, 1, hk), need = upNeed(hk);
  const hbtn = !open ? `<button class="ubtn" id="heroUse"><span>${ICON.coin}${h.price} 解鎖</span><small>${h.stage ? `或單局打過第 ${h.stage} 關免費（最佳 ${STORE.best || 0} 關）` : `你有 ${STORE.coins || 0} 金幣`}</small></button>${IAPP[PID + 'hero.' + h.id] ? `<button class="ubtn bk" id="heroPay" data-p="${PID}hero.${h.id}">直接解鎖 ${IAPP[PID + 'hero.' + h.id]}</button>` : ''}`
    : hmx ? `<button class="ubtn mx" disabled>英雄等級已滿 Lv 30</button>` : `<button class="ubtn${upOk(hk) ? '' : ' no'}" id="heroLvUp" data-k="${hk}"><span>升級　經驗書 ${need.xbooks} 本</span><small>生命 ${HS.hp}→${nx.hp} · 傷害 ${HS.dmg}→${nx.dmg} · ${'刀片上限'} ${bladeCapOf(hl + 1)}→${bladeCapOf(hl + 2)} · 技能 +4%</small></button>`;
  const use = open && heroView !== cur ? `<button class="ubtn use" id="heroSet">出戰這個英雄</button>` : '';
  const card = `<div class="hcd"><img src="${PORTRAIT[h.id]}" alt=""><h3>${h.n}</h3><div class="pw">戰力 ${heroPower(heroView)}${heroView === cur ? ' · 出戰中' : ''}</div><div class="lvr"><span>Lv ${hl + 1}</span><small>/ 30</small></div><div class="pb"><i style="width:${(hl + 1) / 30 * 100}%"></i></div><div class="nx">生命 ${HS.hp} · 傷害 ${HS.dmg} · ${'刀片上限'} ${bladeCapOf(hl + 1)}<br>${h.d.split('。')[0]}</div>${hbtn}${use}</div>`;
  const cols = ['#ffd84a', '#7dff9a', '#ff5a6a', '#7ec8ff'];
  const tiles = SK_ORDER.map(i => { const I = skInfo(h, i), k = skKey(i, h), l = mowRaw(k), mx = l >= SK_MAX, n = upNeed(k), br = 1 + skBrk(l), nb = Math.min(30, (Math.floor((l + 1) / 5) + 1) * 5), cd = +skCdOf(i, h).toFixed(1), band = ((l + 1) % 5) / 5 * 100;
    const btn = !open ? '' : mx ? `<button class="ubtn mx" disabled>已滿 Lv 30</button>` : n.books ? `<button class="ubtn bk${upOk(k) ? '' : ' no'}" data-k="${k}" data-n="${I.n}"><span>突破 Lv ${l + 2}　技能書 ${n.books}</span><small>${ICON.coin}${n.coins}</small></button>` : `<button class="ubtn${upOk(k) ? '' : ' no'}" data-k="${k}" data-n="${I.n}"><span>${ICON.coin}${n.coins}</span><small>Lv ${l + 1} → ${l + 2}</small></button>`;
    return `<div class="skt${I.ult ? ' ult' : ''}"><button class="skh" data-d="${I.n}：${I.d.replace(/"/g, '')}（冷卻 ${cd} 秒）"><i style="background:${cols[i]}33;color:${cols[i]}">${I.n.slice(0, 1)}</i>${I.n}${I.ult ? '<u>大招</u>' : ''}<em>Lv ${l + 1}</em></button><div class="pb"><i style="width:${mx ? 100 : band}%;background:${cols[i]}"></i></div><div class="skd">傷害 +${Math.round((skXOf(l) - 1) * 100)}% · 冷卻 ${cd} 秒 · 破盾 <b>${br}</b> 片／下${mx ? '' : `<br>◆ Lv ${nb} 突破`}</div>${btn}</div>`; }).join('');
  $('#heroList').innerHTML = bk + sel + `<div class="ug">${card}<div class="skg">${tiles}</div></div>`;
  $('#heroList').querySelectorAll('.hsel button').forEach(b => b.onclick = () => { heroView = +b.dataset.i; AU.S.streak(0); $('#heroMsg').textContent = ''; renderHeroes(); });
  $('#heroList').querySelectorAll('.skh').forEach(b => b.onclick = () => { $('#heroMsg').textContent = b.dataset.d; });
  $('#heroList').querySelectorAll('.bkbuy').forEach(b => b.onclick = () => iapBuy(b.dataset.p));
  { const b = $('#heroUse'); if (b) b.onclick = () => { const ok = heroBuy(heroView); ok ? AU.S.evolve() : AU.S.hurt(); $('#heroMsg').textContent = ok ? `解鎖了「${h.n}」！` : `金幣不夠，還差 ${h.price - (STORE.coins || 0)}`; renderHeroes(); renderGarage(); }; }
  { const b = $('#heroSet'); if (b) b.onclick = () => { heroBuy(heroView); AU.S.level(); $('#heroMsg').textContent = `現在出戰「${h.n}」`; renderHeroes(); renderGarage(); }; }
  { const b = $('#heroPay'); if (b) b.onclick = () => iapBuy(b.dataset.p); }
  const why = k => { const n = upNeed(k); return (STORE.coins || 0) < n.coins ? `金幣不夠，還差 ${n.coins - (STORE.coins || 0)}` : bookN() < n.books ? `技能書不夠，突破要 ${n.books} 本（你有 ${bookN()} 本）` : xbookN() < n.xbooks ? `經驗書不夠，要 ${n.xbooks} 本（你有 ${xbookN()} 本）` : '已經滿級'; };
  { const b = $('#heroLvUp'); if (b) b.onclick = () => { const k = b.dataset.k, w = why(k), ok = mowBuy(k); ok ? AU.S.level() : AU.S.hurt(); $('#heroMsg').textContent = ok ? `${h.n} 升到 Lv ${mowRaw(k) + 1}` : w; renderHeroes(); renderGarage(); }; }
  $('#heroList').querySelectorAll('.skt .ubtn[data-k]').forEach(b => b.onclick = () => { const k = b.dataset.k, w = why(k), ok = skBuy(k); ok ? AU.S.level() : AU.S.hurt(); $('#heroMsg').textContent = ok ? `「${b.dataset.n}」升到 Lv ${mowRaw(k) + 1}` : w; renderHeroes(); });
  renderQuests(); renderBlade(); renderCars();
}
function renderCars() {
  const cur = carId(), own = STORE.cars || [], CP = (typeof CARPIC !== 'undefined' && CARPIC) || {};
  $('#carList').innerHTML = `<div class="sect">車型（只換外觀，不影響數值）</div><div class="cars">${CARS.map(c => { const o = c.id === 'mower' || own.includes(c.id); return `<button class="car${cur === c.id ? ' on' : ''}${o ? '' : ' lk'}" data-c="${c.id}">${CP[c.id] ? `<img src="${CP[c.id]}" alt="">` : ''}<span>${c.n}</span><small>${cur === c.id ? '使用中' : o ? '點一下換上' : `${c.price} 金幣`}</small></button>`; }).join('')}</div><div class="sect">割草機升級</div>`;
  $('#carList').querySelectorAll('.car').forEach(b => b.onclick = () => { const id = b.dataset.c, C0 = CARS.find(x => x.id === id), had = id === 'mower' || (STORE.cars || []).includes(id), ok = carBuy(id); ok ? (had ? AU.S.level() : AU.S.evolve()) : AU.S.hurt(); $('#heroMsg').textContent = ok ? `換上「${C0.n}」` : `金幣不夠，還差 ${C0.price - (STORE.coins || 0)}`; renderCars(); renderGarage(); });
  const all = MOW.filter(m => !['edge', 'rack'].includes(m.k));
  $('#mowList').innerHTML = all.map(m => { const lv = mowRaw(m.k), MX = mowMax(m.k), mx = lv >= MX; return `<div class="blc"><h4>${m.n.replace(/（.*?）/, '')}<em style="color:#7ee3ff">Lv ${lv}/${MX}</em></h4><div class="skd">${m.d}</div>${mx ? '<button class="ubtn mx" disabled>已滿級</button>' : `<button class="ubtn${upOk(m.k) ? '' : ' no'}" data-k="${m.k}"><span>${ICON.coin}${mowCost(m.k)}</span></button>`}</div>`; }).join('');
  $('#mowList').querySelectorAll('.ubtn[data-k]').forEach(b => b.onclick = () => { const ok = mowBuy(b.dataset.k); ok ? AU.S.level() : AU.S.hurt(); $('#heroMsg').textContent = ok ? '升級了' : `金幣不夠，還差 ${mowCost(b.dataset.k) - (STORE.coins || 0)}`; renderHeroes(); });
}
function renderBlade() {
  const f = mowRaw('forge'), mx = f >= mowMax('forge'), n = upNeed('forge'), hl = 1 + mowRaw('h_' + hero().id), t0 = Math.max(Math.min(BT_FREE, tierOfLv(hl)), btOwned()), T = BLADE_TIER[t0], nt = t0 + 1, np = BT_PRICE[nt], nfree = nt <= BT_FREE;
  const row = (k, nm, eff) => { const l = mowRaw(k), m = l >= mowMax(k), c = mowCost(k); return `<div class="blc"><h4>${nm}<em style="color:#7ee3ff">Lv ${l}/${mowMax(k)}</em></h4><div class="skd">${eff}</div>${m ? '<button class="ubtn mx" disabled>已滿級</button>' : `<button class="ubtn${upOk(k) ? '' : ' no'}" data-k="${k}"><span>${ICON.coin}${c}</span></button>`}</div>`; };
  $('#bladeList').innerHTML = `<div class="blc"><h4>刀片鍛造<em style="color:${T[2]}">Lv ${f}/18</em></h4><div class="tiers">${BLADE_TIER.map((x, i) => `<i class="${i <= t0 ? 'on' : ''}" style="${i <= t0 ? `background:${x[2]};color:${x[2]}` : ''}"></i>`).join('')}</div><div class="skd">${'現在的刀'}：<b>${T[0]}</b>${nt < BLADE_TIER.length ? `<br>${'下一階'}：<b style="color:${BLADE_TIER[nt][2]}">${BLADE_TIER[nt][0]}</b> · ${nfree ? `${'英雄升到'} Lv ${nt * 4 + 1} ${'免費換'}，${'或花金幣提早換'}` : `${'只能用金幣升級'}`}` : ''}<br>${'鍛造'}：${'每級刀片傷害 +6%'}（+${f * 6}%）</div>${nt < BLADE_TIER.length ? `<button class="ubtn bk${(STORE.coins || 0) >= np ? '' : ' no'}" data-bt="1"><span>${'升到'} ${BLADE_TIER[nt][0]}　${ICON.coin}${np.toLocaleString('en-US')}</span><small>${'金幣不夠可以到商店買金幣'}</small></button>` : '<button class="ubtn mx" disabled>MAX</button>'}<div class="skd"></div>${mx ? '<button class="ubtn mx" disabled>已鍛到最高</button>' : `<button class="ubtn${upOk('forge') ? '' : ' no'}" data-k="forge"><span>鍛造　${ICON.coin}${n.coins}</span><small>刀片傷害 +${f * 6}% → +${(f + 1) * 6}%</small></button>`}</div>` + row('edge', '磨刀石', '刀片傷害 +10%／級') + row('rack', '刀架', '開局多帶 6 片刀／級');
  $('#bladeList').querySelectorAll('.ubtn[data-bt]').forEach(b => b.onclick = () => { const ok = btBuyNext(); ok ? AU.S.evolve() : AU.S.hurt(); $('#heroMsg').textContent = ok ? '升級了' : '金幣不夠，可以到商店的「金幣」頁買'; renderHeroes(); });
  $('#bladeList').querySelectorAll('.ubtn[data-k]').forEach(b => b.onclick = () => { const ok = mowBuy(b.dataset.k); ok ? AU.S.level() : AU.S.hurt(); $('#heroMsg').textContent = ok ? '升級了' : `金幣不夠，還差 ${mowCost(b.dataset.k) - (STORE.coins || 0)}`; renderHeroes(); });
}
$('#heroSeg').querySelectorAll('button').forEach((b, i) => b.onclick = () => { AU.S.streak(0); setSeg(i); });
function openHero(seg, view) { AU.init(); heroView = view >= 0 ? view : -1; $('#heroMsg').textContent = ''; renderGarage(); renderHeroes(); setSeg(seg); show('#heroov', true); }
$('#btnCar').onclick = () => openHero(2); // v2.35：首頁直接進車庫（警車、校車…）
$('#btnUp').onclick = () => openHero(QUEST.some(Q => qs(Q.k).n >= questNeed(Q)) ? 3 : 0); // 有任務可領就直接開任務分頁
$('#btnSet').onclick = () => { refreshSet(); show('#setSheet', true); }; $('#btnPSet').onclick = () => { refreshSet(); show('#setSheet', true); }; $('#setClose').onclick = () => show('#setSheet', false);
$('#btnDaily').onclick = () => openDaily(); $('#dailyClose').onclick = () => { show('#dailySheet', false); refreshTitle(); }; $('#dailyGet').onclick = () => { const R = dailyClaim(); if (R) { AU.S.chest(); $('#dailyMsg').textContent = '拿到 ' + rewardText(R); } renderDaily(); renderGarage(); };
$('#btnPack').onclick = () => { AU.init(); shopRun = false; setShTab(0); renderShop(); show('#shopov', true); };
function renderLang() { $('#langRow').innerHTML = LANGS.map(([k, n]) => `<button class="chip${LANG === k ? ' on' : ''}" data-l="${k}">${n}</button>`).join(''); $('#langRow').querySelectorAll('button').forEach(b => b.onclick = () => { if (b.dataset.l === LANG) return; setLang(b.dataset.l); if (G.state === 'title') { location.reload(); return; } relang(); }); }
// v2.38：局內換語言立即整個介面換掉：靜態文字從原文重翻、所有快取的 HUD 文字作廢重畫、開著的面板重新產生
function relang() { translateDom(); uiHero = null; uiTeam = ''; uiItems = ''; uiVsH = ''; lastHud = ''; uiGoal = ''; uiSkLv = ''; hudCoin = -1; uiCov = -1; uiStage = 0; uiSay = 0; uiPerk = 0; slotsDirty = true; renderLang(); try { if (!$('#shopov').classList.contains('hidden')) renderShop(); } catch (e) { } try { if (!$('#rshopov').classList.contains('hidden')) renderPause(); } catch (e) { } try { if (!$('#heroov').classList.contains('hidden')) renderHeroes(); } catch (e) { } try { hud(); } catch (e) { } translateDom(); }
renderLang(); show('#optRate', !!NAT); $('#optRate').onclick = () => nat('rate');
$('#optHow').onclick = () => { show('#setSheet', false); show('#howSheet', true); }; $('#howClose').onclick = () => show('#howSheet', false);

$('#heroClose').onclick = () => { show('#heroov', false); refreshTitle(); if (G.state === 'path') { rebase(); pathPrep(); uiTeam = ''; } };
$('#pathUp').onclick = () => { show('#trainSheet', false); openHero(0); }; $('#pathShop').onclick = () => { shopRun = false; renderShop(); show('#shopov', true); };
let pathSel = -1, pathAnim = 0;
function pathStep(n) { ['#pathS1', '#pathS2', '#pathS3'].forEach((q, i) => show(q, i === n)); $('#pathSteps').querySelectorAll('i').forEach((e, i) => { e.className = i === n ? 'on' : i < n ? 'done' : ''; }); }
function pathStat(k) { const bank = Math.round((V2.stageBank || 0) * k); $('#pathStat').innerHTML = `<div class="pcell"><b>${Math.round((V2.stageRaw || 0) * k)}</b>本關金幣</div><div class="pcell"><b>×${V2.mult}</b>倍率</div><div class="pcell big2"><b>+${bank}</b>入帳金幣</div><div class="pcell"><b>${mmss(V2.stageTime || 0)}</b>用時</div><div class="pcell"><b>${Math.round((V2.stageKills || 0) * k)}</b>割掉雜草</div><div class="pcell"><b>${(STORE.coins || 0) - (V2.stageBank || 0) + bank}</b>金幣總數</div><div class="pcell"><b>${cardN()}</b>復活卡</div>`; }
function pathCount() { const t0 = performance.now(), D = 1000, fin = () => { cancelAnimationFrame(pathAnim); pathAnim = 0; pathStat(1); const b = $('#pathGo1'); if (b.disabled) { b.disabled = false; AU.S.chest(); animate(b, { scale: [{ to: 1.12, duration: 120 }, { to: 1, duration: 360, ease: 'outElastic(1,.5)' }] }); } }; cancelAnimationFrame(pathAnim); $('#pathGo1').disabled = true; pathStat(0); $('#pathStat').onclick = fin; const step = now => { const k = Math.min(1, (now - t0) / D); if (k >= 1) return fin(); pathStat(1 - Math.pow(1 - k, 3)); pathAnim = requestAnimationFrame(step); }; pathAnim = requestAnimationFrame(step); }
let trainHero = null;
// 過關第三步「整備」：三個入口（技能訓練、刀片鍛造、商店），各開一個小視窗；不想弄就直接出發
function pathPrep() { if (pathSel < 0) return; $('#pathSteps').querySelectorAll('i')[1].textContent = `2 ${PATH[pathSel].n}路線 ✓`; $('#prepCoin').textContent = STORE.coins || 0;
  $('#hubTrainI').style.backgroundImage = `url(${PORTRAIT[V2.hero.id]})`; $('#hubForgeI').innerHTML = ICON.disc || ''; $('#hubShopI').innerHTML = ICON.leg || '';
  $('#hubTrainS').innerHTML = skHalf() ? '<em>第一次升級半價</em>' : bookN() ? `有 ${bookN()} 本技能書` : '花金幣升技能等級'; $('#hubForgeS').textContent = W.knife ? `${BLADE_TIER[baseTier()][0]} ${baseTier() + 1}/${BLADE_TIER.length} 階 · ${bladeTotal()} 片刀` : '還沒有刀片';
  if (!$('#trainSheet').classList.contains('hidden')) renderTrain(); if (!$('#forgeSheet').classList.contains('hidden')) renderForge(); }
function costBtn(c, attr, half) { const no = (STORE.coins || 0) < c; return no ? `<button class="tb no" ${attr}>還差 ${c - (STORE.coins || 0)} 金幣</button>` : `<button class="tb" ${attr}><span>${ICON.coin}${c}${half ? `<s>${c * 2}</s>` : ''}</span></button>`; }
function renderTrain() { const T = (V2.team || []).map(t => t.H); if (!trainHero || !T.includes(trainHero)) trainHero = V2.hero; const h = trainHero, bk = bookN(), half = skHalf(), CL = ['k1', 'k2', 'k3', 'k5'];
  $('#trainInfo').innerHTML = `${ICON.coin}<b>${STORE.coins || 0}</b>${bk ? `技能書 <b>${bk}</b> 本` : ''}${half ? '<em>第一次升級半價</em>' : ''}`;
  $('#trainHeroes').innerHTML = T.length > 1 ? T.map((x, i) => `<button class="tm${x === h ? ' on' : ''}" data-i="${i}" style="background-image:url(${PORTRAIT[x.id]})" aria-label="${x.n}"></button>`).join('') : '';
  const cols = ['#ffd84a', '#7dff9a', '#ff5a6a', '#7ec8ff'];
  $('#trainList').innerHTML = '<div class="trg">' + SK_ORDER.map(i => { const I = skInfo(h, i), k = skKey(i, h), l = mowRaw(k), mx = l >= SK_MAX, n = upNeed(k), band = ((l + 1) % 5) / 5 * 100;
    const btn = mx ? `<button class="ubtn mx" disabled>已滿 Lv 30</button>` : n.books ? `<button class="ubtn bk tb${upOk(k) ? '' : ' no'}" data-k="${k}" data-n="${I.n}"><span>突破　技能書 ${n.books}</span><small>${ICON.coin}${n.coins}</small></button>` : `<button class="ubtn tb${upOk(k) ? '' : ' no'}" data-k="${k}" data-n="${I.n}"><span>${half ? `<s style="opacity:.6">${Math.round(n.coins * 2)}</s> ` : ''}${ICON.coin}${n.coins}</span><small>Lv ${l + 1} → ${l + 2}</small></button>`;
    return `<div class="skt${I.ult ? ' ult' : ''}"><div class="skh"><i style="background:${cols[i]}33;color:${cols[i]}">${I.n.slice(0, 1)}</i>${I.n}${I.ult ? '<u>大招</u>' : ''}<em>Lv ${l + 1}</em></div><div class="pb"><i style="width:${mx ? 100 : band}%;background:${cols[i]}"></i></div>${btn}</div>`; }).join('') + '</div>';
  const pp = [PID + 'books3', PID + 'books10'].filter(p => IAPP[p]); $('#trainPay').innerHTML = pp.length ? '技能書（突破用）：' + pp.map(p => `<button class="chip pay" data-p="${p}">${PROD[p].books} 本　${IAPP[p]}</button>`).join('') : '';
  $('#trainHeroes').querySelectorAll('.tm').forEach(b => b.onclick = () => { trainHero = T[+b.dataset.i]; AU.S.streak(0); renderTrain(); });
  $('#trainList').querySelectorAll('button.tb').forEach(b => b.onclick = () => { const k = b.dataset.k, nd = upNeed(k), ok = skBuy(k); if (!ok) toast((STORE.coins || 0) < nd.coins ? `金幣不夠，還差 ${nd.coins - (STORE.coins || 0)}` : `技能書不夠，突破要 ${nd.books} 本`); ok ? AU.S.level() : AU.S.hurt(); if (ok) toast(`「${b.dataset.n}」升到 Lv ${mowRaw(k) + 1}，威力 +${mowRaw(k) * 8}%`); pathPrep(); });
  $('#trainPay').querySelectorAll('.pay').forEach(b => b.onclick = () => iapBuy(b.dataset.p)); }
function renderForge() { const t = bladeTier(), tp = V2.temper % 3, fc = forgeCost(), rc = refillCost();
  const bt = baseTier(); $('#forgeInfo').innerHTML = `${ICON.coin}<b>${STORE.coins || 0}</b>${W.knife ? `${BLADE_TIER[bt][0]} ${bt + 1}/${BLADE_TIER.length} 階 · 進度 ${tp}/3 · 刀片傷害 +${V2.temper * 10}% · ${bladeTotal()} 片刀` : ''}`;
  const rows = [];
  if (W.knife) { rows.push(`<div class="trow k5"><b>鍛造</b><p><strong>刀片傷害 +10%</strong>每關 1 次</p>${forgeOk() ? costBtn(fc, 'data-a="forge"') : `<span class="tb max">${V2.forgeAt === V2.seg ? '本關已鍛造' : '已鍛到頂'}</span>`}</div>`);
    rows.push(`<div class="trow k2"><b>補刀</b><p><strong>+12 片刀</strong>現在 ${bladeTotal()} 片 · 每關 1 次</p>${refillOk() ? costBtn(rc, 'data-a="refill"') : '<span class="tb max">本關已補刀</span>'}</div>`); }
  for (const [k, n, d] of [['edge', '磨刀石', '刀片傷害 +10%'], ['rack', '刀架', '開場多帶 6 片刀']]) { const l = mowRaw(k), mx = l >= mowMax(k); rows.push(`<div class="trow"><b>${n}</b><p><strong>Lv ${l}${mx ? '' : ' → ' + (l + 1)}</strong>${d} · 永久</p>${mx ? '<span class="tb max">滿級</span>' : costBtn(mowCost(k), `data-a="mow" data-k="${k}"`)}</div>`); }
  $('#forgeList').innerHTML = rows.join('');
  $('#forgeList').querySelectorAll('button.tb').forEach(b => b.onclick = () => { const a = b.dataset.a, ok = a === 'forge' ? forge() : a === 'refill' ? refill() : mowBuy(b.dataset.k); ok ? AU.S.level() : AU.S.hurt(); if (ok) { if (a === 'mow') rebase(); slotsDirty = true; toast(a === 'forge' ? `鍛造完成：刀片傷害 +${V2.temper * 10}%，現在 ${BLADE_TIER[baseTier()][0]} ${baseTier() + 1}/${BLADE_TIER.length} 階` : a === 'refill' ? `補了 12 片刀，現在 ${bladeTotal()} 片` : '升級了'); } pathPrep(); }); }
$('#hubTrain').onclick = () => { AU.S.streak(0); renderTrain(); show('#trainSheet', true); }; $('#trainClose').onclick = () => show('#trainSheet', false);
$('#hubForge').onclick = () => { AU.S.streak(0); renderForge(); show('#forgeSheet', true); }; $('#forgeClose').onclick = () => show('#forgeSheet', false);
function openPathNext() { const nb = bossOf(stageNo()), ty = BTY[nb.ty || 0], T = V2.team || [], j = T.findIndex(t => HVS[t.H.id] === (nb.ty || 0) && !t.dead), li = HERO.findIndex((h, i) => HVS[h.id] === (nb.ty || 0) && !heroOpen(i)), lp = li >= 0 ? PID + 'hero.' + HERO[li].id : '';
  const need = stagePower(V2.seg || 0), mine = myPower(), low = mine < need; $('#pathNext').innerHTML = `下一關首領「${bossName(stageNo())}」是<b>${ty.n}</b>，帶 <b>${bossTotal(V2.seg)}</b> 片刀（你現在 ${bladeTotal()} 片）<br>${'刀的系別'}：<b style="color:${BFAM[bossOf(stageNo()).fam || 0].c}">${BFAM[bossOf(stageNo()).fam || 0].n}</b> · ${'克制牠的是'} <b style="color:${BFAM[((bossOf(stageNo()).fam || 0) + 4) % 5].c}">${BFAM[((bossOf(stageNo()).fam || 0) + 4) % 5].n}</b>${'：打首領時地上會出現這一系的附魔道具'}<br>${ty.d}<br><span class="pwline ${low ? 'warn' : 'ok'}">推薦戰力 <b>${need}</b> · 你的戰力 <b>${mine}</b>${low ? '　戰力不足，下一步記得升級技能、鍛造刀片' : ''}</span>` + (j >= 0 ? `<br>隊伍裡的「${T[j].H.n}」剋制牠（傷害 +30%）${j === V2.cur ? '' : '，可以換他上場'}` : li >= 0 && IAPP[lp] && T.length < TEAM_MAX ? `<br>「${HERO[li].n}」剋制牠（傷害 +30%）<button class="chip pay" id="pathHeroPay" data-p="${lp}">解鎖並馬上加入隊伍　${IAPP[lp]}</button>` : '');
  const hb = $('#pathHeroPay'); if (hb) hb.onclick = () => iapBuy(hb.dataset.p); }
function openPath() { if (!__TAP__ && V2.revAsk) { V2.revAsk = false; setTimeout(() => nat('review'), 1800); } /* 過關成就時刻：叫系統評分（在殼裡才有，網頁版沒有） */ const nb = bossOf(stageNo()); pathSel = -1; trainHero = null; $('#pathSteps').querySelectorAll('i')[1].textContent = '2 選路線'; $('#pathov .say').textContent = `第 ${V2.seg} 關 過關！` + (V2.chapCoin ? `第 ${V2.chapN} 章完成` : ''); pathStep(0); pathCount();
  openPathNext();
  $('#pathBtns').innerHTML = PATH.map((p, i) => `<button class="shi" data-i="${i}" style="${(nb.ty || 0) === i ? 'outline:3px solid var(--gold)' : ''}"><div><b>${p.n}路線 Lv ${V2.path[i]} → ${V2.path[i] + 1}${(nb.ty || 0) === i ? '（剋制下一個首領）' : ''}</b><p>${p.d}</p></div><span>選</span></button>`).join('');
  $('#pathBtns').querySelectorAll('.shi').forEach(b => b.onclick = () => { pathSel = +b.dataset.i; AU.S.level(); pathPrep(); pathStep(2); });
  show('#pathov', true); }
$('#pathGo1').onclick = () => { pathStep(1); AU.S.streak(0); animate('#pathBtns .shi', { y: { from: 40, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(80), duration: 320, ease: 'outBack(1.5)' }); };
$('#pathStart').onclick = () => { if (pathSel < 0) return; const i = pathSel; pathSel = -1; show('#trainSheet', false); show('#forgeSheet', false); show('#pathov', false); pathPick(i); AU.S.evolve(); callout(PATH[i].n + '路線 +1', 3, PATH[i].d); };
function renderQuests() { $('#questList').innerHTML = QUEST.map(Q => { const q = qs(Q.k), need = questNeed(Q), ok = q.n >= need; return `<button class="shi${ok ? '' : ' no'}" data-k="${Q.k}"><div><b>${Q.n} Lv ${q.lv + 1}</b><p>${Math.min(q.n, need)} / ${need}</p></div><span>${ok ? '領 ' : ''}${ICON.coin}${questCoin(Q)}</span></button>`; }).join('');
  $('#questList').querySelectorAll('.shi').forEach(b => b.onclick = () => { const c = questClaim(b.dataset.k); c ? AU.S.chest() : AU.S.hurt(); $('#heroMsg').textContent = c ? `任務完成，拿到 ${c} 金幣` : '還沒達標'; if (__TAP__ && c) $('#heroMsg').textContent += '、' + rewardText(SpinTap.questExtra(b.dataset.k)); renderHeroes(); }); }
function renderShop() {
  $('#shCoin').textContent = STORE.coins || 0; const bo = STORE.boost || {}, own = STORE.paints || [0], cur = STORE.paint || 0;
  if (__TAP__) tapShop(); else { iapEnsure(); show('#shPayT', false); show('#shPay', !!NAT); setTimeout(() => setShTab(shTab)); const sp = $('#shPay');
    sp.innerHTML = payBlock([PID + 'starter', PID + 'revive5', PID + 'revive20', PID + 'xbooks5', PID + 'xbooks20', PID + 'books3', PID + 'books10']); { const sc = $('#shCoins'); sc.innerHTML = NAT ? payBlock([PID + 'coins1', PID + 'coins2', PID + 'coins3']) : '<p class="note">' + '金幣包只在 App 版提供' + '</p>'; sc.querySelectorAll('.shi.pay[data-p]').forEach(b => b.onclick = () => iapBuy(b.dataset.p)); sc.querySelectorAll('.iapretry').forEach(b => b.onclick = () => { iapT = 0; iapEnsure(); b.querySelector('p').textContent = '連線中…'; }); } sp.querySelectorAll('.shi.pay[data-p]').forEach(b => b.onclick = () => iapBuy(b.dataset.p)); sp.querySelectorAll('.iapretry').forEach(b => b.onclick = () => { iapT = 0; iapEnsure(); b.querySelector('p').textContent = '連線中…'; }); }
  $('#shItems').innerHTML = ITEM.map((it, i) => { if (it.bagOnly) return ''; const n = itemN(i), full = n >= ITEM_MAX, no = (STORE.coins || 0) < it.price; return `<button class="shi${full ? ' had' : no ? ' no' : ''}" data-i="${i}">${ICON[it.ic]}<div><b>${it.n}<em>持有 ${n}/${ITEM_MAX}</em></b><p>${it.d} · 冷卻 ${it.cd} 秒</p></div><span>${full ? '已滿' : ICON.coin + it.price}</span></button>`; }).join('');
  $('#shItems').querySelectorAll('.shi').forEach(b => b.onclick = () => { const i = +b.dataset.i, it = ITEM[i], ok = itemBuy(i); ok ? AU.S.chest() : AU.S.hurt(); renderShop(); $('#shMsg').textContent = ok ? `買了「${it.n}」，現在有 ${itemN(i)} 個` : itemN(i) >= ITEM_MAX ? `「${it.n}」最多帶 ${ITEM_MAX} 個` : `金幣不夠，還差 ${it.price - (STORE.coins || 0)}。打一局可以賺金幣`; });
  $('#shList').innerHTML = SHOP.map((it, i) => { const had = (it.boost && bo[it.boost]) || (it.can && !it.can()), no = (STORE.coins || 0) < it.price; return `<button class="shi${had ? ' had' : no ? ' no' : ''}" data-i="${i}"><div><b>${it.n}</b><p>${it.d}</p></div><span>${had ? (it.can ? '明天再來' : '已買') : ICON.coin + it.price}</span></button>`; }).join('');
  $('#shPaint').innerHTML = PAINT.map((p, i) => { const c = p[1] || [1.6, .3, .3], o = own.includes(i); return `<button class="shp${cur === i ? ' on' : ''}${!o && (STORE.coins || 0) < p[2] ? ' no' : ''}" data-p="${i}"><i style="background:rgb(${Math.min(255, c[0] * 130) | 0},${Math.min(255, c[1] * 130) | 0},${Math.min(255, c[2] * 130) | 0})"></i><b>${p[0]}</b><span>${cur === i ? '使用中' : o ? '換上' : ICON.coin + p[2]}</span></button>`; }).join('');
  $('#shList').querySelectorAll('.shi').forEach(b => b.onclick = () => { const it = SHOP[+b.dataset.i], ok = shopBuy(it); ok ? AU.S.chest() : AU.S.hurt(); renderShop(); $('#shMsg').textContent = ok ? `買了「${it.n}」` : it.can && !it.can() ? '今天已經買過，明天再來' : (STORE.boost || {})[it.boost] ? '這個已經買了，下一局會用掉' : `金幣不夠，還差 ${it.price - (STORE.coins || 0)}。打一局可以賺金幣`; if (ok) animate('#shCoin', { scale: [{ to: 1.4, duration: 80 }, { to: 1, duration: 300, ease: 'outBack(2)' }] }); });
  { const cur = carId(), own = STORE.cars || [], CP = (typeof CARPIC !== 'undefined' && CARPIC) || {}; /* v2.37：商店「車型」頁：警車、校車、消防車…（只換外觀） */
    $('#shCars').innerHTML = `<div class="cars">${CARS.map(c => { const o = c.id === 'mower' || own.includes(c.id); return `<button class="car${cur === c.id ? ' on' : ''}${o ? '' : ' lk'}" data-c="${c.id}">${CP[c.id] ? `<img src="${CP[c.id]}" alt="">` : ''}<span>${c.n}</span><small>${cur === c.id ? '使用中' : o ? '點一下換上' : `${c.price} 金幣`}</small></button>`; }).join('')}</div>`;
    $('#shCars').querySelectorAll('.car').forEach(b => b.onclick = () => { const id = b.dataset.c, C0 = CARS.find(x => x.id === id), had = id === 'mower' || (STORE.cars || []).includes(id), ok = carBuy(id); ok ? (had ? AU.S.level() : AU.S.evolve()) : AU.S.hurt(); $('#shMsg').textContent = ok ? `換上「${C0.n}」` : `金幣不夠，還差 ${C0.price - (STORE.coins || 0)}`; renderShop(); try { renderGarage(); } catch (e) { } }); }
  { const sb = $('#shBlade'), t0 = Math.min(BT_MAX, permTier()), T = BLADE_TIER[t0], nt = t0 + 1, N = BLADE_TIER[nt]; /* v2.38：商店放一張「升級寶刀」卡，點了直接去升級頁的刀片鍛造（局內商店不顯示） */
    if (sb) { show('#shBlade', !shopRun); sb.innerHTML = `<button class="shi" id="shBladeGo" style="border-color:${(N || T)[2]}">${ICON.disc || ''}<div><b>${'升級寶刀'}</b><p>${'現在的刀'}：<b style="color:${T[2]}">${T[0]}</b>${N ? ` → ${'下一階'}：<b style="color:${N[2]}">${N[0]}</b>` : ` · ${'已經是最強的刀'}`}</p></div><span>${N ? ICON.coin + BT_PRICE[nt] : 'MAX'}</span></button>`;
      $('#shBladeGo').onclick = () => { show('#shopov', false); openHero(1); }; } }
  if (shopRun && P) { $('#shCoin').textContent = P.coins; $('#shItemsT').textContent = '用這一局撿到的金幣買，馬上生效'; show('#shListT', false); show('#shList', false);
    const dd = teamDead(), rvRow = dd.length ? `<button class="shi rvt${cardN() > 0 && reviveLeft() > 0 ? '' : ' no'}" data-rv="1">${ICON.heart || ''}<div><b>${'救回倒下的隊友'}</b><p>${dd.map(x => x.H.n).join('、')} · ${'用 1 張復活卡，回到半血'}</p></div><span>${'復活卡'} ${cardN()}</span></button>` : '';
    $('#shItems').innerHTML = rvRow + MENU.map((it, i) => `<button class="shi${P.coins < it.price ? ' no' : ''}" data-i="${i}">${ICON[it.ic] || ''}<div><b>${it.n}</b><p>${it.d}</p></div><span>${ICON.coin}${it.price}</span></button>`).join('');
    $('#shItems').querySelectorAll('.shi').forEach(b => b.onclick = () => { if (b.dataset.rv) { const ok = reviveTeammate(); ok ? AU.S.level() : AU.S.hurt(); $('#shMsg').textContent = ok ? '隊友回來了' : (cardN() <= 0 ? (__TAP__ ? '復活卡用完了，可以在商店看視頻領' : '復活卡用完了，可以在「特惠」買') : '這一局的復活次數用完了'); uiTeam = ''; renderShop(); return; } const ok = menuBuy(+b.dataset.i); ok ? AU.S.chest() : AU.S.hurt(); slotsDirty = true; hudCoin = -1; renderShop(); }); }
  else { $('#shItemsT').textContent = '道具（放進物品格，局內點一下就用）'; show('#shListT', true); show('#shList', true); }
  $('#shPaint').querySelectorAll('.shp').forEach(b => b.onclick = () => { const ok = paintBuy(+b.dataset.p); ok ? AU.S.level() : AU.S.hurt(); renderShop(); $('#shMsg').textContent = ok ? `換上「${PAINT[+b.dataset.p][0]}」` : `金幣不夠，還差 ${PAINT[+b.dataset.p][2] - (STORE.coins || 0)}`; });
}
$('#btnShop').onclick = () => { AU.init(); shopRun = false; renderShop(); show('#shopov', true); animate('#shopov .shi, #shopov .shp', { y: { from: 30, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(40), duration: 300, ease: 'outBack(1.5)' }); };
$('#shClose').onclick = () => { show('#shopov', false); if (shopRun) { shopRun = false; if (rshopFromPlay) resumeGame(); return; } refreshTitle(); if (G.state === 'path') { pathPrep(); uiItems = ''; } };
if (!__TAP__) $('#shRestore').onclick = async () => { payMsg('向 App Store 查詢買過的東西…'); const r = await nat('restore'); payMsg(r.ok ? '查詢完成：買過的英雄會自動回來' : '現在連不上 App Store，晚點再試'); };
let PART = null;
function showPart() {
  PART = openPart(); if (!PART) return endParts();
  const q = PART.q, c = $('#partCard'); c.style.setProperty('--q', QUAL_C[q]);
  $('#pQ').textContent = QUAL_N[q]; $('#pN').textContent = PART_N[PART.type]; $('#pV').textContent = '+' + PART.val;
  const d = PART.val - PART.cur; $('#pD').innerHTML = `裝上後每一局開場<b>${PART_S[PART.type]} +${PART.val}</b><br>現在裝的是 +${PART.cur} ${d > 0 ? `<b class="up">▲ ${d}</b>` : d < 0 ? `<b class="dn">▼ ${-d}</b>` : '（一樣）'}`;
  $('#pLeft').textContent = `還有 ${meta().opens} 箱 · 拆掉可得 ${OMETA.expR[q].reduce((a, b) => a + b, 0)} 經驗`;
  $('#pEquip').className = 'big ' + (d > 0 ? 'gold' : 'blue'); $('#pScrap').className = 'big ' + (d > 0 ? 'blue' : 'gold');
  AU.S.part(q);
  animate(c, { scale: [{ from: .2, to: 1.12, duration: 240, ease: 'outBack(2.5)' }, { to: 1, duration: 300, ease: 'outElastic(1,.5)' }], rotate: { from: rnd(-14, 14), to: 0, duration: 420, ease: 'outBack(2)' } });
}
function endParts() { show('#partov', false); PART = null; saveStore(); refreshTitle(); }
$('#btnParts').onclick = () => { AU.init(); if (meta().opens <= 0) return; show('#partCard', true); show('#partlog', false); show('#pBtns', true); show('#pDone', false); show('#partov', true); showPart(); };
$('#pEquip').onclick = () => { if (!PART) return; equipPart(PART); AU.S.click(); showPart(); };
$('#pScrap').onclick = () => { if (!PART) return; const r = scrapPart(PART); if (r.ups) AU.S.level(); else AU.S.click(); showPart(); };
$('#pAuto').onclick = () => { // 變強就裝，否則拆掉換經驗
  let o = PART, up = 0, lv = 0, xp = 0, n = 0, best = 0; const lv0 = meta().lv;
  while (o) { n++; if (o.val > o.cur) { equipPart(o); up++; } else { const r = scrapPart(o); xp += r.xp; lv += r.ups; } if (o.q > best) best = o.q; o = openPart(); }
  PART = null; show('#partCard', false); show('#pBtns', false); show('#pDone', true); show('#partlog', true); $('#pLeft').textContent = '';
  $('#partlog').innerHTML = `開了 <b>${n}</b> 箱<br>裝上更好的零件 <b>${up}</b> 個<br>拆掉換得 <b>${xp}</b> 經驗${lv ? `<br>等級 LV ${lv0} → <b>LV ${meta().lv}</b>` : ''}<br>最高品質：<b style="color:${QUAL_C[best]}">${QUAL_N[best]}</b>`;
  if (lv) AU.S.level(); AU.S.part(best);
};
$('#pClose').onclick = endParts;
$('#optSnd').onclick = () => { AU.on = !AU.on; refreshSet(); if (AU.on) AU.S.click(); };
$('#optMus').onclick = () => { AU.mus = !AU.mus; refreshSet(); };
$('#optFx').onclick = () => { STORE.fx = STORE.fx === 'lite' ? 'full' : 'lite'; saveStore(); doResize(); refreshSet(); };
$('#optQ').onclick = () => { STORE.q = STORE.q === 'eco' ? 'std' : STORE.q === 'std' ? 'hd' : 'eco'; saveStore(); doResize(); refreshSet(); };
$('#btnStart').onclick = () => { AU.init(); if (saveList().length) openSaves(); else startRun(false); };
$('#btnNew').onclick = () => startRun(false);
function openSaves() { let ov = $('#saveov'); if (!ov) { ov = document.createElement('div'); ov.id = 'saveov'; ov.className = 'ov hidden'; document.body.appendChild(ov); }
  const L = saveList(), d = ms => { try { const x = new Date(ms); return (x.getMonth() + 1) + '/' + x.getDate() + ' ' + String(x.getHours()).padStart(2, '0') + ':' + String(x.getMinutes()).padStart(2, '0'); } catch (e) { return ''; } };
  ov.innerHTML = `<div class="svbox"><div class="svh"><b>${'選擇存檔'}</b><button class="svx" aria-label="close">✕</button></div><div class="svl">${L.map(R => { const H = HERO.find(h => h.id === R.hero) || HERO[0]; return `<div class="svi"><img src="${PORTRAIT[H.id]}" alt=""><div class="svt"><b>${H.n}</b><small>${'第'} ${R.seg + 1} ${'關'} · ${'擊殺'} ${R.kills || 0} · ${d(R.when)}</small></div><button class="svgo" data-id="${R.id}">${'讀取'}</button><button class="svdel" data-id="${R.id}" aria-label="delete">🗑</button></div>`; }).join('')}</div><button class="big gold svnew">${'新的一局'}<small>${'存檔會留著'}${L.length >= SAVE_MAX ? ' · ' + '存檔滿了，最舊的會被取代' : ''}</small></button></div>`;
  ov.querySelector('.svx').onclick = () => show('#saveov', false);
  ov.querySelectorAll('.svgo').forEach(b => b.onclick = () => { if (saveUse(+b.dataset.id || b.dataset.id)) { show('#saveov', false); startRun(true); } });
  ov.querySelectorAll('.svdel').forEach(b => b.onclick = () => { saveDelete(+b.dataset.id || b.dataset.id); AU.S.hurt(); if (saveList().length) openSaves(); else { show('#saveov', false); refreshTitle(); } });
  ov.querySelector('.svnew').onclick = () => { show('#saveov', false); startRun(false); };
  translateDom(); show('#saveov', true); }
$('#btnSaveQuit').onclick = () => { show('#pause', false); try { bankRunCoins(); runSave(); } catch (e) { } toast(`${'已存檔'}：${'下次從第'} ${(STORE.run ? STORE.run.seg : 0) + 1} ${'關開頭繼續'}${V2.bankedNow ? ` · +${V2.bankedNow} ${'金幣'}` : ''}`); V2.bankedNow = 0; toTitle(); };
$('#btnAgain').onclick = () => startRun();
$('#btnMenu').onclick = () => toTitle();
function toTitle() { if (window.__langReload) { location.reload(); return; } G.state = 'title'; ['#items', '#team', '#setSheet', '#blink', '#sk2', '#sk3', '#sk4', '#rshopov', '#guideov', '#trainSheet', '#forgeSheet', '#shopBtn', '#hud', '#horn', '#sos', '#heroov', '#flee', '#bosswarn', '#bossbar', '#shopov', '#retreatov', '#result', '#pause', '#levelup', '#boxov', '#reviveov', '#pathov'].forEach(s => show(s, false)); show('#title', true); hideStreak(); refreshTitle(); AU.music(false); }
function hideStreak() { const se = $('#streak'); if (se) { se.style.opacity = 0; } uiSt = 0; }
function startRun(resume) { if (__TAP__) SpinTap.newRun();
  AU.init(); AU.music(true); if (resume && STORE.run) STORE.heroId = STORE.run.hero; else runDetach(); V2.runSaved = false;
  ['#title', '#retreatov', '#result', '#pause', '#levelup', '#boxov', '#reviveov'].forEach(s => show(s, false)); show('#hud', true); show('#horn', true); show('#blink', true); show('#shopBtn', true); show('#sk2', true); show('#sk3', true); show('#sk4', true); show('#items', true); show('#team', true); uiItems = ''; uiTeam = ''; uiDown = 0; uiGift = 0; uiBook = 0; uiSkLv = ''; uiGoal = ''; uiCard = 0; uiTier = 0; uiCov = -1; uiTemper = 0; uiBT = -1; uiPN = 0; uiWarn = false; uiBoss = false; uiBK = 0; uiUlt = 0; uiSosN = 0; uiPerk = 0; uiStage = 0; uiShopHint = false; uiLoot = 0; uiSay = 0; uiSU = 0; show('#flee', false); show('#bosswarn', false); show('#bossbar', false);
  $('#covS2').style.left = '50%'; $('#covS3').style.left = '99%';
  resetVisual();
  hudLv = 0; hudCoin = -1; newRun(); G.state = 'play'; G.won = false; G.cam = [P.x, P.y]; updateView(); slotsDirty = true;
  if (resume && runLoad()) { V2.runSaved = true; hudLv = 0; hudCoin = -1; slotsDirty = true; return; }
  // 開局只放 6 顆經驗（原版是 13 顆經驗 + 1 個寶箱，一出生腳邊太滿）
  const t = [1, 1, 1, 1, 1, 1], o = t.length;
  for (let n = 0; n < o; n++) { const i = r100(400, 500), a = n * (360 / o) * r100(80, 120) * .01 * Math.PI / 180; dropItem(P.x + i * Math.cos(a), P.y + i * Math.sin(a), t[n]); }
}
function pauseGame() { if (G.state !== 'play') return; G.state = 'pause'; show('#btnSaveQuit', true); show('#btnQuit', false); show('#pause', true); AU.music(false); }
function resumeGame() { if (G.state !== 'pause') return; G.state = 'play'; rshopFromPlay = false; show('#pause', false); show('#rshopov', false); show('#shopov', false); shopRun = false; show('#guideov', false); AU.music(true); }
// 局內商店、指南各自一個畫面；暫停只留選單
let rshopFromPlay = false;
let shopRun = false; // v2.37：局內商店和首頁商店是同一個介面（同樣的分頁），局內的「道具」頁用這一局的金幣、馬上生效
function openRShop(fromPlay) { if (fromPlay) { if (G.state !== 'play') return; G.state = 'pause'; AU.music(false); } else if (G.state !== 'pause') return; rshopFromPlay = !!fromPlay; shopRun = true; renderShop(); show('#shopov', true); }
$('#rshopClose').onclick = () => { if (rshopFromPlay) resumeGame(); else show('#rshopov', false); };
$('#btnPShop').onclick = () => openRShop(false);
$('#btnPGuide').onclick = () => { renderSlots($('#pslots'), true); renderPause(); show('#guideov', true); };
$('#guideClose').onclick = () => show('#guideov', false);
function renderPause() {
  const g = guideData();
  $('#pMenuCoin').textContent = P.coins;
  $('#pMenu').innerHTML = MENU.map((it, i) => `<button class="shi${P.coins < it.price ? ' no' : ''}" data-i="${i}">${ICON[it.ic] || ''}<div><b>${it.n}</b><p>${it.d}</p></div><span>${ICON.coin}${it.price}</span></button>`).join('');
  $('#pMenu').querySelectorAll('.shi').forEach(b => b.onclick = () => { const ok = menuBuy(+b.dataset.i); ok ? AU.S.chest() : AU.S.hurt(); slotsDirty = true; hudCoin = -1; renderPause(); });
  if (!__TAP__) { iapEnsure(); let pp = $('#pPay'); if (!pp) { pp = document.createElement('div'); pp.id = 'pPay'; pp.style.marginBottom = '10px'; $('#pMenu').parentNode.insertBefore(pp, $('#pMenu').previousElementSibling && $('#pMenu').previousElementSibling.classList.contains('sect') ? $('#pMenu').previousElementSibling : $('#pMenu')); } pp.innerHTML = payBlock([PID + 'starter', PID + 'revive5', PID + 'xbooks5', PID + 'books3', PID + 'revive20', PID + 'xbooks20', PID + 'books10']); payWire(pp); } // v2.37：局內商店也有真金購買
  $('#pGuide').innerHTML = `<h4>英雄：${V2.hero.n}（LV ${curLv()}）</h4><p>${V2.hero.d}</p>` + V2.hero.perks.map(p => `<p class="${P.lv >= p[0] ? 'ok' : 'nx'}">${P.lv >= p[0] ? '✔' : '🔒'} ${p[0]} 級：${p[1]}</p>`).join('') + `<h4>刀片：${g.name}</h4><p>耐久：每片刀要被精英的刀砍中 <b>${g.dur}</b> 次才碎 · 外圈齒輪 <b>${g.gear}</b> 個</p>` + (g.ult ? `<p>大招「${g.ult[0]}」：${g.ult[1]}（命中時 ${Math.round(g.ult[2] * 100)}% 機率，冷卻 ${ULT_CD} 秒）</p>` : '') + `<p>磨刀：刀片每打倒 ${KILLS_PER_PICK} 株算撿到 1 把刀（現在 ${g.kills}/${KILLS_PER_PICK}）；精英倒下 25% 掉 1 把</p>` + (g.has.length ? `<p>已有能力：${g.has.join('；')}</p>` : '<p>還沒有特殊能力。</p>') + (g.next ? `<p class="nx">下一階「${g.next[0]}」：${g.next[3]}；耐久 ${g.nx.dur} 次、齒輪 ${g.nx.gear} 個、大招「${g.nx.ult[0]}」<br>怎麼升：${g.nextBy}</p>` : '<p class="nx">已經是最高階。</p>')
    + '<h4>武器進化（武器 5 級 + 配對被動 → 掉金色禮盒）</h4>' + g.evo.map(e => `<div class="ev${e.done ? ' done' : ''}"><b>${e.n}</b>${e.done ? ' ✔ 已進化' : ''}<br><span class="${e.hasW ? 'ok' : ''}">${e.w} ${e.hasW ? e.lv + '/5' : '未取得'}</span> ＋ <span class="${e.hasP ? 'ok' : ''}">${e.p}${e.hasP ? ' ✔' : ' 未取得'}</span><br><i>${e.d}</i></div>`).join('');
}
$('#pauseBtn').onclick = pauseGame;
// 血量低時的急救鍵：直接買烤火雞
$('#sos').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); if (G.state === 'play' && menuBuy(0, true)) { AU.S.chest(); callout('烤火雞外送！', 2, '生命回復 50%'); hudCoin = -1; } else { AU.S.hurt(); callout('金幣不夠', 1, `烤火雞要 ${MENU[0].price}，你有 ${P ? P.coins : 0}`); } }); $('#btnResume').onclick = resumeGame;
$('#btnQuit').onclick = () => { show('#pause', false); G.won = false; V2.home = !V2.boss; G.state = 'result'; showResult(); };
$('#flee').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); if (bossFlee()) { callout('撤退！', 2, '首領回祭壇休息、回了一點血，地圖上看得到牠。升級好了走近就再開打'); AU.S.pizza(); } });
// ---------- HUD ----------
let slotsDirty = true, uiBladeN = -1, uiGoal = '', uiSkLv = '', uiBook = 0;
function renderSlots(el, full) {
  let h = ''; if (full) for (const id of P.weps) h += `<div class="slot w nm${P.evo.has(id) ? ' evo' : ''}">${ICON[OSK[id].ic]}<b>${P.evo.has(id) ? '★' : skillLv(id)}</b><u>${OSK[id].n}</u></div>`;
  if (P.sk.has(201)) { h += `<div class="btier" style="--c:${BLADE_TIER[bladeTier()][2]}"><b class="bladeN">${bladeTotal()}</b>片刀 · ${BLADE_TIER[bladeTier()][0]} ${bladeTier() + 1}/${BLADE_TIER.length} 階${bladeTier() < 6 ? ' ' + '▮'.repeat(V2.temper % 3) + '▯'.repeat(3 - V2.temper % 3) : ''}</div>`; }
  if (full) for (const id of P.pas) h += `<div class="slot nm">${ICON[OSK[id].ic]}<b>${skillLv(id)}</b><u>${OSK[id].n}</u></div>`; el.innerHTML = h;
}
let uiShopHint = false, uiTemp = 0, uiZero = false, uiHero = '', uiLoot = 0, uiBl = '', uiSlow = false; let lastHud = '', hudLv = 0, hudCoin = -1, uiCov = -1, uiSt = 0, uiTier = 0, hornReady = true, uiTemper = 0, uiBT = -1, uiPN = 0, uiWarn = false, uiBoss = false, uiBK = 0, uiSos = false, uiSosC = false, uiUlt = 0, uiSosN = 0, uiPerk = 0, uiStage = 0, uiSay = 0, uiSU = 0;
// v2.29 對陣條：左邊英雄（點名字換人），右邊正在打的目標（首領優先，否則最近的精英／小首領／隊長）
let uiVsH = '', uiFoe = null, uiFoeK = '', uiSub = '', uiSayT = -9, uiSayN = 0, uiDropT = 0;
const SHD = '<svg class="vshd" viewBox="0 0 24 24"><path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5z" fill="#4fa3ff" stroke="#cfe6ff" stroke-width="1.5"/></svg>';
function foeLv(e) { const s = V2.seg || 0, b = 2 + 5 * s; return Math.max(1, b + (e.boss ? (chapEnd(s) ? 5 : 3) : e.mini ? 1 : 0) + (e.lvAdj || 0)); }
function pickFoe() { if (V2.boss && V2.boss.alive) return V2.boss; let T = uiFoe; if (T && (!T.alive || (T.x - P.x) ** 2 + (T.y - P.y) ** 2 > 1500 * 1500 || T.boss)) T = null; if (T) return T; let bd = 1200 * 1200; for (const e of EN) { if (!e.alive || !(e.elite || e.mini || e.capt) || e.boss) continue; const d = (e.x - P.x) ** 2 + (e.y - P.y) ** 2; if (d < bd) { bd = d; T = e; } } return T; }
function renderDrop() { const T = V2.team || []; $('#heroDrop').innerHTML = T.map((t, j) => { const f = j === V2.cur ? P.hp / P.maxHp : (t.dead ? 0 : t.f), st = j === V2.cur ? '出戰中' : t.dead ? '倒下' : V2.swapCd > 0 ? Math.ceil(V2.swapCd) + ' 秒' : '換上'; return `<button class="hd${j === V2.cur ? ' on' : ''}${t.dead ? ' dead' : ''}" data-j="${j}"><img src="${PORTRAIT[t.H.id]}" alt=""><span>${t.H.n}</span><span class="hb"><i style="width:${Math.round(clamp(f, 0, 1) * 100)}%"></i></span><em>${st}</em></button>`; }).join(''); }
$('#vsMe').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); AU.init(); if ((V2.team || []).length < 2 || G.state !== 'play') return; const open = $('#heroDrop').classList.contains('hidden'); if (open) renderDrop(); show('#heroDrop', open); });
$('#heroDrop').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); const b = e.target.closest('.hd'); if (!b) return; const j = +b.dataset.j; if (j !== V2.cur) doSwap(j); show('#heroDrop', false); });
document.addEventListener('pointerdown', e => { if (!e.target.closest('#heroDrop,#vsMe')) show('#heroDrop', false); }, true);
function vsHud() {
  if (G.state !== 'play' && !$('#bagPop').classList.contains('hidden')) show('#bagPop', false);
  const H = V2.hero; if (!H || !P) return;
  if (H.id !== uiVsH) { uiVsH = H.id; $('#vsImg').src = PORTRAIT[H.id]; $('#heroName').textContent = H.n; }
  $('#heroName').classList.toggle('sw', (V2.team || []).length > 1);
  const lv = 'LV ' + curLv(); if ($('#vsLv').textContent !== lv) { $('#vsLv').textContent = lv; } /* v2.38：頭像上的等級改顯示局內等級，和下面的經驗條一致；英雄永久等級看首頁 */
  { const hl = heroLv(), cap = heroLvCap(); $('#vsXp').style.transform = `scaleX(${hl >= 30 ? 1 : clamp(heroXp() / hxNeed(hl), 0, 1)})`; $('#vsXp').style.background = hl >= cap && hl < 30 ? '#ffb347' : ''; } $('#vsHp').style.transform = `scaleX(${clamp(P.hp / P.maxHp, 0, 1)})`;
  const sh = bladeTotal() + '/' + bladeCap() + (bladeFull() ? ' MAX' : ''); if ($('#vsSh').textContent !== sh) $('#vsSh').textContent = sh; const bl = BLADE_TIER[bladeTier()][0]; if ($('#vsBl').textContent !== bl) $('#vsBl').textContent = bl;
  const T = pickFoe(); uiFoe = T; $('#vs').classList.toggle('solo', !T); $('#vsFoe').classList.toggle('hidden', !T);
  if (T) { const cur = T.kn.length + (T.kres || 0); T.knMax = Math.max(T.knMax || 0, cur, T.sh0 || 0); const face = T.boss ? '首領' : T.mini ? '小首領' : T.capt ? '隊長' : '精英', nm = T.boss ? T.BD.n : T.mini ? miniOf().n : T.capt ? '帶刀隊長' : (T.et && T.et.n) || '精英', k = face + '|' + nm + '|' + foeLv(T) + '|' + cur + '|' + T.knMax;
    if (k !== uiFoeK) { uiFoeK = k; $('#fFace').textContent = face; $('#fFace').classList.toggle('boss', !!(T.boss || T.mini)); $('#fName').textContent = nm; $('#fLv').textContent = 'LV ' + foeLvOf(T); $('#fSh').innerHTML = cur > 0 ? `<small>${(EBLADE[T.kb] || {}).n || ''}</small><b>${cur}/${T.knMax}</b>${SHD}` : '<span class="brk">破防！</span>'; }
    $('#fHp').style.transform = `scaleX(${clamp(T.hp / T.maxhp, 0, 1)})`; }
  if ((V2.bossSayN || 0) !== uiSayN) { uiSayN = V2.bossSayN || 0; uiSayT = G.t; }
  const sub = `${mmss(G.t)} · 第 ${stageNo()} 關` + (V2.boss ? (G.t - uiSayT < 3 && V2.bossSay ? ' · ▶ ' + V2.bossSay : '') : V2.altar ? ' · 首領祭壇出現了（小地圖金色菱形）' : V2.clearT > 0 ? '' : (killPct() >= .7 && bossGate() > 0 ? ` · 首領 ${mmss(bossGate())} 後出現` : ` · 清怪 ${Math.min(70, Math.floor(killPct() * 100))}% / 70%`));
  if (sub !== uiSub) { uiSub = sub; $('#vsSub').textContent = sub; }
  if (!$('#heroDrop').classList.contains('hidden')) { if (G.state !== 'play') show('#heroDrop', false); else if (G.t - uiDropT > .5) { uiDropT = G.t; renderDrop(); } }
  if (!STICK.on && G.state === 'play' && stickEl.style.display !== 'block') stickIdle();
}
function hud() { vsHud(); if (V2.toastQ) { toast(V2.toastQ); V2.toastQ = null; }
  if (!P) return;
  const k = `${Math.floor(G.t)}|${P.coins}|${P.pellets}|${P.lv}|${Math.round(P.exp / P.need * 200)}`;
  if (k !== lastHud) {
    lastHud = k; $('#timer').textContent = mmss(G.t);
    $('#cStar').innerHTML = ICON.star + P.pellets; $('#cCoin').innerHTML = ICON.coin + P.coins;
    if (hudLv !== P.lv) { if (hudLv) animate('#lvl', { scale: [{ to: 1.6, duration: 140 }, { to: 1, duration: 520, ease: 'outElastic(1,.4)' }] }); hudLv = P.lv; }
    if (hudCoin !== P.coins) { if (hudCoin >= 0) animate('#cCoin', { scale: [{ to: 1.25, duration: 80 }, { to: 1, duration: 300, ease: 'outBack(2)' }] }); hudCoin = P.coins; }
    $('#lvl').textContent = 'LV ' + curLv(); $('#xpFill').style.transform = `scaleX(${clamp(P.exp / P.need, 0, 1)})`;
  }
  if (slotsDirty) { slotsDirty = false; renderSlots($('#slots')); uiBladeN = -1; }
  { const bn = W.knife ? bladeTotal() : 0; if (bn !== uiBladeN) { uiBladeN = bn; const el = $('#slots').querySelector('.bladeN'); if (el) el.textContent = bn; }
    const cv0 = coverage(), need = V2.boss ? 0 : V2.altar ? (V2.bossKn || bossTotal(V2.seg || 0)) : cv0 < MINI_COV ? miniTotal(V2.seg || 0) : bossTotal(V2.seg || 0), gt = V2.boss ? '' : V2.altar ? `首領 <b>${need}</b> 片刀 · 在小地圖的金色菱形` : cv0 < MINI_COV ? `小首領 <b>${need}</b> 片刀 · 草坪 <b>${Math.round(cv0 / MINI_COV * 100)}%</b>` : `首領 <b>${need}</b> 片刀 · 草坪 <b>${Math.min(100, Math.round(cv0 / STAGE_COV * 100))}%</b>`, gk = gt + (bn >= need ? 1 : 0); if (gk !== uiGoal) { uiGoal = gk; const g = $('#goal'); g.innerHTML = gt; g.className = !gt ? '' : bn >= need ? 'ok' : 'warn'; } }
  { let sig = ''; for (let i = 0; i < ITEM.length; i++) sig += itemN(i) + ','; if (sig !== uiItems) { uiItems = sig; renderItems(); } const els = $('#items').children; for (let i = 0; i < Math.min(QUICK, els.length); i++) { const c = V2.itCd[i] / ITEM[i].cd; els[i].lastElementChild.style.transform = `scaleY(${c > 0 ? c : 0})`; } }
  { const T = V2.team || [], sig = V2.cur + '|' + T.map(t => t.dead ? 1 : 0).join(''); if (sig !== uiTeam) { uiTeam = sig; renderTeam(); } const els = $('#team').children; for (let j = 0; j < els.length; j++) { const t = T[j], f = j === V2.cur ? P.hp / P.maxHp : t.f; els[j].firstElementChild.style.transform = `scaleX(${t.dead ? 0 : clamp(f, 0, 1)})`; els[j].lastElementChild.style.transform = `scaleY(${j !== V2.cur && !t.dead && V2.swapCd > 0 ? V2.swapCd / SWAP_CD : 0})`; }
    const ht = `${Math.max(0, Math.ceil(P.hp))}/${Math.round(P.maxHp)}`; if (ht !== uiHp) { uiHp = ht; $('#hpNum').textContent = ht; $('#hpFill').style.transform = `scaleX(${clamp(P.hp / P.maxHp, 0, 1)})`; $('#hpTxt').classList.toggle('low', P.hp / P.maxHp < .3); } }
  if ((V2.downN || 0) !== uiDown) { if ((V2.downN || 0) > uiDown) { callout(`${V2.downName} 倒下！`, 3, `${V2.hero.n} 接手上場，2.5 秒無敵`); AU.S.hurt(); } uiDown = V2.downN || 0; uiTeam = ''; }
  if ((V2.cardGot || 0) !== uiCard) { if ((V2.cardGot || 0) > uiCard) callout('拿到復活卡', 3, `章末首領的獎勵，現在有 ${cardN()} 張`); uiCard = V2.cardGot || 0; }
  if ((V2.bookGot || 0) !== uiBook) { if ((V2.bookGot || 0) > uiBook) callout('拿到技能書', 3, `${V2.bookWhy} · 過關後可以用它把技能升 1 級`); uiBook = V2.bookGot || 0; }
  if ((V2.giftN || 0) !== uiGift) { if ((V2.giftN || 0) > uiGift) { const it = ITEM[V2.giftI]; callout('拿到' + it.n, 2, '放進物品格了，點一下就能用'); } uiGift = V2.giftN || 0; }
  // v2：覆蓋率、喇叭冷卻、連割
  const cv = coverage(), cp = Math.floor(cv / STAGE_COV * 100);
  if (cp !== uiCov) { uiCov = cp; $('#covFill').style.width = Math.min(100, cv / STAGE_COV * 100) + '%'; $('#covPct').textContent = Math.min(100, Math.round(cv / STAGE_COV * 100)) + '%'; const a = cv >= STAR_COV[0], b = cv >= STAR_COV[1]; if (a !== $('#covS2').classList.contains('on')) { $('#covS2').classList.toggle('on', a); if (a) { callout('小首領來了', 2, `「${miniOf().n}」· 看牠頭上的數字，刀比牠多再硬碰`); AU.S.warn(); } } if (b !== $('#covS3').classList.contains('on')) { $('#covS3').classList.toggle('on', b); if (b) { callout('首領現身', 4, `「${bossName(stageNo())}」· 看小地圖的金色菱形`); AU.S.warn(); } } }
  const hk = clamp(1 - P.hornCd / ((P.hornMax || HORN_CD) * skCdK(0)), 0, 1), hb = $('#horn'); hb.classList.toggle('cd', hk < 1); $('#hornRing').style.background = hk < 1 ? `conic-gradient(#ffe14d ${hk * 360}deg, rgba(0,0,0,.55) 0)` : 'none'; $('#hornRing').style.webkitMask = $('#hornRing').style.mask = 'radial-gradient(circle, transparent 62%, #000 64%)';
  if (hk >= 1 && !hornReady) { hornReady = true; animate(hb, { scale: [{ to: 1.25, duration: 140 }, { to: 1, duration: 420, ease: 'outElastic(1,.4)' }] }); } else if (hk < 1) hornReady = false;
  const se = $('#streak'); if (V2.streak >= 5 && !/title|result|revive|herodown|btpick|herolv|path/.test(G.state)) { if (V2.streak !== uiSt) { if (uiSt < 5) animate(se, { opacity: 1, duration: 120 }); uiSt = V2.streak; $('#stN').textContent = V2.streak; se.style.transform = `scale(${1 + Math.min(.25, V2.streak / 1600)})`; animate('#stN', { scale: [{ to: 1.35, duration: 50 }, { to: 1, duration: 160, ease: 'outBack(3)' }] }); } $('#stBar').style.transform = `scaleX(${clamp(V2.streakT / 1, 0, 1)})`; } else if (uiSt >= 5) { uiSt = 0; animate(se, { opacity: 0, duration: 250 }); }
  if (V2.temper !== uiTemper) { if (V2.temper > uiTemper && bladeTier() === uiBT) { callout('刀片傷害 +10%', 1, '刀階跟英雄等級走：每 4 級換新刀'); AU.S.level(); } uiTemper = V2.temper; slotsDirty = true; }
  if (V2.pickN !== uiPN) { uiPN = V2.pickN; slotsDirty = true; }
  if (bladeTier() !== uiBT) { if (uiBT >= 0 && bladeTier() > uiBT) { const B = BLADE_TIER[bladeTier()], X = BLADE_X[bladeTier()]; callout(B[0] + '！', 5, `${B[3]} · 耐久 ${X.dur} · 齒輪 ${X.gear} · 大招「${X.ult[0]}」`); FXQ.push({ k: 'tierup' }); AU.S.evolve(); } uiBT = bladeTier(); slotsDirty = true; }
  { const low = P.hp / P.maxHp < .4 && G.state === 'play', can = P.coins >= MENU[0].price; if (low !== uiSos || can !== uiSosC) { uiSos = low; uiSosC = can; show('#sos', low); $('#sos').classList.toggle('no', !can); } if (low) { const t = can ? '150 金幣' : `還差 ${MENU[0].price - P.coins} 金幣`; if ($('#sosT').textContent !== t) $('#sosT').textContent = t; } }
  if ((V2.sosN || 0) !== uiSosN) { if (V2.sosN > uiSosN) { callout('快掛了！', 3, '按左下角買烤火雞，回 50% 生命'); AU.S.warn(); } uiSosN = V2.sosN || 0; }
  if ((V2.perkN2 || 0) !== uiPerk) { if (V2.perkN2 > uiPerk) callout(V2.hero.n + ' ' + '強化！', 4, V2.perkTxt); uiPerk = V2.perkN2 || 0; }
  if (V2.ultN !== uiUlt) { if (V2.ultN > uiUlt) { const X = BLADE_X[V2.ultT].ult; callout(X[0] + '！', 3, X[1]); } uiUlt = V2.ultN; }
  if ((V2.stageUp || 0) !== uiSU) { if (V2.stageUp > uiSU) { const nb = bossOf(stageNo()); callout(stageTitle(), 4, stageDef().s + (stageDef().mod ? `【${MODN[stageDef().mod]}】` : '')); AU.S.streak(2); } uiSU = V2.stageUp || 0; }
  if (V2.hero && V2.hero.id !== uiHero) { uiHero = V2.hero.id; $('#hudHero').src = PORTRAIT[uiHero]; const K = HSK[uiHero]; $('#hornTxt').textContent = K.s1; SKID.forEach((id, i) => { const b = $(id).querySelector('b'); b.textContent = K.sk[i].n; const nm = K.sk[i].n; b.className = /[\u3040-\u9fff\uac00-\ud7af]/.test(nm) ? (nm.length >= 4 ? 'w2' : '') : nm.length > 16 ? 'wl3' : nm.length > 9 ? 'wl2' : 'wl1'; /* v2.34：外文技能名按長度縮字，不溢出圓鈕 */ }); }
  { const sig = uiHero + [0, 1, 2, 3].map(i => skLv(i)).join(''); if (sig !== uiSkLv) { uiSkLv = sig; [['#horn', 0], ['#sk2', 1], ['#sk3', 2], ['#sk4', 3]].forEach(([id, k]) => { $(id).querySelector('.sklvb').textContent = 'Lv ' + (skLv(k) + 1); }); } }
  if (V2.skCd) SKID.forEach((id, i) => { const el = $(id), c = V2.skCd[i] > 0; if (c !== el.classList.contains('cd')) el.classList.toggle('cd', c); const tx = c ? Math.ceil(V2.skCd[i]) + '' : ''; if (el._t !== tx) { el._t = tx; el.querySelector('small').textContent = tx; } });
  { const bc = V2.blinkCd > 0, bb = $('#blink'); if (bc !== bb.classList.contains('cd')) bb.classList.toggle('cd', bc); const tx = bc ? Math.ceil(V2.blinkCd) + '' : ''; if (tx !== uiBl) { uiBl = tx; $('#blinkCd').textContent = tx; } if ((V2.slowT > 0) !== uiSlow) { uiSlow = V2.slowT > 0; if (uiSlow) callout('變慢了！', 1, '離開毒液，或按閃現脫身'); } }
  if (!uiShopHint && P.coins >= 150) { uiShopHint = true; callout('金幣夠了', 2, '點小地圖旁邊的「商店」：補血、限時神刀、護盾、加速'); }
  if ((V2.tempN || 0) !== uiTemp) { if ((V2.tempN || 0) > uiTemp) { callout('限時好刀！', 3, `${BLADE_TIER[V2.tempTier][0]} · 22 秒 · ${BLADE_TIER[V2.tempTier][3] || ''}`); AU.S.evolve(); } uiTemp = V2.tempN || 0; }
  { const z = W.knife && bladeTotal() === 0; if (z !== uiZero) { uiZero = z; if (z) { callout('沒刀了！', 2, '先躲開頭上數字比你大的怪，去撿地上的刀片泡泡'); AU.S.warn(); } } }
  if ((V2.lootN || 0) !== uiLoot) { if ((V2.lootN || 0) > uiLoot) { callout('掉寶！', 3, V2.loot); AU.S.chest(); } uiLoot = V2.lootN || 0; }
  if (stageNo() !== uiStage) { if (!uiStage) callout(stageTitle(), 4, stageDef().s + `【本關首領 ${bossTotal(V2.seg)} 片刀】`); uiStage = stageNo(); $('#stage').textContent = stageTitle() + (stageDef().mod ? ' · ' + MODN[stageDef().mod].split('：')[0] : ''); }
  if ((V2.bossSayN || 0) !== uiSay) { uiSay = V2.bossSayN || 0; if (V2.boss) { $('#bbSkill').textContent = '▶ ' + V2.bossSay; animate('#bbSkill', { scale: [{ from: 1.8, to: 1, duration: 260, ease: 'outBack(2)' }], opacity: [{ from: 1, to: 1, duration: 1500 }, { to: 0, duration: 400 }] }); } }
  // 首領：警告和血條
  if (V2.warn > 0 !== uiWarn) { uiWarn = V2.warn > 0; if (uiWarn) { $('#bwName').textContent = bossOf(stageNo()).n; AU.S.warn(); if (navigator.vibrate) try { navigator.vibrate([80, 60, 80, 60, 200]); } catch (_) { } } show('#bosswarn', uiWarn); }
  if (!!V2.boss !== uiBoss) { uiBoss = !!V2.boss; if (uiBoss) { } else if (V2.bossKills > uiBK) { uiBK = V2.bossKills; callout(`第 ${V2.seg} 關通過！`, 5, '首領倒下，禮盒和刀掉出來了'); } }
  if (V2.boss) $('#bbFill').style.transform = `scaleX(${clamp(V2.boss.hp / V2.boss.maxhp, 0, 1)})`;
  if (V2.tier > uiTier) { uiTier = V2.tier; callout(TIERS[V2.tier - 1][1], V2.tier); AU.S.streak(V2.tier - 1); if (navigator.vibrate) try { navigator.vibrate([30, 30, 60]); } catch (_) { } } else if (V2.tier < uiTier) uiTier = V2.tier;
}
// ---------- level-up（1 武器 + 2 技能，洗牌） ----------
function cardFor(id) {
  if (id >= 100) { const S = OSK[id], h = skillLv(id), pt = evoPartner(id), wid = EVO[id] ? id : pt, ev = pt && !P.evo.has(wid) ? `<em class="evh${P.sk.has(pt) ? ' ok' : ''}">${P.sk.has(pt) ? '✔ ' : ''}配「${OSK[pt].n}」進化：${EVO[wid].n}</em>` : ''; return { t: id < 200 ? 't1' : 't2', ic: ICON[S.ic], n: S.n, d: S.d[h >= 5 ? 4 : h] + ev, st: h + 1, nw: h === 0 }; }
  if (id === DT.Chicken) return { t: 't3', ic: ICON.turkey, n: '烤火雞', d: '恢復50%生命值', st: 0 };
  if (id === DT.Coin3) return { t: 't3', ic: ICON.coin, n: '金幣', d: '獲得隨機數量的金幣', st: 0 };
  return { t: 't3', ic: ICON.star, n: '星星徽章', d: '獲得1個星星徽章', st: 0 };
}
function openLevelUp() {
  const box = $('#cards'); box.innerHTML = ''; $('#lvsub').textContent = `${'強化'} · 三選一`;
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
  if (BOX.data.evo) { const id = BOX.data.evo, E = EVO[id]; evolve(id); const row = document.createElement('div'); row.className = 'rwi evo'; row.innerHTML = `${ICON[OSK[id].ic]}<div><b>進化！${E.n}</b><p>${OSK[id].n} ＋ ${OSK[E.pas].n}：${E.d}</p></div>`; L.prepend(row); setTimeout(() => { callout(E.n + '！', 5); AU.S.evolve(); }, 250); }
  slotsDirty = true; show('#bgrid', false); show('#rwlist', true); show('#rwOk', true);
  animate('#rwlist .rwi', { x: { from: -120, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(110), duration: 460, ease: 'outBack(1.5)' });
  animate('#rwOk', { scale: { from: 0, to: 1 }, delay: 400, duration: 500, ease: 'outElastic(1,.5)' });
  if (idx.length >= 3) AU.S.evolve();
}
$('#rwOk').onclick = () => { show('#boxov', false); BOX.shown = false; G.state = 'play'; };
// ---------- revive / result ----------
$('#btnRevive').onclick = async () => { if (cardN() <= 0 && IAPP[PID + 'revive5']) { if (!(await iapBuy(PID + 'revive5')) || cardN() <= 0) { setRevive(); return; } } if (!reviveAccept()) { AU.S.hurt(); return; } show('#reviveov', false); AU.S.level(); hudCoin = -1; };
function openHeroLv() { const H = V2.hero, C = V2.hlvCap || [bladeCap(), bladeCap()]; AU.S.level(); $('#hlvT').textContent = 'LV ' + heroLv() + '！';
  $('#hlvCap').innerHTML = `${'可攜帶刀片'} <b>${C[0]} → ${C[1]}</b>（<b style="color:#7dff7a">+${C[1] - C[0]}</b>）${V2.hlvTier ? `<br>${'換新刀'}：<b style="color:${BLADE_TIER[V2.hlvTier][2]}">${BLADE_TIER[V2.hlvTier][0]}</b>` : ''}<br>${'選一個英雄技能升 1 級'}`;
  $('#hlvList').innerHTML = SK_ORDER.map(i => { const I = skInfo(H, i), k = skKey(i, H), l = mowRaw(k), mx = l >= SK_MAX; return `<button class="${I.ult ? 'ult' : ''}${mx ? ' mx' : ''}" data-i="${i}">${I.n}<small>Lv ${l + 1}${mx ? ' MAX' : ' → ' + (l + 2)} · ${'傷害'} +${Math.round((skXOf(l + (mx ? 0 : 1)) - 1) * 100)}%</small></button>`; }).join('');
  $('#hlvList').querySelectorAll('button').forEach(b => b.onclick = () => { if (heroLvPick(+b.dataset.i)) { AU.S.evolve(); show('#hlvov', false); slotsDirty = true; uiSkLv = ''; } });
  show('#hlvov', true); animate('#hlvov .rv', { scale: { from: .3, to: 1 }, duration: 600, ease: 'outElastic(1,.45)' }); }
$('#btYes').onclick = () => { show('#btov', false); btPick(true); AU.S.level(); }; $('#btNo').onclick = () => { show('#btov', false); btPick(false); };
$('#btnGiveup').onclick = () => { show('#reviveov', false); if (G.state === 'herodown') { heroDownSwap(V2.downJ); uiTeam = ''; return; } saveExit(); toast(`${'已存檔'}：${'下次從第'} ${(V2.seg || 0) + 1} ${'關開頭繼續'}${V2.bankedNow ? ` · +${V2.bankedNow} ${'金幣'}` : ''}`); V2.bankedNow = 0; toTitle(); };
function showResult() {
  runClear(); // 這一局結束（倒下或收工結算），存檔作廢
  AU.music(false); show('#hud', false); hideStreak();
  const l = G.t, s = runBoxes(); // v2.26：零件箱改成按過關數給（原版按分鐘和擊殺數，一局能拿 200 箱）
  show('#sos', false); show('#flee', false); const R = v2Result(), sm = Math.floor(s * R.mult), cm = Math.floor(P.coins * R.mult) + R.covCoin; show('#horn', false); show('#blink', false); show('#shopBtn', false); show('#sk2', false); show('#sk3', false); show('#sk4', false); show('#items', false); show('#team', false);
  STORE.coins = (STORE.coins || 0) + cm; STORE.stars = (STORE.stars || 0) + sm; meta().opens += sm; const stt = STORE.stats || (STORE.stats = {}); stt.bestStar = Math.max(stt.bestStar || 0, R.star);
  const st = STORE.stats || (STORE.stats = {}); if (!st.bestT || l > st.bestT) { st.bestT = l; st.bestLv = P.lv; } st.runs = (st.runs || 0) + 1; saveStore();
  G.res = { stars: s };
  $('#resT').textContent = V2.home ? (R.stage ? `通過 ${R.stage} 關，收工！` : '收工回家') : R.stage ? `倒在第 ${R.stage + 1} 關` : 'GAME OVER'; $('#resT').style.color = R.passed ? '#ffd24a' : '#ff3b4e';
  document.querySelectorAll('#resStar i').forEach((el, i) => el.classList.toggle('on', i < R.star));
  $('#resMult').textContent = `通過 ${R.stage} 關 · 獎勵倍率 ×${R.mult} · 零件箱 +${sm} · 金幣 +${cm + (V2.banked || 0)}（含草坪加成 ${R.covCoin}）`;
  const fun = [`割掉 ${P.kills} 株外星雜草，夠鋪 ${Math.max(1, Math.round(P.kills / 40))} 個後院草坪`, `老爸的割草機跑了 ${mmss(G.t)}，鄰居還在睡`, `撿了 ${P.coins} 枚金幣，夠買 ${Math.max(1, Math.floor(P.coins / 8))} 份熱狗`];
  { const f = R.fun.slice().sort(() => Math.random() - .5).slice(0, 3); $('#resFun').textContent = f.join('\n'); const need = stagePower(V2.seg || 0), mine = myPower(); $('#resPow').innerHTML = !G.won && mine < need ? `第 ${(V2.seg || 0) + 1} 關推薦戰力 <b>${need}</b>，你的戰力 <b>${mine}</b>。回首頁升級英雄、技能和裝備再來` : ''; }
  $('#resStats').innerHTML = [['存活', mmss(G.t)], ['草坪', Math.floor(R.cov * 100) + '%'], ['擊殺', P.kills], ['最長連割', V2.maxStreak], ['等級', 'LV ' + curLv()], ['星星徽章', '×' + s]].map(([a, b]) => `<div class="st"><small>${a}</small><b>${b}</b></div>`).join('');
  const tot = Object.values(P.dmgBy).reduce((a, b) => a + b, 0) || 1, nm = { 201: '割草刀片', 202: '捕蚊燈閃電', 203: '煙火光束', 204: '飛天球桿', 205: '白頭鷹', fk: '彈飛的荊棘' }, col = { 201: '#d9e2f2', 202: '#ffe14d', 203: '#ff3b4e', 204: '#7ee3ff', 205: '#c79a6a', fk: '#c78bff' };
  $('#resDmg').innerHTML = Object.entries(P.dmgBy).sort((a, b) => b[1] - a[1]).map(([k, v]) => `<div class="dl" style="--c:${col[k]}"><span>${nm[k]}</span><i style="width:${Math.max(2, v / tot * 100)}%"></i><span>${Math.round(v / tot * 100)}%</span></div>`).join('');
  { let tip = $('#resTip'); if (!tip) { tip = document.createElement('div'); tip.id = 'resTip'; $('#resStats').after(tip); } const hl = heroLv(); tip.innerHTML = hl < 30 ? `${V2.capHit ? `<b>${'這局刀片滿了'}</b> · ` : ''}${'升級英雄可以帶更多刀片'}：${bladeCapOf(hl)} → <b>${bladeCapOf(hl + 1)}</b>` : ''; show('#resTip', hl < 30); }
  show('#result', true); if (__TAP__) tapDouble(cm);
  animate('#resStar i.on', { scale: [{ from: 0, to: 1.5, duration: 220, ease: 'outBack(3)' }, { to: 1, duration: 300, ease: 'outElastic(1,.5)' }], rotate: { from: -180, to: 0, duration: 420 }, delay: stagger(260, { start: 500 }), onBegin: () => AU.S.level() });
  animate('#resT', { scale: { from: 3, to: 1 }, opacity: { from: 0, to: 1 }, duration: 600, ease: 'outBack(2)' });
  animate('#resStats .st', { y: { from: 40, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(70, { start: 250 }), duration: 420, ease: 'outCubic' });
  animate('#result .menu .big', { y: { from: 30, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(80, { start: 700 }), duration: 380, ease: 'outBack(1.4)' });
  document.querySelectorAll('#resDmg .dl i').forEach((el, i) => { const w = el.style.width; animate(el, { width: { from: '0%', to: w }, delay: 600 + i * 80, duration: 700, ease: 'outCubic' }); });
}
// ---------- 撤離點 ----------
function openRetreat() {
  AU.S.pizza(); const nx = V2.mult + .5, nb = bossOf(stageNo());
  $('#rtSay').textContent = `第 ${V2.seg} 關通過！` + pick(['披薩到了，要回家吃，還是打下一關？', '外送！現在回家還是熱的。', '先生，你的披薩。下一關的首領看起來不太好惹。']);
  $('#rtLoot').innerHTML = `目前：星星徽章 ×${P.pellets} · 金幣 ${P.coins} · 草坪 ${Math.floor(coverage() * 100)}%`;
  $('#rtHomeS').textContent = '不結算，下次可以讀這個存檔繼續'; $('#rtStayS').textContent = `下一關首領「${nb.n}」（${nb.sk.map(k => SKN[k]).join('、')}）· 倍率 ×${nx}，倒下只拿一半`;
  show('#retreatov', true);
  animate('#retreatov .pz', { y: { from: -260, to: 0 }, rotate: { from: -540, to: 0 }, duration: 700, ease: 'outBounce' });
  animate('#retreatov .say', { scale: { from: 0, to: 1 }, delay: 350, duration: 420, ease: 'outBack(2)' });
  animate('#retreatov .big', { y: { from: 50, to: 0 }, opacity: { from: 0, to: 1 }, delay: stagger(90, { start: 600 }), duration: 380, ease: 'outBack(1.5)' });
}
$('#btnStay').onclick = () => { show('#retreatov', false); retreatChoose(false); callout(`第 ${stageNo()} 關`, 4, '雜草變強了。先割草撿東西，準備好再去找首領'); AU.S.streak(1); };
$('#btnHome').onclick = () => { show('#retreatov', false); retreatChoose(true); saveExit(); toast(`${'已存檔'}：${'下次從第'} ${(V2.seg || 0) + 1} ${'關開頭繼續'}${V2.bankedNow ? ` · +${V2.bankedNow} ${'金幣'}` : ''}`); V2.bankedNow = 0; toTitle(); };
// ---------- 分享 ----------
$('#btnShare').onclick = () => shareShot();
function shareShot() {
  requestShot((src) => {
    const W2 = 1080, H2 = 1350, c = document.createElement('canvas'); c.width = W2; c.height = H2; const x = c.getContext('2d');
    const sw = src.width, sh = src.height, k = Math.max(W2 / sw, 900 / sh); x.fillStyle = '#04050c'; x.fillRect(0, 0, W2, H2);
    x.drawImage(src, (W2 - sw * k) / 2, 0, sw * k, sh * k);
    const g = x.createLinearGradient(0, 700, 0, H2); g.addColorStop(0, 'rgba(4,5,12,0)'); g.addColorStop(.35, 'rgba(4,5,12,.92)'); x.fillStyle = g; x.fillRect(0, 700, W2, H2 - 700);
    x.textAlign = 'center'; x.fillStyle = '#ffd24a'; x.font = '900 64px Anton, Impact, sans-serif'; x.fillText(G.won ? '撐到天亮！' : `撐了 ${mmss(G.t)}`, W2 / 2, 990);
    x.fillStyle = '#fff'; x.font = '700 40px "Noto Sans TC", sans-serif'; x.fillText(`LV ${curLv()} · 割掉 ${P.kills} 株外星雜草 · ${W.knife ? W.knife.arr.length : 0} 片刀`, W2 / 2, 1070);
    x.fillStyle = '#9fb4ff'; x.font = '700 34px "Noto Sans TC", sans-serif'; x.fillText($('#resFun').textContent, W2 / 2, 1140);
    x.fillStyle = '#ff3b4e'; x.font = '900 54px Anton, Impact, sans-serif'; x.fillText('SPIN MOWER 我的刀盾', W2 / 2, 1260);
    c.toBlob(async b => {
      const f = new File([b], 'liberty-mower.png', { type: 'image/png' });
      try { if (navigator.canShare && navigator.canShare({ files: [f] })) { await navigator.share({ files: [f], title: 'Spin Mower 我的刀盾', text: `我撐了 ${mmss(G.t)}，割掉 ${P.kills} 株外星雜草！` }); return; } } catch (e) { }
      try { if (window.claude && claude.use) { const d = await claude.use('downloads'); await d.save({ filename: 'liberty-mower.png', data: b }); return; } } catch (e) { }
      const a = document.createElement('a'); a.href = URL.createObjectURL(b); a.download = 'liberty-mower.png'; document.body.appendChild(a); a.click(); a.remove();
    }, 'image/png');
  });
}
// ---------- loop ----------
addEventListener('resize', doResize);
let lastNow = 0, frameT = 0;
let uiPrevSt = '';
function frameStep(dt) {
  readInput();
  const prev = uiPrevSt; /* v2.38：記住上一幀看到的狀態，狀態在別處改（例如英雄倒下）也接得到 */
  update(dt);
  updVisual(dt);
  if (G.state !== prev) { uiPrevSt = G.state;
    if (G.state === 'level') openLevelUp();
    if (G.state === 'box') openBox();
    if (G.state === 'revive' || G.state === 'herodown') { const hd = G.state === 'herodown'; $('#reviveov .rv').textContent = hd ? V2.hero.n + ' ' + '倒下了！' : '倒下了！'; $('#reviveov .tag').textContent = hd ? '用 1 張復活卡原地復活、回滿生命；或換下一個英雄上場' : '用 1 張復活卡：回滿生命，無敵 3 秒。復活卡在首頁商店買，章末首領也會掉。'; $('#btnGiveup').textContent = hd ? '換 ' + heroDownNext() + ' 上場' : '存檔離開'; $('#rvMsg').textContent = ''; setRevive(); show('#reviveov', true); animate('#reviveov .rv', { scale: { from: .3, to: 1 }, rotate: { from: -12, to: 0 }, duration: 700, ease: 'outElastic(1,.45)' }); }
    if (G.state === 'btpick' && V2.btAsk) { const B = V2.btAsk, M = myBt(), F = BFAM[B.f]; $('#btT').textContent = '撿到新刀' + '：' + btName(B.f, B.g); $('#btT').style.color = F.c;
      $('#btInfo').innerHTML = `<b style="color:${F.c}">${F.n} ${B.g}${' 級'}</b> · ${F.d}<br>${'克制'} <b>${BFAM[(B.f + 1) % 5].n}</b> · ${'被克制'} <b>${BFAM[(B.f + 4) % 5].n}</b><br><small>${'整組 24 片一起換；這一關的怪會跟著你換的刀調整'}</small>`;
      $('#btYes').textContent = '換成' + ' ' + btName(B.f, B.g); $('#btNo').textContent = '保留' + ' ' + btName(M.f, M.g); show('#btov', true); }
    if (G.state === 'herolv' || G.state === 'herolv2') { if (G.state === 'herolv2') { G.state = 'herolv'; uiPrevSt = 'herolv'; } openHeroLv(); }
    if (G.state === 'result') showResult();
    if (G.state === 'retreat') openRetreat();
    if (G.state === 'path') openPath();
  }
  hud();
}
window.__frameStep = frameStep; // 驗收腳本用：快轉時也走同一條「更新 → 換畫面 → HUD」的路
let ctxWarned = false;
function ctxGuard() { const t = ctxLostFor(); if (t < 0) { if (ctxWarned) { ctxWarned = false; toast('畫面恢復了'); } return; }
  if (G.state === 'play') pauseGame(); if (!ctxWarned && t > 800) { ctxWarned = true; toast('畫面中斷，正在恢復…'); }
  if (t > 4000 && !document.hidden) { try { if (P && V2.team && (G.state === 'pause' || G.state === 'play')) { runSave(); } } catch (e) { } location.reload(); } } // 4 秒還沒回來：把這一局存起來，重新載入後可以「繼續上一局」
function loop(now) {
  requestAnimationFrame(loop); ctxGuard();
  let dt = (now - lastNow) / 1000; lastNow = now; dt = clamp(dt, 0, .05); frameT += dt;
  try { frameStep(dt); if (!window.NORENDER) renderFrame(frameT, dt); } catch (e) { console.error(e); const el = $('#err') || Object.assign(document.body.appendChild(document.createElement('div')), { id: 'err' }); el.textContent = String(e && e.stack || e).slice(0, 400); }
}
setSafe(); doResize(); refreshTitle(); iapLoad(); if (__TAP__) dispatchEvent(new Event('spin-ui-ready'));
$('#btnStart').disabled = true; $('#btnStart').textContent = '載入中…';
initPhysics().then(ok => { $('#btnStart').disabled = false; $('#btnStart').innerHTML = `<span>開始割草</span><small id="startSub">第 1 關 · ${STAGE[0].n}</small>`; if (!ok) console.warn('physics off'); renderGarage(); updateView(); try { warm(); } catch (e) { } });
requestAnimationFrame(t => { lastNow = t; loop(t); });
titleFx();

function titleFx() {
  animate('#title .logo .a', { y: { from: -60, to: 0 }, opacity: { from: 0, to: 1 }, duration: 700, ease: 'outBack(1.6)' });
  animate('#title .logo .b', { y: { from: 60, to: 0 }, opacity: { from: 0, to: 1 }, delay: 120, duration: 700, ease: 'outBack(1.6)' });
  animate('#title .logo', { y: [{ to: -6, duration: 1600, ease: 'inOutSine' }, { to: 0, duration: 1600, ease: 'inOutSine' }], loop: true, delay: 900 });
  animate('#btnStart', { scale: [{ to: 1.05, duration: 700, ease: 'inOutSine' }, { to: 1, duration: 700, ease: 'inOutSine' }], loop: true });
}

Object.assign(window, { renderShop, doHonk, callout, openPath, doItem, openRetreat, renderGarage, startRun, show, openLevelUp, openBox, showResult, toTitle });

// v2.37：首頁商店分頁：特惠 / 金幣 / 道具 / 塗裝
let shTab = 0; function setShTab(t) { shTab = t; $('#shSeg').querySelectorAll('button').forEach(b => b.classList.toggle('on', +b.dataset.t === t)); document.querySelectorAll('#shopov .shtab').forEach(d => d.classList.toggle('hidden', +d.dataset.t !== t)); if (!__TAP__) show('#shRestore', !!NAT && t < 2); }
$('#shSeg').querySelectorAll('button').forEach(b => b.onclick = () => { AU.S.streak(0); setShTab(+b.dataset.t); });
