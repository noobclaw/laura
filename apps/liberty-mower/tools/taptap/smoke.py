"""Smoke test of the TapTap package in headless Chrome with a fake `tap` host.

Usage: python3 tools/taptap/smoke.py <folder with index.html> <out dir> [--chrome /path/to/chrome]
Checks: boots to the home screen; Simplified Chinese without the national-day words; nothing clickable under the
host capsule; the shop sells by video (no price), a finished video moves a pack one step and a full pack is granted;
a video closed early grants nothing; the save is mirrored into tap storage. Writes smoke-*.png and smoke.json.
"""
import functools, http.server, json, pathlib, sys, threading, time
from playwright.sync_api import sync_playwright

root, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve()
chrome = sys.argv[sys.argv.index('--chrome') + 1] if '--chrome' in sys.argv else None
out.mkdir(parents=True, exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(H, directory=str(root)))
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{srv.server_address[1]}/index.html'

FAKE = """
window.__tap = { store: {}, calls: [], ended: true };
window.tap = {
  getStorageSync: k => window.__tap.store[k] || '',
  setStorageSync: (k, v) => { window.__tap.store[k] = v; },
  removeStorageSync: k => { delete window.__tap.store[k]; },
  getSystemInfoSync: () => ({ windowWidth: innerWidth, windowHeight: innerHeight }),
  getMenuButtonBoundingClientRect: () => ({ left: innerWidth - 94, right: innerWidth - 7, top: 14, bottom: 46, width: 87, height: 32 }),
  createRewardedVideoAd: o => { window.__tap.calls.push(['create', o.adUnitId]); let close; return {
    onClose: f => close = f, onError: () => {}, load: () => Promise.resolve(),
    show: () => { window.__tap.calls.push(['show']); setTimeout(() => close && close({ isEnded: window.__tap.ended }), 150); return Promise.resolve(); } }; }
};
"""
UNDER = """() => { const c = window.tap.getMenuButtonBoundingClientRect();
  return [...document.querySelectorAll('button, .coinpill, .icb')].filter(n => { const r = n.getBoundingClientRect(), s = getComputedStyle(n);
    return r.width && r.height && s.visibility !== 'hidden' && s.display !== 'none' && n.offsetParent !== null && r.left < c.right && r.right > c.left && r.top < c.bottom && r.bottom > c.top; })
  .map(n => n.id || n.className || n.textContent.trim().slice(0, 10)); }"""
rep, errs = {}, []
def check(k, ok, d=''): rep[k] = 'pass' if ok else ('FAIL ' + str(d)).strip()
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=chrome, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    pg = b.new_context(viewport={'width': 844, 'height': 390}, device_scale_factor=2, locale='zh-CN').new_page()
    pg.on('pageerror', lambda e: errs.append(str(e)[:300]))
    pg.add_init_script(FAKE)
    t0 = time.time(); pg.goto(url)
    ok = True
    try: pg.wait_for_selector('#title.home:not(.hidden)', timeout=90000)
    except Exception as e: ok = False; errs.append('home not shown: ' + str(e)[:150])
    rep['secondsToHome'] = round(time.time() - t0, 1); check('home', ok)
    pg.wait_for_timeout(2500)
    pg.screenshot(path=str(out / 'smoke-home.png'))
    text = pg.evaluate('document.body.innerText')
    check('simplifiedChinese', '我的刀盾' in text and ('设置' in pg.content() or '开始' in text or '商店' in text), text[:120])
    words = [w for w in ('国庆', '國慶', '独立宣言', '自由万岁', '星条') if w in text]
    check('noNationalDayWords', not words, words)
    under = pg.evaluate(UNDER); check('homeClearOfCapsule', not under, under)
    check('versionLine', pg.evaluate("(document.getElementById('tapVersion')||{}).textContent||''").startswith('版本 V'))
    has_ads = pg.evaluate('window.SpinTap && window.SpinTap.available()')
    rep['adUnit'] = 'set' if has_ads else 'empty'
    pg.evaluate("document.getElementById('btnShop').click()"); pg.wait_for_timeout(800)
    shop = pg.evaluate("document.getElementById('shopov').innerText")
    check('noAppStorePrice', not any(s in shop for s in ('$', '¥', '￥', 'App Store')), shop[:200])
    pg.screenshot(path=str(out / 'smoke-shop.png'))
    shopwords = [w for w in ('国庆', '國慶', '独立宣言', '自由万岁', '星条', 'App Store') if w in shop]
    check('shopNoNationalDayOrStore', not shopwords, shopwords)
    if has_ads:
        check('shopSellsByVideo', '看视频' in shop, shop[:200])
        pid = 'com.laura.spinmower.starter'
        before = pg.evaluate("JSON.parse(localStorage.getItem('lmo_save')||'{}').starter||0")
        btn = f"document.querySelector('#shPay [data-p=\"{pid}\"]')"
        for i in range(5):
            pg.evaluate(f"{btn} && {btn}.click()"); pg.wait_for_timeout(700)
        after = pg.evaluate("JSON.parse(localStorage.getItem('lmo_save')||'{}').starter||0")
        check('packGrantedAfterFiveVideos', before == 0 and after == 1, (before, after))
        pg.evaluate("window.__tap.ended = false")
        r = pg.evaluate("window.SpinTap.watch('com.laura.spinmower.books3')")
        check('closedEarlyGrantsNothing', not r.get('done') and not r.get('step'), r)
    pg.evaluate("document.querySelectorAll('#shopov button').forEach(b => { if (b.textContent.trim() === '✕') b.click(); })")
    pg.evaluate("document.getElementById('shopov').classList.add('hidden'); document.getElementById('btnStart').click()")
    pg.wait_for_timeout(9000)
    pg.screenshot(path=str(out / 'smoke-play.png'))
    under = pg.evaluate(UNDER); check('playClearOfCapsule', not under, under)
    store = pg.evaluate('window.__tap.store')
    check('saveInTapStorage', len(store.get('lmo_save', '')) > 10, list(store))
    b.close()
rep['errors'] = errs[:15]
print(json.dumps(rep, ensure_ascii=False, indent=2)); (out / 'smoke.json').write_text(json.dumps(rep, ensure_ascii=False, indent=2))
sys.exit(0 if all(v == 'pass' for k, v in rep.items() if k not in ('errors', 'secondsToHome', 'adUnit')) else 1)
