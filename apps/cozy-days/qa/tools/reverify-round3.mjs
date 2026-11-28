// Claude QA round 3 (2026-11-28): re-verify Codex 0843a70 + 943e684 in a real browser (current build/).
// AF-01 sizes on stages 1-6, AF-09 idle motion (normal / reduced), AF-06 streak tiers, victory big tier,
// settings toggles, N-01 (320 labels), N-02 (storage message), C-13 (frames failing in a row), stage 21 repaired.
// Usage: (cd apps/cozy-days && python3 -m http.server 18771) & node qa/tools/reverify-round3.mjs
import { createRequire } from 'node:module';
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { SortingSession } from '../../src/session.js';
import { applyAmericanArt } from '../../src/art.js';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';
const require = createRequire('/opt/npm-tools/node_modules/');
const { chromium } = require('playwright');
const BASE = 'http://127.0.0.1:18771/';
const OUT = new URL('../evidence/r3/', import.meta.url).pathname;
await mkdir(OUT, { recursive: true });
const KEY = 'sorting-playthrough-v1';
const report = {};
const settle = ms => new Promise(r => setTimeout(r, ms));
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const shot = (page, name) => page.screenshot({ path: `${OUT}${name}.jpg`, type: 'jpeg', quality: 70 });
const payload = async n => applyAmericanArt(balanceStage(JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url), 'utf8')), n, CAMPAIGN_EDITION));
async function context(viewport = { width: 390, height: 844 }, locale = 'en-US', init) {
  const ctx = await browser.newContext({ viewport, deviceScaleFactor: viewport.width < 500 ? 2 : 1, locale });
  if (init) await ctx.addInitScript(init.fn, init.arg);
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(String(e).slice(0, 200)));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text().slice(0, 200)); });
  return { ctx, page, errors };
}
async function setFrontier(page, n) {
  await page.click('.play-button'); await page.waitForSelector('#play-board'); await settle(1500);
  await page.click('button[aria-label*="ause"], .pause-button').catch(() => {}); await settle(300);
  await page.click('#modal-content button:nth-child(2)').catch(() => {}); await settle(5500);
  const save = JSON.parse(await page.evaluate(k => localStorage.getItem(k), KEY));
  const find = o => { if (o && typeof o === 'object') { if ('frontier' in o && 'cursor' in o) return o; for (const v of Object.values(o)) { const f = find(v); if (f) return f; } } return null; };
  const p = find(save);
  p.frontier = n; p.cursor = n; p.attempt = null; p.power = 5;
  for (let i = 1; i < n; i++) p.ratings[i] = 3;
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [KEY, JSON.stringify(save)]);
  await page.reload(); await settle(3500);
}
// Diff of two PNG screenshots in the page (canvas), returns changed fraction and bbox.
async function idleDiff(page, ms) {
  const a = (await page.screenshot({ type: 'png' })).toString('base64');
  await settle(ms);
  const b = (await page.screenshot({ type: 'png' })).toString('base64');
  return page.evaluate(async ([a, b]) => {
    const load = s => new Promise(r => { const i = new Image(); i.onload = () => r(i); i.src = 'data:image/png;base64,' + s; });
    const [ia, ib] = await Promise.all([load(a), load(b)]);
    const c = document.createElement('canvas'); c.width = ia.width; c.height = ia.height; const x = c.getContext('2d');
    x.drawImage(ia, 0, 0); const da = x.getImageData(0, 0, c.width, c.height).data;
    x.drawImage(ib, 0, 0); const db = x.getImageData(0, 0, c.width, c.height).data;
    let n = 0, minX = 1e9, minY = 1e9, maxX = -1, maxY = -1;
    for (let i = 0; i < da.length; i += 4) { const d = Math.abs(da[i] - db[i]) + Math.abs(da[i + 1] - db[i + 1]) + Math.abs(da[i + 2] - db[i + 2]); if (d > 30) { n++; const p = i / 4, X = p % c.width, Y = (p / c.width) | 0; minX = Math.min(minX, X); minY = Math.min(minY, Y); maxX = Math.max(maxX, X); maxY = Math.max(maxY, Y); } }
    return { changed: n / (da.length / 4), bbox: n ? [minX, minY, maxX, maxY] : null, size: [c.width, c.height] };
  }, [a, b]);
}

// 1. AF-01 stages 1-6 (fresh player plays through with the kernel plan; screenshots at each start).
// 2. AF-06 streak tiers + victory peak on stage 1.  3. AF-09 idle normal.
{
  const { ctx, page, errors } = await context();
  await page.goto(BASE); await settle(3000);
  report.stages = [];
  for (let n = 1; n <= 6; n++) {
    await page.click('.play-button').catch(() => {}); await page.waitForSelector('#play-board', { timeout: 20000 }); await settle(2500);
    await shot(page, `stage-${String(n).padStart(3, '0')}-start`);
    if (n === 1) report.idleNormal = await idleDiff(page, 5000);
    await page.focus('#play-board');
    const p = await payload(n);
    const r = new SortingSession(p.stage, p.forms, {});
    const praise = [];
    let focus = null, picks = 0, peak = 0;
    while (r.inspect().phase === 'live' && picks < 200) {
      const st = r.inspect();
      const ch = st.board.filter(id => !r.isObstructed(id));
      const nd = new Set(st.bays.filter(x => x.available && x.group !== -1 && x.filled < x.required).map(x => x.group));
      const tg = ch.find(id => nd.has(r.tokenInfo(id).group)) ?? ch[0];
      let idx = ch.indexOf(focus);
      if (idx < 0) { await page.keyboard.press('ArrowRight'); idx = 0; }
      while (idx !== ch.indexOf(tg)) { await page.keyboard.press('ArrowRight'); idx = (idx + 1) % ch.length; }
      const left = st.board.length;
      await page.keyboard.press('Enter');
      focus = tg; r.dispatch({ kind: 'collect', tokenId: tg }); picks++;
      await page.waitForFunction(k => { const m = document.querySelector('#play-left')?.textContent.match(/\d+/); return !m || Number(m[0]) < k || document.querySelector('#modal')?.open || document.querySelector('.result'); }, left, { timeout: 5000 }).catch(() => {});
      if (n === 1) {
        const pr = await page.evaluate(() => [...document.querySelectorAll('.collection-praise')].map(e => ({ text: e.textContent, tier: e.className, streak: e.dataset.streak, font: getComputedStyle(e).fontSize, sparks: document.querySelectorAll('.streak-spark').length })));
        if (pr.length) { praise.push({ pick: picks, pr }); if ([3, 5, 8].includes(picks)) await shot(page, `streak-${picks}`); }
      }
      if (r.inspect().phase === 'done' && n === 1) {
        const t0 = Date.now(); let f = 0;
        while (Date.now() - t0 < 3000) {
          const v = await page.evaluate(() => ({ field: !!document.querySelector('.victory-field'), confetti: document.querySelectorAll('.victory-field .confetti').length, light: document.querySelectorAll('.victory-light').length, fieldBox: (() => { const b = document.querySelector('.victory-field')?.getBoundingClientRect(); return b ? [Math.round(b.width), Math.round(b.height)] : null; })(), praise: document.querySelector('.victory-praise')?.textContent ?? null }));
          peak = Math.max(peak, v.confetti); if (f % 3 === 0) await shot(page, `victory-${String(f).padStart(2, '0')}`); f++;
          report.victoryLast = v;
        }
      }
    }
    await settle(2500);
    if (n === 1) { report.streak = praise; report.victoryPeakConfetti = peak; await shot(page, 'victory-final'); report.victoryNote = await page.evaluate(() => document.querySelector('#modal-content, .result')?.innerText.slice(0, 300)); }
    report.stages.push({ n, picks, phase: r.inspect().phase });
    await page.click('text=Next level').catch(() => {}); await settle(1500);
    if (!(await page.$('#play-board'))) { await page.goto(BASE); await settle(2500); }
  }
  report.stagesErrors = errors.slice(0, 5);
  await ctx.close();
}
// AF-09 reduced motion idle.
{
  const { ctx, page } = await context(undefined, undefined, { fn: () => localStorage.setItem('sorting-motion', 'off'), arg: null });
  await page.goto(BASE); await settle(3000);
  await page.click('.play-button'); await page.waitForSelector('#play-board'); await settle(2500);
  report.idleReduced = await idleDiff(page, 5000);
  await ctx.close();
}
// Settings toggles.
{
  const { ctx, page } = await context();
  await page.goto(BASE); await settle(3000);
  await page.click('#settings'); await settle(1200);
  await shot(page, 'settings-en');
  report.settings = await page.evaluate(() => [...document.querySelectorAll('#modal label, #modal .row, #modal p')].map(e => e.innerText.trim().replace(/\s+/g, ' ')).filter(Boolean).slice(0, 12));
  await ctx.close();
}
// N-01: 320 wide stage 1 and 8 request labels.
{
  const { ctx, page } = await context({ width: 320, height: 568 });
  await page.goto(BASE); await settle(3000);
  await setFrontier(page, 8);
  await page.click('.play-button'); await page.waitForSelector('#play-board'); await settle(3000);
  await shot(page, 'm320-stage-008');
  report.n01 = await page.evaluate(() => [...document.querySelectorAll('#app span, #app b, #app button')].filter(e => e.offsetParent && e.textContent.trim() && getComputedStyle(e).overflow !== 'visible' && (e.scrollWidth > e.clientWidth + 1 || e.scrollHeight > e.clientHeight + 2)).map(e => e.textContent.trim().slice(0, 30)));
  await ctx.close();
}
// N-02: backup write fails -> storage message.
{
  const { ctx, page, errors } = await context(undefined, undefined, { fn: k => { const set = Storage.prototype.setItem; Storage.prototype.setItem = function (key, value) { if (key === k + '-damaged') throw new DOMException('quota', 'QuotaExceededError'); return set.call(this, key, value); }; }, arg: KEY });
  await page.goto(BASE); await settle(2500);
  await page.evaluate(k => localStorage.setItem(k, '{"broken":'), KEY);
  await page.reload(); await settle(3500);
  await shot(page, 'n02-backup-fails');
  report.n02 = await page.evaluate(k => ({ mainKept: localStorage.getItem(k) === '{"broken":', screen: document.body.innerText.slice(0, 220) }), KEY);
  await ctx.close();
}
// C-13: make every frame throw inside the game view (document.hidden getter), expect pause dialog and frozen clock.
{
  const { ctx, page, errors } = await context();
  await page.goto(BASE); await settle(3000);
  await page.click('.play-button'); await page.waitForSelector('#play-board'); await settle(2500);
  const before = await page.evaluate(() => document.querySelector('#play-time')?.textContent);
  await page.evaluate(() => Object.defineProperty(document, 'hidden', { configurable: true, get() { throw new Error('QA injected frame failure'); } }));
  await settle(3000);
  const s1 = await page.evaluate(() => ({ modal: document.querySelector('#modal')?.open, text: document.querySelector('#modal-content')?.innerText.slice(0, 200), time: document.querySelector('#play-time')?.textContent }));
  await settle(3000);
  const s2 = await page.evaluate(() => document.querySelector('#play-time')?.textContent);
  await shot(page, 'c13-frame-halt');
  report.c13 = { timeBefore: before, afterInjection: s1, timeThreeSecondsLater: s2, clockFrozen: s1.time === s2, frameErrorsLogged: errors.filter(e => /Frame error/.test(e)).length };
  await ctx.close();
}
// Stage 21 (repaired) start screen.
{
  const { ctx, page } = await context();
  await page.goto(BASE); await settle(3000);
  await setFrontier(page, 21);
  await page.click('.play-button'); await page.waitForSelector('#play-board'); await settle(3000);
  await shot(page, 'stage-021-start');
  await ctx.close();
}
await browser.close();
await writeFile(`${OUT}reverify-round3.json`, JSON.stringify(report, null, 1));
console.log(JSON.stringify(report, null, 1));
