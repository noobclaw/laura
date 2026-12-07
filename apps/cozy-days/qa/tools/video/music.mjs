// Record clean game BGM (sorting sounds off) from the TapTap H5 build, for the promo soundtrack.
// Usage: node qa/tools/video/music.mjs <unzipped H5 package dir> <out dir> [stage=3] [ms=60000]  → <out>/music.webm
// then: ffmpeg -fflags +genpts -i music.webm -af aresample=async=1:first_pts=0,loudnorm=I=-16 music.wav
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
await page.addInitScript(() => { localStorage.setItem('sorting-sound','off'); localStorage.setItem('sorting-music','on'); });
await page.addInitScript(([key, s]) => {
  const store = { [key]: s, 'sorting-language': 'zh-CN', 'sorting-first-pick-done': '1', 'sorting-review-at': String(Date.now()) };
  window.tap = { getStorageSync: k => store[k] ?? '', setStorageSync: (k, v) => { store[k] = v; }, removeStorageSync: k => { delete store[k]; }, getStorageInfoSync: () => ({ keys: Object.keys(store) }) };
}, [KEY, saveText]);

const wait = ms => new Promise(r => setTimeout(r, ms));
await page.goto(url);
await page.waitForSelector('.play-button', { timeout: 60000 });
await wait(1500);
await page.mouse.click(270, 300);
await wait(Number(process.argv[5] || 60000));
const audio = await page.evaluate(async () => {
  if (!window.__audioRecorder) return null;
  const stopped = new Promise(r => { window.__audioRecorder.onstop = r; });
  window.__audioRecorder.stop(); await stopped;
  const blob = new Blob(window.__audioChunks, { type: 'audio/webm' });
  const buf = new Uint8Array(await blob.arrayBuffer());
  let bin = ''; for (let i = 0; i < buf.length; i += 0x8000) bin += String.fromCharCode(...buf.subarray(i, i + 0x8000));
  return btoa(bin);
});
const fs = await import('node:fs'); fs.mkdirSync(OUTDIR, { recursive: true });
if (audio) fs.writeFileSync(OUTDIR + '/music.webm', Buffer.from(audio, 'base64'));
console.log('music', !!audio);
await context.close(); await browser.close(); server.close();
