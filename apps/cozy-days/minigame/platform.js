// Platform layer for the Douyin (`tt`) and WeChat (`wx`) mini-game editions.
//
// The two runtimes expose nearly the same API under different globals, so one module serves both; the few places
// where they differ (Douyin's sidebar revisit, WeChat's share menu) check `kind`. Everything the rest of the game
// needs from the host goes through here: screen canvas and size, touches, images, package files, storage, rewarded
// video, lifecycle, vibration and audio. No other file touches `tt` or `wx` directly.
import { MINIGAME_CONFIG } from './config.js';

const root = globalThis;
export const api = root.tt ?? root.wx ?? null;
export const kind = root.tt ? 'douyin' : root.wx ? 'wechat' : 'none';

const safe = (fn, fallback = null) => { try { return fn(); } catch { return fallback; } };

// ---------------------------------------------------------------- screen
export function systemInfo() {
  const info = safe(() => api.getWindowInfo?.() ?? null) ?? safe(() => api.getSystemInfoSync(), {}) ?? {};
  const width = info.windowWidth || info.screenWidth || 375;
  const height = info.windowHeight || info.screenHeight || 667;
  const dpr = Math.min(3, info.pixelRatio || 2);
  const top = info.safeArea?.top ?? info.statusBarHeight ?? 20;
  const bottom = info.safeArea ? Math.max(0, height - info.safeArea.bottom) : 0;
  const platform = safe(() => (api.getDeviceInfo?.() ?? api.getSystemInfoSync()).platform, '') || info.platform || '';
  return { width, height, dpr, safeTop: top, safeBottom: bottom, platform: String(platform).toLowerCase() };
}

// The host's capsule (··· / close) in the top-right corner, in screen px. Our top-right controls stay left of it.
export function menuButton() {
  const rect = safe(() => api.getMenuButtonBoundingClientRect?.());
  return rect && rect.width > 0 && rect.left > 0 ? { left: rect.left, right: rect.right, top: rect.top, bottom: rect.bottom } : null;
}

let screenCanvas = null;
export function screen() {
  if (!screenCanvas) screenCanvas = api.createCanvas();
  return screenCanvas;
}
// Offscreen canvases (shadow silhouettes, tinted glyphs, cached panels).
export const offscreen = (width, height) => {
  const canvas = api.createCanvas();
  canvas.width = Math.max(1, Math.round(width));
  canvas.height = Math.max(1, Math.round(height));
  return canvas;
};

// ---------------------------------------------------------------- input
// Touch handlers receive points in screen px: (phase, {id, x, y}).
export function onTouch(handler) {
  const relay = phase => event => {
    for (const touch of event.changedTouches ?? event.touches ?? []) {
      const x = touch.clientX ?? touch.x ?? touch.pageX, y = touch.clientY ?? touch.y ?? touch.pageY;
      handler(phase, { id: touch.identifier ?? 0, x, y });
    }
  };
  api.onTouchStart(relay('start'));
  api.onTouchMove(relay('move'));
  api.onTouchEnd(relay('end'));
  api.onTouchCancel(relay('cancel'));
}

// ---------------------------------------------------------------- package files
// Paths are package paths ('sub/art/x.webp'); subpackages must be loaded first (loadSubpackage).
export function loadImage(path) {
  return new Promise((resolve, reject) => {
    const image = api.createImage();
    image.onload = () => resolve(image);
    image.onerror = () => reject(new Error(`Image unavailable: ${path}`));
    image.src = path;
  });
}

export function readBinary(path) {
  return new Promise((resolve, reject) => {
    const fs = api.getFileSystemManager();
    fs.readFile({ filePath: path, success: res => resolve(res.data), fail: err => reject(new Error(`File unavailable: ${path} ${err?.errMsg ?? ''}`)) });
  });
}

export function loadSubpackage(name, onProgress) {
  return new Promise((resolve, reject) => {
    if (typeof api.loadSubpackage !== 'function') return resolve();
    const task = api.loadSubpackage({ name, success: () => resolve(), fail: err => reject(new Error(`Subpackage ${name} failed: ${err?.errMsg ?? ''}`)) });
    task?.onProgressUpdate?.(res => onProgress?.((res.progress ?? 0) / 100));
  });
}

// ---------------------------------------------------------------- storage
// The host storage is the only durable store. Each write is read back; a value that did not stick throws, so the
// save layer reports it instead of the player losing progress silently.
export function createStorage(host = api) {
  return {
    getItem(key) {
      const value = safe(() => host.getStorageSync(key));
      return typeof value === 'string' && value !== '' ? value : null;
    },
    setItem(key, value) {
      const text = String(value);
      host.setStorageSync(key, text);
      const back = safe(() => host.getStorageSync(key));
      if (back !== text) {
        const error = new Error('Storage write not verified');
        error.name = 'QuotaExceededError';
        throw error;
      }
    },
    removeItem(key) { safe(() => host.removeStorageSync(key)); },
  };
}

// ---------------------------------------------------------------- rewarded video
// Same contract as the TapTap edition (src/platform/host-taptap.js): watch() → 'rewarded' | 'closed' |
// 'unavailable' | 'busy'. The ad object is a singleton; onClose is registered once and a reward needs isEnded.
const WATCH_TIMEOUT_MS = 180_000;
export function createRewardedVideo({ host = api, unit = MINIGAME_CONFIG.rewardedUnit } = {}) {
  let ad = null, pending = null, serial = 0;
  const settle = outcome => { const resolve = pending; pending = null; resolve?.(outcome); };
  function instance() {
    if (ad) return ad;
    if (typeof host?.createRewardedVideoAd !== 'function' || !unit) return null;
    ad = host.createRewardedVideoAd({ adUnitId: unit });
    // WeChat before base library 2.1.0 passes no argument when the video ended normally.
    ad.onClose?.(res => settle(res == null || res.isEnded ? 'rewarded' : 'closed'));
    ad.onError?.(() => settle('unavailable'));
    safe(() => ad.load?.()?.catch?.(() => {}));
    return ad;
  }
  return {
    available: () => typeof host?.createRewardedVideoAd === 'function' && Boolean(unit),
    warm() { safe(instance); },
    watch() {
      if (pending) return Promise.resolve('busy');
      const video = safe(instance);
      if (!video) return Promise.resolve('unavailable');
      const id = ++serial;
      return new Promise(resolve => {
        pending = resolve;
        setTimeout(() => { if (pending === resolve && serial === id) settle('unavailable'); }, WATCH_TIMEOUT_MS);
        Promise.resolve().then(() => video.show())
          .catch(() => Promise.resolve().then(() => video.load()).then(() => video.show()))
          .catch(() => { if (pending === resolve) settle('unavailable'); });
      });
    },
  };
}

// ---------------------------------------------------------------- Douyin sidebar revisit (侧边栏复访)
// Douyin requires games to offer the "enter from the sidebar" path: show a button that explains it, and reward the
// player when the game was launched from the sidebar. checkScene says whether the sidebar exists in this Douyin
// version; launch scene 021036 means "opened from the sidebar"; navigateToScene opens the sidebar.
export function createSidebar(host = api) {
  const SIDEBAR_SCENES = new Set(['021036', '101036']);
  let launchScene = '';
  const sceneOf = options => String(options?.scene ?? '');
  if (kind === 'douyin') {
    launchScene = sceneOf(safe(() => host.getLaunchOptionsSync?.()));
    safe(() => host.onShow?.(options => { launchScene = sceneOf(options); }));
  }
  return {
    supported() {
      if (kind !== 'douyin' || typeof host.checkScene !== 'function') return Promise.resolve(false);
      return new Promise(resolve => {
        try { host.checkScene({ scene: 'sidebar', success: res => resolve(Boolean(res?.isExist)), fail: () => resolve(false) }); } catch { resolve(false); }
      });
    },
    fromSidebar: () => SIDEBAR_SCENES.has(launchScene),
    open() {
      return new Promise(resolve => {
        if (typeof host.navigateToScene !== 'function') return resolve(false);
        try { host.navigateToScene({ scene: 'sidebar', success: () => resolve(true), fail: () => resolve(false) }); } catch { resolve(false); }
      });
    },
  };
}

// ---------------------------------------------------------------- share
export function enableShareMenu(title) {
  if (kind === 'wechat') {
    safe(() => api.showShareMenu?.({ withShareTicket: false, menus: ['shareAppMessage', 'shareTimeline'] }));
    safe(() => api.onShareAppMessage?.(() => ({ title })));
    safe(() => api.onShareTimeline?.(() => ({ title })));
  } else if (kind === 'douyin') {
    safe(() => api.onShareAppMessage?.(() => ({ title })));
  }
}
export function share(title) {
  safe(() => api.shareAppMessage?.({ title }));
}

// ---------------------------------------------------------------- lifecycle, feedback
export const onShow = fn => safe(() => api.onShow?.(fn));
export const onHide = fn => safe(() => api.onHide?.(fn));
export const vibrate = () => safe(() => api.vibrateShort?.({ type: 'light' }));
export const audioContext = () => {
  const create = api?.createWebAudioContext;
  if (typeof create !== 'function') throw new Error('No Web Audio');
  return create.call(api);
};

// The player's calendar: a fixed offset in minutes (LocalCalendar's numeric zone, same sign as getTimezoneOffset).
// A fixed offset needs no Intl time zone data, which some trimmed mini-game engines lack.
export const calendarZone = () => new Date().getTimezoneOffset();
