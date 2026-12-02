// TapTap H5 mini-game package (TapTap 小游戏 → H5小游戏).
//
// Run after the normal build:   node web/build.mjs && node web/build-taptap.mjs [V1.0.0]
// Env (optional): TAPTAP_PORTRAIT_UNIT / TAPTAP_LANDSCAPE_UNIT override src/platform/taptap-config.js, so the
// rewarded-video unit ids can live in CI variables; TAPTAP_OUT + TAPTAP_NO_ZIP=1 build a test copy elsewhere.
// Output: dist/taptap-h5/cozy-days/ (index.html inside) and dist/cozy-days-taptap-h5-V1.0.0.zip to upload under
// 版本发布 → 游戏包体 (or 游戏包管理 → 包体管理). TapTap's H5 rule: the zip unpacks to exactly one top-level folder that
// contains index.html (≤ 300 MB).
//
// Differences from the web/native build:
//  - src/platform/host.js is swapped for src/platform/host-taptap.js (tap storage + rewarded video), so ad code
//    exists only in this bundle. The App Store / Play builds keep the ad-free host.
//  - Only runtime files are packed (same selection as apps/cozy-days-ios/prepare_assets.sh); no lab page,
//    sources, QA material or art sources.
import { build } from 'esbuild';
import { readFile, writeFile, mkdir, rm, cp, readdir, stat } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import path from 'node:path';

const version = process.argv[2] ?? 'V1.0.1';
if (!/^V\d+\.\d+\.\d+$/.test(version)) throw new Error(`Version must look like V1.0.0 (TapTap: V x.y.z), got ${version}`);
const OUT = process.env.TAPTAP_OUT ?? 'dist/taptap-h5/cozy-days';
const ZIP = `dist/cozy-days-taptap-h5-${version}.zip`;
// TapTap: 整包不超过 60 MB. Some H5 uploads report a lower limit; the size is printed so it can be checked.
const HARD_LIMIT = 60 * 1024 * 1024;

if (!existsSync('build/licenses.json')) throw new Error('Run `node web/build.mjs` first (it writes build/licenses.json).');
await rm(OUT, { recursive: true, force: true });
await rm(ZIP, { force: true });
await mkdir(OUT, { recursive: true });

// 1) Bundle with the TapTap host.
const unitOverride = process.env.TAPTAP_PORTRAIT_UNIT || process.env.TAPTAP_LANDSCAPE_UNIT
  ? { portrait: process.env.TAPTAP_PORTRAIT_UNIT ?? '', landscape: process.env.TAPTAP_LANDSCAPE_UNIT ?? '' }
  : null;
const hostSwap = {
  name: 'taptap-host',
  setup(b) {
    b.onResolve({ filter: /platform\/host\.js$/ }, args => ({ path: path.resolve(args.resolveDir, args.path.replace(/host\.js$/, 'host-taptap.js')) }));
    if (unitOverride) b.onLoad({ filter: /platform\/taptap-config\.js$/ }, () => ({
      contents: `export const TAPTAP_REWARDED_UNITS = Object.freeze(${JSON.stringify(unitOverride)});`,
      loader: 'js',
    }));
  },
};
const result = await build({
  entryPoints: ['examples/play.js'],
  outdir: `${OUT}/build`,
  entryNames: 'game-[hash]',
  chunkNames: 'shared-[hash]',
  bundle: true,
  splitting: true,
  format: 'esm',
  platform: 'browser',
  target: 'es2022',
  minify: true,
  metafile: true,
  legalComments: 'external',
  define: { 'process.env.NODE_ENV': '"production"' },
  plugins: [hostSwap],
  logLevel: 'info',
});
const entry = Object.entries(result.metafile.outputs).find(([, value]) => value.entryPoint === 'examples/play.js')[0];
const inputs = Object.keys(result.metafile.inputs);
if (!inputs.some(file => file.endsWith('src/platform/host-taptap.js')) || inputs.some(file => file.endsWith('src/platform/host.js')))
  throw new Error('Host swap failed: the TapTap bundle must use src/platform/host-taptap.js only.');

// 2) Page: point at the TapTap bundle, drop the lab link (lab.html is not shipped).
let page = await readFile('index.html', 'utf8');
page = page.replace(/<script type="module" src="[^"]+"><\/script>/, `<script type="module" src="./${path.relative(OUT, entry)}"></script>`);
page = page.replace(/<a id="lab-link" href="\.\/lab\.html"><\/a>/, '<a id="lab-link" hidden></a>');
await writeFile(`${OUT}/index.html`, page);

// 3) Runtime files.
const SKIP = [
  /^presentation\/american-v1\/(source|revisions|prompts)(\/|$)/,
  /^presentation\/american-v1\/polish-20261129\/.*(-source\.png|-prompt\.txt|technical-report\.json)$/,
  /\.md$/,
];
async function copyTree(from) {
  for (const name of await readdir(from)) {
    const rel = path.join(from, name);
    if (SKIP.some(rule => rule.test(rel))) continue;
    if ((await stat(rel)).isDirectory()) await copyTree(rel);
    else {
      await mkdir(path.dirname(path.join(OUT, rel)), { recursive: true });
      await cp(rel, path.join(OUT, rel));
    }
  }
}
await copyTree('data');
await copyTree('presentation');
await mkdir(`${OUT}/examples`, { recursive: true });
await cp('examples/game.css', `${OUT}/examples/game.css`);
await cp('build/licenses.json', `${OUT}/build/licenses.json`);
await cp('THIRD_PARTY_NOTICES.txt', `${OUT}/THIRD_PARTY_NOTICES.txt`);

// Every image the game references must be packed (same check as the iOS asset step).
const manifest = JSON.parse(await readFile('presentation/american-v1/manifest.json', 'utf8'));
const furniture = JSON.parse(await readFile('presentation/american-v1/furniture.json', 'utf8'));
for (const asset of [...Object.values(manifest.items), ...Object.values(manifest.rooms), ...Object.values(furniture)])
  if (!existsSync(path.join(OUT, asset.path))) throw new Error(`Missing packaged asset: ${asset.path}`);

// 4) Checks: ASCII paths only, rewarded video only in this bundle.
let files = 0, bytes = 0;
async function scan(dir) {
  for (const name of await readdir(dir)) {
    const full = path.join(dir, name);
    if (!/^[\x20-\x7e]+$/.test(name)) throw new Error(`Non-ASCII path in package: ${full}`);
    const info = await stat(full);
    if (info.isDirectory()) await scan(full);
    else { files++; bytes += info.size; }
  }
}
await scan(OUT);
const bundleText = (await Promise.all(Object.keys(result.metafile.outputs).filter(file => file.endsWith('.js')).map(file => readFile(file, 'utf8')))).join('\n');
if (!bundleText.includes('createRewardedVideoAd')) throw new Error('TapTap bundle is missing the rewarded-video host.');
for (const file of await readdir('build'))
  if (/^(game|shared)-.*\.js$/.test(file) && (await readFile(`build/${file}`, 'utf8')).includes('createRewardedVideoAd'))
    throw new Error(`Ad code leaked into the web/native bundle: build/${file}`);

// 5) Zip: one top-level folder (cozy-days/) holding index.html.
if (process.env.TAPTAP_NO_ZIP === '1') { console.log(`TapTap H5 test copy: ${OUT} (${files} files)`); process.exit(0); }
execFileSync('zip', ['-r', '-X', '-q', '-9', path.relative(path.dirname(OUT), ZIP), path.basename(OUT)], { cwd: path.dirname(OUT), stdio: 'inherit' });
const zipBytes = (await stat(ZIP)).size;
const mb = n => (n / 1024 / 1024).toFixed(1);
console.log(`TapTap H5 package: ${ZIP}`);
console.log(`  ${files} files, ${mb(bytes)} MB unpacked, ${mb(zipBytes)} MB zipped, entry ${entry}`);
if (zipBytes > HARD_LIMIT) throw new Error(`Package is ${mb(zipBytes)} MB, above the 60 MB TapTap limit.`);
