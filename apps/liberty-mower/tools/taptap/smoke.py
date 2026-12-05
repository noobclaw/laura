"""Smoke test of the TapTap package in headless Chrome with a fake `tap` host.

Usage: python3 tools/taptap/smoke.py <folder with index.html> <out dir> [--chrome /path/to/chrome] [--no-ads]
  --no-ads  the package was built without an ad unit: every "watch a video" button must be hidden.
Checks (each one pass/FAIL in smoke.json; any FAIL exits 1):
  loading screen goes away; home in Simplified Chinese; html[data-tier=lite]; pixel ratio <= 1.5 once 3D is in;
  no App Store / paid tabs / prices / restore; nothing under the host capsule; shop video gives coins;
  a video closed early gives nothing; daily cap; revive by video once per run; results double coins once;
  the save is written to tap storage and comes back after localStorage is wiped; no page errors.
"""
import functools, http.server, json, pathlib, sys, threading, time
from playwright.sync_api import sync_playwright

root, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve()
chrome = sys.argv[sys.argv.index('--chrome') + 1] if '--chrome' in sys.argv else None
NO_ADS = '--no-ads' in sys.argv
out.mkdir(parents=True, exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(H, directory=str(root)))
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{srv.server_address[1]}/index.html'

# tap storage lives in sessionStorage so it survives a localStorage wipe and a reload, like the real host's storage
FAKE = """
window.__ads = { shows: 0, ended: true, creates: 0 };
window.tap = {
  getStorageSync: k => { const v = sessionStorage.getItem('tap:' + k); return v === null ? '' : v; },
  setStorageSync: (k, v) => { sessionStorage.setItem('tap:' + k, String(v)); },
  removeStorageSync: k => sessionStorage.removeItem('tap:' + k),
  getMenuButtonBoundingClientRect: () => ({ left: innerWidth - 94, right: innerWidth - 7, top: 14, bottom: 46, width: 87, height: 32 }),
  createRewardedVideoAd: o => { window.__ads.creates++; window.__ads.unit = o.adUnitId; let close; return {
    onClose: f => close = f, onError: () => {}, load: () => Promise.resolve(),
    show: () => { window.__ads.shows++; setTimeout(() => close && close({ isEnded: window.__ads.ended }), 120); return Promise.resolve(); } }; }
};
"""
UNDER = """() => { const c = window.tap.getMenuButtonBoundingClientRect();
  return [...document.querySelectorAll('button, .coinpill, .icb')].filter(n => { const r = n.getBoundingClientRect(), s = getComputedStyle(n);
    return r.width && r.height && s.visibility !== 'hidden' && s.display !== 'none' && n.offsetParent !== null && r.left < c.right && r.right > c.left && r.top < c.bottom && r.bottom > c.top; })
  .map(n => n.id || n.className || n.textContent.trim().slice(0, 10)); }"""
VIS = "s => { const e = document.querySelector(s); if (!e || e.classList.contains('hidden')) return false; const r = e.getBoundingClientRect(), c = getComputedStyle(e); return r.width > 0 && r.height > 0 && c.display !== 'none' && c.visibility !== 'hidden'; }"
rep, errs = {}, []
def check(k, ok, d=''): rep[k] = 'pass' if ok else ('FAIL ' + json.dumps(d, ensure_ascii=False)[:300]).strip()
def coins(pg): return pg.evaluate("STORE.coins || 0")
def wait_vis(pg, sel, ms=10000):
    try: pg.wait_for_function(f"({VIS})({json.dumps(sel)})", timeout=ms); return True
    except Exception: return False

with sync_playwright() as p:
    b = p.chromium.launch(executable_path=chrome, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    LAND = '--landscape' in sys.argv
    ctx = b.new_context(viewport={'width': 844, 'height': 390} if LAND else {'width': 390, 'height': 844}, device_scale_factor=3, locale='zh-CN')
    pg = ctx.new_page()
    pg.on('pageerror', lambda e: errs.append(str(e)[:300]))
    pg.add_init_script(FAKE)
    t0 = time.time(); pg.goto(url)
    try: pg.wait_for_selector('#tapLoad', state='detached', timeout=60000); gone = True
    except Exception: gone = False
    rep['secondsToLoaderGone'] = round(time.time() - t0, 1); check('loadingScreenGoes', gone)
    check('home', pg.evaluate(VIS, '#title'))
    t3 = time.time()
    try: pg.wait_for_function("!document.getElementById('btnStart').disabled", timeout=90000); ready3d = True
    except Exception: ready3d = False
    rep['secondsTo3D'] = round(time.time() - t0, 1); check('startEnabledAfter3D', ready3d)
    pg.wait_for_timeout(1200); pg.screenshot(path=str(out / 'smoke-home.png'))
    text = pg.evaluate('document.body.innerText')
    check('simplifiedChinese', '暴走割草机' in text and ('开始割草' in text or '继续' in text), text[:120])
    check('liteTier', pg.evaluate("document.documentElement.dataset.tier") == 'lite')
    pr = pg.evaluate("document.getElementById('gl').width / innerWidth"); rep['pixelRatio'] = round(pr, 2)
    check('pixelRatioCap', 0 < pr <= 1.51, pr)
    check('homeClearOfCapsule', not pg.evaluate(UNDER), pg.evaluate(UNDER))
    check('versionLine', pg.evaluate("(document.getElementById('tapVersion')||{}).textContent||''").startswith('版本 V'))
    paid = [s for s in ('#homePay', '#homePayAll', '#btnPack', '#shPay', '#shRestore', '#shCoins') if pg.evaluate(VIS, s)]
    check('noPaidEntriesOnHome', not paid, paid)

    # shop
    pg.evaluate("document.getElementById('btnShop').click()"); pg.wait_for_timeout(700)
    shop = pg.evaluate("document.getElementById('shopov').innerText"); tabs = pg.evaluate("[...document.querySelectorAll('#shSeg button')].filter(b => b.offsetParent).map(b => b.textContent)")
    rep['shopTabs'] = tabs
    check('shopNoAppStore', not any(s in shop for s in ('$', '¥', '￥', 'App Store', '特惠', '恢复购买', '恢復購買')), shop[:200])
    check('shopKeepsCoinItems', pg.evaluate("[...document.querySelectorAll('#shopov .shtab')].map(t => t.innerText).join(' ')").count('车型') >= 1 and '道具' in tabs)
    pg.screenshot(path=str(out / 'smoke-shop.png'))
    if NO_ADS:
        check('noVideoButtonsWithoutUnit', '免费' not in tabs and not pg.evaluate("!!document.querySelector('#shAds [data-ad]')"), tabs)
    else:
        check('shopVideoTab', tabs[:1] == ['免费'] and pg.evaluate("document.querySelectorAll('#shAds [data-ad]').length") == 4, tabs)
        c0 = coins(pg); pg.evaluate("document.querySelector('#shAds [data-ad=coins]').click()"); pg.wait_for_timeout(600)
        check('videoGivesCoins', coins(pg) > c0 and pg.evaluate("window.__ads.shows") == 1, (c0, coins(pg)))
        rep['adUnit'] = pg.evaluate("window.__ads.unit")
        pg.evaluate("window.__ads.ended = false"); c1 = coins(pg)
        pg.evaluate("document.querySelector('#shAds [data-ad=coins]').click()"); pg.wait_for_timeout(600)
        check('closedEarlyGivesNothing', coins(pg) == c1 and '没看完' in pg.evaluate("document.getElementById('shMsg').textContent"), (c1, coins(pg)))
        pg.evaluate("window.__ads.ended = true")
        for _ in range(8): pg.evaluate("{ const b = document.querySelector('#shAds [data-ad=card]'); b && b.click(); }"); pg.wait_for_timeout(450)
        check('dailyCap', pg.evaluate("SpinTap.left('card')") == 0 and pg.evaluate("STORE.tapAds.n.card") == 2, pg.evaluate("STORE.tapAds"))
        pg.screenshot(path=str(out / 'smoke-shop-videos.png'))
    pg.evaluate("document.getElementById('shClose').click()"); pg.wait_for_timeout(400)

    # a run: hero down -> revive by video (once), then the results screen -> double coins (once)
    pg.evaluate("document.getElementById('btnStart').click()"); pg.wait_for_timeout(1500)
    pg.evaluate("{ const b = [...document.querySelectorAll('#saveList button, .slot button, button')].find(b => b.offsetParent && /新的一局|开始/.test(b.textContent)); b && b.click(); }")
    pg.wait_for_function("G.state === 'play'", timeout=30000); pg.wait_for_timeout(3000)
    pg.screenshot(path=str(out / 'smoke-play.png'))
    check('playClearOfCapsule', not pg.evaluate(UNDER), pg.evaluate(UNDER))
    pg.evaluate("STORE.cards = 0; P.hp = 0; G.state = 'revive'"); wait_vis(pg, '#reviveov')
    rv = wait_vis(pg, '#btnRvAd', 3000 if NO_ADS else 10000)
    if NO_ADS: check('noReviveVideoWithoutUnit', not rv)
    else:
        check('reviveVideoOffered', rv)
        pg.screenshot(path=str(out / 'smoke-revive.png'))
        pg.evaluate("document.getElementById('btnRvAd').click()"); pg.wait_for_timeout(700)
        check('reviveByVideo', pg.evaluate("G.state") == 'play' and pg.evaluate("P.hp") > 0 and pg.evaluate("STORE.cards") == 0, pg.evaluate("[G.state, P.hp]"))
        pg.evaluate("P.hp = 0; G.state = 'revive'"); wait_vis(pg, '#reviveov'); pg.wait_for_timeout(500)
        check('reviveVideoOncePerRun', not pg.evaluate(VIS, '#btnRvAd'))
    pg.evaluate("P.coins = 500; reviveDecline()")
    check('resultsShown', wait_vis(pg, '#result', 15000)); pg.wait_for_timeout(1500)
    if NO_ADS: check('noDoubleWithoutUnit', not pg.evaluate(VIS, '#btnTapDbl'))
    else:
        c2 = coins(pg); check('doubleOffered', wait_vis(pg, '#btnTapDbl'))
        pg.screenshot(path=str(out / 'smoke-result.png'))
        pg.evaluate("document.getElementById('btnTapDbl').click()"); pg.wait_for_timeout(700)
        c3 = coins(pg); pg.evaluate("document.getElementById('btnTapDbl').click()"); pg.wait_for_timeout(700)
        check('doubleOnce', c3 > c2 and coins(pg) == c3 and pg.evaluate("document.getElementById('btnTapDbl').disabled"), (c2, c3, coins(pg)))

    # save: in tap storage, and back after the WebView loses localStorage
    pg.evaluate("saveStore()")
    same = pg.evaluate("window.tap.getStorageSync('lmo_save') === localStorage.getItem('lmo_save')")
    check('saveInTapStorage', same and len(pg.evaluate("window.tap.getStorageSync('lmo_save')")) > 50)
    want = coins(pg)
    pg.evaluate("localStorage.clear()"); pg.reload()
    try: pg.wait_for_selector('#tapLoad', state='detached', timeout=60000)
    except Exception: pass
    check('saveRestoredFromTap', coins(pg) == want and want > 0, (want, coins(pg)))
    rep['saveBytes'] = len(pg.evaluate("localStorage.getItem('lmo_save') || ''"))
    b.close()
rep['errors'] = errs[:15]
check('noPageErrors', not errs, errs[:3])
print(json.dumps(rep, ensure_ascii=False, indent=2)); (out / 'smoke.json').write_text(json.dumps(rep, ensure_ascii=False, indent=2))
sys.exit(0 if all(not str(v).startswith('FAIL') for v in rep.values()) else 1)
