// TapTap H5 mini-game platform layer for Spin Mower (我的刀盾). tools/build_taptap.py swaps src/platform/host.js
// for this file with an esbuild plugin, so only the TapTap package carries it. It runs after the classic game scripts
// (sim/*.js) and before ui.js. Storage was already restored by tap-boot.js in <head>.
//
// window.SpinTap is what ui.js uses (inside `if (__TAP__)` blocks):
//   ads()            a rewarded video can be shown (unit id set, inside TapTap)
//   left(key)        videos left today for a placement (see tap-rewards.js AD_RULES)
//   watch(key, R)    show one video; when it was watched to the end, record the receipt, give R (or R()) and save once.
//                    Resolves { code: 'ok', R } | 'closed' | 'none' | 'limit' | 'busy' | 'dup'
//   newRun(), revived  the hero-down video works once per run
import { AD_RULES, SHOP_KEYS, TAP_DAILY, adsLeft, claimAd, shopGift, doubleGift, questExtra } from './tap-rewards.js';

// esbuild defines: rewarded-video unit ids from CI, one per screen orientation ('' and '' = no video buttons).
// The game turns with the phone; a missing orientation falls back to the other unit.
const UNIT_P = __SPIN_TAP_UNIT__, UNIT_L = __SPIN_TAP_UNIT_L__;
const land = () => innerWidth > innerHeight;
const unitNow = () => land() ? (UNIT_L || UNIT_P) : (UNIT_P || UNIT_L);
const VERSION = __SPIN_TAP_VERSION__;    // esbuild define: package version, e.g. 'V1.0.2'
const host = () => window.tap;
window.SPIN_VERSION = VERSION;

// ---------- rewarded video: one instance per unit (so at most one per orientation), 180 s timeout ----------
const ads = {}; let pending = null, timer = 0;
function settle(r) { const cb = pending; pending = null; clearTimeout(timer); if (cb) cb(r); }
function instance() {
  const u = unitNow(); if (ads[u]) return ads[u];
  const t = host(); if (!u || !t || typeof t.createRewardedVideoAd !== 'function') return null;
  const ad = ads[u] = t.createRewardedVideoAd({ adUnitId: u });
  if (ad.onClose) ad.onClose(res => settle(res && res.isEnded ? 'rewarded' : 'closed'));
  if (ad.onError) ad.onError(() => settle('none'));
  try { const p = ad.load && ad.load(); if (p && p.catch) p.catch(() => { }); } catch (e) { }
  return ad;
}
function showVideo() {
  return new Promise(resolve => {
    if (pending) return resolve('busy');
    const a = instance(); if (!a) return resolve('none');
    pending = resolve; timer = setTimeout(() => settle('closed'), 180000);
    let shown; try { shown = a.show(); } catch (e) { return settle('none'); }
    if (shown && shown.catch) shown.catch(() => { const l = a.load && a.load(); if (l && l.then) l.then(() => a.show()).catch(() => settle('none')); else settle('none'); });
  });
}
let seq = 0;
const watchId = () => 'w' + Date.now().toString(36) + '-' + (++seq).toString(36) + '-' + Math.random().toString(36).slice(2, 8);

const SpinTap = window.SpinTap = {
  rules: AD_RULES, shopKeys: SHOP_KEYS, shopGift, doubleGift, questExtra,
  revived: false,
  ads() { const t = host(); return !!(unitNow() && t && typeof t.createRewardedVideoAd === 'function'); },
  left(key) { return adsLeft(STORE, today(), key); },
  newRun() { this.revived = false; },
  async watch(key, R) {
    if (!this.ads()) return { code: 'none' };
    if (this.left(key) <= 0) return { code: 'limit' };
    const r = await showVideo();
    if (r !== 'rewarded') return { code: r };
    const gift = typeof R === 'function' ? R() : R;
    const c = claimAd(STORE, today(), key, watchId());
    if (!c.ok) return { code: c.why === 'cap' ? 'limit' : c.why };
    if (gift) give(gift);
    saveStore();
    return { code: 'ok', R: gift };
  },
};

// ---------- free sources that replace the App Store items ----------
DAILY.splice(0, DAILY.length, ...TAP_DAILY.map(R => JSON.parse(JSON.stringify(R))));
{ const claim = questClaim; questClaim = function (k) { const c = claim(k); if (c) { give(questExtra(k)); saveStore(); } return c; }; }

// ---------- quality tier: html[data-tier] follows the 特效 setting (lite unless the player picked full) ----------
const tier = () => { document.documentElement.dataset.tier = STORE.fx === 'lite' ? 'lite' : 'full'; };
{ const save = saveStore; saveStore = function () { save(); tier(); }; tier(); }

// ---------- host capsule (··· ⊙ in the top-right corner) ----------
// Portrait: every top bar moves below it (--tap-top). Landscape has little height to give, so only the top-right
// groups (home top bar, page headers, in-run HUD row) move left of it (--tap-right, CSS in build_taptap.py).
function fit() {
  const t = host(); if (!t) return; let r = null;
  try { r = t.getMenuButtonBoundingClientRect && t.getMenuButtonBoundingClientRect(); } catch (e) { }
  const ok = r && r.bottom > 0 && r.left > 0, S = document.documentElement.style;
  if (land()) { S.removeProperty('--tap-top'); S.setProperty('--tap-right', (ok ? Math.max(0, Math.round(innerWidth - r.left + 6)) : 100) + 'px'); }
  else { S.removeProperty('--tap-right'); S.setProperty('--tap-top', (ok ? Math.round(r.bottom + 4) : 52) + 'px'); }
}
fit(); addEventListener('resize', fit);

// version line at the bottom of settings; the first video loads in the background
function late() {
  const fx = document.getElementById('optFx');
  if (fx && fx.parentNode && !document.getElementById('tapVersion')) {
    const v = document.createElement('button'); v.id = 'tapVersion'; v.textContent = '版本' + ' ' + VERSION;
    v.style.cssText = 'background:none;border:0;color:#bfcbff;font-size:13px;min-height:32px;touch-action:manipulation';
    let taps = 0, last = 0;
    v.onclick = () => {
      const now = performance.now();
      taps = now - last < 1000 ? taps + 1 : 1;
      last = now;
      if (taps === 5) { taps = 0; window.__tapReport(); }
    };
    document.getElementById('setSheet').appendChild(v);
  }
  setTimeout(() => { try { instance(); } catch (e) { } }, 2500);
}
if (document.readyState === 'loading') addEventListener('DOMContentLoaded', late); else late();
