// TapTap H5 smoke test (CI): load the TapTap build in Chrome with a fake `tap` host, spend all energy by
// restarting, watch a rewarded video from the energy dialog, and check that the reward, the save in tap storage
// and the hidden shop all behave. Build the test copy first:
//   TAPTAP_OUT=dist/taptap-smoke TAPTAP_NO_ZIP=1 TAPTAP_PORTRAIT_UNIT=smoke-unit node web/build-taptap.mjs
//   node qa/tools/taptap-smoke.mjs dist/taptap-smoke
// PW_MODULES points at a node_modules folder holding playwright-core (or playwright); CHROME at a Chrome binary.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';

const ROOT = path.resolve(process.argv[2] ?? 'dist/taptap-smoke');
const require = createRequire(path.join(process.env.PW_MODULES ?? '/opt/npm-tools/node_modules', '/'));
let pw;
try { pw = require('playwright-core'); } catch { pw = require('playwright'); }
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.css': 'text/css', '.webp': 'image/webp', '.png': 'image/png', '.jpg': 'image/jpeg', '.txt': 'text/plain' };
const server = createServer(async (req, res) => {
  const file = path.join(ROOT, decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/\/$/, '/index.html'));
  if (!file.startsWith(ROOT)) { res.writeHead(403).end(); return; }
  try { res.writeHead(200, { 'content-type': TYPES[path.extname(file)] ?? 'application/octet-stream' }).end(await readFile(file)); }
  catch { res.writeHead(404).end(); }
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const url = `http://127.0.0.1:${server.address().port}/index.html`;

const FAKE_TAP = () => {
  const state = window.__tap = { store: {}, calls: [], ended: true };
  window.tap = {
    getStorageSync: key => state.store[key] ?? '',
    setStorageSync: (key, value) => { state.store[key] = value; state.calls.push(['set', key]); },
    removeStorageSync: key => { delete state.store[key]; },
    getStorageInfoSync: () => ({ keys: Object.keys(state.store) }),
    getSystemInfoSync: () => ({ windowWidth: innerWidth, windowHeight: innerHeight }),
    // Same place as the capsule seen on a phone (V1.0.10 screenshot): ~87x32 px, 7 px from the right edge.
    getMenuButtonBoundingClientRect: () => ({ left: innerWidth - 94, right: innerWidth - 7, top: 14, bottom: 46, width: 87, height: 32 }),
    createRewardedVideoAd(options) {
      state.calls.push(['create', options.adUnitId, options.orientation]);
      const on = {};
      return {
        onLoad: fn => { on.load = fn; }, onError: fn => { on.error = fn; }, onClose: fn => { on.close = fn; },
        load: () => Promise.resolve(),
        show: () => { state.calls.push(['show']); setTimeout(() => on.close?.({ isEnded: state.ended }), 300); return Promise.resolve(); },
        destroy() {},
      };
    },
  };
};

const browser = await pw.chromium.launch({ executablePath: process.env.CHROME ?? '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await (await browser.newContext({ viewport: { width: 390, height: 844 }, locale: 'en-US' })).newPage();
const errors = [];
page.on('pageerror', error => errors.push(String(error).slice(0, 200)));
await page.addInitScript(FAKE_TAP);
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
const report = { url };
const check = (name, ok, detail = '') => { report[name] = ok ? 'pass' : `FAIL ${detail}`; };
const modalText = () => page.evaluate(() => document.querySelector('#modal')?.open ? document.querySelector('#modal-content').innerText.replace(/\s+/g, ' ') : '');
const toastText = () => page.evaluate(() => document.querySelector('#toast')?.textContent ?? '');

const underCapsule = () => page.evaluate(() => {
  const c = window.tap.getMenuButtonBoundingClientRect();
  return [...document.querySelectorAll('button, .bay')].filter(node => {
    const r = node.getBoundingClientRect();
    return r.width && r.height && getComputedStyle(node).visibility !== 'hidden' && r.left < c.right && r.right > c.left && r.top < c.bottom && r.bottom > c.top;
  }).map(node => node.id || node.className || node.textContent.trim().slice(0, 12));
});
try {
  await page.goto(url);
  await page.waitForSelector('.play-button', { timeout: 30000 });
  check('loaderFinished', await page.waitForSelector('#boot-loader', { state: 'detached', timeout: 20000 }).then(() => true, () => false));
  check('versionInSettings', await page.evaluate(() => /^V\d+\.\d+\.\d+$/.test(window.COZY_VERSION ?? '')));
  // With an ad unit the shop trades videos for packs, so it is shown.
  check('shopShownWithAds', await page.evaluate(() => document.querySelector('#shop')?.hidden === false));
  check('liteTier', await page.evaluate(() => document.documentElement.dataset.tier === 'lite'));
  check('noGameCenterTab', await page.evaluate(() => document.querySelectorAll('#navigation button').length === 4));
  check('labLinkHidden', await page.evaluate(() => document.querySelector('#lab-link')?.hidden === true));
  const homeUnder = await underCapsule();
  check('homeClearOfCapsule', homeUnder.length === 0, JSON.stringify(homeUnder));
  await page.click('.play-button');
  await page.waitForSelector('#play-board', { timeout: 30000 });
  // TapTap draws the round on a 2D canvas (web/board-2d.js); check it is there and painted, then pick once.
  check('board2d', await page.waitForFunction(() => {
    const c = document.querySelector('#play-board canvas.board-2d');
    if (!c || !c.width) return false;
    const d = c.getContext('2d').getImageData(c.width >> 1, c.height >> 1, 1, 1).data;
    return d[3] > 0;
  }, null, { timeout: 15000 }).then(() => true, () => false));
  await page.screenshot({ path: 'dist/taptap-smoke-board.png' }).catch(() => {});
  const gameUnder = await underCapsule();
  check('gameClearOfCapsule', gameUnder.length === 0, JSON.stringify(gameUnder));
  await wait(1500);

  let offer = null;
  for (let i = 0; i < 20 && !offer; i++) {
    await page.click('button[aria-label*="ause"], .pause-button');
    await wait(400);
    await page.locator('#modal-content button', { hasText: 'Restart' }).first().click();
    await wait(400);
    await page.locator('#modal-content button', { hasText: 'Restart' }).first().click();
    await wait(1500);
    const text = await modalText();
    if (/Watch a video/.test(text)) offer = text;
  }
  check('energyOfferShown', Boolean(offer), 'no video offer after spending all energy');
  report.energyDialog = offer;
  const before = await page.evaluate(() => window.__tap.calls.filter(call => call[0] === 'show').length);
  await page.locator('#modal-content button', { hasText: 'Watch a video' }).click();
  await wait(1200);
  report.toastAfterVideo = await toastText();
  check('rewardToast', /Reward added/.test(report.toastAfterVideo), report.toastAfterVideo);
  await page.waitForSelector('#play-board', { timeout: 30000 }).catch(() => {});
  const tap = await page.evaluate(() => window.__tap);
  check('videoShown', tap.calls.filter(call => call[0] === 'show').length === before + 1);
  check('unitUsed', tap.calls.some(call => call[0] === 'create' && call[1] === 'smoke-unit' && call[2] === 'portrait'), JSON.stringify(tap.calls.filter(c => c[0] === 'create')));
  const save = tap.store['sorting-playthrough-v1'] ?? '';
  check('savedInTapStorage', save.length > 100);
  check('adReceiptSaved', /"ad:\d{4}-\d{2}-\d{2}:energy:/.test(save));

  // A video closed early grants nothing.
  await page.evaluate(() => { window.__tap.ended = false; });
  let closedOffer = null;
  for (let i = 0; i < 4 && !closedOffer; i++) {
    await page.click('button[aria-label*="ause"], .pause-button');
    await wait(400);
    await page.locator('#modal-content button', { hasText: 'Restart' }).first().click();
    await wait(400);
    await page.locator('#modal-content button', { hasText: 'Restart' }).first().click();
    await wait(1500);
    if (/Watch a video/.test(await modalText())) closedOffer = true;
  }
  if (closedOffer) {
    await page.locator('#modal-content button', { hasText: 'Watch a video' }).click();
    await wait(1200);
    report.toastAfterEarlyClose = await toastText();
    check('earlyCloseNoReward', /closed early/.test(report.toastAfterEarlyClose), report.toastAfterEarlyClose);
  } else check('earlyCloseNoReward', false, 'could not reach the energy dialog again');
} catch (error) {
  report.exception = String(error).slice(0, 300);
} finally {
  report.pageErrors = errors;
  await browser.close();
  server.close();
}
console.log(JSON.stringify(report, null, 2));
const failed = Object.entries(report).filter(([, value]) => typeof value === 'string' && value.startsWith('FAIL'));
if (failed.length || report.exception || errors.length) process.exit(1);
