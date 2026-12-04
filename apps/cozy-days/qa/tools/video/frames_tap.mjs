// Fake-clock frame capture of the TapTap H5 build with real mouse taps (实机录屏 / promo gameplay).
// Usage: node qa/tools/video/frames_tap.mjs <unzipped H5 package dir> <out dir> 3 timeline-stage3.json taps-stage3.json
//   → <out>/frames/*.jpg (30 fps, 540×960). timeline = pick timing from a real-time run; taps = [frame, x, y, …] per pick
//   in 540×960 page pixels (found by frame differencing; another stage needs new files).
// then: ffmpeg -framerate 30 -i <out>/frames/%05d.jpg -vf scale=720:1280:flags=lanczos -c:v libx264 -crf 18 -pix_fmt yuv420p play30.mp4
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';
const REPO = decodeURIComponent(new URL('../../..', import.meta.url).pathname).replace(/\/$/, '');
const { Playthrough } = await import(REPO + '/src/playthrough.js');
const { applyAmericanArt } = await import(REPO + '/src/art.js');
const { balanceStage, CAMPAIGN_EDITION } = await import(REPO + '/src/campaign.js');

const ROOT = path.resolve(process.argv[2]);
const OUTDIR = path.resolve(process.argv[3]);
const STAGE = Number(process.argv[4] ?? 3);
const KEY = 'sorting-playthrough-v1';
const base = JSON.parse(await readFile(REPO + '/qa/evidence/polish-20261129/scene-fixtures.json'))['1'];
const loadStage = async n => applyAmericanArt(balanceStage(JSON.parse(await readFile(`${REPO}/data/stage-${String(n).padStart(3, '0')}.json`)), n));
const record = structuredClone(base);
const frontier = 40;
Object.assign(record.player, { attempt: null, frontier, cursor: frontier, ratings: Object.fromEntries(Array.from({ length: frontier - 1 }, (_, i) => [i + 1, 3])), power: 5, powerAt: Date.now() });
record.result = null;
let save;
const game = await new Playthrough({ record, contentEdition: CAMPAIGN_EDITION, loadStage, persist: async s => { save = structuredClone(s); } }).initialize();
await game.claimDaily();
await game.start(STAGE);
await game.save();
const saveText = JSON.stringify(save);
// Plan the picks with the same engine: a free item some box asks for, as its index among the free items.
const plan = [];
for (let k = 0; k < 80 && game.round.inspect().phase === 'live'; k++) {
  const state = game.round.inspect();
  const choices = state.board.filter(id => !game.round.isObstructed(id));
  const id = [...state.board].reverse().find(t => !game.round.isObstructed(t) && state.bays.some(b => b.available && b.group === game.round.tokenInfo(t).group && b.filled < b.required));
  if (id === undefined) break;
  plan.push(choices.indexOf(id));
  await game.move({ kind: 'collect', tokenId: id });
}
console.log('plan', plan.length, game.round.inspect().phase);

const require = createRequire('/opt/npm-tools/node_modules/');
let pw; try { pw = require('playwright-core'); } catch { pw = require('playwright'); }
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.css': 'text/css', '.webp': 'image/webp', '.png': 'image/png', '.jpg': 'image/jpeg', '.mp3': 'audio/mpeg', '.txt': 'text/plain' };
const server = createServer(async (req, res) => {
  const file = path.join(ROOT, decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/\/$/, '/index.html'));
  try { res.writeHead(200, { 'content-type': TYPES[path.extname(file)] ?? 'application/octet-stream' }).end(await readFile(file)); }
  catch { res.writeHead(404).end(); }
});
await new Promise(r => server.listen(0, '127.0.0.1', r));
const url = `http://127.0.0.1:${server.address().port}/index.html`;
const browser = await pw.chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--autoplay-policy=no-user-gesture-required', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const context = await browser.newContext({ viewport: { width: 540, height: 960 }, deviceScaleFactor: 1, locale: 'zh-CN', isMobile: true, hasTouch: true,  });
const page = await context.newPage();
await page.clock.install({ time: new Date('2026-12-03T10:00:00Z') });
await page.addInitScript(() => {
  // Tap the game's own WebAudio output so the clip carries the real in-game sound.
  const Native = window.AudioContext || window.webkitAudioContext;
  if (!Native) return;
  window.__audioChunks = [];
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (target, ...rest) {
    const ctx = this.context;
    if (target === ctx.destination) {
      if (!ctx.__tap) {
        ctx.__tap = ctx.createMediaStreamDestination();
        const rec = new MediaRecorder(ctx.__tap.stream, { mimeType: 'audio/webm;codecs=opus' });
        rec.ondataavailable = e => e.data.size && window.__audioChunks.push(e.data);
        rec.start(1000);
        window.__audioRecorder = rec;
        window.__audioStartedAt = performance.now();
      }
      connect.call(this, ctx.__tap);
    }
    return connect.call(this, target, ...rest);
  };
});
await page.addInitScript(([key, s]) => {
  const store = { [key]: s, 'sorting-language': 'zh-CN', 'sorting-first-pick-done': '1', 'sorting-review-at': String(Date.now()) };
  window.tap = { getStorageSync: k => store[k] ?? '', setStorageSync: (k, v) => { store[k] = v; }, removeStorageSync: k => { delete store[k]; }, getStorageInfoSync: () => ({ keys: Object.keys(store) }) };
}, [KEY, saveText]);

const fs = await import('node:fs');
const T = JSON.parse(fs.readFileSync(process.argv[5]));
const TAPS = JSON.parse(fs.readFileSync(process.argv[6]));
const FRAMES = OUTDIR + '/frames'; fs.mkdirSync(FRAMES, { recursive: true });
await page.goto(url);
for (let i = 0; i < 600; i++) { await page.clock.runFor(100); if (await page.$('.play-button')) break; }
await page.clock.runFor(3000);
let n = 0;
const shot = async () => { await page.screenshot({ path: `${FRAMES}/${String(n++).padStart(5, '0')}.jpg`, type: 'jpeg', quality: 92 }); };
const step = 1000 / 30;
// home screen a moment, then play
for (let i = 0; i < 15; i++) { await page.clock.runFor(step); await shot(); }
const t0 = n * step;
await page.evaluate(() => document.querySelector('.play-button').click());
const rel = T.picks.map(p => p - T.tPlay);
const end = rel[rel.length - 1] + 6000;
let k = 0, focused = false;
while (n * step - t0 < end) {
  const now = n * step - t0;
  while (k < rel.length && rel[k] <= now) {
    const [, x, y] = TAPS[k];
    await page.mouse.move(x, y); await page.mouse.down(); await page.clock.runFor(60); await page.mouse.up(); k++;
  }
  await page.clock.runFor(step); await shot();
  if (n % 300 === 0) console.log('frame', n, 'pick', k);
}
fs.writeFileSync(OUTDIR + '/frames.json', JSON.stringify({ frames: n, playFrame: 15, step }));
console.log('done', n, k);
await context.close(); await browser.close(); server.close();
