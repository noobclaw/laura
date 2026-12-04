// Smoke run of a built mini-game package with the fake host: boot, home, first round played to the end by tapping
// uncovered items, result, then every other screen and dialog. Screenshots go to the folder given as the second
// argument.   node minigame/test/smoke.mjs dist/minigame-douyin qa/evidence/minigame
import { mkdirSync } from 'node:fs';
import path from 'node:path';
import { launch } from './harness.mjs';

const dir = process.argv[2] ?? 'dist/minigame-douyin';
const out = process.argv[3] ?? '/tmp/minigame-shots';
mkdirSync(out, { recursive: true });
const shot = name => app.shot(path.join(out, `${name}.png`));
const kind = dir.includes('wechat') ? 'wx' : 'tt';
const app = await launch({ dir, kind });
const step = async (label, fn) => { process.stdout.write(`- ${label} … `); await fn(); console.log('ok'); };

await step('boot to home', async () => {
  await app.until(() => app.cozy()?.view === 'home', 20000, 'home');
  await app.wait(300);
  await shot('01-home');
});

await step('open level 1', async () => {
  await app.tapRegion('play');
  await app.until(() => app.cozy().view === 'game' && app.cozy().board, 15000, 'round');
  await app.wait(700);
  await shot('02-round');
});

await step('play level 1 by tapping uncovered items', async () => {
  const game = app.cozy().game;
  for (let i = 0; i < 80 && game.round && game.round.inspect().phase === 'live'; i++) {
    const state = game.round.inspect();
    const wanted = new Set(state.bays.filter(b => b.available && b.group !== -1 && b.filled < b.required).map(b => b.group));
    const free = state.board.filter(id => !game.round.isObstructed(id));
    const id = [...free].reverse().find(id => wanted.has(game.round.tokenInfo(id).group)) ?? free[free.length - 1];
    const p = app.cozy().board.project(id);
    await app.tap(p.x, p.y);
    await app.until(() => !app.cozy().busy, 5000, 'move');
    if (i === 2) await shot('03-round-moving');
  }
  await app.until(() => app.cozy().view === 'result', 8000, 'result');
  await app.wait(1200);
  await shot('04-result');
});

await step('result → home, map dialog', async () => {
  await app.tapRegion('result-2');
  await app.until(() => app.cozy().view === 'home', 5000, 'home');
  await app.tapRegion('map');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'map');
  await shot('05-map');
  await app.tapRegion('dialog-close');
});

await step('daily check-in', async () => {
  await app.wait(900); // the daily dialog may open by itself after level 1
  console.log(app.cozy().dialogs.map(d => d.title));
  while (app.cozy().dialogs.length && app.cozy().dialogs.at(-1).kind !== 'daily') { await app.tapRegion('dialog-close'); await app.wait(100); }
  if (!app.cozy().dialogs.length) await app.tapRegion('daily');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'daily');
  await shot('06-daily');
  await app.tapRegion('daily-claim');
  await app.until(() => app.cozy().dialogs.length === 0, 3000, 'claimed');
  await shot('07-home-after-daily');
});

await step('settings', async () => {
  await app.tapRegion('settings');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'settings');
  await shot('08-settings');
  await app.tapRegion('dialog-close');
});

if (kind === 'tt') await step('sidebar reward dialog', async () => {
  await app.tapRegion('sidebar');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'sidebar');
  await shot('09-sidebar');
  await app.tapRegion('dialog-close');
});

for (const name of ['album', 'merits', 'events']) {
  await step(`${name} screen`, async () => {
    await app.tapRegion(`nav-${name}`);
    await app.until(() => app.cozy().view === name, 3000, name);
    await app.wait(400);
    await shot(`10-${name}`);
  });
}

await step('level 2, pause, tool video', async () => {
  await app.tapRegion('nav-home');
  await app.until(() => app.cozy().view === 'home', 3000, 'home');
  await app.tapRegion('play');
  await app.until(() => app.cozy().view === 'game' && app.cozy().board, 15000, 'round 2');
  await app.tapRegion('pause');
  await app.until(() => app.cozy().dialogs.length === 1, 3000, 'pause');
  await shot('11-pause');
  await app.tapRegion('dialog-close');
});

console.log(app.errors.length ? `\nconsole errors:\n${app.errors.join('\n')}` : '\nno console errors');
process.exit(app.errors.length ? 1 : 0);
