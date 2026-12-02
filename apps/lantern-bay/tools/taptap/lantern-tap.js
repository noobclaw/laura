// TapTap H5 bridge for Lantern Bay (2026-12). Inlined into index.html by tools/build_taptap.py only.
// GDScript reaches it through JavaScriptBridge (code/taptap_bridge.gd).
//  - save/load: tap.setStorageSync (read back to verify) + localStorage mirror; the WebView may drop IndexedDB.
//  - watch(cb): one rewarded video; cb('rewarded') only when onClose reports isEnded.
//    Other results: 'closed' (closed early), 'unavailable' (no fill / not inside TapTap), 'busy'.
window.lanternTap = (function () {
  var UNIT = window.LANTERN_AD_UNIT || '';
  var KEY = 'lanternbay-voyage';
  var LIMIT = 900000;
  var TIMEOUT = 180000;
  var ad = null, pending = null, timer = 0;
  function api() { return typeof window.tap === 'object' && window.tap ? window.tap : null; }
  function settle(result) {
    if (!pending) return;
    var cb = pending; pending = null; clearTimeout(timer);
    try { cb(result); } catch (e) { console.error(e); }
  }
  function instance() {
    if (ad) return ad;
    var t = api();
    if (!t || typeof t.createRewardedVideoAd !== 'function' || !UNIT) return null;
    ad = t.createRewardedVideoAd({ adUnitId: UNIT, orientation: 'portrait' });
    if (ad.onClose) ad.onClose(function (res) { settle(res && res.isEnded ? 'rewarded' : 'closed'); });
    if (ad.onError) ad.onError(function () { settle('unavailable'); });
    try { var p = ad.load && ad.load(); if (p && p.catch) p.catch(function () {}); } catch (e) {}
    return ad;
  }
  function tapRead() {
    try { var v = api() && api().getStorageSync(KEY); return typeof v === 'string' ? v : ''; } catch (e) { return ''; }
  }
  return {
    hasAds: function () { var t = api(); return !!(t && typeof t.createRewardedVideoAd === 'function' && UNIT); },
    load: function () {
      var v = tapRead();
      if (v) return v;
      try { return localStorage.getItem(KEY) || ''; } catch (e) { return ''; }
    },
    save: function (text) {
      text = String(text);
      var ok = false, t = api();
      if (t && typeof t.setStorageSync === 'function') {
        try {
          if (text.length <= LIMIT) { t.setStorageSync(KEY, text); ok = tapRead() === text; }
          else if (t.removeStorageSync) t.removeStorageSync(KEY);
        } catch (e) {}
      }
      try { localStorage.setItem(KEY, text); ok = true; } catch (e) {}
      return ok;
    },
    watch: function (cb) {
      if (pending) { cb('busy'); return; }
      var video = null;
      try { video = instance(); } catch (e) { video = null; }
      if (!video) { cb('unavailable'); return; }
      pending = cb;
      timer = setTimeout(function () { settle('unavailable'); }, TIMEOUT);
      Promise.resolve().then(function () { return video.show(); })
        .catch(function () { return Promise.resolve().then(function () { return video.load(); }).then(function () { return video.show(); }); })
        .catch(function () { settle('unavailable'); });
    },
    ready: function () {
      try { instance(); } catch (e) {}
    },
  };
})();
