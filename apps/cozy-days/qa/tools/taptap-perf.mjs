// TapTap H5 timing (CI): how long a phone-like CPU (Chrome CPU throttling) takes to boot and to open a round.
// node qa/tools/taptap-perf.mjs dist/taptap-smoke   (same env as taptap-smoke.mjs)
// Prints the gaps between the performance marks play.js leaves: round-tap → round-stage → round-pictures →
// round-view → round-scenes → round-frame. Runs twice: tap at once, and tap after the idle warm-up.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';

const ROOT = path.resolve(process.argv[2] ?? 'dist/taptap-smoke');
const THROTTLE = Number(process.env.CPU_THROTTLE ?? 6);
const require = createRequire(path.join(process.env.PW_MODULES ?? '/opt/npm-tools/node_modules', '/'));
let pw;
try { pw = require('playwright-core'); } catch { pw = require('playwright'); }
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.css': 'text/css', '.webp': 'image/webp', '.png': 'image/png' };
const server = createServer(async (req, res) => {
  const file = path.join(ROOT, decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/\/$/, '/index.html'));
  if (!file.startsWith(ROOT)) { res.writeHead(403).end(); return; }
  try { res.writeHead(200, { 'content-type': TYPES[path.extname(file)] ?? 'application/octet-stream' }).end(await readFile(file)); }
  catch { res.writeHead(404).end(); }
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const url = `http://127.0.0.1:${server.address().port}/index.html`;
const browser = await pw.chromium.launch({ executablePath: process.env.CHROME ?? '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });

async function run(waitBeforeTap) {
  const page = await (await browser.newContext({ viewport: { width: 390, height: 844 }, locale: 'zh-CN' })).newPage();
  await page.addInitScript(() => { const store = {}; window.tap = { getStorageSync: k => store[k] ?? '', setStorageSync: (k, v) => { store[k] = v; }, removeStorageSync: k => { delete store[k]; } }; });
  const cdp = await page.context().newCDPSession(page);
  await cdp.send('Emulation.setCPUThrottlingRate', { rate: THROTTLE });
  const t0 = Date.now();
  await page.goto(url);
  await page.waitForSelector('.play-button', { timeout: 120000 });
  await page.waitForSelector('#boot-loader', { state: 'detached', timeout: 120000 }).catch(() => {});
  const boot = Date.now() - t0;
  await page.waitForTimeout(waitBeforeTap);
  await page.click('.play-button');
  await page.waitForFunction(() => performance.getEntriesByName('round-frame').length > 0, null, { timeout: 120000 });
  const marks = await page.evaluate(() => Object.fromEntries(['round-tap', 'round-stage', 'round-pictures', 'round-view', 'round-scenes', 'round-frame'].map(n => [n, Math.round(performance.getEntriesByName(n).at(-1)?.startTime ?? -1)])));
  const gaps = {};
  const names = Object.keys(marks);
  for (let i = 1; i < names.length; i++) gaps[`${names[i - 1]} → ${names[i]}`] = marks[names[i]] - marks[names[i - 1]];
  gaps.total = marks['round-frame'] - marks['round-tap'];
  gaps.firstFrame = await page.evaluate(() => document.querySelector('#play-board')?.dataset.firstFrame ?? '');
  gaps.attach = await page.evaluate(() => Math.round((performance.getEntriesByName('board-attached').at(-1)?.startTime ?? -1) - (performance.getEntriesByName('round-scenes').at(-1)?.startTime ?? 0)));
  await page.close();
  return { bootToHomeMs: boot, roundMs: gaps };
}
const result = { cpuThrottle: THROTTLE, tapAtOnce: await run(300), tapAfterWarmup: await run(12000) };
console.log(JSON.stringify(result, null, 2));
await browser.close();
server.close();
