// Runs a built mini-game package (dist/minigame-<target>/game.js) in Node with a fake `tt` (or `wx`) host drawn on
// @napi-rs/canvas, so the canvas screens can be driven by taps and screenshotted without the Douyin / WeChat tools.
// It is a smoke harness: it checks our code against the host API as documented, not the real hosts' quirks.
import { readFileSync, existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import vm from 'node:vm';

// CANVAS_MODULES: a node_modules folder holding @napi-rs/canvas when it is not installed with the app (CI).
const require = createRequire(process.env.CANVAS_MODULES ? path.join(process.env.CANVAS_MODULES, 'index.js') : import.meta.url);
const { Canvas, Image } = require('@napi-rs/canvas');

export async function launch({ dir, kind = 'tt', width = 390, height = 844, dpr = 2, capsule = true, storage = new Map(), ads = 'rewarded', launchScene = '', noIntl = false } = {}) {
  const handlers = { start: [], move: [], end: [], cancel: [], show: [], hide: [] };
  const errors = [];
  let screen = null, adShows = 0, sidebarOpened = 0;
  const host = {
    createCanvas() {
      const canvas = new Canvas(width * dpr, height * dpr);
      if (!screen) screen = canvas;
      return canvas;
    },
    createImage() {
      const image = new Image();
      const wrapper = {
        onload: null, onerror: null,
        get width() { return image.width; }, get height() { return image.height; },
        set src(file) {
          const full = path.join(dir, file);
          if (!existsSync(full)) { setTimeout(() => wrapper.onerror?.(new Error('missing')), 1); return; }
          image.onload = () => { wrapper._image = image; wrapper.onload?.(); };
          image.onerror = error => wrapper.onerror?.(error);
          image.src = readFileSync(full);
        },
      };
      return wrapper;
    },
    getSystemInfoSync: () => ({ windowWidth: width, windowHeight: height, pixelRatio: dpr, statusBarHeight: 47, safeArea: { top: 47, bottom: height - 34 }, platform: 'ios' }),
    getMenuButtonBoundingClientRect: () => (capsule ? { left: width - 97, right: width - 10, top: 51, bottom: 83, width: 87, height: 32 } : null),
    getFileSystemManager: () => ({
      readFile({ filePath, success, fail }) {
        const full = path.join(dir, filePath);
        setTimeout(() => {
          if (!existsSync(full)) return fail?.({ errMsg: 'no such file' });
          const bytes = readFileSync(full);
          success({ data: bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.length) });
        }, 1);
      },
    }),
    loadSubpackage({ name, success }) { setTimeout(success, 5); return { onProgressUpdate(fn) { fn({ progress: 100 }); } }; },
    getStorageSync: key => storage.get(key) ?? '',
    setStorageSync: (key, value) => { storage.set(key, value); },
    removeStorageSync: key => { storage.delete(key); },
    onTouchStart: fn => handlers.start.push(fn),
    onTouchMove: fn => handlers.move.push(fn),
    onTouchEnd: fn => handlers.end.push(fn),
    onTouchCancel: fn => handlers.cancel.push(fn),
    onShow: fn => handlers.show.push(fn),
    onHide: fn => handlers.hide.push(fn),
    getLaunchOptionsSync: () => ({ scene: launchScene }),
    checkScene: ({ success }) => setTimeout(() => success({ isExist: true }), 1),
    navigateToScene: ({ success }) => { sidebarOpened++; setTimeout(success, 1); },
    vibrateShort() {},
    shareAppMessage() {},
    onShareAppMessage() {},
    showShareMenu() {},
    createRewardedVideoAd() {
      let close = null, error = null;
      return {
        onClose(fn) { close = fn; }, onError(fn) { error = fn; },
        load: () => Promise.resolve(),
        show() {
          adShows++;
          if (ads === 'unavailable') return Promise.reject(new Error('no fill'));
          setTimeout(() => close?.({ isEnded: ads === 'rewarded' }), 5);
          return Promise.resolve();
        },
      };
    },
  };
  // A fresh global scope per launch.
  const context = {
    console: { log: (...a) => console.log(...a), warn: (...a) => console.warn(...a), error: (...a) => { errors.push(a.map(String).join(' ')); } },
    setTimeout, clearTimeout, setInterval, clearInterval, Promise, Date, Math, JSON,
    requestAnimationFrame: fn => setTimeout(() => fn(Date.now()), 16),
    [kind]: host,
  };
  if (noIntl) context.Intl = undefined;
  vm.createContext(context);
  context.globalThis = context;
  // The images handed to drawImage must be the canvas library's own Image objects.
  const unwrap = canvasProto => {
    const draw = canvasProto.drawImage;
    canvasProto.drawImage = function (image, ...rest) { return draw.call(this, image?._image ?? image, ...rest); };
  };
  const probe = new Canvas(1, 1).getContext('2d');
  if (!probe.constructor.prototype.__unwrapped) { unwrap(probe.constructor.prototype); probe.constructor.prototype.__unwrapped = true; }
  vm.runInContext(readFileSync(path.join(dir, 'game.js'), 'utf8'), context, { filename: 'game.js' });
  const cozy = () => context.__cozy;
  const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
  const touch = (phase, x, y) => { for (const fn of handlers[phase]) fn({ changedTouches: [{ identifier: 1, clientX: x, clientY: y }] }); };
  const api = {
    errors, cozy, wait, storage,
    get adShows() { return adShows; }, get sidebarOpened() { return sidebarOpened; },
    async until(test, ms = 15000, label = 'condition') {
      const end = Date.now() + ms;
      while (Date.now() < end) { if (test()) return; await wait(20); }
      throw new Error(`Timed out waiting for ${label}`);
    },
    async tap(x, y) { touch('start', x, y); await wait(30); touch('end', x, y); await wait(60); },
    async drag(x0, y0, x1, y1) { touch('start', x0, y0); for (let i = 1; i <= 6; i++) { touch('move', x0 + (x1 - x0) * i / 6, y0 + (y1 - y0) * i / 6); await wait(16); } touch('end', x1, y1); await wait(60); },
    region(id) { return cozy().ui.regions().find(r => r.id === id) ?? null; },
    async tapRegion(id) {
      await api.until(() => api.region(id), 5000, `region ${id}`);
      const r = api.region(id).rect;
      await api.tap(r.x + r.w / 2, r.y + r.h / 2);
    },
    hide() { for (const fn of handlers.hide) fn(); },
    show(scene = '') { for (const fn of handlers.show) fn({ scene }); },
    async shot(file) { await wait(80); const { writeFileSync } = await import('node:fs'); writeFileSync(file, await screen.encode('png')); },
  };
  return api;
}
