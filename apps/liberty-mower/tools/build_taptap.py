"""TapTap H5 mini-game package of Spin Mower (暴走割草机), mainland China, no in-app purchases, rewarded videos.

Usage: python3 tools/build_taptap.py V1.0.2
  env  SPIN_TAPTAP_PORTRAIT_UNIT, SPIN_TAPTAP_LANDSCAPE_UNIT  rewarded-video unit ids (Dirichlet 推广位 ID, one per screen
       orientation; one alone serves both); both empty = every "watch a video" button hidden
       ESBUILD, ACORN             as for build.py
Output: dist/taptap-h5/spin-mower/{index.html, game.js, c-*.js}   (the folder CI uploads; its zip is the upload)
        dist/spin-mower-taptap-h5-<version>.zip                    (one top folder, index.html inside, ASCII paths)

Works on a copy of the sources (build/taptap-src); the web/iOS sources and index.html are not touched:
  1. mainland wording: the US national-day theme becomes a summer night (NEUTRAL); US flags -> racing flags;
  2. App Store content out: product catalogue emptied, shop tabs 特惠/金币 replaced by a video tab, 恢复购买 removed,
     App Store strings removed from the dictionaries (ui.js's own App Store code is dropped by __TAP__ = true);
  3. build.py in TapTap mode (SPIN_TAP=1): tools/taptap/esb.mjs swaps the platform layer (host.js -> host-taptap.js)
     and splits render.js (Three.js, effects) into a chunk loaded after the first paint;
  4. <head> gets the boot script (tap storage, Simplified Chinese, light effects) and a loading screen with real
     progress; top bars move below the host capsule; Google Fonts links dropped (blocked in mainland China);
  5. guards: the build fails if any file still carries App Store / StoreKit / Game Center / review / national-day
     content, a US flag pattern, an external URL, or a non-ASCII path.
"""
import json, os, re, shutil, subprocess, sys, zipfile

D = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = sys.argv[1] if len(sys.argv) > 1 else 'V1.0.2'
if not re.fullmatch(r'V\d+\.\d+\.\d+', VERSION): sys.exit('version must look like V1.0.2')
UNIT = os.environ.get('SPIN_TAPTAP_PORTRAIT_UNIT', '').strip()
UNIT_L = os.environ.get('SPIN_TAPTAP_LANDSCAPE_UNIT', '').strip()

# Mainland wording: the US national-day theme becomes a neutral summer-night theme, in the source text (the game's
# zh-Hant) and in every language. key -> (zh-Hant, zh-Hans, en, ja, ko, de, fr, es, ar)
NEUTRAL = {
    # 2026-12-04: TapTap already has a game named 我的刀盾, so the mainland package is 暴走割草机 (iOS keeps its name)
    'SPIN MOWER 我的刀盾': ("SPIN MOWER 暴走割草機", "SPIN MOWER 暴走割草机", "SPIN MOWER Blade Clash", "SPIN MOWER ブレードクラッシュ", "SPIN MOWER 블레이드 클래시", "SPIN MOWER Blade Clash", "SPIN MOWER Blade Clash", "SPIN MOWER Blade Clash", "SPIN MOWER Blade Clash"),
    'Spin Mower 我的刀盾': ("Spin Mower 暴走割草機", "Spin Mower 暴走割草机", "Spin Mower: Blade Clash", "Spin Mower：ブレードクラッシュ", "Spin Mower: 블레이드 클래시", "Spin Mower: Blade Clash", "Spin Mower Blade Clash", "Spin Mower Blade Clash", "Spin Mower Blade Clash"),
    '我的刀盾': ("暴走割草機", "暴走割草机", "Blade Clash", "ブレードクラッシュ", "블레이드 클래시", "Blade Clash", "Blade Clash", "Blade Clash", "Blade Clash"),
    '國慶煙火': ('夏夜煙火', '夏夜烟火', 'Summer Night Fireworks', '夏夜の花火', '여름밤 불꽃놀이', 'Sommernachtsfeuerwerk', "Feux d'artifice d'été", 'Fuegos artificiales de verano', 'ألعاب نارية في ليلة صيفية'),
    '國慶禮盒': ('煙火禮盒', '烟火礼盒', 'Fireworks Gift Box', '花火ギフトボックス', '불꽃놀이 선물 상자', 'Feuerwerks-Geschenkbox', "Coffret feux d'artifice", 'Caja de fuegos artificiales', 'صندوق هدايا الألعاب النارية'),
    '星條刃': ('流星刃', '流星刃', 'Meteor Blade', '流星の刃', '유성 칼날', 'Meteorklinge', 'Lame météore', 'Hoja meteoro', 'نصل الشهاب'),
    '星條巨像': ('流星巨像', '流星巨像', 'Meteor Colossus', '流星の巨像', '유성 거상', 'Meteorkoloss', 'Colosse météore', 'Coloso meteoro', 'عملاق الشهاب'),
    '楓樹街的國慶夜': ('楓樹街的夏夜', '枫树街的夏夜', 'Summer Night on Maple Street', 'メープル通りの夏の夜', '메이플 거리의 여름밤', 'Sommernacht in der Maple Street', "Nuit d'été sur Maple Street", 'Noche de verano en Maple Street', 'ليلة صيفية في شارع القيقب'),
    '獨立宣言': ('割草手冊', '割草手册', "Mower's Handbook", '芝刈りの手引き', '잔디깎기 안내서', 'Rasenmäher-Handbuch', 'Manuel de la tondeuse', 'Manual del cortacésped', 'دليل جزّ العشب'),
    '自由之刃': ('疾風之刃', '疾风之刃', 'Gale Blade', '疾風の刃', '질풍의 칼날', 'Sturmklinge', 'Lame de la tempête', 'Hoja vendaval', 'نصل العاصفة'),
    '自由審判': ('草坪審判', '草坪审判', 'Lawn Judgment', '芝生の審判', '잔디의 심판', 'Rasengericht', 'Jugement de la pelouse', 'Juicio del césped', 'حكم المرج'),
    '自由萬歲！': ('草坪萬歲！', '草坪万岁！', 'Long Live the Lawn!', '芝生万歳！', '잔디 만세!', 'Es lebe der Rasen!', 'Vive la pelouse !', '¡Viva el césped!', 'يحيا المرج!'),
}
NLANGS = ['zh-Hans', 'en', 'ja', 'ko', 'de', 'fr', 'es', 'ar']
GENERIC = [('國慶', '夏夜'), ('獨立日', '夏夜'), ('星條', '流星')]   # what is left after NEUTRAL (comments)
NATIONAL = ['國慶', '国庆', '星條', '星条', '獨立宣言', '独立宣言', '獨立日', '自由萬歲', '自由万岁', 'Fourth of July', 'Independence',
            'Stars and Stripes', 'Star-Spangled', 'Liberty Blade', 'Liberty Judgment', '独立記念', '독립']


def neutral_src(text):
    for k in sorted(NEUTRAL, key=len, reverse=True): text = text.replace(k, NEUTRAL[k][0])
    for a, b in GENERIC: text = text.replace(a, b)
    return text


# Strings that must not reach a TapTap package (App Store payment, Apple services, US national-day theme)
BANNED = ['App Store', 'StoreKit', 'SpinNative', 'com.laura.spinmower', 'apps.apple.com', 'Game Center', 'GameCenter',
          "nat('review')", 'requestReview', '恢復購買', '恢复购买', '特惠', '我的刀盾'] + NATIONAL
DICT_DROP = re.compile(r'App Store|恢復購買|特惠')   # dictionary keys of App Store UI (their code is gone)


def sub1(text, old, new, what):
    if text.count(old) != 1: sys.exit(f'{what}: expected exactly one match in the source; update tools/build_taptap.py')
    return text.replace(old, new)


def rd(p): return open(p, encoding='utf-8').read()
def wr(p, s): open(p, 'w', encoding='utf-8').write(s)


src = os.path.join(D, 'build', 'taptap-src')
shutil.rmtree(src, ignore_errors=True)
shutil.copytree(D, src, ignore=shutil.ignore_patterns('qa', 'build', 'dist', 'store', 'docs', 'index.html', '*.png'))

# ---- 1. dictionaries: App Store UI out, mainland wording, TapTap-only strings in ----
extra_dir = os.path.join(D, 'i18n', 'taptap')
for f in sorted(os.listdir(os.path.join(src, 'i18n'))):
    if not f.endswith('.json'): continue
    lang = f[:-5]; p = os.path.join(src, 'i18n', f); words = json.load(open(p, encoding='utf-8'))
    for k in [k for k in words if DICT_DROP.search(k)]: del words[k]
    if lang in NLANGS:
        i = NLANGS.index(lang) + 1
        for k, v in NEUTRAL.items():
            if k not in words: sys.exit(f'{k} is not in {f} any more; update NEUTRAL in tools/build_taptap.py')
        for k in [k for k in words if any(t in k for t in NEUTRAL)]:
            v = words.pop(k)
            if k in NEUTRAL: v = NEUTRAL[k][i]
            elif lang == 'zh-Hans': v = v.replace('国庆烟火', '夏夜烟火')
            words[neutral_src(k)] = v
    extra = os.path.join(extra_dir, f)
    if os.path.exists(extra): words.update(json.load(open(extra, encoding='utf-8')))
    wr(p, json.dumps(words, ensure_ascii=False, separators=(',', ':')))
for d in ('sim', 'src'):
    for f in os.listdir(os.path.join(src, d)):
        if f.endswith(('.js', '.html')): p = os.path.join(src, d, f); wr(p, neutral_src(rd(p)))

# ---- 2. US flags -> racing flags (models are classic scripts, patched on the copy) ----
p = os.path.join(src, 'sim', 'models.js'); m = rd(p)
m = sub1(m, "const colAt = (u, v) => (u < .42 && v < .54) ? COL.navy : (Math.floor(v * 13) % 2 ? COL.white : COL.red);",
         "const colAt = (u, v) => ((Math.floor(u * 6) + Math.floor(v * 4)) % 2 ? COL.white : COL.ink); // TapTap: racing flag", 'flag pattern in sim/models.js')
wr(p, m)
p = os.path.join(src, 'sim', 'wbmodels.js'); w = rd(p)
pole = re.search(r"M\.flagpole = \(\) => \{.*?return m; \};", w)
if not pole or '#2a4fae' not in pole.group(0): sys.exit('flagpole model changed in sim/wbmodels.js; update tools/build_taptap.py')
chk = ''.join(f".push().t({-20 + 4 * i + 2}, {74 + 4 * j + 2}, .6).rbox(2, 2, .2, .1, 1).pop()" for i in range(4) for j in range(2) if (i + j) % 2)
w = w.replace(pole.group(0), "M.flagpole = () => { const m = new MB(); m.mat(H('#c9d2e2'), .9, 0, .4).cyl(1.2, 90, 6); m.mat(H('#ffffff'), .3, .1, 0).push().t(-14, 78, 0).rbox(14, 8, .5, .3, 1).pop(); m.mat(H('#15131c'), .3, .1, 0)" + chk + "; return m; }; // TapTap: racing flag")
wr(p, w)
p = os.path.join(src, 'sim', 'lmmodels.js'); l = rd(p)
b5 = re.search(r"M\.blade5 = \(\) => \{.*", l)
if not b5 or "'#e2283c'" not in b5.group(0): sys.exit('blade5 model changed in sim/lmmodels.js; update tools/build_taptap.py')
l = l.replace(b5.group(0), b5.group(0).replace("'#f4f1e8'", "'#ffd24a'").replace("'#e2283c'", "'#ff8a1a'").replace("'#1f3f9e'", "'#6b3fd6'"))
wr(p, l)

# ---- 3. App Store catalogue and native-shell hooks out of the classic scripts ----
p = os.path.join(src, 'sim', 'v2.js'); v = rd(p)
prod = re.search(r"\n// 內購商品（App Store Connect[^\n]*\nconst PID = 'com\.laura\.spinmower\.';\nconst PROD = \{.*?\n(?=function iapGrant)", v, re.S)
if not prod: sys.exit('product catalogue changed in sim/v2.js; update tools/build_taptap.py')
v = v.replace(prod.group(0), "\n// TapTap 小遊戲：沒有內購，商品表是空的（看視頻領取見 src/platform/tap-rewards.js）\nconst PID = 'tap.';\nconst PROD = {};\n")
wr(p, v)
p = os.path.join(src, 'sim', 'core.js'); c = rd(p)
c = sub1(c, 'if (window.SpinNative) {', 'if (false) {', 'audio wake in sim/core.js'); c = re.sub(r'/\*[^*]*App 裡由原生設定音訊[^*]*\*/', '', c)
wr(p, c)

# ---- 4. shop: video tab first, blade card on the items tab, no paid tabs, no restore ----
p = os.path.join(src, 'src', 'shell.html'); h = rd(p)
h = sub1(h, '<div class="seg" id="shSeg"><button data-t="0" class="on">特惠</button><button data-t="1">金幣</button><button data-t="2">道具</button><button data-t="3">車型</button></div>',
         '<div class="seg" id="shSeg"><button data-t="0" class="on">免費</button><button data-t="2">道具</button><button data-t="3">車型</button></div>', 'shop tabs')
h = sub1(h, '<div class="shtab" data-t="0"><div id="shBlade"></div><div class="sect hidden" id="shPayT">特惠（App Store 付款）</div><div id="shPay" class="hidden"></div></div>',
         '<div class="shtab" data-t="0"><div id="shAds"></div></div>', 'shop deals tab')
h = sub1(h, '<div class="shtab hidden" data-t="1"><div id="shCoins"></div></div>', '', 'shop coins tab')
h = sub1(h, '<div class="shtab hidden" data-t="2"><div class="sect" id="shItemsT">', '<div class="shtab hidden" data-t="2"><div id="shBlade"></div><div class="sect" id="shItemsT">', 'shop items tab')
h = sub1(h, '<button class="chip hidden" id="shRestore" style="align-self:center;min-height:36px;font-size:13px">恢復購買</button>', '', 'restore button')
h = re.sub(r'<link rel="preconnect" href="https://fonts\.googleapis\.com">\n', '', h)
h = re.sub(r'<link href="https://fonts\.googleapis\.com/[^"]*" rel="stylesheet">\n', '', h)


def expand_insets(css):
    sides = {'0': ('0',) * 4, '-5px': ('-5px',) * 4, 'auto 0 0 0': ('auto', '0', '0', '0')}
    def expand(m):
        values = sides[m[1]]
        return ''.join(f'{k}:{v};' for k, v in zip(('top', 'right', 'bottom', 'left'), values)) + m[0]
    return re.sub(r'(?<![\w-])inset:(0|-5px|auto 0 0 0)(?=[;}])', expand, css)


h = sub1(h, '<div class="ver">v2.38</div>', f'<div class="ver">{VERSION}</div>', 'TapTap home version')
h = expand_insets(h.replace('font-display:block', 'font-display:swap'))
h = sub1(h, '.big:has(small)', '.big{flex-direction:column;gap:0;line-height:1.25}.big:has(small)', 'stacked buttons')
h = sub1(h, 'border:1px solid color-mix', 'border:1px solid rgba(255,255,255,.35);border:1px solid color-mix', 'card border')
h = sub1(h, 'border:3px solid var(--q);background:radial-gradient',
         'border:3px solid var(--q);background-color:#121838;background:radial-gradient', 'part card background')
wr(p, h)

# ---- 4b. Renderer and startup changes live only in the disposable copy. ----
p = os.path.join(src, 'src', 'render.js')
r = sub1(rd(p), "export const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, stencil: false, powerPreference: 'high-performance', preserveDrawingBuffer: false });",
         """function createRenderer() {
  const options = { canvas, antialias: false, stencil: false, preserveDrawingBuffer: false };
  // Probe first: r187 logs an error and attaches listeners even on a rejected power preference.
  function create(attrs) {
    const context = canvas.getContext('webgl2', { alpha: true, ...attrs });
    if (!context) throw new Error('WebGL2 無法使用');
    return new THREE.WebGLRenderer({ ...attrs, canvas, context });
  }
  try { return create({ ...options, powerPreference: 'high-performance' }); }
  catch (first) {
    try { return create(options); }
    catch (e) { throw new Error('無法啟動 WebGL2，請更新系統或 WebView' + ' · ' + e.message); }
  }
}
export const renderer = createRenderer();""", 'renderer creation')
r = sub1(r, 'const composer = new EffectComposer(renderer, { frameBufferType: THREE.HalfFloatType });',
         """const hdr = renderer.extensions.has('EXT_color_buffer_half_float') || renderer.extensions.has('EXT_color_buffer_float');
const composer = new EffectComposer(renderer, { frameBufferType: hdr ? THREE.HalfFloatType : THREE.UnsignedByteType });""", 'composer framebuffer')
r = sub1(r, 'function im(key, cap, o) { const f = MBS[key]; MD[key] = new IM(f(), cap, o); return MD[key]; }',
         """function im(key, cap, o) {
  Object.defineProperty(MD, key, { configurable: true, enumerable: false, get() {
    const mesh = new IM(MBS[key](), cap, o);
    Object.defineProperty(MD, key, { value: mesh, enumerable: true });
    return mesh;
  } });
}
export function modelStats() {
  return { count: Object.keys(MD).length, total: Object.getOwnPropertyNames(MD).length, fbo: hdr ? 'F16' : 'U8' };
}""", 'lazy model registry')
# Replace only the optional debris initializer. The simulation and particle paths are unchanged.
start = 'export async function initPhysics() {'
end = 'let debI = 0;'
if r.count(start) != 1 or r.count(end) != 1 or r.index(start) >= r.index(end):
    sys.exit('debris initializer changed')
physics = r[r.index(start):r.index(end)]
if 'await RAPIER.init();' not in physics or not physics.endswith('\n}\n') or physics.count('function ') != 1:
    sys.exit('unexpected debris initializer')
r = sub1(r, physics, """export async function initPhysics() {
  for (const key of ['m_dad', 'blade0', 'm_weed', 'm_bush', 'm_fence', 'gemB']) void MD[key];
  return RAPIER.init();
}
""", 'optional debris physics')
r = sub1(r, 'export function warm() { renderer.compile(scene, camera); }', '', 'scene warmup')
wr(p, r)

p = os.path.join(src, 'src', 'ui.js')
u = sub1(rd(p), 'onHitFx, warm, ctxLostFor', 'onHitFx, ctxLostFor', 'warm import')
u = sub1(u, 'if (t > 4000 && !document.hidden) {', """if (t > 4000 && !document.hidden && !ctxGuard.handled) {
    ctxGuard.handled = true;
    try {
      if (sessionStorage.getItem('spin.ctxReload')) return;
      sessionStorage.setItem('spin.ctxReload', '1');
      if (sessionStorage.getItem('spin.ctxReload') !== '1') return;
    } catch (e) { return; }""", 'context reload limit')
u = sub1(u, "if (__TAP__) dispatchEvent(new Event('spin-ui-ready'));", 'window.__tapTimes.ui = performance.now();', 'UI built')
u = sub1(u, "initPhysics().then(ok => { $('#btnStart').disabled = false;", "initPhysics().then(() => {", 'start lock')
u = sub1(u, "if (!ok) console.warn('physics off'); renderGarage(); updateView(); try { warm(); } catch (e) { } });",
         """renderGarage(); updateView();
  $('#btnStart').disabled = false;
  dispatchEvent(new Event('spin-ui-ready'));
}).catch(window.__tapFail);""", 'playable event')
wr(p, u)

# ---- 5. build in TapTap mode ----
env = dict(os.environ, SPIN_TAP='1', SPIN_TAP_VERSION=VERSION, SPIN_TAPTAP_PORTRAIT_UNIT=UNIT, SPIN_TAPTAP_LANDSCAPE_UNIT=UNIT_L)
r = subprocess.run([sys.executable, os.path.join(src, 'build.py')], cwd=src, capture_output=True, text=True, env=env)
print(r.stdout.strip())
if r.returncode: print(r.stderr); sys.exit('build.py (TapTap mode) failed')
T = os.path.join(src, 'build', 'tap')
html = rd(os.path.join(T, 'index.html'))
files = json.load(open(os.path.join(T, 'files.json')))
# untranslated strings that are really in the package (App Store strings are in the sources but not in the bundle)
shipped = html + rd(os.path.join(T, 'boot.js')) + ''.join(rd(os.path.join(T, f)) for f in files)
LANGS = [f[:-5] for f in os.listdir(os.path.join(src, 'i18n')) if f.endswith('.json')]
DICTS = {l: json.load(open(os.path.join(src, 'i18n', l + '.json'), encoding='utf-8')) for l in LANGS}
used = [k for k in json.load(open(os.path.join(src, 'build', 'i18n', 'keys.json'), encoding='utf-8')) if json.dumps(k, ensure_ascii=False) in shipped]
miss = sorted({k for k in used for l in LANGS if k not in DICTS[l]})
if miss: sys.exit(f'{len(miss)} untranslated strings in the package (add them to i18n/taptap/<lang>.json): {miss[:12]}')

# ---- 6. <head>: boot script + loading screen; capsule; title ----
LOADER_CSS = ('#tapLoad{position:fixed;inset:0;z-index:99999;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:18px;'
              'background:radial-gradient(ellipse at 50% 35%,#24307a 0%,#141b45 55%,#0a0e2a 100%);color:#fff;transition:opacity .4s;font-family:"Noto Sans TC",system-ui,sans-serif}'
              '#tapLoad b{font-size:34px;font-weight:900;letter-spacing:4px;color:#ffd24a;text-shadow:0 3px 0 #8a5a00,0 0 24px rgba(255,210,74,.35)}'
              '#tapLoad .tb{width:64vw;max-width:260px;height:14px;border-radius:8px;background:#0b0f2c;border:2px solid #34429c;overflow:hidden}'
              '#tapLoadFill{display:block;height:100%;background:linear-gradient(90deg,#ffb020,#ffd24a);transform:scaleX(0);transform-origin:left;transition:transform .25s}'
              '#tapLoad small{font-size:13px;opacity:.75}')
LOADER_CSS = expand_insets(LOADER_CSS)
LOADER_HTML = '<div id="tapLoad"><b>暴走割草机</b><div class="tb"><i id="tapLoadFill"></i></div><small>正在加载 <span id="tapLoadPct">0%</span></small></div>'
boot = rd(os.path.join(T, 'boot.js'))
if '<head>' not in html or '<body>' not in html: sys.exit('no <head>/<body> in index.html')
head = (f'<head>\n<script>window.__TAP_FILES={json.dumps(files)};</script>\n<script>' + boot.replace('</script', '<\\/script') +
        f'</script>\n<style>{LOADER_CSS}</style>')
html = html.replace('<head>', head, 1).replace('<body>', '<body>\n' + LOADER_HTML, 1)
n_top = len(re.findall(r'env\(safe-area-inset-top(,0px)?\)', html))
html = re.sub(r'env\(safe-area-inset-top(,0px)?\)', 'var(--tap-top,env(safe-area-inset-top,0px))', html)
TAP_CSS = ('html{--st:var(--tap-top,0px)}'   # portrait rules read var(--st): the capsule height
           '#shAds{display:flex;flex-direction:column;gap:8px;width:100%}#shAds .shi>svg{width:36px;height:36px;flex:none}#shAds .shi div{flex:1}'  # video tab = items-tab look
           '@media (orientation:landscape){#title .topbar{padding-right:var(--tap-right,0px)!important}'   # landscape: top-right groups move left of the capsule
           '.phead{padding-right:calc(14px + var(--sr,0px) + var(--tap-right,0px))!important}'
           '#hud .row{right:calc(12px + var(--sr,0px) + var(--tap-right,0px))!important}'
           '#result .menu #btnTapDbl{flex:1.8 1 0;white-space:nowrap}#result .menu #btnTapDbl small{white-space:nowrap}}')  # landscape results: the video button gets room for one line
TAP_CSS += '''
/* Keep the hero stats clear of the animated CTA and the portrait touch targets above the item strip. */
@media(orientation:landscape) and (max-height:440px){
  #title .hcard{width:31vh;height:31vh}
  #result{align-content:start;align-content:safe center;padding-top:calc(8px + var(--st));padding-bottom:calc(10px + var(--sb));row-gap:2px}
  #result h2{font-size:34px}
  #result .stats{gap:6px}
  #result .st{padding:4px 12px}
  #result .fun{font-size:13px;line-height:1.35;max-width:100%}
  #result #resPow{font-size:13px;line-height:1.35}
  #result .menu .big{min-height:44px;padding:3px 4px}
}
@media(orientation:portrait){
  #title.home .startrow{margin-bottom:18px}
  #title.home .startrow .big{width:72vw!important;max-width:260px;padding:6px 22px}
}
@media(orientation:portrait) and (max-width:600px){
  #vs.solo{left:10px;transform:none}
  #vs.solo .vh{width:calc(100vw - 216px);max-width:172px}
  #heroName{overflow:hidden;text-overflow:ellipsis}
  #sk3{bottom:calc(78px + var(--sb,0px))!important}
  #horn{bottom:calc(91px + var(--sb,0px))!important}
  #sk2{bottom:calc(157px + var(--sb,0px))!important}
  #sk4{bottom:calc(183px + var(--sb,0px))!important}
  #blink{bottom:calc(251px + var(--sb,0px))!important}
}
#tapDiag{position:fixed;top:0;right:0;bottom:0;left:0;z-index:100001;display:flex;align-items:center;justify-content:center;background:rgba(3,7,30,.83);color:#f6f8ff;font:14px/1.45 system-ui,sans-serif}
#tapDiag section{width:92%;max-width:620px;max-height:92vh;overflow:auto;touch-action:pan-y;background:#121838;border:2px solid #5563c3;border-radius:18px;padding:18px;text-align:start}
#tapDiag h2{margin:0;color:#ffd24a;font:bold 19px/1.3 system-ui,sans-serif}
#tapDiag p{margin:10px 0;color:#ffe4b4;white-space:pre-wrap;overflow-wrap:break-word}
#tapDiag p:empty{display:none}
#tapDiag pre{margin:12px 0;padding:12px;border-radius:10px;background:#090f2b;color:#d5e2ff;white-space:pre-wrap;word-break:break-word;font:13px/1.55 system-ui,sans-serif;direction:ltr;text-align:left}
#tapDiag footer{display:flex;justify-content:flex-end}
#tapDiag button{min-height:40px;padding:0 16px;background:#33439b;border:0;border-radius:10px;color:white;font:bold 14px system-ui,sans-serif}
#tapDiag button+button{background:#ffd24a;color:#312000;margin-left:12px}
@media(orientation:landscape){#tapDiag section{max-width:calc(100vw - 2 * var(--tap-right,100px));padding:12px 16px}#tapDiag pre{margin:8px 0;padding:8px 12px;font-size:12px}}
'''
html = html.replace('</head>', f'<style>{TAP_CSS}</style>\n</head>', 1)
html = re.sub(r'<title>[^<]*</title>', '<title>暴走割草机</title>', html, count=1)
html = html.replace('<html lang="zh-Hant">', '<html lang="zh-Hans">', 1)

# ---- 7. write the package ----
out_root = os.path.join(D, 'dist', 'taptap-h5'); top = os.path.join(out_root, 'spin-mower')
shutil.rmtree(out_root, ignore_errors=True); os.makedirs(top)
wr(os.path.join(top, 'index.html'), html)
for f in files: shutil.copy(os.path.join(T, f), os.path.join(top, f))

# ---- 8. guards ----
bad = []
for f in sorted(os.listdir(top)):
    if not re.fullmatch(r'[A-Za-z0-9._-]+', f): bad.append(f'non-ASCII or odd file name: {f}')
    body = rd(os.path.join(top, f))
    if re.search(r"""<script\b[^>]*\btype\s*=\s*["']?module\b""", body, re.I): bad.append(f'{f}: module script')
    if f.startswith('c-') and f.endswith('.js'):
        if os.path.getsize(os.path.join(top, f)) >= 1500000: bad.append(f'{f}: 3D chunk too large')
        if 'WebAssembly.instantiate' in body: bad.append(f'{f}: unexpected WASM')
    for word in BANNED:
        if word in body: bad.append(f'{f}: contains "{word}"')
    if 'COL.navy : (Math.floor(v * 13)' in body or 'u<.42&&v<.54' in body.replace(' ', ''): bad.append(f'{f}: US flag pattern')
    for u in re.findall(r'(?:src|href)\s*=\s*["\'](https?://[^"\']+)', body): bad.append(f'{f}: external resource {u[:60]}')
if 'game.js' not in files or not any(f.startswith('c-') for f in files): bad.append('3D chunk not split out')
if bad: sys.exit('TapTap package guard failed:\n  ' + '\n  '.join(bad[:30]))

# The inline globals bypass esbuild. Parse the final HTML scripts too, including the boot IIFE.
blocks = re.findall(r'<script\b[^>]*>(.*?)</script\s*>', html, re.I | re.S)
if not blocks or len(blocks) != len(re.findall(r'<script\b', html, re.I)): sys.exit('incomplete script extraction')
scripts = {f'index.html#{i}': block for i, block in enumerate(blocks, 1)}
scripts.update({f: rd(os.path.join(top, f)) for f in os.listdir(top) if f.endswith('.js')})
subprocess.run(['node', '-e', """
const acorn = require(process.env.ACORN || 'acorn');
for (const [name, code] of Object.entries(JSON.parse(require('fs').readFileSync(0, 'utf8')))) {
  try { acorn.parse(code, { ecmaVersion: 2017, sourceType: 'script' }); }
  catch (e) { console.error(name, e.message, code.slice(e.pos - 40, e.pos + 40)); process.exit(1); }
}
"""], input=json.dumps(scripts, ensure_ascii=False), text=True, check=True)
print(f'ES2017 classic scripts: {len(blocks)} HTML blocks + {len(files)} JS files; shipped translations: 0 miss')

zpath = os.path.join(D, 'dist', f'spin-mower-taptap-h5-{VERSION}.zip')
with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    z.write(top, 'spin-mower/')
    for f in sorted(os.listdir(top)): z.write(os.path.join(top, f), 'spin-mower/' + f)
sizes = ', '.join(f'{f} {os.path.getsize(os.path.join(top, f)) / 1e6:.2f} MB' for f in sorted(os.listdir(top)))
print(f'{zpath}: {os.path.getsize(zpath) / 1e6:.1f} MB zipped ({sizes}); top bars moved {n_top}; '
      f'ad units portrait {UNIT or "-"} / landscape {UNIT_L or "-"}{"" if UNIT or UNIT_L else " (video buttons hidden)"}; version {VERSION}')
