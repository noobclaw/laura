// Simplified-Chinese store screenshots for the TapTap listing (CI). Same five scenes and size as the App Store
// set (1206×2622, store/screenshots in apps/cozy-days-ios), taken from the TapTap build with a fake `tap` host:
//   1 mid-game board · 2 early board · 3 late board · 4 home · 5 daily check-in
// Saves are made by the real engine first (as qa/tools/create-ux-fixtures.mjs does), so they always match the
// current content edition. Usage (after the TapTap test build, see taptap-smoke.mjs):
//   node qa/tools/taptap-store-shots.mjs dist/taptap-smoke store-taptap/screenshots
import { createServer } from 'node:http';
import { readFile, mkdir } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';
import { Playthrough } from '../../src/playthrough.js';
import { applyAmericanArt } from '../../src/art.js';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';

const ROOT = path.resolve(process.argv[2] ?? 'dist/taptap-smoke');
const OUT = path.resolve(process.argv[3] ?? 'store-taptap/screenshots');
const KEY = 'sorting-playthrough-v1';
await mkdir(OUT, { recursive: true });

// --- saves from the engine
const base = JSON.parse(await readFile(new URL('../evidence/polish-20261129/scene-fixtures.json', import.meta.url)))['1'];
const loadStage = async (n, { edition } = {}) => applyAmericanArt(balanceStage(JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url))), n, edition));
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
async function makeSave({ stage = null, frontier = 60, picks = 0, claimDaily = false }) {
  const record = structuredClone(base);
  // A player part-way through the campaign: every level before the frontier cleared, mostly with three stars.
  const ratings = Object.fromEntries(Array.from({ length: frontier - 1 }, (_, i) => [i + 1, i % 5 === 3 ? 2 : 3]));
  Object.assign(record.player, { attempt: null, frontier, cursor: frontier, ratings, power: 5, powerAt: Date.now() });
  record.result = null;
  let save;
  const game = await new Playthrough({ record, contentEdition: CAMPAIGN_EDITION, loadStage, persist: async s => { save = structuredClone(s); } }).initialize();
  if (claimDaily) await game.claimDaily();
  if (stage) {
    const started = await game.start(stage);
    if (started !== 'ok') throw new Error(`stage ${stage} did not start: ${started}`);
    for (let k = 0; k < picks && game.round.inspect().phase === 'live'; k++) {
      const state = game.round.inspect();
      const id = [...state.board].reverse().find(t => !game.round.isObstructed(t) && state.bays.some(b => b.available && b.group === game.round.tokenInfo(t).group && b.filled < b.required));
      if (id === undefined) break;
      await game.move({ kind: 'collect', tokenId: id });
    }
  }
  await game.save();
  return JSON.stringify(save);
}
const scenes = [
  { file: '1-play-mid.jpg', save: await makeSave({ stage: 21, frontier: 120, picks: 9, claimDaily: true }), play: true },
  { file: '2-play-early.jpg', save: await makeSave({ stage: 5, frontier: 120, picks: 2, claimDaily: true }), play: true },
  { file: '3-play-late.jpg', save: await makeSave({ stage: 100, frontier: 120, picks: 6, claimDaily: true }), play: true },
  { file: '4-home.jpg', save: await makeSave({ claimDaily: true }) },
  { file: '5-daily.jpg', save: await makeSave({}), expectDaily: true },
];

if (process.env.SAVES_ONLY) {
  for (const scene of scenes) { const save = JSON.parse(scene.save); console.log(scene.file, save.player.frontier, save.player.attempt?.number ?? '-'); }
  process.exit(0);
}

// --- browser
const require = createRequire(path.join(process.env.PW_MODULES ?? '/opt/npm-tools/node_modules', '/'));
let pw;
try { pw = require('playwright-core'); } catch { pw = require('playwright'); }
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.css': 'text/css', '.webp': 'image/webp', '.png': 'image/png', '.txt': 'text/plain' };
const server = createServer(async (req, res) => {
  const file = path.join(ROOT, decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/\/$/, '/index.html'));
  if (!file.startsWith(ROOT)) { res.writeHead(403).end(); return; }
  try { res.writeHead(200, { 'content-type': TYPES[path.extname(file)] ?? 'application/octet-stream' }).end(await readFile(file)); }
  catch { res.writeHead(404).end(); }
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const url = `http://127.0.0.1:${server.address().port}/index.html`;
const browser = await pw.chromium.launch({ executablePath: process.env.CHROME ?? '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
const report = [];
let failed = false;
for (const scene of scenes) {
  const context = await browser.newContext({ viewport: { width: 402, height: 874 }, deviceScaleFactor: 3, locale: 'zh-CN', isMobile: true, hasTouch: true });
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', error => errors.push(String(error).slice(0, 160)));
  await page.addInitScript(([key, save]) => {
    const store = { [key]: save, 'sorting-language': 'zh-CN', 'sorting-first-pick-done': '1', 'sorting-review-at': String(Date.now()) };
    window.tap = {
      getStorageSync: k => store[k] ?? '', setStorageSync: (k, v) => { store[k] = v; }, removeStorageSync: k => { delete store[k]; },
      getStorageInfoSync: () => ({ keys: Object.keys(store) }),
    };
  }, [KEY, scene.save]);
  await page.goto(url);
  await page.waitForSelector('.play-button', { timeout: 30000 });
  await page.waitForSelector('#boot-loader', { state: 'detached', timeout: 20000 }).catch(() => {});
  await wait(2500);
  if (scene.play) {
    await page.click('.play-button');
    await page.waitForSelector('#play-board', { timeout: 30000 });
    await wait(4000);
  }
  const modal = await page.evaluate(() => document.querySelector('#modal')?.open ? document.querySelector('#modal')?.dataset.kind ?? 'other' : null);
  if (scene.expectDaily ? modal !== 'daily' : modal) { failed = true; errors.push(`unexpected modal state: ${modal}`); }
  await page.screenshot({ path: path.join(OUT, scene.file), type: 'jpeg', quality: 88 });
  report.push({ file: scene.file, modal, errors });
  if (errors.length) failed = true;
  await context.close();
}
await browser.close();
server.close();
console.log(JSON.stringify(report, null, 2));
if (failed) process.exit(1);
