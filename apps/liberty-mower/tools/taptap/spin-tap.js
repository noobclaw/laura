// TapTap H5 mini-game bridge for Spin Mower (我的刀盾). tools/build_taptap.py inlines this as the first <script> of
// the TapTap index.html, before the game's own scripts. Only the TapTap package carries it.
//  - storage: the save ('lmo_save'), language and video progress are mirrored into tap storage, because a WebView
//    can lose localStorage; on start a missing local copy is restored from tap storage.
//  - window.SpinTap: the shop's paid items become rewarded-video packs (src/ui.js tapBuy). A reward counts only
//    when the host reports the video ended (isEnded). Per-day cap on videos.
//  - the host capsule (··· / close) over the top-right corner: --tap-top pushes every top bar below it.
(function () {
  var UNIT = '__SPIN_TAP_UNIT__'; if (UNIT.indexOf('__') === 0) UNIT = '';
  var VERSION = '__SPIN_TAP_VERSION__';
  window.SPIN_VERSION = VERSION;
  var tap = function () { return window.tap; };
  var KEYS = ['lmo_save', 'spin_lang', 'spin_tap_ads'];
  var proto = Storage.prototype, rawSet = proto.setItem, rawGet = proto.getItem, rawRemove = proto.removeItem;
  // restore what the WebView lost, before the game reads it
  try {
    KEYS.forEach(function (k) {
      if (rawGet.call(localStorage, k) !== null) return;
      var t = tap(), v = ''; try { v = t && t.getStorageSync ? t.getStorageSync(k) : ''; } catch (e) {}
      if (typeof v === 'string' && v) rawSet.call(localStorage, k, v);
    });
    if (rawGet.call(localStorage, 'spin_lang') === null) rawSet.call(localStorage, 'spin_lang', 'zh-Hans');
    // first launch in a TapTap WebView starts on the light effects (settings > 特效 switches back)
    if (rawGet.call(localStorage, 'lmo_save') === null) rawSet.call(localStorage, 'lmo_save', '{"fx":"lite"}');
  } catch (e) {}
  proto.setItem = function (k, v) {
    rawSet.call(this, k, v);
    if (this === window.localStorage && KEYS.indexOf(k) >= 0) { var t = tap(); try { if (t && t.setStorageSync && String(v).length < 900000) t.setStorageSync(k, String(v)); } catch (e) {} }
  };
  proto.removeItem = function (k) { rawRemove.call(this, k); if (this === window.localStorage && KEYS.indexOf(k) >= 0) { var t = tap(); try { t && t.removeStorageSync && t.removeStorageSync(k); } catch (e) {} } };

  // ---------- rewarded video ----------
  var ad = null, pending = null, timer = null;
  function settle(r) { var cb = pending; pending = null; clearTimeout(timer); if (cb) cb(r); }
  function instance() {
    if (ad) return ad;
    var t = tap(); if (!UNIT || !t || typeof t.createRewardedVideoAd !== 'function') return null;
    ad = t.createRewardedVideoAd({ adUnitId: UNIT, orientation: innerWidth > innerHeight ? 'landscape' : 'portrait' });
    if (ad.onClose) ad.onClose(function (res) { settle(res && res.isEnded ? 'rewarded' : 'closed'); });
    if (ad.onError) ad.onError(function () { settle('unavailable'); });
    try { var p = ad.load && ad.load(); if (p && p.catch) p.catch(function () {}); } catch (e) {}
    return ad;
  }
  function showVideo() {
    return new Promise(function (resolve) {
      if (pending) return resolve('busy');
      var a = instance(); if (!a) return resolve('unavailable');
      pending = resolve; timer = setTimeout(function () { settle('closed'); }, 180000);
      var shown; try { shown = a.show(); } catch (e) { return settle('unavailable'); }
      if (shown && shown.catch) shown.catch(function () { var l = a.load && a.load(); if (l && l.then) l.then(function () { return a.show(); }).catch(function () { settle('unavailable'); }); else settle('unavailable'); });
    });
  }
  // videos needed per item (replaces the App Store prices); items not listed are not offered on TapTap
  var P = 'com.laura.spinmower.';
  var NEED = {}; NEED[P + 'starter'] = 5; NEED[P + 'revive5'] = 2; NEED[P + 'books3'] = 2; NEED[P + 'xbooks5'] = 2;
  NEED[P + 'hero.baby'] = 12; NEED[P + 'hero.earl'] = 12; NEED[P + 'hero.santa'] = 12;
  var DAILY_CAP = 20;
  function today() { var d = new Date(); return d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate(); }
  function state() { var s = {}; try { s = JSON.parse(rawGet.call(localStorage, 'spin_tap_ads') || '{}') || {}; } catch (e) {} if (s.day !== today()) { s.day = today(); s.n = 0; } s.p = s.p || {}; return s; }
  function save(s) { try { localStorage.setItem('spin_tap_ads', JSON.stringify(s)); } catch (e) {} }
  var zh = function () { return String(rawGet.call(localStorage, 'spin_lang') || 'zh-Hans').indexOf('zh') === 0; };
  window.SpinTap = {
    available: function () { var t = tap(); return !!(UNIT && t && typeof t.createRewardedVideoAd === 'function'); },
    offer: function () { return this.available() ? Object.keys(NEED) : []; },
    label: function (pid) { var s = state(); return (zh() ? '看视频 ' : 'Watch ') + (s.p[pid] || 0) + '/' + NEED[pid]; },
    watch: function (pid) {
      var need = NEED[pid]; if (!need) return Promise.resolve({ code: 'none' });
      if (!this.available()) return Promise.resolve({ code: 'none' });
      if (state().n >= DAILY_CAP) return Promise.resolve({ code: 'limit' });
      return showVideo().then(function (r) {
        if (r !== 'rewarded') return { code: r === 'unavailable' ? 'none' : 'closed' };
        var s = state(); s.n++; var n = (s.p[pid] || 0) + 1;
        if (n >= need) { s.p[pid] = 0; s.seq = (s.seq || 0) + 1; save(s); return { done: true, tid: 'tap-' + pid + '-' + Date.now() + '-' + s.seq }; }
        s.p[pid] = n; save(s); return { step: true, n: n, need: need };
      });
    }
  };

  // ---------- capsule + version ----------
  function fit() {
    var t = tap(), gap = 0;
    try { var r = t && t.getMenuButtonBoundingClientRect && t.getMenuButtonBoundingClientRect(); if (r && r.bottom > 0) gap = Math.round(r.bottom + 4); } catch (e) {}
    if (!gap && t) gap = 52;
    if (gap) document.documentElement.style.setProperty('--tap-top', gap + 'px');
  }
  fit(); addEventListener('resize', fit);
  addEventListener('DOMContentLoaded', function () {
    var fx = document.getElementById('optFx'); if (!fx || !fx.parentNode) return;
    var v = document.createElement('div'); v.id = 'tapVersion'; v.textContent = (zh() ? '版本 ' : 'Version ') + VERSION;
    v.style.cssText = 'width:100%;text-align:center;font-size:12px;opacity:.6;margin-top:8px';
    fx.parentNode.appendChild(v);
    setTimeout(function () { try { instance(); } catch (e) {} }, 2500);   // preload the first video
  });
})();
