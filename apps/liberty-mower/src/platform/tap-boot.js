// TapTap only. Install before storage, legacy scripts and Three.js run.
import { restore, mirror, tapRead } from './tap-storage.js';

// i18n_tx wraps labels in __L(). LEGACY may have failed before its translator was usable.
function __L(key) {
  try { return window.__L(key); } catch (e) { return key; }
}
let done = false, pendingError;
function earlyError(message) {
  if (done || pendingError != null) return;
  // Give the 3D loader's own rejection handler priority over the capture listener.
  pendingError = setTimeout(() => {
    if (!done) window.__tapFail(new Error(message));
  }, 80);
}
function scriptError(e) {
  if (e.target && e.target.tagName === 'SCRIPT') {
    earlyError('Script load failed: ' + e.target.src);
  } else if (e.message) {
    const where = e.filename ? e.filename + ':' + e.lineno + ':' + e.colno + '\n' : '';
    earlyError(where + e.message);
  }
}
function rejected(e) {
  const reason = e.reason;
  earlyError(String(reason?.stack || reason?.message || reason));
}
addEventListener('error', scriptError, true);
addEventListener('unhandledrejection', rejected);

if (typeof globalThis === 'undefined') window.globalThis = window;
if (!window.WeakRef) window.WeakRef = class { constructor(target) { this.deref = () => target; } };
if (!window.FinalizationRegistry) window.FinalizationRegistry = class { register() {} unregister() { return false; } };
if (window.crypto && !crypto.randomUUID && crypto.getRandomValues) {
  crypto.randomUUID = () => {
    const b = crypto.getRandomValues(new Uint8Array(16));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    return Array.from(b, (n, i) => ([4, 6, 8, 10].includes(i) ? '-' : '') + (256 + n).toString(16).slice(1)).join('');
  };
}
function install(proto, key, value) {
  if (!proto[key]) Object.defineProperty(proto, key, { value, configurable: true, writable: true });
}
function at(index) {
  let i = Math.trunc(Number(index)) || 0;
  if (i < 0) i += this.length;
  return i >= 0 && i < this.length ? this[i] : undefined;
}
install(Array.prototype, 'at', at);
install(String.prototype, 'at', at);
install(String.prototype, 'replaceAll', function (search, replacement) {
  if (search instanceof RegExp) {
    if (!search.global) throw new TypeError('replaceAll requires a global RegExp');
    return String(this).replace(search, replacement);
  }
  const literal = String(search).replace(/[.*+?^$()|[\]\\]/g, '\\$&');
  return String(this).replace(new RegExp(literal, 'g'), replacement);
});
install(Object, 'fromEntries', entries => {
  const result = {};
  for (const [key, value] of entries)
    Object.defineProperty(result, key, { value, configurable: true, writable: true, enumerable: true });
  return result;
});
if (window.CanvasRenderingContext2D) install(CanvasRenderingContext2D.prototype, 'roundRect', function (x, y, w, h, radii = 0) {
  const list = Array.isArray(radii) ? radii : [radii];
  if (!list.length || list.length > 4) throw new RangeError('roundRect: 1–4 radii');
  const points = list.map(r => r && typeof r === 'object' ? [Number(r.x ?? 0), Number(r.y ?? 0)] : [+r, +r]);
  if (points.some(p => p.some(n => n < 0))) throw new RangeError('roundRect: negative radius');
  if (![x, y, w, h].every(Number.isFinite) || points.some(p => !p.every(Number.isFinite))) return;
  // CSS corner order. Reflect the path for negative dimensions, including its winding.
  const [a, b = a, c = a, d = b] = points;
  const W = Math.abs(w), H = Math.abs(h);
  const fit = (side, sum) => sum ? side / sum : 1;
  const scale = Math.min(1, fit(W, a[0] + b[0]), fit(W, c[0] + d[0]), fit(H, a[1] + d[1]), fit(H, b[1] + c[1]));
  const corner = (p, left, top, angle) => {
    const rx = p[0] * scale, ry = p[1] * scale;
    this.ellipse(left ? rx : W - rx, top ? ry : H - ry, rx, ry, 0, angle, angle + Math.PI / 2);
  };
  this.save();
  this.translate(x, y);
  this.scale(w < 0 ? -1 : 1, h < 0 ? -1 : 1);
  this.moveTo(a[0] * scale, 0);
  corner(b, false, true, -Math.PI / 2);
  corner(c, false, false, 0);
  corner(d, true, false, Math.PI / 2);
  corner(a, true, true, Math.PI);
  this.closePath();
  this.restore();
  this.moveTo(x, y);
});

const times = window.__tapTimes = { boot: performance.now() };
let observer;
const tap = window.tap;
try {
  window.__tapStore = restore(tap, localStorage);
  mirror(tap, localStorage, Storage.prototype, k => { window.__tapStoreFail = (window.__tapStoreFail || 0) + 1; console.warn('tap storage write failed: ' + k); });
} catch (e) { window.__tapStore = { error: String(e) }; }
try {
  if (localStorage.getItem('spin_lang') === null) localStorage.setItem('spin_lang', 'zh-Hans');
  let s = {}; try { s = JSON.parse(localStorage.getItem('lmo_save') || '{}') || {}; } catch (e) { s = null; }
  if (s && !('fx' in s)) { s.fx = 'lite'; localStorage.setItem('lmo_save', JSON.stringify(s)); }
  document.documentElement.dataset.tier = s && s.fx !== 'lite' ? 'full' : 'lite';
} catch (e) { document.documentElement.dataset.tier = 'lite'; }

// ---------- loading screen ----------
const FILES = window.__TAP_FILES || {};   // { 'game.js': bytes, 'chunk-xxx.js': bytes } written by the build
const total = Object.values(FILES).reduce((a, b) => a + b, 0) || 1;
const got = {}; let shown = 0;
function bar(p) { shown = Math.max(shown, p); const f = document.getElementById('tapLoadFill'), n = document.getElementById('tapLoadPct'); if (f) f.style.transform = `scaleX(${shown / 100})`; if (n) n.textContent = Math.round(shown) + '%'; }
function measure() { if (done) return; let b = 0; for (const k in got) b += got[k]; bar(Math.min(95, 8 + 87 * b / total)); }
try {
  const name = u => { try { return decodeURIComponent(new URL(u, location.href).pathname.split('/').pop()); } catch (e) { return ''; } };
  const seen = list => { for (const e of list) { const f = name(e.name); if (FILES[f]) got[f] = FILES[f]; } measure(); };
  seen(performance.getEntriesByType('resource'));
  observer = new PerformanceObserver(l => seen(l.getEntries()));
  observer.observe({ entryTypes: ['resource'] });
} catch (e) { }
const tick = setInterval(() => { if (!done) bar(Math.min(95, shown + (shown < 60 ? 1.2 : 0.3))); }, 250);   // parse time between files

let failure = '', gpu;
function device() {
  if (gpu) return gpu;
  // Reuse the live GL2 context. Release any temporary probes on memory-limited devices.
  let model = '?';
  function probe(type) {
    try {
      const live = type === 'webgl2' && window.__SPIN_3D__ && window.__SPIN_3D__.renderer;
      const gl = live ? live.getContext() : document.createElement('canvas').getContext(type);
      if (!gl) return '−';
      if (model === '?') {
        const ext = gl.getExtension('WEBGL_debug_renderer_info');
        model = gl.getParameter(ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
      }
      if (!live) gl.getExtension('WEBGL_lose_context')?.loseContext();
      return '✓';
    } catch (e) { return '−'; }
  }
  gpu = 'WebGL2 ' + probe('webgl2') + '   WebGL1 ' + probe('webgl') + '\nGPU  ' + model;
  return gpu;
}
function saveStatus() {
  if (!tap || !tap.getStorageSync) return '—';
  try {
    const local = localStorage.getItem('lmo_save');
    return local && tapRead(tap, 'lmo_save') === local ? '✓' : '!';
  } catch (e) { return '!'; }
}
function report() {
  document.getElementById('tapDiag')?.remove();
  const root = document.createElement('div');
  root.id = 'tapDiag';
  root.innerHTML = '<section role="dialog" aria-modal="true"><h2></h2><p></p><pre></pre><footer><button></button><button></button></footer></section>';
  root.querySelector('h2').textContent = (failure ? '啟動失敗' : '啟動報告') + '  ' + __SPIN_TAP_VERSION__;
  root.querySelector('p').textContent = failure ? '請重新載入，若仍無法遊玩，請截圖回報。' + '\n' + failure : '';
  const m = window.__SPIN_3D__;
  const stats = m && m.modelStats ? m.modelStats() : null;
  const ms = key => times[key] == null ? '—' : Math.round(times[key]) + ' ms';
  const lines = [
    'Boot ' + ms('boot') + '  ·  UI ' + ms('ui') + '  ·  3D ' + ms('script3D') + '  ·  ' + '就緒' + ' ' + ms('ready'),
    Object.keys(FILES).map(k => k + '  ' + FILES[k] + ' B').join('  ·  '),
    '模型' + ' ' + (stats ? stats.count + '/' + stats.total : '—') + '  ·  ' + document.documentElement.dataset.tier +
      '  ·  ' + '像素比' + ' ' + (stats ? m.renderInfo().pr : '—') + '  ·  FBO ' + (stats ? stats.fbo : '—'),
    'Tap ' + '存檔同步' + ' ' + saveStatus() + '  ·  ' + '寫入失敗' + ' ' + (window.__tapStoreFail || 0),
    gpu || 'WebGL / GPU …',
    innerWidth + '×' + innerHeight + '  ·  DPR ' + devicePixelRatio + '  ·  RAM ' + (navigator.deviceMemory || '?') + ' GB  ·  ' + location.protocol,
    'UA  ' + navigator.userAgent,
  ];
  const pre = root.querySelector('pre');
  pre.textContent = lines.join('\n');
  // Creating a diagnostic GL context can block for seconds on a cold GPU.
  function showDevice() {
    if (root.isConnected) pre.textContent = pre.textContent.replace('WebGL / GPU …', device());
  }
  const [close, reload] = root.querySelectorAll('button');
  close.textContent = '關閉';
  close.onclick = () => root.remove();
  reload.textContent = '重新載入';
  reload.onclick = () => location.reload();
  document.body.appendChild(root);
  if (!gpu) {
    if (pendingError != null && !times.request3D) setTimeout(showDevice, 250);
    else showDevice();
  }
}
window.__tapReport = report;
function finish(ready) {
  done = true;
  clearTimeout(pendingError);
  removeEventListener('error', scriptError, true);
  removeEventListener('unhandledrejection', rejected);
  clearInterval(tick);
  clearTimeout(limit);
  if (observer) observer.disconnect();
  const el = document.getElementById('tapLoad');
  if (!el) return;
  if (!ready) { el.remove(); return; }
  bar(100);
  el.style.opacity = '0';
  el.style.pointerEvents = 'none';
  setTimeout(() => el.remove(), 450);
}
window.__tapFail = error => {
  finish(false);
  failure = String(error?.message || error).slice(0, 320);
  const button = document.getElementById('btnStart');
  if (button) {
    button.disabled = false;
    button.textContent = '啟動失敗';
    button.onclick = report;
  }
  report();
};
addEventListener('spin-ui-ready', () => {
  failure = '';
  document.getElementById('tapDiag')?.remove();
  times.ready = window.__tapLoaded = performance.now();
  finish(true);
});
const limit = setTimeout(() => {
  // Stop covering the UI after 15 s. A slow chunk can still succeed until its own 20 s timeout.
  const button = document.getElementById('btnStart');
  const start = button && button.onclick;
  window.__tapFail(new Error('啟動超過 15 秒'));
  addEventListener('spin-ui-ready', () => { if (button && start) button.onclick = start; }, { once: true });
}, 15000);
