// TapTap build of the game script (called by build.py when SPIN_TAP=1, after the i18n pass wrote build/i18n/src).
// Usage: node tools/taptap/esb.mjs <app dir> <portrait unit id or ''> <version> [<landscape unit id>]
//   build/tap/game.js + build/tap/c-*.js   ES modules: the game, with render.js (Three.js, effects, physics) split
//                                          out and loaded after the first paint
//   build/tap/boot.js                      classic script for <head>: tap storage, defaults, loading screen
//   build/tap/files.json                   bytes per file, for the loading bar
// The esbuild plugin is the platform switch: src/platform/host.js -> host-taptap.js, and ui.js's './render.js' ->
// platform/render-lazy.js. `__TAP__` is defined true, so App Store code paths in ui.js are dropped from the bundle.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';

const [, , APP, UNIT = '', VERSION = 'V1.0.0', UNIT_L = ''] = process.argv;
const bin = process.env.ESBUILD || '';
const req = createRequire(bin && bin.includes('node_modules') ? path.resolve(path.dirname(bin), '..', 'esbuild', 'package.json') : import.meta.url);
const esbuild = req('esbuild');

const SRC = path.join(APP, 'build', 'i18n', 'src'), OUT = path.join(APP, 'build', 'tap');
fs.rmSync(OUT, { recursive: true, force: true }); fs.mkdirSync(OUT, { recursive: true });
const ALIAS = { three: 'three.module.js', postprocessing: 'postprocessing.js', 'quarks.core': 'quarks.core.js', 'three.quarks': 'three.quarks.js', '@dimforge/rapier3d-compat': 'rapier.js', animejs: 'anime.js' };
const alias = Object.fromEntries(Object.entries(ALIAS).map(([k, v]) => [k, path.resolve(APP, 'vendor', v)]));
const define = { __TAP__: 'true', __SPIN_TAP_UNIT__: JSON.stringify(UNIT), __SPIN_TAP_UNIT_L__: JSON.stringify(UNIT_L), __SPIN_TAP_VERSION__: JSON.stringify(VERSION) };
const swap = {
  name: 'taptap-platform',
  setup(b) {
    b.onResolve({ filter: /platform\/host\.js$/ }, a => ({ path: path.resolve(a.resolveDir, a.path.replace(/host\.js$/, 'host-taptap.js')) }));
    b.onResolve({ filter: /^\.\/render\.js$/ }, a => /ui\.js$/.test(a.importer) ? { path: path.resolve(a.resolveDir, 'platform', 'render-lazy.js') } : undefined);
  },
};
const common = { bundle: true, minify: true, target: 'es2020', legalComments: 'none', logLevel: 'warning', charset: 'utf8', alias, define };  // utf8: Chinese stays readable for the package guards
const r = await esbuild.build({ ...common, entryPoints: { game: path.join(SRC, 'main.js') }, outdir: OUT, format: 'esm', splitting: true, chunkNames: 'c-[hash]', plugins: [swap], metafile: true });
await esbuild.build({ ...common, entryPoints: [path.join(SRC, 'platform', 'tap-boot.js')], outfile: path.join(OUT, 'boot.js'), format: 'iife' });

const files = {};
for (const f of Object.keys(r.metafile.outputs)) files[path.basename(f)] = fs.statSync(f).size;
fs.writeFileSync(path.join(OUT, 'files.json'), JSON.stringify(files));
const game = fs.readFileSync(path.join(OUT, 'game.js'), 'utf8');
if (/from"three"|WebGLRenderer/.test(game)) { console.error('render.js was not split out of game.js'); process.exit(1); }
console.log('tap bundle', Object.entries(files).map(([k, v]) => `${k} ${(v / 1e6).toFixed(2)} MB`).join(', '));
