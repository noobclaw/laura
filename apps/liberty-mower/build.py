"""Build index.html: sim/*.js (classic globals) + esbuild bundle of src/main.js with vendored libs.
v2.33: every Chinese UI string is first wrapped in __L(...) (tools/i18n_tx.js, needs the `acorn` npm package;
set ACORN=/path/to/acorn if it is not resolvable) and the dictionaries in i18n/*.json are embedded.
Usage: python3 build.py   (needs esbuild: set ESBUILD=/path/to/esbuild, default `npx esbuild`)"""
import base64, os, subprocess, sys, shlex, json, shutil
D = os.path.dirname(os.path.abspath(__file__))
LEGACY = ['core.js', 'icons.js', 'odata.js', 'mb.js', 'wbmodels.js', 'models.js', 'lmmodels.js', 'osim.js', 'ometa.js', 'v2.js']
ALIAS = {'three': 'three.module.js', 'postprocessing': 'postprocessing.js', 'quarks.core': 'quarks.core.js',
         'three.quarks': 'three.quarks.js', '@dimforge/rapier3d-compat': 'rapier.js', 'animejs': 'anime.js'}
T = os.path.join(D, 'build', 'i18n'); shutil.rmtree(T, ignore_errors=True); os.makedirs(os.path.join(T, 'src'))
KB = os.path.join(T, 'keys.json')
def tx(src, out, mod=False):
    r = subprocess.run(['node', os.path.join(D, 'tools', 'i18n_tx.cjs'), src, out, KB] + (['module'] if mod else []), capture_output=True, text=True)
    if r.returncode: print(r.stderr); sys.exit(1)
for f in LEGACY: tx(os.path.join(D, 'sim', f), os.path.join(T, f))
for sub in ('', 'platform'):
    os.makedirs(os.path.join(T, 'src', sub), exist_ok=True)
    for f in os.listdir(os.path.join(D, 'src', sub)):
        if f.endswith('.js'): tx(os.path.join(D, 'src', sub, f), os.path.join(T, 'src', sub, f), True)
LG = ['en', 'zh-Hans', 'ja', 'ko', 'de', 'fr', 'es', 'ar']
I18N = {l: json.load(open(os.path.join(D, 'i18n', l + '.json'), encoding='utf-8')) for l in LG}
keys = json.load(open(KB, encoding='utf-8')); miss = [k for l in LG for k in keys if k not in I18N[l]]
if miss: print('i18n: %d untranslated keys, e.g. %s' % (len(miss), miss[:5]))
esb = shlex.split(os.environ.get('ESBUILD', 'npx esbuild'))
cmd = esb + [os.path.join(T, 'src', 'main.js'), '--bundle', '--format=iife', '--minify', '--target=es2020', '--legal-comments=none',
             '--outfile=build/bundle.js', '--log-level=warning', '--define:__TAP__=' + ('true' if os.environ.get('SPIN_TAP') else 'false')] + [f'--alias:{k}=./vendor/{v}' for k, v in ALIAS.items()]
TAP = bool(os.environ.get('SPIN_TAP'))  # TapTap mini-game build: tools/taptap/esb.mjs (platform swap, split 3D chunk)
if TAP: cmd = ['node', os.path.join(D, 'tools', 'taptap', 'esb.mjs'), D, os.environ.get('SPIN_TAPTAP_PORTRAIT_UNIT', '').strip(), os.environ.get('SPIN_TAP_VERSION', 'V1.0.0'), os.environ.get('SPIN_TAPTAP_LANDSCAPE_UNIT', '').strip()]
r = subprocess.run(cmd, cwd=D, capture_output=True, text=True)
if r.returncode: print(r.stdout, r.stderr); sys.exit(1)
if TAP: print(r.stdout.strip())
rt = 'const I18N = ' + json.dumps(I18N, ensure_ascii=False, separators=(',', ':')) + ';\n' + open(os.path.join(D, 'tools', 'i18n_runtime.js'), encoding='utf-8').read()
_src = '\n'.join(open(os.path.join(T, f), encoding='utf-8').read() for f in LEGACY)
import re as _re
_tabs = sorted(set(_re.findall(r'(?m)^(?:const|let|var) ([A-Za-z_$][\w$]*) = [\[{]', _src)))  # v2.38: data tables re-translated on an in-run language switch
legacy = rt + '\nconst __I18N_TABLES = ' + json.dumps(_tabs) + ';\n' + _src + '\ntranslateDom();\n'
bundle = '' if TAP else open(os.path.join(D, 'build', 'bundle.js'), encoding='utf-8').read()
shell = open(os.path.join(D, 'src', 'shell.html'), encoding='utf-8').read()
with open(os.path.join(D, 'src', 'spin-mower-logo.svg'), 'rb') as logo:
    logo_url = 'data:image/svg+xml;base64,' + base64.b64encode(logo.read()).decode('ascii')
shell = shell.replace('__SPIN_MOWER_LOGO__', logo_url)
out = shell.replace('/*__LEGACY__*/', legacy.replace('</script', '<\\/script')).replace('/*__BUNDLE__*/', bundle.replace('</script', '<\\/script'))
if TAP:  # the game script is build/tap/game.js (an ES module with a lazily loaded chunk), not inlined
    if '<script>\n/*__BUNDLE__*/\n</script>' not in shell: sys.exit('bundle placeholder changed in src/shell.html')
    out = shell.replace('<script>\n/*__BUNDLE__*/\n</script>', '<script type="module" src="game.js"></script>').replace('/*__LEGACY__*/', legacy.replace('</script', '<\\/script'))
    open(os.path.join(D, 'build', 'tap', 'index.html'), 'w', encoding='utf-8').write(out)
else:
    open(os.path.join(D, 'index.html'), 'w', encoding='utf-8').write(out)
print('index.html', len(out), 'bytes')
