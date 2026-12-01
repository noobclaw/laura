// End-to-end check of a packaged Cozy Days desktop build (Electron), driven by Playwright.
// usage: node qa/e2e.mjs --exe <path to executable> --out <dir> [--media] [--video]
//   PW_DIR must point at a folder where `playwright` is installed (kept out of the app lockfile).
// smoke: launch, logo, menus, Game Center/energy/shop absence in 11 languages, keyboard + mouse play,
//        level clear, tools, save after relaunch, sample levels across the campaign.
// media: 1920x1080 full-screen store screenshots (en, zh-CN) and optional gameplay capture.
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync, readFileSync, rmSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const opts = Object.fromEntries(process.argv.slice(2).reduce((acc, a, i, all) => {
  if (a.startsWith('--')) acc.push([a.slice(2), all[i + 1] && !all[i + 1].startsWith('--') ? all[i + 1] : true]);
  return acc;
}, []));
const here = path.dirname(fileURLToPath(import.meta.url));
const game = process.env.GAME_DIR ? path.resolve(process.env.GAME_DIR) : path.resolve(here, '../game');
const OUT = path.resolve(opts.out ?? 'qa-out');
mkdirSync(OUT, { recursive: true });
const { _electron: electron } = createRequire(path.join(process.env.PW_DIR ?? '.', 'package.json'))('playwright');
const { SortingSession } = await import(pathToFileURL(path.join(game, 'src/session.js')));
const { balanceStage, CAMPAIGN_EDITION } = await import(pathToFileURL(path.join(game, 'src/campaign.js')));
const { applyAmericanArt } = await import(pathToFileURL(path.join(game, 'src/art.js')));

const SAVE_KEY = 'cozy-days-windows-playthrough-v1';
const LOCALES = ['zh-CN', 'zh-TW', 'en', 'ja', 'ko', 'de', 'fr', 'es', 'it', 'pt-BR', 'ar'];
// Words that must never be on screen in the Steam edition: Game Center / leaderboards, energy, shops, purchases.
const FORBIDDEN = /game ?center|leaderboard|ranking|rangliste|classement|clasificaci|classifica|ranking|ランキング|순위|排行|الترتيب|energ|体力|體力|エネルギー|에너지|طاقة|\bshop\b|商店|补给站|補給站|ショップ|상점|boutique|tienda|negozio|\bloja\b|المتجر|purchase|购买|購買|内购|內購|課金|구매|kauf|achat|compra|acquist/i;
const settle = ms => new Promise(r => setTimeout(r, ms));
const pickTimes = []; // wall-clock time of every Enter that picks an object (trailer montage)
const report = { exe: opts.exe, platform: process.platform, arch: process.arch, started: new Date().toISOString(), steps: [], consoleErrors: [] };
let app, page;

async function step(name, fn) {
  const t0 = Date.now();
  try {
    const detail = await fn();
    report.steps.push({ name, ok: true, ms: Date.now() - t0, ...(detail === undefined ? {} : { detail }) });
    console.log(`ok   ${name}`);
  } catch (error) {
    report.steps.push({ name, ok: false, ms: Date.now() - t0, error: String(error?.stack ?? error).slice(0, 800) });
    console.log(`FAIL ${name}: ${String(error).slice(0, 300)}`);
    await shot(`fail-${name}`).catch(() => {});
  }
}
const assert = (cond, msg) => { if (!cond) throw new Error(msg); };
const shot = name => page.screenshot({ path: path.join(OUT, `${name}.png`) });

async function launch(locale = 'en-US') {
  const args = process.platform === 'linux' ? ['--no-sandbox'] : [];
  if (opts.hidpi) args.push('--force-device-scale-factor=1.875');
  app = await electron.launch({ executablePath: opts.exe, args: [...args, `--lang=${locale}`], timeout: 90000 });
  page = await app.firstWindow({ timeout: 90000 });
  page.on('pageerror', e => report.consoleErrors.push(`pageerror: ${String(e).slice(0, 300)}`));
  page.on('console', m => { if (m.type() === 'error') report.consoleErrors.push(m.text().slice(0, 300)); });
  await page.waitForSelector('.play-button', { timeout: 90000 });
  await settle(1500);
}
async function close() { await app?.close().catch(() => {}); app = page = null; }

const mouseClick = async selector => {
  // The game rebuilds its buttons after every action; wait until it is idle and retry if a node is swapped mid-way.
  for (let attempt = 0; attempt < 6; attempt++) {
    await page.waitForFunction(() => !document.getElementById('app')?.hasAttribute('aria-busy'), null, { timeout: 15000 }).catch(() => {});
    await page.locator(selector).first().waitFor({ state: 'visible', timeout: 15000 });
    const box = await page.locator(selector).first().boundingBox();
    if (box) { await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2); return; }
    await settle(300);
  }
  throw new Error(`no box for ${selector}`);
};
const playLeft = () => page.evaluate(() => Number(document.querySelector('#play-left')?.textContent.match(/\d+/)?.[0] ?? NaN));
const boardState = () => page.evaluate(() => ({
  left: Number(document.querySelector('#play-left')?.textContent.match(/\d+/)?.[0] ?? NaN),
  trayItems: document.querySelectorAll('.tray .cell img').length,
  trayLocked: document.querySelectorAll('.tray .cell.locked').length,
  baysLocked: document.querySelectorAll('.bays .bay.locked').length,
  modal: document.querySelector('#modal')?.open ? document.querySelector('#modal-content').innerText.slice(0, 300) : null,
  toast: document.querySelector('#toast.show')?.innerText ?? null,
  result: !!document.querySelector('.result'),
  lost: !!document.querySelector('.lost-card')
}));
async function closeModal() {
  if (await page.evaluate(() => document.querySelector('#modal')?.open)) { await page.keyboard.press('Escape'); await settle(400); }
}

// Same stage the UI builds: data file -> campaign balance -> American art.
async function mirror(number) {
  const raw = JSON.parse(readFileSync(path.join(game, `data/stage-${String(number).padStart(3, '0')}.json`), 'utf8'));
  const p = applyAmericanArt(balanceStage(raw, number, CAMPAIGN_EDITION));
  return { p, r: new SortingSession(p.stage, p.forms, {}) };
}
// Greedy keyboard plan (Arrow keys + Enter): needed objects first, otherwise the one needed soonest.
async function playByKeyboard(number, { limit = 999, pace = 0, onPick } = {}) {
  const { p, r } = await mirror(number);
  await page.focus('#play-board');
  let focus = null, picks = 0;
  while (r.inspect().phase === 'live' && picks < limit) {
    const st = r.inspect();
    const ch = st.board.filter(id => !r.isObstructed(id));
    const need = new Set(st.bays.filter(b => b.available && b.group !== -1 && b.filled < b.required).map(b => b.group));
    const upcoming = p.stage.shipments.slice(st.cursor).map(x => x.group);
    let target = ch.find(id => need.has(r.tokenInfo(id).group));
    if (target === undefined) target = [...ch].sort((a, b) => { const ga = upcoming.indexOf(r.tokenInfo(a).group), gb = upcoming.indexOf(r.tokenInfo(b).group); return (ga < 0 ? 999 : ga) - (gb < 0 ? 999 : gb); })[0];
    let idx = ch.indexOf(focus);
    if (idx < 0) { await page.keyboard.press('ArrowRight'); idx = 0; }
    while (idx !== ch.indexOf(target)) { await page.keyboard.press('ArrowRight'); idx = (idx + 1) % ch.length; }
    const left = st.board.length;
    pickTimes.push(Date.now());
    await page.keyboard.press('Enter');
    focus = target; r.dispatch({ kind: 'collect', tokenId: target }); picks++;
    await page.waitForFunction(n => { const m = document.querySelector('#play-left')?.textContent.match(/\d+/); return !m || Number(m[0]) < n || document.querySelector('#modal')?.open || document.querySelector('.result'); }, left, { timeout: 6000 }).catch(() => {});
    if (pace) await settle(pace);
    if (onPick) await onPick(picks, r);
  }
  return { picks, mirrorPhase: r.inspect().phase, shipments: p.stage.shipments.length };
}
async function editSave(mutator) {
  const raw = await page.evaluate(k => localStorage.getItem(k), SAVE_KEY);
  assert(raw, 'no save in localStorage');
  const save = JSON.parse(raw);
  const findPlayer = o => { if (o && typeof o === 'object') { if ('frontier' in o && 'cursor' in o) return o; for (const v of Object.values(o)) { const f = findPlayer(v); if (f) return f; } } return null; };
  const player = findPlayer(save);
  assert(player, 'player record not found in save');
  mutator(player, save);
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, JSON.stringify(save)]);
  await page.reload();
  await page.waitForSelector('.play-button', { timeout: 60000 });
  await settle(1500);
}
// Put the save at exactly this level: earlier levels cleared with 3 stars, nothing beyond it.
const jumpTo = number => editSave(player => {
  player.frontier = number; player.cursor = number; player.attempt = null;
  for (const key of Object.keys(player.ratings)) if (Number(key) >= number) delete player.ratings[key];
  for (let n = 1; n < number; n++) player.ratings[n] = 3;
});
async function startFromHome() {
  await mouseClick('.play-button');
  await page.waitForSelector('#play-board canvas', { timeout: 60000 });
  await settle(2500);
}
async function collectScreenTexts() {
  const texts = {};
  texts.home = await page.evaluate(() => document.body.innerText);
  await mouseClick('#settings'); await settle(600);
  texts.settings = await page.evaluate(() => document.querySelector('#modal-content').innerText); await closeModal();
  await mouseClick('.map-shortcut'); await settle(800);
  texts.map = await page.evaluate(() => document.querySelector('#modal-content').innerText); await closeModal();
  const navs = await page.locator('#navigation button').count();
  for (let i = 1; i < navs; i++) { await page.locator('#navigation button').nth(i).click(); await settle(700); texts[`nav${i}`] = await page.evaluate(() => document.body.innerText); }
  await page.locator('#navigation button').first().click(); await settle(700);
  return { texts, navs };
}

// ---------------------------------------------------------------- smoke
if (opts['skip-smoke']) {
  await launch();
  // A fresh profile has no save until a level starts; create one so later steps can jump between levels.
  if (!(await page.evaluate(k => localStorage.getItem(k), SAVE_KEY))) {
    await page.evaluate(() => localStorage.setItem('sorting-language', 'en'));
    await startFromHome(); await settle(1500); await backHome();
  }
}
else {
await step('launch and home screen', async () => {
  await launch();
  const info = await app.evaluate(({ app, Menu, BrowserWindow }) => {
    const w = BrowserWindow.getAllWindows()[0];
    return { name: app.getName(), version: app.getVersion(), userData: app.getPath('userData'), menu: Menu.getApplicationMenu()?.items.map(i => i.label) ?? null, title: w.getTitle(), size: w.getContentSize(), devTools: w.webContents.isDevToolsOpened() };
  });
  const logo = await page.evaluate(() => { const l = document.querySelector('.game-logo'); const r = l?.getBoundingClientRect(); return l ? { text: l.innerText.replace(/\s+/g, ' '), visible: r.width > 0 && r.height > 0 } : null; });
  assert(logo?.visible, 'game logo not visible');
  assert(info.userData.endsWith('Cozy Days'), `unexpected save folder ${info.userData}`);
  if (process.platform !== 'darwin') assert(info.menu === null, `menu bar present: ${info.menu}`);
  else assert(!JSON.stringify(info.menu).match(/Developer|Reload/i), `mac menu exposes dev items: ${info.menu}`);
  await shot('smoke-home');
  return { ...info, logo };
});

await step('no Game Center, leaderboard, energy or shop in any language', async () => {
  const hits = [], navCounts = {};
  for (const locale of LOCALES) {
    await page.evaluate(l => localStorage.setItem('sorting-language', l), locale);
    await page.reload(); await page.waitForSelector('.play-button', { timeout: 60000 }); await settle(1200);
    const { texts, navs } = await collectScreenTexts();
    navCounts[locale] = navs;
    for (const [screen, text] of Object.entries(texts)) { const m = text.match(FORBIDDEN); if (m) hits.push(`${locale}/${screen}: "${m[0]}" in "${text.slice(Math.max(0, m.index - 30), m.index + 40).replace(/\s+/g, ' ')}"`); }
    writeFileSync(path.join(OUT, `texts-${locale}.json`), JSON.stringify(texts, null, 1));
    if (['en', 'ar'].includes(locale)) await shot(`smoke-home-${locale}`);
  }
  const hiddenUi = await page.evaluate(() => ['#shop', '#power', '#lab-link'].map(s => { const e = document.querySelector(s); return [s, !!e && e.getClientRects().length > 0 && getComputedStyle(e).display !== 'none']; }));
  assert(hiddenUi.every(([, visible]) => !visible), `visible: ${JSON.stringify(hiddenUi)}`);
  assert(Object.values(navCounts).every(n => n === 3), `nav counts ${JSON.stringify(navCounts)}`);
  assert(!hits.length, hits.join('\n'));
  await page.evaluate(() => localStorage.setItem('sorting-language', 'en'));
  await page.reload(); await page.waitForSelector('.play-button'); await settle(1200);
  return { languages: LOCALES.length, navCounts };
});

await step('level 1: mouse start, keyboard play to a clear', async () => {
  await startFromHome();
  const tools = await page.evaluate(() => [...document.querySelectorAll('[data-tool]')].map(b => [b.dataset.tool, b.querySelector('.tool-count')?.textContent ?? '', b.getAttribute('aria-disabled')]));
  await shot('smoke-level-001-start');
  const run = await playByKeyboard(1);
  await page.waitForSelector('.result', { timeout: 20000 });
  await settle(2500);
  const result = await page.evaluate(() => ({ text: document.querySelector('.result').innerText.replace(/\s+/g, ' ').slice(0, 200), stars: document.querySelectorAll('.result-stars .glyph:not(.unearned)').length }));
  await shot('smoke-level-001-result');
  assert(run.mirrorPhase === 'done', `mirror ended ${run.mirrorPhase}`);
  assert(result.stars >= 1, 'no stars on result');
  return { ...run, result, toolsAtLevel1: tools };
});

await step('level 2 by mouse: next button and clicking objects on the board', async () => {
  const next = page.locator('.result .row button.primary').first();
  const box = await next.boundingBox();
  await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
  await page.waitForSelector('#play-board canvas', { timeout: 60000 }); await settle(2500);
  const board = await page.locator('#play-board').boundingBox();
  const before = await boardState();
  let hit = null, probes = 0;
  // Probe a grid of points until a click picks something (object count drops or it lands in the tray) or reports "covered".
  outer: for (let gy = 0.25; gy <= 0.85; gy += 0.1) for (let gx = 0.2; gx <= 0.8; gx += 0.1) {
    probes++;
    await page.mouse.move(board.x + board.width * gx, board.y + board.height * gy);
    await page.mouse.click(board.x + board.width * gx, board.y + board.height * gy);
    await settle(500);
    const now = await boardState();
    if (now.left < before.left || now.trayItems > before.trayItems || now.toast) { hit = { gx: +gx.toFixed(2), gy: +gy.toFixed(2), before, now }; break outer; }
  }
  await shot('smoke-level-002-mouse');
  assert(hit, `no mouse click on the board changed the game after ${probes} probes`);
  return { probes, hit };
});

await step('pause menu by mouse and back to home (round stays saved)', async () => {
  await mouseClick('.game-head .round-button');
  await settle(500);
  const text = await page.evaluate(() => document.querySelector('#modal-content').innerText);
  assert(!FORBIDDEN.test(text), `pause menu text: ${text}`);
  await page.locator('#modal-content button').nth(1).click();
  await page.waitForSelector('.play-button', { timeout: 20000 }); await settle(1000);
  return { pause: text.replace(/\s+/g, ' ') };
});

await step('save survives quitting and relaunching', async () => {
  const before = await page.evaluate(k => ({ save: localStorage.getItem(k)?.length ?? 0, stars: document.querySelector('#stars')?.innerText, play: document.querySelector('.play-button')?.innerText.replace(/\s+/g, ' ') }), SAVE_KEY);
  await close();
  await launch();
  const after = await page.evaluate(k => ({ save: localStorage.getItem(k)?.length ?? 0, stars: document.querySelector('#stars')?.innerText, play: document.querySelector('.play-button')?.innerText.replace(/\s+/g, ' ') }), SAVE_KEY);
  assert(after.save > 0 && after.stars === before.stars && after.play === before.play, `before ${JSON.stringify(before)} after ${JSON.stringify(after)}`);
  await startFromHome();
  const resumed = await boardState();
  await shot('smoke-level-002-resumed');
  await mouseClick('.game-head .round-button'); await settle(400);
  await page.locator('#modal-content button').nth(1).click();
  await page.waitForSelector('.play-button'); await settle(800);
  return { before, after, resumed };
});

await step('tools are included, unlimited and work (level 8)', async () => {
  await jumpTo(8);
  await startFromHome();
  const badges = await page.evaluate(() => [...document.querySelectorAll('[data-tool]')].map(b => [b.dataset.tool, b.querySelector('.tool-count')?.textContent ?? '', b.getAttribute('aria-disabled')]));
  const log = { badges };
  const use = async (tool, confirm = false) => {
    const before = await boardState();
    await mouseClick(`[data-tool="${tool}"]`); await settle(700);
    let modal = (await boardState()).modal;
    if (confirm && modal) { await page.locator('#modal-content button.primary').first().click(); await settle(900); }
    const after = await boardState();
    log[tool] = { before, modal, after };
    assert(!FORBIDDEN.test(`${modal ?? ''} ${after.modal ?? ''} ${after.toast ?? ''}`), `${tool} showed: ${modal ?? after.modal ?? after.toast}`);
    await closeModal();
    return { before, after };
  };
  await use('scan'); await shot('smoke-level-008-scan');
  const sweep = await use('sweep', true);
  assert(sweep.after.left < sweep.before.left, 'Fill did not complete a request');
  // Put one unneeded object in the tray, then Return should take it back out.
  const { r } = await mirror(8);
  await page.focus('#play-board'); await page.keyboard.press('ArrowRight'); await page.keyboard.press('Enter'); await settle(800);
  const ret = await use('return');
  const rub = await use('rub');
  if (await page.evaluate(() => !!document.querySelector('[data-tool="rub"].selected'))) { await page.focus('#play-board'); await page.keyboard.press('ArrowRight'); await page.keyboard.press('Enter'); await settle(900); }
  log.rubAfterPick = await boardState();
  if ((await boardState()).baysLocked > 0) {
    await mouseClick('.bays .bay.locked'); await settle(600);
    if (await page.evaluate(() => document.querySelector('#modal')?.open)) { await page.locator('#modal-content button.primary').first().click(); await settle(900); }
    log.addRequest = await boardState();
  }
  await shot('smoke-level-008-tools');
  assert(badges.every(([, count, disabled]) => count === '∞' && disabled !== 'true'), `tool badges ${JSON.stringify(badges)}`);
  void r; void ret; void rub;
  await mouseClick('.game-head .round-button'); await settle(400);
  await page.locator('#modal-content button').nth(1).click();
  await page.waitForSelector('.play-button'); await settle(800);
  return log;
});

for (const n of [30, 90, 160]) {
  await step(`level ${n} loads and plays 12 objects`, async () => {
    await jumpTo(n);
    await startFromHome();
    const run = await playByKeyboard(n, { limit: 12 });
    const state = await boardState();
    await shot(`smoke-level-${String(n).padStart(3, '0')}`);
    assert(Number.isFinite(state.left) && !state.lost, `state ${JSON.stringify(state)}`);
    await mouseClick('.game-head .round-button'); await settle(400);
    await page.locator('#modal-content button').nth(1).click();
    await page.waitForSelector('.play-button'); await settle(800);
    return { ...run, state };
  });
}

}

// ---------------------------------------------------------------- media (store screenshots, gameplay capture)
async function fullscreen() {
  if (opts.hidpi) {
    await app.evaluate(({ BrowserWindow }) => { const w = BrowserWindow.getAllWindows()[0]; w.setFullScreen(false); w.setContentSize(1024, 576); w.center(); });
    await settle(1500);
    return page.evaluate(() => [innerWidth, innerHeight, devicePixelRatio]);
  }
  await app.evaluate(({ BrowserWindow }) => BrowserWindow.getAllWindows()[0].setFullScreen(true));
  await settle(2500);
  // Bare Xvfb has no window manager, so full screen may not resize the window; fill the display directly.
  await app.evaluate(({ BrowserWindow, screen }) => { const w = BrowserWindow.getAllWindows()[0], d = screen.getPrimaryDisplay().bounds; const [cw, ch] = w.getContentSize(); if (cw < d.width || ch < d.height) w.setBounds(d); });
  await settle(1500);
  return page.evaluate(() => [innerWidth, innerHeight, devicePixelRatio]);
}
// Finish the current level with the included Fill helper (the desktop edition has no limit on helpers).
async function finishWithFill(max = 60) {
  for (let i = 0; i < max; i++) {
    const st = await boardState();
    if (st.result) return true;
    if (st.lost) { await page.locator('.lost-card button').first().click(); await settle(700); continue; }
    if (st.modal) { const primary = page.locator('#modal-content button.primary'); if (await primary.count()) { await primary.first().click(); await settle(700); continue; } await closeModal(); }
    await mouseClick('[data-tool="sweep"]'); await settle(650);
  }
  return (await boardState()).result;
}
async function backHome() {
  if (await page.locator('.play-button').count()) return;
  if (await page.locator('.game-head .round-button').count()) { await mouseClick('.game-head .round-button'); await settle(400); await page.locator('#modal-content button').nth(1).click(); }
  else await page.locator('#navigation button').first().click();
  await page.waitForSelector('.play-button', { timeout: 30000 }); await settle(800);
}
const totalOf = async n => (await mirror(n)).p.stage.shipments.reduce((s, x) => s + x.quantity, 0);
if (opts.media) {
  const plans = { en: { levels: [6, 15, 24, 48, 75, 110, 140], starts: [6, 24, 75], finish: [6, 24], extras: true }, 'zh-CN': { levels: [24, 75], starts: [], finish: [6], extras: false } };
  for (const [locale, plan] of Object.entries(plans)) {
    const dir = path.join(OUT, `store-${locale}${opts.hidpi ? '-hidpi' : ''}`); mkdirSync(dir, { recursive: true });
    const save = name => page.screenshot({ path: path.join(dir, `${name}.png`) });
    await step(`store screenshots ${locale}`, async () => {
      await page.evaluate(l => localStorage.setItem('sorting-language', l), locale);
      await jumpTo(24);
      const viewport = await fullscreen();
      assert(Math.round(viewport[0] * viewport[2]) >= 1920 && Math.abs(viewport[0] / viewport[1] - 16 / 9) < 0.01, `viewport ${viewport}`);
      await save('01-home');
      if (plan.extras) { await mouseClick('.map-shortcut'); await settle(1200); await save('02-map'); await closeModal(); }
      for (const n of [...new Set([...plan.levels, ...plan.finish])].sort((a, b) => a - b)) {
        const tag = String(n).padStart(3, '0');
        await jumpTo(n); await startFromHome();
        if (plan.starts.includes(n)) await save(`10-level-${tag}-start`);
        if (plan.levels.includes(n)) {
          await playByKeyboard(n, { limit: Math.round((await totalOf(n)) * 0.25) });
          await settle(900); await save(`11-level-${tag}-mid`);
          if (n === 15 && plan.extras) { await mouseClick('[data-tool="scan"]'); await settle(1100); await save('12-level-015-hint'); }
        }
        if (plan.finish.includes(n)) {
          assert(await finishWithFill(), `level ${n} did not finish`);
          await settle(500); await save(`13-level-${tag}-clear`);
          await settle(2300); await save(`14-level-${tag}-result`);
        }
        await backHome();
      }
      if (plan.extras) {
        await page.locator('#navigation button').nth(1).click(); await settle(1200); await save('30-album');
        await page.locator('#navigation button').nth(2).click(); await settle(1200); await save('31-achievements');
        await page.locator('#navigation button').first().click(); await settle(800);
      }
      return { viewport };
    });
  }
}

if (opts.video) {
  await step('gameplay capture (CDP screencast, en)', async () => {
    await page.evaluate(() => localStorage.setItem('sorting-language', 'en'));
    await jumpTo(12);
    await fullscreen();
    const dir = path.join(OUT, 'video-frames'); rmSync(dir, { recursive: true, force: true }); mkdirSync(dir, { recursive: true });
    const cdp = await page.context().newCDPSession(page);
    const frames = [];
    cdp.on('Page.screencastFrame', async ({ data, metadata, sessionId }) => {
      const file = `f${String(frames.length).padStart(5, '0')}.jpg`;
      writeFileSync(path.join(dir, file), Buffer.from(data, 'base64'));
      frames.push([file, metadata.timestamp]);
      cdp.send('Page.screencastFrameAck', { sessionId }).catch(() => {});
    });
    await cdp.send('Page.startScreencast', { format: 'jpeg', quality: 92, maxWidth: 1920, maxHeight: 1080, everyNthFrame: 1 });
    const marks = { start: Date.now() };
    await settle(2500);
    await startFromHome(); marks.level12 = Date.now();
    await playByKeyboard(12, { limit: 22, pace: 180 });
    await mouseClick('[data-tool="scan"]'); await settle(1500);
    await playByKeyboard(12, { limit: 6, pace: 180 }).catch(() => {});
    await finishWithFill();
    await settle(4500); marks.result = Date.now();
    await jumpTo(33); await startFromHome(); marks.level33 = Date.now();
    await playByKeyboard(33, { limit: 24, pace: 180 });
    await settle(1500); marks.end = Date.now();
    await cdp.send('Page.stopScreencast');
    await settle(500);
    writeFileSync(path.join(dir, 'frames.json'), JSON.stringify({ frames, marks, picks: pickTimes.filter(t => t >= marks.start) }));
    const span = frames.length > 1 ? frames.at(-1)[1] - frames[0][1] : 0;
    return { frames: frames.length, seconds: +span.toFixed(1), fps: +(frames.length / Math.max(span, 1)).toFixed(1), marks };
  });
}

await close();
report.finished = new Date().toISOString();
report.passed = report.steps.filter(s => s.ok).length;
report.failed = report.steps.filter(s => !s.ok).length;
writeFileSync(path.join(OUT, 'report.json'), JSON.stringify(report, null, 1));
console.log(`\n${report.passed} passed, ${report.failed} failed, ${report.consoleErrors.length} console errors`);
process.exit(report.failed ? 1 : 0);
