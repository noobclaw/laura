"""Build index.html: sim/*.js (classic globals) + esbuild bundle of src/main.js with vendored libs.
Usage: python3 build.py   (needs esbuild: set ESBUILD=/path/to/esbuild, default `npx esbuild`)"""
import os, subprocess, sys, shlex
D = os.path.dirname(os.path.abspath(__file__))
LEGACY = ['core.js', 'icons.js', 'odata.js', 'mb.js', 'wbmodels.js', 'models.js', 'lmmodels.js', 'osim.js', 'ometa.js', 'v2.js']
ALIAS = {'three': 'three.module.js', 'postprocessing': 'postprocessing.js', 'quarks.core': 'quarks.core.js',
         'three.quarks': 'three.quarks.js', '@dimforge/rapier3d-compat': 'rapier.js', 'animejs': 'anime.js'}
esb = shlex.split(os.environ.get('ESBUILD', 'npx esbuild'))
cmd = esb + ['src/main.js', '--bundle', '--format=iife', '--minify', '--target=es2020', '--legal-comments=none',
             '--outfile=build/bundle.js', '--log-level=warning'] + [f'--alias:{k}=./vendor/{v}' for k, v in ALIAS.items()]
os.makedirs(os.path.join(D, 'build'), exist_ok=True)
r = subprocess.run(cmd, cwd=D, capture_output=True, text=True)
if r.returncode: print(r.stderr); sys.exit(1)
legacy = '\n'.join(open(os.path.join(D, 'sim', f), encoding='utf-8').read() for f in LEGACY)
bundle = open(os.path.join(D, 'build', 'bundle.js'), encoding='utf-8').read()
shell = open(os.path.join(D, 'src', 'shell.html'), encoding='utf-8').read()
out = shell.replace('/*__LEGACY__*/', legacy.replace('</script', '<\\/script')).replace('/*__BUNDLE__*/', bundle.replace('</script', '<\\/script'))
open(os.path.join(D, 'index.html'), 'w', encoding='utf-8').write(out)
print('index.html', len(out), 'bytes')
