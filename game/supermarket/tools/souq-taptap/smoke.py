"""Boots the TapTap package in headless Chrome with a fake `tap` host and checks it starts, hides the loader,
keeps clear of the capsule and mirrors the save into tap storage. Writes smoke-*.png next to the report.

Usage: python3 smoke.py <package top folder (has index.html)> <out dir>
"""
import functools, http.server, json, pathlib, sys, threading, time
from playwright.sync_api import sync_playwright

root, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve()
out.mkdir(parents=True, exist_ok=True)
class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map, '.wasm': 'application/wasm', '.js': 'application/javascript'}
    def log_message(self, *args): pass
handler = functools.partial(Handler, directory=str(root))
server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{server.server_address[1]}/index.html'

FAKE_TAP = """
window.__tap = { store: {}, calls: [] };
window.tap = {
  getStorageSync: k => window.__tap.store[k] || '',
  setStorageSync: (k, v) => { window.__tap.store[k] = v; window.__tap.calls.push(['set', k]); },
  getSystemInfoSync: () => ({ windowWidth: innerWidth, windowHeight: innerHeight }),
  getMenuButtonBoundingClientRect: () => ({ left: innerWidth - 94, right: innerWidth - 7, top: 14, bottom: 46, width: 87, height: 32 }),
  createRewardedVideoAd: o => { window.__tap.calls.push(['create', o.adUnitId]); let close; return {
    onClose: f => close = f, onError: () => {}, load: () => Promise.resolve(),
    show: () => { window.__tap.calls.push(['show']); setTimeout(() => close && close({ isEnded: true }), 200); return Promise.resolve(); } }; }
};
"""
report, errors = {}, []
def check(name, ok, detail=''): report[name] = 'pass' if ok else f'FAIL {detail}'.strip()
with sync_playwright() as p:
    browser = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    page = browser.new_context(viewport={'width': 390, 'height': 844}, device_scale_factor=2).new_page()
    page.on('pageerror', lambda e: errors.append(str(e)[:300]))
    page.on('console', lambda m: errors.append(m.text[:300]) if m.type == 'error' else None)
    page.add_init_script(FAKE_TAP)
    t0 = time.time(); page.goto(url)
    page.wait_for_timeout(1500); page.screenshot(path=str(out / 'smoke-loading.png'))
    try:
        page.wait_for_function('window.__souqReady || window.__souqError', timeout=240000)
    except Exception as e:
        errors.append('not ready: ' + str(e)[:200])
    report['secondsToReady'] = round(time.time() - t0, 1)
    check('ready', bool(page.evaluate('window.__souqReady')), str(page.evaluate('window.__souqError || ""')))
    page.wait_for_timeout(2500)
    check('loaderGone', page.evaluate("!document.getElementById('loader')"))
    check('canvasBelowCapsule', page.evaluate("document.getElementById('unity-canvas').getBoundingClientRect().top >= 46"))
    page.screenshot(path=str(out / 'smoke-store.png'))
    page.wait_for_timeout(7000)   # the game saves every 5 s
    store = page.evaluate('window.__tap.store')
    check('savedInTapStorage', len(store.get('save.v2', '')) > 100, json.dumps(list(store)))
    page.screenshot(path=str(out / 'smoke-later.png'))
    browser.close()
report['errors'] = errors[:20]
print(json.dumps(report, ensure_ascii=False, indent=2))
(out / 'smoke.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
sys.exit(0 if all(v == 'pass' for k, v in report.items() if k not in ('errors', 'secondsToReady')) else 1)
