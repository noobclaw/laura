// Platform host for the TapTap H5 mini-game. Only bundled by web/build-taptap.mjs.
//
// Inside TapTap the page runs in a WebView where the host injects a global `tap`. Two things come from it:
//  - storage: tap.setStorageSync / getStorageSync, verified by reading back, mirrored to localStorage. Some WebViews
//    lose localStorage between launches, which would wipe progress.
//  - rewarded video: tap.createRewardedVideoAd (a singleton). A reward is granted only when onClose reports isEnded.
// In a normal browser (local testing of this build) there is no `tap`: storage falls back to localStorage and
// ads report unavailable, so the game stays playable.
import { TAPTAP_REWARDED_UNITS } from './taptap-config.js';

// tap storage keeps up to about 1 MB per key; larger values stay in localStorage only.
const TAP_VALUE_LIMIT = 900_000;
// If the host never reports a close (crash, backgrounding), stop waiting so the UI unlocks.
const WATCH_TIMEOUT_MS = 180_000;

export function createTapStorage(host = globalThis) {
  const tap = () => host.tap;
  const local = () => { try { return host.localStorage ?? null; } catch { return null; } };
  const tapRead = key => {
    try {
      const value = tap()?.getStorageSync?.(key);
      return typeof value === 'string' && value !== '' ? value : null;
    } catch { return null; }
  };
  const tapWrite = (key, value) => {
    const api = tap();
    if (typeof api?.setStorageSync !== 'function') return false;
    try {
      api.setStorageSync(key, value);
      return tapRead(key) === value;
    } catch { return false; }
  };
  const tapRemove = key => { try { tap()?.removeStorageSync?.(key); } catch {} };
  return {
    getItem(key) {
      const fromTap = tapRead(key);
      if (fromTap !== null) return fromTap;
      try { return local()?.getItem(key) ?? null; } catch { return null; }
    },
    setItem(key, value) {
      const text = String(value);
      let stored = false;
      if (text.length <= TAP_VALUE_LIMIT) stored = tapWrite(key, text);
      else tapRemove(key); // never leave an older copy in tap storage that would shadow the newer local one
      try { local()?.setItem(key, text); stored = true; } catch (error) { if (!stored) throw error; }
    },
    removeItem(key) {
      tapRemove(key);
      try { local()?.removeItem(key); } catch {}
    },
  };
}

function orientationOf(host) {
  let width = host.innerWidth, height = host.innerHeight;
  if (!(width > 0 && height > 0)) {
    try {
      const info = host.tap?.getSystemInfoSync?.() ?? {};
      width = info.windowWidth || info.screenWidth;
      height = info.windowHeight || info.screenHeight;
    } catch {}
  }
  return width > height ? 'landscape' : 'portrait';
}

export function createRewardedVideo({ host = globalThis, units = TAPTAP_REWARDED_UNITS } = {}) {
  let ad = null, pending = null, serial = 0;
  const unitFor = () => units?.[orientationOf(host)] || null;
  const settle = outcome => {
    const resolve = pending;
    pending = null;
    resolve?.(outcome);
  };
  function instance() {
    if (ad) return ad;
    const api = host.tap, adUnitId = unitFor();
    if (typeof api?.createRewardedVideoAd !== 'function' || !adUnitId) return null;
    ad = api.createRewardedVideoAd({ adUnitId, orientation: orientationOf(host) });
    ad.onClose?.(res => settle(res && res.isEnded ? 'rewarded' : 'closed'));
    ad.onError?.(() => settle('unavailable'));
    ad.load?.()?.catch?.(() => {});
    return ad;
  }
  return {
    available: () => typeof host.tap?.createRewardedVideoAd === 'function' && Boolean(unitFor()),
    // Preload once the page is laid out, so the first tap shows a video without waiting.
    warm() { try { instance(); } catch {} },
    // -> 'rewarded' (watched to the end) | 'closed' (closed early) | 'unavailable' (no fill / not in TapTap) | 'busy'
    watch() {
      if (pending) return Promise.resolve('busy');
      let video;
      try { video = instance(); } catch { video = null; }
      if (!video) return Promise.resolve('unavailable');
      const id = ++serial;
      return new Promise(resolve => {
        pending = resolve;
        host.setTimeout?.(() => { if (pending === resolve && serial === id) settle('unavailable'); }, WATCH_TIMEOUT_MS);
        const show = () => Promise.resolve().then(() => video.show());
        show()
          .catch(() => Promise.resolve().then(() => video.load()).then(() => video.show()))
          .catch(() => { if (pending === resolve) settle('unavailable'); });
      });
    },
  };
}

// Copy the game's keys from tap storage back into localStorage at launch. Settings readers elsewhere (sound, music,
// motion) read localStorage directly; this keeps them right after a WebView cleared it.
export function hydrateLocalStorage(host = globalThis, prefix = 'sorting-') {
  try {
    const keys = host.tap?.getStorageInfoSync?.()?.keys ?? [];
    for (const key of keys) {
      if (typeof key !== 'string' || !key.startsWith(prefix)) continue;
      const value = host.tap.getStorageSync(key);
      if (typeof value === 'string' && value !== '' && host.localStorage?.getItem(key) !== value) host.localStorage?.setItem(key, value);
    }
  } catch {}
}

export function createPlatform(host = globalThis) {
  hydrateLocalStorage(host);
  // TapTap's WebView on mid-range phones cannot keep up with the full 3D presentation; use the light tier
  // (web/scenes.jsx and the html[data-tier=lite] rules in examples/game.css).
  if (host.document?.documentElement) host.document.documentElement.dataset.tier = 'lite';
  return {
    kind: 'taptap',
    storage: createTapStorage(host),
    ads: createRewardedVideo({ host }),
    menuButton: () => menuButtonRect(host),
  };
}

// TapTap draws its own capsule (··· / close) over the top-right corner of the page. Returns its rect in CSS px,
// or null when the host does not report one (then the page keeps a fixed reserve, see examples/game.css).
export function menuButtonRect(host = globalThis) {
  try {
    const rect = host.tap?.getMenuButtonBoundingClientRect?.();
    if (rect && rect.width > 0 && rect.height > 0 && rect.left > 0) return { left: rect.left, right: rect.right, top: rect.top, bottom: rect.bottom };
  } catch {}
  return null;
}
