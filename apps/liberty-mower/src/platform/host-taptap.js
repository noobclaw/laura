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

const UNIT = __SPIN_TAP_UNIT__;          // esbuild define: rewarded-video unit id from CI ('' = no video buttons)
const VERSION = __SPIN_TAP_VERSION__;    // esbuild define: package version, e.g. 'V1.0.1'
const host = () => window.tap;
window.SPIN_VERSION = VERSION;

// ---------- rewarded video: one instance for the whole game, 180 s timeout ----------
let ad = null, pending = null, timer = 0;
function settle(r) { const cb = pending; pending = null; clearTimeout(timer); if (cb) cb(r); }
function instance() {
  if (ad) return ad;
  const t = host(); if (!UNIT || !t || typeof t.createRewardedVideoAd !== 'function') return null;
  ad = t.createRewardedVideoAd({ adUnitId: UNIT });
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
  ads() { const t = host(); return !!(UNIT && t && typeof t.createRewardedVideoAd === 'function'); },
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

// ---------- host capsule (··· ⊙ in the top-right corner): every top bar sits below it ----------
function fit() {
  const t = host(); let gap = 0;
  try { const r = t && t.getMenuButtonBoundingClientRect && t.getMenuButtonBoundingClientRect(); if (r && r.bottom > 0) gap = Math.round(r.bottom + 4); } catch (e) { }
  if (!gap && t) gap = 52;
  if (gap) document.documentElement.style.setProperty('--tap-top', gap + 'px');
}
fit(); addEventListener('resize', fit);

// version line at the bottom of settings; the first video loads in the background
function late() {
  const fx = document.getElementById('optFx');
  if (fx && fx.parentNode && !document.getElementById('tapVersion')) {
    const v = document.createElement('div'); v.id = 'tapVersion'; v.textContent = '版本' + ' ' + VERSION;
    v.style.cssText = 'width:100%;text-align:center;font-size:12px;opacity:.6;margin-top:8px'; fx.parentNode.appendChild(v);
  }
  setTimeout(() => { try { instance(); } catch (e) { } }, 2500);
}
if (document.readyState === 'loading') addEventListener('DOMContentLoaded', late); else late();
