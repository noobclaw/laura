// zh-CN TapTap store screenshots (2026-12) from the built TapTap package, 402x874 @3x = 1206x2622.
// node qa/claude_tools/taptap_store_shots.mjs <built folder> <out dir> [playwright-core dir]
// States come from engine-valid saves put in the fake tap storage; buttons are clicked by their
// harbor_screen.gd coordinates (720-unit wide layout).
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { readFile, mkdir } from 'node:fs/promises';
import { extname, join, resolve } from 'node:path';

const root = resolve(process.argv[2] ?? 'build/taptap');
const out = resolve(process.argv[3] ?? 'store-taptap/screenshots');
const require = createRequire(import.meta.url);
const { chromium } = require(process.argv[4] ?? 'playwright-core');
await mkdir(out, { recursive: true });

const journey = JSON.parse(await readFile('data/journey.json', 'utf8'));
const shapes = JSON.parse(await readFile('data/shapes.json', 'utf8'));
const harbor = JSON.parse(await readFile('data/harbor.json', 'utf8'));
const near = (a, b) => [1, 12].includes((((a % 13) - (b % 13)) % 13 + 13) % 13);
// A round of stage `stage` after `moves` greedy actions (plays preferred), still in progress.
function midRound(stage, moves) {
  const spec = journey[stage], geo = shapes[spec.shape];
  let vanished = 0, reserve = [...spec.reserve], surface = [...spec.head], bank = 0, run = 0;
  const rewind = [];
  const open = s => !(vanished & (1 << s)) && geo.covers[s].every(o => vanished & (1 << o));
  const snap = () => ({ vanished, reserve: [...reserve], surface: [...surface], bank, run, outcome: 0 });
  for (let i = 0; i < moves; i++) {
    const o = spec.field.map((c, s) => s).filter(s => open(s) && near(spec.field[s], surface.at(-1)));
    rewind.push(snap());
    if (o.length) { vanished |= 1 << o[0]; surface.push(spec.field[o[0]]); run++; }
    else { bank += run * run; run = 0; surface.push(reserve.shift()); }
  }
  return { schema: 1, origin: spec, current: snap(), rewind };
}
const route = harbor.chapter_route.map(Number);
function save({ wins, built, round, stage }) {
  const best = {};
  route.slice(0, wins).forEach((id, i) => { best[String(id)] = 120 + i * 17; });
  return JSON.stringify({
    preferences: { language: 'zh', card_back: 'shell', music: false, sound: false, motion: true, peek: false, empty: false, stage, best,
      help_seen: true, lesson_seen: true, harbor: { claimed: route.slice(0, wins), built }, ads: { day: '', used: 0 } },
    round: round ?? midRound(stage, 0), longest: 4,
  });
}

const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = createServer(async (req, res) => {
  try {
    const file = join(root, decodeURIComponent(new URL(req.url, 'http://x').pathname));
    if (!file.startsWith(root)) throw new Error('outside');
    res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' });
    res.end(await readFile(file));
  } catch { res.writeHead(404); res.end(); }
}).listen(0);
const url = `http://127.0.0.1:${server.address().port}/lantern-bay/index.html`;
const browser = await chromium.launch({ executablePath: process.env.CHROME || undefined, args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });

async function shot(name, saved, clicks = []) {
  const page = await browser.newPage({ viewport: { width: 402, height: 874 }, deviceScaleFactor: 3, locale: 'zh-CN' });
  await page.addInitScript(text => {
    const store = new Map([['lanternbay-voyage', text]]);
    window.tap = { getStorageSync: k => store.get(k) ?? '', setStorageSync: (k, v) => store.set(k, String(v)), removeStorageSync: k => store.delete(k) };
  }, saved);
  await page.goto(url);
  await page.waitForSelector('#status', { state: 'detached', timeout: 240000 });
  await page.waitForTimeout(3500);
  const box = await page.locator('#canvas').boundingBox();
  const tall = 720 * box.height / box.width, lift = Math.max(0, tall - 1280);
  for (const [ux, uy] of clicks) {
    const y = uy >= 800 ? uy + lift : uy;
    await page.mouse.click(box.x + ux / 720 * box.width, box.y + y / tall * box.height);
    await page.waitForTimeout(2500);
  }
  await page.screenshot({ path: join(out, name) });
  await page.close();
  console.log('shot', name);
}

const s = route[3];
await shot('1-harbor.png', save({ wins: 6, built: 2, stage: route[6] }));
await shot('2-board.png', save({ wins: 3, built: 1, stage: s, round: midRound(s, 7) }), [[360, 1104]]);
await shot('3-voyage.png', save({ wins: 6, built: 2, stage: route[6] }), [[130, 1196]]);
await shot('4-harbor-complete.png', save({ wins: 10, built: 3, stage: route[9] }));
await shot('5-looks.png', save({ wins: 10, built: 3, stage: route[9] }), [[532, 1196]]);
await browser.close();
server.close();
