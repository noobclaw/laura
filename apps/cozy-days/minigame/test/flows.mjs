// Flow checks of a built mini-game package with the fake host (see harness.mjs). Each check starts a fresh launch.
//   node minigame/test/flows.mjs dist/minigame-douyin
import assert from 'node:assert/strict';
import { launch } from './harness.mjs';

const dir = process.argv[2] ?? 'dist/minigame-douyin';
const kind = dir.includes('wechat') ? 'wx' : 'tt';
let failures = 0;
async function check(name, fn) {
  process.stdout.write(`- ${name} … `);
  try { await fn(); console.log('ok'); } catch (error) { failures++; console.log(`FAILED\n  ${error.stack?.split('\n').slice(0, 3).join('\n  ')}`); }
}
const home = async app => app.until(() => app.cozy()?.view === 'home', 20000, 'home');

// Taps uncovered items (wanted ones first) until the round ends; returns the end phase.
async function autoplay(app, { wrongOnly = false } = {}) {
  const game = app.cozy().game;
  await app.until(() => app.cozy().board, 15000, 'board');
  for (let i = 0; i < 400; i++) {
    const round = game.round;
    if (!round || round.inspect().phase !== 'live') break;
    const state = round.inspect();
    const wanted = new Set(state.bays.filter(b => b.available && b.group !== -1 && b.filled < b.required).map(b => b.group));
    const free = state.board.filter(id => !round.isObstructed(id));
    const pool = wrongOnly ? free.filter(id => !wanted.has(round.tokenInfo(id).group)) : free;
    const id = wrongOnly ? pool[pool.length - 1] : [...pool].reverse().find(id => wanted.has(round.tokenInfo(id).group)) ?? pool[pool.length - 1];
    if (id === undefined) break;
    const p = app.cozy().board.project(id);
    await app.tap(p.x, p.y);
    await app.until(() => !app.cozy().busy, 5000, 'move');
  }
  await app.wait(300);
  return game.round?.inspect().phase ?? 'done';
}
async function openLevel(app) {
  await app.tapRegion('play');
  await app.until(() => app.cozy().view === 'game' && app.cozy().board, 15000, 'round');
}
async function clearLevel(app) {
  await openLevel(app);
  await autoplay(app);
  await app.until(() => app.cozy().view === 'result', 8000, 'result');
  await app.tapRegion('result-2');
  await home(app);
  while (app.cozy().dialogs.length) { await app.tapRegion('dialog-close'); await app.wait(50); }
}

await check('progress survives a relaunch (host storage)', async () => {
  const storage = new Map();
  let app = await launch({ dir, kind, storage });
  await home(app);
  await clearLevel(app);
  assert.equal(app.cozy().game.inspect().player.frontier, 2);
  app.hide(); // onHide saves
  await app.wait(300);
  app = await launch({ dir, kind, storage });
  await home(app);
  assert.equal(app.cozy().game.inspect().player.frontier, 2);
  assert.ok(app.errors.length === 0, app.errors.join('\n'));
});

await check('runs without Intl (fixed-offset calendar)', async () => {
  const app = await launch({ dir, kind, noIntl: true });
  await home(app);
  await clearLevel(app);
  assert.equal(app.cozy().game.inspect().player.frontier, 2);
  assert.equal(typeof app.cozy().game.inspect().zone, 'number');
  assert.ok(app.errors.length === 0, app.errors.join('\n'));
});

await check('out of energy → video → +1 energy → round opens', async () => {
  const app = await launch({ dir, kind });
  await home(app);
  const game = app.cozy().game;
  // Spend the energy with restarts of level 1 (each costs 1).
  await openLevel(app);
  while (game.powerStatus().amount > 0) await game.start(1, { restart: true });
  await app.tapRegion('pause');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'pause');
  await app.tapRegion('dlg-1-2'); // retry
  await app.until(() => app.cozy().dialogs.at(-1)?.title?.includes('重新开始'), 3000, 'restart dialog');
  await app.tapRegion('dlg-1-0');
  await app.until(() => app.cozy().dialogs.at(-1)?.title?.includes('体力'), 5000, 'energy dialog');
  const shows = app.adShows;
  await app.tapRegion('dlg-1-0'); // watch video
  await app.until(() => app.adShows === shows + 1, 3000, 'video shown');
  await app.until(() => !app.cozy().busy && app.cozy().view === 'game' && app.cozy().dialogs.length === 0, 8000, 'round reopened');
  assert.equal(game.adStatus('energy').left, 4);
});

await check('video closed early gives nothing', async () => {
  const app = await launch({ dir, kind, ads: 'closed' });
  await home(app);
  const game = app.cozy().game;
  await openLevel(app);
  while (game.powerStatus().amount > 0) await game.start(1, { restart: true });
  const before = game.adStatus('energy').left;
  await game.save();
  await app.tapRegion('pause');
  await app.tapRegion('dlg-1-2');
  await app.until(() => app.cozy().dialogs.at(-1)?.title?.includes('重新开始'), 3000, 'restart dialog');
  await app.tapRegion('dlg-1-0');
  await app.until(() => app.cozy().dialogs.at(-1)?.title?.includes('体力'), 5000, 'energy dialog');
  await app.tapRegion('dlg-1-0');
  await app.until(() => !app.cozy().busy && app.adShows === 1, 5000, 'video');
  await app.wait(200);
  assert.equal(game.adStatus('energy').left, before);
  assert.equal(game.powerStatus().amount, 0);
});

await check('filling the tray loses the round; lost card shows retry and home', async () => {
  const app = await launch({ dir, kind });
  await home(app);
  await openLevel(app);
  // Taps use the 'careful' preference, which will not fill the last tray cell; collect moves can.
  const game = app.cozy().game;
  for (let i = 0; i < 20 && game.round.inspect().phase === 'live'; i++) {
    const round = game.round, state = round.inspect();
    const wanted = new Set(state.bays.filter(b => b.available && b.group !== -1 && b.filled < b.required).map(b => b.group));
    const id = state.board.filter(id => !round.isObstructed(id) && !wanted.has(round.tokenInfo(id).group)).pop();
    await game.move({ kind: 'collect', tokenId: id });
  }
  assert.equal(game.round.inspect().phase, 'lost');
  await app.until(() => app.region('lost-0'), 3000, 'lost card');
  await app.shot('/tmp/minigame-lost.png');
  await app.tapRegion('lost-1'); // back home (level 1 has no rescue tools: retry, back)
  await home(app);
});

await check('sidebar launch: claim once a day', async () => {
  const app = await launch({ dir, kind, launchScene: '021036' });
  await home(app);
  if (kind !== 'tt') return; // sidebar is Douyin only
  await app.until(() => app.cozy().dialogs.at(-1)?.title === '侧边栏奖励', 5000, 'sidebar dialog');
  const game = app.cozy().game;
  const scan = game.wallet('scan'), power = game.powerStatus().amount;
  await app.tapRegion('dlg-1-0');
  await app.until(() => game.wallet('scan') === scan + 1, 3000, 'reward');
  assert.equal(game.powerStatus().amount, power + 1);
  assert.equal(game.adStatus('sidebar').left, 0);
  await app.tapRegion('sidebar');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'dialog');
  assert.equal(app.region('dlg-1-0'), null, 'no claim button after claiming');
});

await check('sidebar button opens the Douyin sidebar', async () => {
  if (kind !== 'tt') return;
  const app = await launch({ dir, kind });
  await home(app);
  await app.tapRegion('sidebar');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'dialog');
  await app.tapRegion('dlg-1-0');
  await app.until(() => app.sidebarOpened === 1, 3000, 'navigateToScene');
});

await check('empty tool → watch a video → tool granted and used (extra tray cell)', async () => {
  const app = await launch({ dir, kind });
  await home(app);
  const game = app.cozy().game;
  await openLevel(app);
  assert.equal(game.wallet('tray'), 0);
  const open = () => game.round.inspect().tray.filter(cell => cell.available).length;
  const before = open(), left = game.adStatus('tool').left;
  const locked = game.round.inspect().tray.findIndex(cell => !cell.available);
  await app.tapRegion(`tray-${locked}`);
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'video dialog');
  await app.shot('/tmp/minigame-tool-video.png');
  await app.tapRegion('dlg-1-0');
  await app.until(() => open() === before + 1 && !app.cozy().busy, 8000, 'cell opened');
  assert.equal(game.adStatus('tool').left, left - 1);
  assert.equal(game.wallet('tray'), 0, 'the granted cell was used by the tap that asked for it');
});

await check('small screen (360×640) and no capsule', async () => {
  const app = await launch({ dir, kind, width: 360, height: 640, capsule: false });
  await home(app);
  await app.shot('/tmp/minigame-small-home.png');
  await openLevel(app);
  await app.wait(500);
  await app.shot('/tmp/minigame-small-round.png');
  assert.ok(app.errors.length === 0, app.errors.join('\n'));
});

console.log(failures ? `\n${failures} check(s) failed` : '\nall checks passed');
process.exit(failures ? 1 : 0);
