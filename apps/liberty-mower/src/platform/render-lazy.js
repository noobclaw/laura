// Only the TapTap UI imports this facade. Keep the first paint free of 3D work.
let R = null;
function load3D() {
  return new Promise((resolve, reject) => {
    const script = document.createElement('script');
    script.async = true;
    script.src = __SPIN_3D_FILE__;
    const timer = setTimeout(() => finish(new Error('3D 載入逾時（20 秒）')), 20000);
    function finish(error) {
      clearTimeout(timer);
      removeEventListener('error', onError);
      script.onerror = script.onload = null;
      if (error) { script.remove(); reject(error); }
      else resolve(window.__SPIN_3D__);
    }
    function failed(reason) {
      finish(new Error('3D 初始化失敗' + ' · ' + (reason.message || String(reason))));
    }
    function onError(e) {
      if (e.filename === script.src || document.currentScript === script) failed(e.error || e.message);
    }
    addEventListener('error', onError);
    script.onerror = () => finish(new Error('3D 檔案載入失敗' + ' · ' + __SPIN_3D_FILE__));
    script.onload = () => {
      if (window.__spin3DError || !window.__SPIN_3D__) return failed(window.__spin3DError || __SPIN_3D_FILE__);
      finish();
    };
    document.head.appendChild(script);
  });
}
export async function initPhysics() {
  await new Promise(resolve => requestAnimationFrame(() => setTimeout(resolve, 0)));
  window.__tapTimes.request3D = performance.now();
  const m = await load3D();
  window.__tapTimes.script3D = performance.now();
  m.resize();
  const ok = await m.initPhysics();
  R = m;
  dispatchEvent(new Event('spin-3d-ready'));
  return ok;
}
export function renderFrame(t, dt) { if (R) R.renderFrame(t, dt); }
export function updVisual(dt) { if (R) R.updVisual(dt); }
export function resize() { if (R) R.resize(); }
export function resetVisual() { if (R) R.resetVisual(); }
export function requestShot(cb) { if (R) R.requestShot(cb); }
export function updateView() { if (R) R.updateView(); }
export function onHitFx(e) { if (R) R.onHitFx(e); }
export function ctxLostFor() { return R ? R.ctxLostFor() : -1; }
export function renderInfo() { return R ? R.renderInfo() : { w: 0, h: 0, pr: 1, dpr: devicePixelRatio || 1, step: 0, lite: true }; }
