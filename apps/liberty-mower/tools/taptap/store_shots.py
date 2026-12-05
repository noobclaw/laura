"""TapTap store screenshots and gameplay recording from the TapTap package (Simplified Chinese, landscape 1920x1080).

Usage: python3 tools/taptap/store_shots.py <package dir> <out dir> [--chrome PATH]
Writes 1_mow.jpg 2_boss.jpg 3_home.jpg 4_heroes.jpg 5_garage.jpg (1920x1080), and play/ frames for the
实机录屏 (1280x720 at 30 fps, fake clock so it is smooth; the player steers with the keyboard, the game is the whole frame).
No `tap` host in the page, so nothing is shifted for the capsule.
"""
import functools, http.server, pathlib, sys, threading
from playwright.sync_api import sync_playwright

pkg, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve()
chrome = sys.argv[sys.argv.index('--chrome') + 1] if '--chrome' in sys.argv else None
APP = pathlib.Path(__file__).resolve().parents[2]
out.mkdir(parents=True, exist_ok=True); (out / 'play').mkdir(exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(H, directory=str(pkg)))
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{srv.server_address[1]}/index.html'
ARGS = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']
SETUP = "() => { localStorage.setItem('spin_lang', 'zh-Hans'); }"

def boot(pg, fx='full'):
    pg.goto(url); pg.wait_for_function("!document.getElementById('btnStart').disabled", timeout=120000)
    pg.add_script_tag(path=str(APP / 'tools' / 'sim.js'))
    # a player a week in: some coins, heroes levelled, full effects for the store pictures
    pg.evaluate("FX => { STORE.coins = 48600; STORE.fx = FX; STORE.mow = Object.assign(STORE.mow || {}, { h_hank: 9, eng: 2, tank: 2, edge: 2, rack: 1 }); STORE.best = 6; STORE.cards = 4; saveStore(); }", fx)
    pg.reload(); pg.wait_for_function("!document.getElementById('btnStart').disabled", timeout=120000)
    pg.add_script_tag(path=str(APP / 'tools' / 'sim.js'))

def play_to(pg, sec, boss=False):
    pg.evaluate("() => { document.getElementById('btnStart').click(); }"); pg.wait_for_timeout(800)
    pg.evaluate("() => { const b = [...document.querySelectorAll('button')].find(b => b.offsetParent && /新的一局|开始/.test(b.textContent)); b && b.click(); }")
    pg.wait_for_function("G.state === 'play'", timeout=30000)
    pg.evaluate("d => { window.NORENDER = 1; SIM.run({ policy: 'good', dur: d, cont: true }); }", sec)
    if boss:
        pg.evaluate("() => { for (let i = 0; i < 40 && !V2.boss; i++) SIM.run({ policy: 'good', dur: 15, cont: true }); }")
    pg.evaluate("() => { window.NORENDER = 0; G.state = 'play'; ['#levelup', '#boxov', '#reviveov', '#hlvov', '#btov'].forEach(s => { try { show(s, false); } catch (e) {} }); P.hp = P.maxHp; }")

VIDEO_ONLY = '--video-only' in sys.argv


def shots(p):
    b = p.chromium.launch(executable_path=chrome, args=ARGS)
    ctx = b.new_context(viewport={'width': 960, 'height': 540}, device_scale_factor=2, locale='zh-CN')
    pg = ctx.new_page(); pg.add_init_script(SETUP); boot(pg)
    pg.wait_for_timeout(1500); pg.screenshot(path=str(out / '3_home.jpg'), type='jpeg', quality=92)
    pg.evaluate("() => document.getElementById('btnUp').click()"); pg.wait_for_timeout(900)
    pg.screenshot(path=str(out / '4_heroes.jpg'), type='jpeg', quality=92)
    pg.evaluate("() => document.querySelectorAll('.xbtn').forEach(x => x.offsetParent && x.click())"); pg.wait_for_timeout(400)
    pg.evaluate("() => document.getElementById('btnCar').click()"); pg.wait_for_timeout(900)
    pg.screenshot(path=str(out / '5_garage.jpg'), type='jpeg', quality=92)
    pg.evaluate("() => document.querySelectorAll('.xbtn').forEach(x => x.offsetParent && x.click())"); pg.wait_for_timeout(400)
    play_to(pg, 150)
    pg.keyboard.down('KeyD'); pg.wait_for_timeout(2200); pg.screenshot(path=str(out / '1_mow.jpg'), type='jpeg', quality=92); pg.keyboard.up('KeyD')
    play_to(pg, 30, boss=True)
    pg.keyboard.down('KeyW'); pg.wait_for_timeout(2200); pg.screenshot(path=str(out / '2_boss.jpg'), type='jpeg', quality=92); pg.keyboard.up('KeyW')
    b.close()


def video(p):
    # 实机录屏: fake clock, 960x540 (ffmpeg upscales to 1280x720), 30 fps, about 20 s of steering
    b = p.chromium.launch(executable_path=chrome, args=ARGS)
    ctx = b.new_context(viewport={'width': 960, 'height': 540}, device_scale_factor=1, locale='zh-CN')
    pg = ctx.new_page(); pg.add_init_script(SETUP); boot(pg, 'lite')   # what TapTap players see by default
    play_to(pg, 60)
    pg.clock.install(); pg.wait_for_timeout(300)
    keys = ['KeyD', 'KeyW', 'KeyA', 'KeyS', 'KeyD', 'KeyS', 'KeyA', 'KeyW']
    n = 0
    for k in range(15):
        key = keys[k % len(keys)]; pg.keyboard.down(key)
        for _ in range(36):   # 1.2 s per stroke
            pg.clock.run_for(34 if n % 3 == 0 else 33)
            pg.screenshot(path=str(out / 'play' / f'{n:05d}.jpg'), type='jpeg', quality=92); n += 1
        pg.keyboard.up(key)
    b.close()
    print('frames', n)


with sync_playwright() as p:
    if not VIDEO_ONLY: shots(p)
    video(p)
