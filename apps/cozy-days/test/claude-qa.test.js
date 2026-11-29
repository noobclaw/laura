// Regression tests added during Claude QA (apps/cozy-days/qa/AUDIT.md).
import test from 'node:test';
import assert from 'node:assert/strict';
import { PlayerJournal } from '../src/progress.js';

const clockAt = start => {
  let now = start;
  const clock = () => now;
  clock.add = ms => { now += ms; };
  return clock;
};

test('AUD-01: clock moved backwards keeps the next refill within one interval', async () => {
  const clock = clockAt(Date.UTC(2026, 0, 2));
  const journal = new PlayerJournal({ clock });
  for (let i = 0; i < 3; i++) await journal.openRound(1, `r${i}`, 'bonus1');
  clock.add(-24 * 3600 * 1000);
  const status = journal.powerStatus();
  assert.equal(status.amount, 2);
  assert.ok(status.refillIn > 0 && status.refillIn <= 1800, `refillIn ${status.refillIn}`);
  clock.add(1800 * 1000);
  assert.equal(journal.powerStatus().amount, 3);
});

test('AUD-01: clock moved backwards after a forward jump does not lock energy', async () => {
  const clock = clockAt(Date.UTC(2026, 0, 1));
  const journal = new PlayerJournal({ clock });
  for (let i = 0; i < 5; i++) await journal.openRound(1, `c${i}`, 'bonus1');
  clock.add(10 * 3600 * 1000);
  await journal.openRound(1, 'd', 'bonus1');
  clock.add(-10 * 3600 * 1000);
  const status = journal.powerStatus();
  assert.equal(status.amount, 4);
  assert.ok(status.refillIn <= 1800, `refillIn ${status.refillIn}`);
});

test('AUD-05: every win returns the entry energy, as the settings text promises', async () => {
  const journal = new PlayerJournal({ clock: clockAt(0) });
  const rating = { fast: 60, medium: 100 };
  await journal.openRound(1, 'first', 'bonus1');
  await journal.completeRound(1, 30, 18, rating);
  assert.equal(journal.powerStatus().amount, 5);
  await journal.openRound(1, 'replay', 'bonus1');
  assert.equal(journal.powerStatus().amount, 4);
  const replay = await journal.completeRound(1, 30, 18, rating);
  assert.equal(replay.energy, 1);
  assert.equal(journal.powerStatus().amount, 5);
});

test('AUD-05: a loss still costs the entry energy', async () => {
  const journal = new PlayerJournal({ clock: clockAt(0) });
  await journal.openRound(1, 'lose', 'bonus1');
  await journal.checkpointRound('lose', { model: { phase: 'lost' } });
  await journal.closeLostRound('lose');
  assert.equal(journal.powerStatus().amount, 4);
});

test('AUD-05: a replay can never earn energy, even under a two-point bonus policy', async () => {
  const journal = new PlayerJournal({ clock: clockAt(0) });
  const rating = { fast: 60, medium: 100 };
  await journal.openRound(1, 'first', 'bonus2');
  const first = await journal.completeRound(1, 30, 18, rating);
  assert.equal(first.energy, 2);
  const afterFirst = journal.powerStatus().amount;
  await journal.openRound(1, 'replay', 'bonus2');
  await journal.completeRound(1, 30, 18, rating);
  assert.equal(journal.powerStatus().amount, afterFirst);
});

test('AUD-05: the classic entry policy is unchanged (no refund on a replay)', async () => {
  const journal = new PlayerJournal({ clock: clockAt(0) });
  const rating = { fast: 60, medium: 100 };
  await journal.openRound(1, 'a', 'entry');
  await journal.completeRound(1, 30, 18, rating);
  await journal.openRound(1, 'b', 'entry');
  await journal.completeRound(1, 30, 18, rating);
  assert.equal(journal.powerStatus().amount, 3);
});

// C-11 (2026-11-28): first edition ships without ads.
test('C-11 an empty tool points to the shop, never to an ad', async () => {
  const { toolDecision } = await import('../src/progress.js');
  assert.equal(toolDecision({ stage: 9, available: true, credits: 0, used: true }), 'shop');
  assert.equal(toolDecision({ stage: 9, available: true, credits: 0, used: false }), 'intro');
  assert.equal(toolDecision({ stage: 9, available: true, credits: 2, used: true }), 'credit');
});
test('C-11 shop has no remove-ads product', async () => {
  const { SHOP_PRODUCTS } = await import('../src/shop.js');
  assert.deepEqual(SHOP_PRODUCTS.map(p => p.id), ['cozy.toolbox.welcome', 'cozy.toolbox.helpers', 'cozy.space.bundle', 'cozy.energy.refill']);
  assert.ok(!SHOP_PRODUCTS.some(p => /ads?\b|noads/i.test(p.id)));
});

// C-12 (2026-11-28, Codex review of C-02): reading energy must not edit the player record.
test('C-12 a backwards clock is repaired by a queued write, not by the read', async () => {
  const clock = clockAt(Date.UTC(2026, 0, 2));
  const saved = [];
  const journal = new PlayerJournal({ clock, persist: async r => { saved.push(r); } });
  for (let i = 0; i < 3; i++) await journal.openRound(1, `r${i}`, 'bonus1');
  const anchorBefore = journal.inspect().powerAt;
  const writes = saved.length;
  clock.add(-24 * 3600 * 1000);
  const status = journal.powerStatus();
  assert.ok(status.refillIn > 0 && status.refillIn <= 1800);
  assert.equal(journal.inspect().powerAt, anchorBefore, 'read left the record alone');
  await journal.whenSettled();
  assert.equal(saved.length, writes + 1, 'one repair write');
  assert.equal(journal.inspect().powerAt, clock());
  const reloaded = new PlayerJournal({ clock, record: saved.at(-1) });
  assert.ok(reloaded.powerStatus().refillIn <= 1800, 'reload keeps the repair');
});
test('C-12 a failed repair write keeps energy moving and the record unchanged', async () => {
  const clock = clockAt(Date.UTC(2026, 0, 2));
  let fail = false;
  const journal = new PlayerJournal({ clock, persist: async () => { if (fail) throw new Error('disk full'); } });
  for (let i = 0; i < 3; i++) await journal.openRound(1, `f${i}`, 'bonus1');
  const anchorBefore = journal.inspect().powerAt;
  fail = true;
  clock.add(-24 * 3600 * 1000);
  assert.equal(journal.powerStatus().amount, 2);
  await journal.whenSettled();
  assert.equal(journal.inspect().powerAt, anchorBefore, 'failed write did not change the record');
  clock.add(1800 * 1000);
  assert.equal(journal.powerStatus().amount, 3, 'refill still arrives after one interval');
});

// C-18 (2026-11-29 playtest): a stray tap must not send an unrequested item to the tray.
test('C-18 careful taps snap to requested items only; unrequested items need a near-direct hit', async () => {
  const { SortingSession } = await import('../src/session.js');
  const square = [[-10, -10], [10, -10], [10, 10], [-10, 10]];
  const forms = { tile: { extent: [20, 20], outline: square } };
  const at = x => ({ form: 'tile', at: [x, 0], stretch: [1, 1], heading: 0 });
  // group 1 is requested first (open bay); group 9 is requested by nobody yet (third request, bay closed).
  const stage = { specimens: [{ ...at(0), group: 1 }, { ...at(100), group: 9 }, { ...at(200), group: 2 }], shipments: [{ group: 1, quantity: 1 }, { group: 2, quantity: 1 }, { group: 9, quantity: 1 }] };
  const round = new SortingSession(stage, forms, {});
  assert.equal(round.locate([28, 0], 22, 'careful'), 0, 'requested item 18 px away is picked');
  assert.equal(round.locate([128, 0], 22, 'careful'), null, 'unrequested item 18 px away is not picked');
  assert.equal(round.locate([128, 0], 22, 'visible'), 1, 'old behaviour picked it');
  assert.equal(round.locate([115, 0], 22, 'careful'), 1, 'unrequested item 5 px away is still picked');
  assert.equal(round.locate([100, 0], 22, 'careful'), 1, 'direct hit always works');
  const before = round.inspect().tray.filter(c => c.tokenId !== null).length;
  round.dispatch({ kind: 'pointer', point: [128, 0], radius: 22, preference: 'careful' });
  assert.equal(round.inspect().tray.filter(c => c.tokenId !== null).length, before, 'stray tap costs no tray slot');
});
test('C-18 new strings exist in every language', async () => {
  const { translator } = await import('../examples/strings.js');
  const { languageOptions } = await import('../examples/locales/index.js');
  for (const [id] of languageOptions) for (const key of ['priceLoading', 'shopStore', 'purchaseDone', 'purchaseFailed', 'purchasePending', 'shareText', 'rateApp', 'localDevice', 'closeMenu', 'useNow', 'sweepConfirm', 'trayIntro', 'trayLast', 'rescueReturn', 'rescueTray']) {
    const text = translator(id)(key, { n: 2 });
    assert.ok(text && text !== key, `${id}.${key}`);
    if (!['zh-CN', 'zh-TW', 'en'].includes(id)) assert.notEqual(text, translator('en')(key, { n: 2 }), `${id}.${key} is translated`);
  }
});
