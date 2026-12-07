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

const version = process.argv[2] ?? 'V1.0.11';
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
    // 2D canvas board instead of three.js + React + Rapier (web/board-2d.js has the same exports).
    b.onResolve({ filter: /web\/scenes\.jsx$/ }, args => ({ path: path.resolve(args.resolveDir, args.path.replace(/scenes\.jsx$/, 'board-2d.js')) }));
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
  // Older Android WebViews run the TapTap H5 container: syntax down to Chrome 89 (top-level await, import.meta);
  // runtime APIs newer than that (structuredClone, randomUUID, Object.hasOwn, .at) come from src/compat.js.
  target: ['chrome89'],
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
for (const heavy of ['node_modules/three/', 'node_modules/react-dom/', '@dimforge/rapier', 'node_modules/three.quarks', 'node_modules/postprocessing'])
  if (inputs.some(file => file.includes(heavy))) throw new Error(`TapTap bundle still contains ${heavy} (the 2D board swap failed).`);

// 2) Page: point at the TapTap bundle, drop the lab link (lab.html is not shipped).
let page = await readFile('index.html', 'utf8');
page = page.replace(/<script type="module" src="[^"]+"><\/script>/, `<script type="module" src="./${path.relative(OUT, entry)}"></script>`);
page = page.replace(/<a id="lab-link" href="\.\/lab\.html"><\/a>/, '<a id="lab-link" hidden></a>');
page = page.replace(/<title>[^<]*<\/title>/, "<title>收纳日子 Cozy Days</title>");
// Loading screen with progress, shown before the game script arrives. Progress counts the startup files as the
// browser finishes them (PerformanceObserver), weighted by their size, and eases between them so it never sits
// still; it reaches 100 % when the game fires 'cozy-ready' after the home screen is drawn. Nothing is downloaded
// twice. The 3D engine is not on this list: play.js loads it after the home screen.
const outputs = result.metafile.outputs;
const startup = new Map();
const walk = file => {
  if (startup.has(file)) return;
  startup.set(file, outputs[file].bytes);
  for (const item of outputs[file].imports) if (item.kind === 'import-statement' && outputs[item.path]) walk(item.path);
};
walk(entry);
// The loading screen now also waits for the 3D module (dynamic import), so count every script chunk.
for (const file of Object.keys(outputs)) if (file.endsWith('.js') && !startup.has(file)) startup.set(file, outputs[file].bytes);
const sizeOf = async file => (await stat(file)).size;
const startupFiles = [...startup].map(([file, bytes]) => [path.relative(OUT, file), bytes]);
for (const asset of ['examples/game.css', 'presentation/american-v1/home-world.webp', 'presentation/american-v1/ui-icons.webp', 'data/catalog.json'])
  startupFiles.push([asset, await sizeOf(asset)]);
const loader = `<div id="boot-loader" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><div class="boot-card"><div class="boot-title">收纳日子<small>Cozy Days</small></div><div class="boot-bar"><i></i></div><div class="boot-text"></div></div></div>
<style>#boot-loader{position:fixed;inset:0;z-index:100;display:grid;place-items:center;background:linear-gradient(#6ab9a0,#2f6f5d);font-family:system-ui,'PingFang SC',sans-serif;transition:opacity .35s}#boot-loader.done{opacity:0;pointer-events:none}.boot-card{width:min(78vw,320px);text-align:center;color:#fff8df}.boot-title{font-size:40px;font-weight:900;letter-spacing:-1px;text-shadow:0 4px 0 #2b5d4c;margin-bottom:22px}.boot-bar{height:14px;border-radius:9px;background:#ffffff33;border:2px solid #fff3cc;overflow:hidden}.boot-bar i{display:block;height:100%;width:0;background:linear-gradient(#ffe08a,#f2b84b);transition:width .2s}.boot-title small{display:block;font-size:16px;font-weight:700;letter-spacing:1px;margin-top:4px;text-shadow:none;opacity:.85}.boot-text{margin-top:12px;font-size:14px;font-weight:700}</style>
<script>(()=>{const files=${JSON.stringify(startupFiles)},total=files.reduce((n,f)=>n+f[1],0),done=new Set();let loaded=0,shown=0,ready=false;
const zh=/^zh/i.test(navigator.language||''),label=p=>(zh?(/tw|hk|hant/i.test(navigator.language)?'載入中 ':'加载中 '):'Loading ')+p+'%';
const root=document.getElementById('boot-loader'),bar=root.querySelector('i'),text=root.querySelector('.boot-text');
const note=name=>{for(const f of files)if(!done.has(f[0])&&name.indexOf(f[0].replace(/^\\.\\//,''))>=0){done.add(f[0]);loaded+=f[1];}};
try{new PerformanceObserver(list=>list.getEntries().forEach(e=>note(e.name))).observe({type:'resource',buffered:true});}catch(e){}
const tick=()=>{const target=ready?100:Math.min(95,Math.max(loaded/total*95,shown+(95-shown)*0.012));shown+=Math.max(0.3,(target-shown)*0.15);if(shown>target)shown=target;const p=Math.floor(shown);bar.style.width=p+'%';text.textContent=label(p);root.setAttribute('aria-valuenow',p);
if(ready&&p>=100){root.classList.add('done');setTimeout(()=>root.remove(),400);return;}requestAnimationFrame(tick);};
addEventListener('cozy-ready',()=>{ready=true;});setTimeout(()=>{ready=true;},45000);tick();})();</script>`;
// Device diagnostics (2026-12-02: review reported "cannot play" on vivo X200 / Honor 400, not reproducible here).
// Runs before any game code: polyfills what a non-secure WebView may lack, records errors, and if the game has
// not become ready, shows them on screen with the device facts, so a phone screenshot tells us what broke.
const diag = `<script>(function(){
if(window.crypto&&!crypto.randomUUID&&crypto.getRandomValues){crypto.randomUUID=function(){var b=crypto.getRandomValues(new Uint8Array(16));b[6]=b[6]&15|64;b[8]=b[8]&63|128;var h=[].map.call(b,function(x){return(x+256).toString(16).slice(1)}).join('');return h.slice(0,8)+'-'+h.slice(8,12)+'-'+h.slice(12,16)+'-'+h.slice(16,20)+'-'+h.slice(20)};}
var errs=[],ready=false,shown=false;
function gl(){try{var c=document.createElement('canvas');return c.getContext('webgl2')?'webgl2':c.getContext('webgl')?'webgl1':'none'}catch(e){return 'error'}}
function show(){if(shown)return;shown=true;var d=document.createElement('div');d.id='cozy-diag';
d.style.cssText='position:fixed;left:8px;right:8px;bottom:8px;z-index:200;max-height:45vh;overflow:auto;background:#fff8e8;color:#5a2b16;border:2px solid #d9663c;border-radius:12px;padding:10px;font:12px/1.4 system-ui,sans-serif;white-space:pre-wrap;word-break:break-all';
d.textContent='启动遇到问题，请截图发给开发者：\\n'+errs.slice(0,6).join('\\n')+'\\n\\n'+navigator.userAgent+'\\nGL: '+gl()+' · 屏幕 '+innerWidth+'×'+innerHeight+' @'+devicePixelRatio+' · 内存 '+(navigator.deviceMemory||'?')+'G · '+(isSecureContext?'secure':'insecure')+' · '+location.protocol;
document.body.appendChild(d);}
addEventListener('error',function(e){errs.push('错误: '+(e.message||(e.target&&(e.target.src||e.target.href))||'资源加载失败'));setTimeout(show,1500)},true);
addEventListener('unhandledrejection',function(e){var r=e.reason;errs.push('异步错误: '+(r&&(r.stack||r.message)||r));setTimeout(show,1500)});
addEventListener('cozy-ready',function(){ready=true});
setTimeout(function(){if(!ready){errs.push('30 秒内首页未就绪');show()}},30000);
})();</script>`;
page = page.replace(/<head>/, `<head>\n<script>window.COZY_VERSION=${JSON.stringify(version)};</script>\n${diag}`);
page = page.replace(/<body([^>]*)>/, `<body$1>\n${loader}`);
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

// Lossy WebP for the package (see tools/taptap-recompress.py): same pixels sizes, ~5x fewer bytes.
execFileSync('python3', ['tools/taptap-recompress.py', OUT], { stdio: 'inherit' });
// Each distinct stage form stored once (tools/taptap-dedupe-forms.py); readStage restores them.
execFileSync('python3', ['tools/taptap-dedupe-forms.py', OUT], { stdio: 'inherit' });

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
