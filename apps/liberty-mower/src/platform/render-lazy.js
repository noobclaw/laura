// TapTap build only: stands in for ../render.js so the home screen can be shown and tapped before Three.js, the
// effects and the physics engine (about 7 MB of script) are loaded. tools/taptap/esb.mjs points ui.js's import of
// './render.js' here; render.js itself becomes a separate chunk loaded with import() after the first paint.
// Until it arrives every call is a no-op; initPhysics() waits for it, and ui.js keeps the Start button disabled
// until initPhysics() resolves, so a run can never start without the 3D layer.
let R = null;
const later = new Promise(r => requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(r, 30))));
export const loading = later.then(() => import('../render.js')).then(m => {
  R = m; try { m.resize(); } catch (e) { }
  dispatchEvent(new Event('spin-3d-ready'));
  return m;
});
export function renderFrame(t, dt) { if (R) R.renderFrame(t, dt); }
export function updVisual(dt) { if (R) R.updVisual(dt); }
export async function initPhysics() { const m = await loading; return m.initPhysics(); }
export function resize() { if (R) R.resize(); }
export function resetVisual() { if (R) R.resetVisual(); }
export function requestShot(cb) { if (R) R.requestShot(cb); }
export function updateView() { if (R) R.updateView(); }
export function onHitFx(e) { if (R) R.onHitFx(e); }
export function warm() { if (R) R.warm(); }
export function ctxLostFor() { return R ? R.ctxLostFor() : -1; }
export function renderInfo() { return R ? R.renderInfo() : { w: 0, h: 0, pr: 1, dpr: devicePixelRatio || 1, step: 0, lite: true }; }
