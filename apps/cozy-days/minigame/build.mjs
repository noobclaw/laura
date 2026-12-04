// Douyin / WeChat mini-game package for 收纳日子 (Cozy Days).
//
//   node minigame/build.mjs douyin [V1.0.0]      → dist/minigame-douyin/   (open in 抖音开发者工具)
//   node minigame/build.mjs wechat [V1.0.0]      → dist/minigame-wechat/   (open in 微信开发者工具)
// Env (optional): MINIGAME_APPID, MINIGAME_REWARDED_UNIT (rewarded-video ad unit id; empty hides video buttons),
// MINIGAME_OUT (output folder).
//
// Layout of the package:
//   game.js, game.json, project.config.json      main package (≤ 4 MB): the bundled game, the home picture and
//   img/                                          the icon atlas, so the loading and home screens need nothing more.
//   assets/                                       subpackage "assets": stage packs (minigame/data.js) and the 439
//                                                 pictures the rounds, album and furniture use (lossy WebP).
// The build stops if the main package is over 4 MB or the whole package over 20 MB (Douyin's documented limits for
// non-Unity mini-games; WeChat's are the same or larger), so a release cannot go over by accident.
import { build } from 'esbuild';
import { readFile, writeFile, mkdir, rm, cp, readdir, stat } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { buildPacks } from './pack-stages.mjs';

const target = process.argv[2];
if (!['douyin', 'wechat'].includes(target)) throw new Error('Usage: node minigame/build.mjs douyin|wechat [V1.0.0]');
const version = process.argv[3] ?? 'V1.0.0';
if (!/^V\d+\.\d+\.\d+$/.test(version)) throw new Error(`Version must look like V1.0.0, got ${version}`);
const OUT = process.env.MINIGAME_OUT ?? `dist/minigame-${target}`;
const MAIN_LIMIT = 4 * 1024 * 1024, TOTAL_LIMIT = 20 * 1024 * 1024;
const ART = 'presentation/american-v1';
// MINIGAME_IMAGES=png: palette PNG instead of WebP, for a host found not to decode WebP (about +6 MB).
const IMAGES = process.env.MINIGAME_IMAGES === 'png' ? 'png' : 'webp';

await rm(OUT, { recursive: true, force: true });
await mkdir(`${OUT}/img`, { recursive: true });
await mkdir(`${OUT}/assets/data`, { recursive: true });

// 1) Script. One classic script (mini-game runtimes have no ES module loader). es2017 lowers class private fields
//    and optional chaining, which older iOS JavaScriptCore builds inside the hosts do not parse.
const configPlugin = {
  name: 'minigame-config',
  setup(b) {
    b.onLoad({ filter: /minigame[\\/]config\.js$/ }, () => ({
      contents: `export const MINIGAME_CONFIG = Object.freeze(${JSON.stringify({ rewardedUnit: process.env.MINIGAME_REWARDED_UNIT ?? '', version, target, images: IMAGES })});`,
      loader: 'js',
    }));
  },
};
const result = await build({
  entryPoints: ['minigame/main.js'],
  outfile: `${OUT}/game.js`,
  bundle: true,
  format: 'iife',
  platform: 'neutral',
  mainFields: ['main', 'module'],
  target: 'es2017',
  minify: true,
  metafile: true,
  legalComments: 'eof',
  define: { 'process.env.NODE_ENV': '"production"' },
  plugins: [configPlugin],
  logLevel: 'warning',
});
const inputs = Object.keys(result.metafile.inputs);
for (const heavy of ['node_modules/three', 'react', 'rapier', 'animejs', 'examples/play.js', 'web/'])
  if (inputs.some(file => file.includes(heavy))) throw new Error(`Mini-game bundle must not contain ${heavy}`);
const bundle = await readFile(`${OUT}/game.js`, 'utf8');
for (const word of ['document.', 'window.', 'localStorage'])
  if (bundle.includes(word)) console.warn(`warning: bundle mentions ${word} (no DOM in mini-games; check it is guarded)`);

// 2) Config files.
const gameJson = {
  deviceOrientation: 'portrait',
  showStatusBar: false,
  networkTimeout: { request: 10000, connectSocket: 10000, uploadFile: 10000, downloadFile: 10000 },
  subpackages: [{ name: 'assets', root: 'assets/' }],
};
if (target === 'wechat') gameJson.iOSHighPerformance = false;
await writeFile(`${OUT}/game.json`, JSON.stringify(gameJson, null, 2));
const appid = process.env.MINIGAME_APPID ?? (target === 'wechat' ? 'touristappid' : '');
const project = target === 'wechat'
  ? { compileType: 'game', appid, projectname: 'cozy-days', libVersion: '3.6.0', setting: { es6: true, minified: true, urlCheck: true, postcss: false, enhance: false }, packOptions: { ignore: [] } }
  : { appid, projectname: 'cozy-days', compileType: 'game', setting: { es6: true, minified: true, urlCheck: true } };
await writeFile(`${OUT}/project.config.json`, JSON.stringify(project, null, 2));
// A subpackage root needs its own entry file.
await writeFile(`${OUT}/assets/game.js`, '// Subpackage "assets": pictures and stage data only.\n');

// 3) Pictures and data.
await cp(`${ART}/home-world.webp`, `${OUT}/img/home-world.webp`);
await cp(`${ART}/ui-icons.webp`, `${OUT}/img/ui-icons.webp`);
const manifest = JSON.parse(await readFile(`${ART}/manifest.json`, 'utf8'));
const furniture = JSON.parse(await readFile(`${ART}/furniture.json`, 'utf8'));
const pictures = new Set([...Object.values(manifest.items), ...Object.values(manifest.rooms), ...Object.values(furniture)].map(item => item.path));
for (const file of pictures) {
  await mkdir(path.dirname(`${OUT}/assets/${file}`), { recursive: true });
  await cp(file, `${OUT}/assets/${file}`);
}
for (const [name, bytes] of await buildPacks()) await writeFile(`${OUT}/assets/data/${name}`, bytes);
// Lossy WebP, same pixel sizes (the TapTap package's recompression, tools/taptap-recompress.py).
execFileSync('python3', ['tools/taptap-recompress.py', OUT], { stdio: 'inherit' });
if (IMAGES === 'png') execFileSync('python3', ['tools/minigame-png.py', OUT], { stdio: 'inherit' });

// Licences of bundled code and the third-party notices travel with the package.
if (existsSync('THIRD_PARTY_NOTICES.txt')) await cp('THIRD_PARTY_NOTICES.txt', `${OUT}/THIRD_PARTY_NOTICES.txt`);

// 4) Checks: ASCII paths, sizes.
let main = 0, sub = 0, files = 0;
async function scan(dir) {
  for (const name of await readdir(dir)) {
    const full = path.join(dir, name);
    if (!/^[\x20-\x7e]+$/.test(name)) throw new Error(`Non-ASCII path in package: ${full}`);
    const info = await stat(full);
    if (info.isDirectory()) await scan(full);
    else {
      files++;
      if (path.relative(OUT, full).startsWith('assets')) sub += info.size; else main += info.size;
    }
  }
}
await scan(OUT);
for (const file of pictures) if (!existsSync(`${OUT}/assets/${IMAGES === 'png' ? file.replace(/\.webp$/, '.png') : file}`)) throw new Error(`Missing packaged picture: ${file}`);
const mb = n => (n / 1024 / 1024).toFixed(2);
console.log(`${target} mini-game ${version}: ${OUT}`);
console.log(`  ${files} files · main package ${mb(main)} MB (game.js ${mb(bundle.length)} MB) · subpackage assets ${mb(sub)} MB · total ${mb(main + sub)} MB`);
if (main > MAIN_LIMIT) throw new Error(`Main package is ${mb(main)} MB, above 4 MB.`);
if (main + sub > TOTAL_LIMIT) throw new Error(`Package is ${mb(main + sub)} MB, above 20 MB.`);
