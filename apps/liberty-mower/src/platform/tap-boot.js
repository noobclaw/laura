// TapTap build only: the first script in <head>, before the game reads anything (tools/taptap/esb.mjs bundles it
// as a classic script and build_taptap.py inlines it).
//  1. save: restore tap storage into localStorage, then mirror every save write into tap storage (tap-storage.js);
//  2. first launch: Simplified Chinese, light effects (html[data-tier=lite]: no shadows, no post effects,
//     pixel ratio at most 1.5);
//  3. loading screen (#tapLoad, also injected by build_taptap.py): real progress of the game files as they arrive,
//     weighted by size, at most 95 %; 100 % and fade out when ui.js reports `spin-ui-ready`; gone after 45 s anyway.
import { restore, mirror } from './tap-storage.js';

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
const got = {}; let shown = 0, done = false;
function bar(p) { shown = Math.max(shown, p); const f = document.getElementById('tapLoadFill'), n = document.getElementById('tapLoadPct'); if (f) f.style.transform = `scaleX(${shown / 100})`; if (n) n.textContent = Math.round(shown) + '%'; }
function measure() { if (done) return; let b = 0; for (const k in got) b += got[k]; bar(Math.min(95, 8 + 87 * b / total)); }
try {
  const name = u => { try { return decodeURIComponent(new URL(u, location.href).pathname.split('/').pop()); } catch (e) { return ''; } };
  const seen = list => { for (const e of list) { const f = name(e.name); if (FILES[f]) got[f] = FILES[f]; } measure(); };
  seen(performance.getEntriesByType('resource'));
  new PerformanceObserver(l => seen(l.getEntries())).observe({ type: 'resource', buffered: true });
} catch (e) { }
const tick = setInterval(() => { if (!done) bar(Math.min(95, shown + (shown < 60 ? 1.2 : 0.3))); }, 250);   // parse time between files
function finish() {
  if (done) return; done = true; clearInterval(tick); bar(100);
  const el = document.getElementById('tapLoad'); if (!el) return;
  el.style.opacity = '0'; el.style.pointerEvents = 'none'; setTimeout(() => el.remove(), 450);
  window.__tapLoaded = performance.now();
}
addEventListener('spin-ui-ready', finish);
setTimeout(finish, 45000);
