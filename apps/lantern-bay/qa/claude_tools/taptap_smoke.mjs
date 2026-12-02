// TapTap H5 smoke test (2026-12): run the built package in Chrome with a fake `tap` host.
// node qa/claude_tools/taptap_smoke.mjs <built folder containing lantern-bay/> [playwright-core dir]
// Starts from a lost round restored from tap storage, so it also proves the restore path:
// loss panel -> rewarded video watched to the end -> 5 cards back, saved to tap storage.
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { extname, join, resolve } from 'node:path';

const root = resolve(process.argv[2] ?? 'build/taptap');
const require = createRequire(import.meta.url);
const { chromium } = require(process.argv[3] ?? 'playwright-core');
const shotDir = resolve('qa/results/taptap');
await mkdir(shotDir, { recursive: true });

// Build a lost round with the same rules as code/round_rules.gd (greedy play).
const journey = JSON.parse(await readFile('data/journey.json', 'utf8'));
const shapes = JSON.parse(await readFile('data/shapes.json', 'utf8'));
const near = (a, b) => [1, 12].includes((((a % 13) - (b % 13)) % 13 + 13) % 13);
function lostRound() {
  for (let stage = 0; stage < journey.length; stage++) {
    const spec = journey[stage], geo = shapes[spec.shape];
    let vanished = 0, reserve = [...spec.reserve], surface = [...spec.head], bank = 0, run = 0;
    const open = s => !(vanished & (1 << s)) && geo.covers[s].every(o => vanished & (1 << o));
    const options = () => spec.field.map((c, s) => s).filter(s => open(s) && (!surface.length || near(spec.field[s], surface.at(-1))));
    const left = () => spec.field.filter((c, s) => !(vanished & (1 << s))).length;
    for (let guard = 0; guard < 200; guard++) {
      const o = options();
      if (o.length) { vanished |= 1 << o[0]; surface.push(spec.field[o[0]]); run++; if (!left()) break; }
      else if (reserve.length) { bank += run * run; run = 0; surface.push(reserve.shift()); }
      else { bank += run * run; return { stage, spec, state: { vanished, reserve, surface, bank, run, outcome: -1 } }; }
    }
  }
  throw new Error('no greedy loss found');
}
const lost = lostRound();
const save = {
  preferences: { language: 'zh', card_back: 'shell', music: false, sound: false, motion: true, peek: false, empty: false, stage: lost.stage, best: {}, help_seen: true, lesson_seen: true },
  round: { schema: 1, origin: lost.spec, current: lost.state, rewind: [] },
  longest: 3,
};

const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png' };
const server = createServer(async (req, res) => {
  try {
    const file = join(root, decodeURIComponent(new URL(req.url, 'http://x').pathname));
    if (!file.startsWith(root)) throw new Error('outside');
    const body = await readFile(file);
    res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' });
    res.end(body);
  } catch { res.writeHead(404); res.end(); }
}).listen(0);
const port = server.address().port;

const results = {};
const check = (name, ok) => { results[name] = ok ? 'pass' : 'FAIL'; };
const browser = await chromium.launch({ executablePath: process.env.CHROME || undefined, args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 });
const errors = [];
page.on('pageerror', e => errors.push(String(e)));
page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
await page.addInitScript(saved => {
  const store = new Map([['lanternbay-voyage', saved]]);
  window.__ads = { shown: 0, end: true };
  window.tap = {
    getStorageSync: k => (store.has(k) ? store.get(k) : ''),
    setStorageSync: (k, v) => { store.set(k, String(v)); },
    removeStorageSync: k => store.delete(k),
    createRewardedVideoAd() {
      let close = () => {};
      return {
        load: () => Promise.resolve(),
        show: () => { window.__ads.shown++; setTimeout(() => close({ isEnded: window.__ads.end }), 300); return Promise.resolve(); },
        onClose: f => { close = f; },
        onError: () => {},
      };
    },
  };
  window.__tapStore = store;
}, JSON.stringify(save));

await page.goto(`http://127.0.0.1:${port}/lantern-bay/index.html`);
const started = await page.waitForSelector('#status', { state: 'detached', timeout: 240000 }).then(() => true, () => false);
check('engineStarted', started);
check('bridgeHasAds', await page.evaluate(() => window.lanternTap.hasAds()));
await page.waitForTimeout(4000);
await page.screenshot({ path: join(shotDir, 'loss-panel.png') });

// The loss panel's first button is the video offer. Panel layout is 720 units wide; find the canvas box.
const box = await page.locator('#canvas').boundingBox();
const viewH = 720 * box.height / box.width;           // game units tall
const panelTop = (viewH - 550) / 2;                    // _panel centres its height
const tapAt = async (ux, uy) => page.mouse.click(box.x + ux / 720 * box.width, box.y + uy / viewH * box.height);
await page.evaluate(() => { window.__before = window.__tapStore.get('lanternbay-voyage'); });
await tapAt(360, panelTop + 262 + 35);
await page.waitForTimeout(2500);
check('videoShown', (await page.evaluate(() => window.__ads.shown)) === 1);
const after = JSON.parse(await page.evaluate(() => window.__tapStore.get('lanternbay-voyage')));
check('rewardSaved', after.round.current.outcome === 0 && after.round.current.reserve.length === Math.min(5, lost.state.surface.length - 1));
check('adCounted', after.preferences.ads && after.preferences.ads.used === 1);
await page.screenshot({ path: join(shotDir, 'after-reward.png') });

// Harbor home (no shop button) for a visual check.
await page.keyboard.press('Escape');
await page.waitForTimeout(500);
check('noErrors', errors.filter(e => !/AudioContext|autoplay/i.test(e)).length === 0);
console.log(JSON.stringify({ results, errors: errors.slice(0, 5), panelTop, viewH }, null, 2));
await writeFile(join(shotDir, 'smoke.json'), JSON.stringify({ results, errors }, null, 2));
await browser.close();
server.close();
process.exit(Object.values(results).every(v => v === 'pass') ? 0 : 1);
