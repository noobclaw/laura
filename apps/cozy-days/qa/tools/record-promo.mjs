// taptap.io promo video: record real gameplay of one stage (portrait), no reduced motion, English UI.
// Usage: python3 -m http.server 18771 (in apps/cozy-days), then node qa/tools/record-promo.mjs <stage> <outDir>
import { createRequire } from 'node:module';
import { readFile, rename, mkdir } from 'node:fs/promises';
import { SortingSession } from '../../src/session.js';
import { applyAmericanArt } from '../../src/art.js';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';
const require = createRequire('/opt/npm-tools/node_modules/');
const { chromium } = require('playwright');
const stageNo = Number(process.argv[2] || 1);
const out = process.argv[3] || '/tmp/cozy-promo';
const settle = ms => new Promise(r => setTimeout(r, ms));
await mkdir(out, { recursive: true });
const W = 540, H = 1170;
const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const c = await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, locale: 'en-US', recordVideo: { dir: out, size: { width: W, height: H } } });
const p = await c.newPage();
await p.goto('http://127.0.0.1:18771/'); await settle(3500);
await p.click('.play-button'); await p.waitForSelector('#play-board'); await settle(2500);
await p.focus('#play-board');
const raw = JSON.parse(await readFile(new URL(`../../data/stage-${String(stageNo).padStart(3, '0')}.json`, import.meta.url), 'utf8'));
const pl = applyAmericanArt(balanceStage(raw, stageNo, CAMPAIGN_EDITION));
const r = new SortingSession(pl.stage, pl.forms, {});
let focus = null, n = 0;
while (r.inspect().phase === 'live' && n < 60) {
  const st = r.inspect();
  const ch = st.board.filter(id => !r.isObstructed(id));
  const nd = new Set(st.bays.filter(x => x.group !== -1 && x.filled < x.required).map(x => x.group));
  const tg = ch.find(id => nd.has(r.tokenInfo(id).group)) ?? ch[0];
  let i = ch.indexOf(focus); if (i < 0) { await p.keyboard.press('ArrowRight'); i = 0; }
  while (i !== ch.indexOf(tg)) { await p.keyboard.press('ArrowRight'); i = (i + 1) % ch.length; }
  await p.keyboard.press('Enter'); focus = tg; r.dispatch({ kind: 'collect', tokenId: tg }); n++;
  await settle(700);
}
await settle(4000);
const video = await p.video().path();
await c.close(); await b.close();
await rename(video, `${out}/stage${stageNo}.webm`);
console.log(JSON.stringify({ stage: stageNo, picks: n, phase: r.inspect().phase }));
