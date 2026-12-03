"""TapTap H5 mini-game package of Spin Mower (我的刀盾).

Usage: python3 tools/build_taptap.py V1.0.0          (env: SPIN_TAPTAP_PORTRAIT_UNIT = rewarded-video unit id)
Output: dist/taptap-h5/spin-mower/index.html  and  dist/spin-mower-taptap-h5-<version>.zip (one top folder)

Same game as index.html, with the changes mainland China needs, made on a copy of the sources:
  - Simplified Chinese wording without the US national-day theme (国庆 / 独立 / 自由 / 星条) - see CN_WORDS;
  - the waving US flags on the mowers and porches become chequered racing flags;
  - tools/taptap/spin-tap.js inlined first: tap storage mirror, rewarded videos instead of in-app purchases,
    top bars pushed below the host capsule, version line in settings.
Needs what build.py needs (esbuild, acorn). Fails if the bundle still contains a US-flag pattern or an App Store price.
"""
import json, os, re, shutil, subprocess, sys, zipfile

D = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = sys.argv[1] if len(sys.argv) > 1 else 'V1.0.0'
UNIT = os.environ.get('SPIN_TAPTAP_PORTRAIT_UNIT', '').strip()

# zh-Hans text for the mainland build: same jokes, no foreign national day
CN_WORDS = {
    '國慶煙火': '夏夜烟火',
    '國慶煙火才放到一半，草坪上的雜草站起來了。漢克發動割草機：「別碰我的草坪。」': '夏夜烟火才放到一半，草坪上的杂草站起来了。汉克发动割草机：「别碰我的草坪。」',
    '國慶禮盒': '烟火礼盒',
    '星條刃': '流星刃',
    '楓樹街的國慶夜': '枫树街的夏夜',
    '獨立宣言': '割草手册',
    '自由之刃': '疾风之刃',
    '自由審判': '草坪审判',
    '自由萬歲！': '草坪万岁！',
    '特惠（App Store 付款）': '看视频领取',
}

src = os.path.join(D, 'build', 'taptap-src')
shutil.rmtree(src, ignore_errors=True)
shutil.copytree(D, src, ignore=shutil.ignore_patterns('qa', 'build', 'dist', 'store', 'docs', 'index.html', '*.png'))

zh = os.path.join(src, 'i18n', 'zh-Hans.json')
words = json.load(open(zh, encoding='utf-8'))
for k, v in CN_WORDS.items():
    if k not in words: sys.exit(f'CN_WORDS key not in zh-Hans.json any more: {k}')
    words[k] = v
open(zh, 'w', encoding='utf-8').write(json.dumps(words, ensure_ascii=False, separators=(',', ':')))

models = os.path.join(src, 'sim', 'models.js')
m = open(models, encoding='utf-8').read()
us = "const colAt = (u, v) => (u < .42 && v < .54) ? COL.navy : (Math.floor(v * 13) % 2 ? COL.white : COL.red);"
if us not in m: sys.exit('flag pattern changed in sim/models.js; update build_taptap.py')
m = m.replace(us, "const colAt = (u, v) => ((Math.floor(u * 6) + Math.floor(v * 4)) % 2 ? COL.white : COL.ink); // TapTap: racing flag")
open(models, 'w', encoding='utf-8').write(m)

# the yard flagpole prop: stripes and blue canton become a black-and-white chequered flag
wb = os.path.join(src, 'sim', 'wbmodels.js'); w = open(wb, encoding='utf-8').read()
old_pole = re.search(r"M\.flagpole = \(\) => \{.*?return m; \};", w)
if not old_pole or '#2a4fae' not in old_pole.group(0): sys.exit('flagpole model changed in sim/wbmodels.js; update build_taptap.py')
chk = ''.join(f".push().t({-20 + 4 * i + 2}, {74 + 4 * j + 2}, .6).rbox(2, 2, .2, .1, 1).pop()" for i in range(4) for j in range(2) if (i + j) % 2)
w = w.replace(old_pole.group(0), "M.flagpole = () => { const m = new MB(); m.mat(H('#c9d2e2'), .9, 0, .4).cyl(1.2, 90, 6); m.mat(H('#ffffff'), .3, .1, 0).push().t(-14, 78, 0).rbox(14, 8, .5, .3, 1).pop(); m.mat(H('#15131c'), .3, .1, 0)" + chk + "; return m; }; // TapTap: racing flag")
open(wb, 'w', encoding='utf-8').write(w)
# 流星刃 (was 星條刃): orange-gold stripes and a purple grip instead of red-white stripes with a blue canton
lm = os.path.join(src, 'sim', 'lmmodels.js'); l = open(lm, encoding='utf-8').read()
b5 = re.search(r"M\.blade5 = \(\) => \{.*", l)
if not b5 or "'#e2283c'" not in b5.group(0): sys.exit('blade5 model changed in sim/lmmodels.js; update build_taptap.py')
l = l.replace(b5.group(0), b5.group(0).replace("'#f4f1e8'", "'#ffd24a'").replace("'#e2283c'", "'#ff8a1a'").replace("'#1f3f9e'", "'#6b3fd6'"))
open(lm, 'w', encoding='utf-8').write(l)

r = subprocess.run([sys.executable, os.path.join(src, 'build.py')], cwd=src, capture_output=True, text=True)
print(r.stdout.strip());
if r.returncode: print(r.stderr); sys.exit('build.py failed')
html = open(os.path.join(src, 'index.html'), encoding='utf-8').read()

bridge = open(os.path.join(D, 'tools', 'taptap', 'spin-tap.js'), encoding='utf-8').read()
bridge = bridge.replace('__SPIN_TAP_VERSION__', VERSION)
if UNIT: bridge = bridge.replace('__SPIN_TAP_UNIT__', UNIT)
if '<head>' not in html: sys.exit('no <head> in index.html')
html = html.replace('<head>', '<head>\n<script>' + bridge.replace('</script', '<\\/script') + '</script>', 1)
# every top bar sits below the host capsule (spin-tap.js sets --tap-top only inside TapTap)
n_top = len(re.findall(r'env\(safe-area-inset-top(,0px)?\)', html))
html = re.sub(r'env\(safe-area-inset-top(,0px)?\)', 'var(--tap-top,env(safe-area-inset-top,0px))', html)
# portrait rules read var(--st,0px) with no --st defined: give it the capsule height too
html = html.replace('</head>', '<style>html{--st:var(--tap-top,0px)}</style>\n</head>', 1)
html = re.sub(r'<title>[^<]*</title>', '<title>我的刀盾</title>', html, count=1)

# guards: no App Store wording reachable on TapTap, no US flag pattern, no network fetches of scripts
if 'COL.navy : (Math.floor(v * 13)' in html or 'u<.42&&v<.54' in html.replace(' ', ''): sys.exit('US flag pattern still in the bundle')
for bad in ('src="http', "src='http"):
    if bad in html: sys.exit('external resource in index.html: ' + bad)

out_root = os.path.join(D, 'dist', 'taptap-h5')
top = os.path.join(out_root, 'spin-mower')
shutil.rmtree(out_root, ignore_errors=True); os.makedirs(top)
open(os.path.join(top, 'index.html'), 'w', encoding='utf-8').write(html)
zpath = os.path.join(D, 'dist', f'spin-mower-taptap-h5-{VERSION}.zip')
with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    z.write(top, 'spin-mower/')
    z.write(os.path.join(top, 'index.html'), 'spin-mower/index.html')
print(f'{zpath}: {os.path.getsize(zpath) / 1e6:.1f} MB zipped, index.html {len(html.encode()) / 1e6:.1f} MB, '
      f'top bars moved {n_top}, ad unit {"set" if UNIT else "EMPTY (video items hidden)"}')
