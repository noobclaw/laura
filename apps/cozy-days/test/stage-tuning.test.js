// neighborhood-5 difficulty tuning (Claude QA, 2026-11-28).
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { balanceStage, CAMPAIGN_EDITION, isNeighborhood } from '../src/campaign.js';
import { tunedStages, tuneStage } from '../src/stage-tuning.js';
const N5 = 'neighborhood-5';
import { applyAmericanArt } from '../src/art.js';
import { SortingSession } from '../src/session.js';
import { Playthrough } from '../src/playthrough.js';
const raw = async n => JSON.parse(await readFile(new URL(`../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url)));
const loadStage = async (n, { edition } = {}) => applyAmericanArt(isNeighborhood(edition) ? balanceStage(await raw(n), n, edition) : await raw(n));

test('neighborhood-5 tunes stages 21-160 only (1-20 keep the tutorial layout)', () => {
  assert.deepEqual(tunedStages(N5), Array.from({ length: 140 }, (_, i) => i + 21));
});
test('tuning changes only the stacking order: placements, requests and ratings stay as balanced', async () => {
  for (let n = 1; n <= 160; n++) {
    const p = await raw(n), base = balanceStage(p, n, 'neighborhood-3'), tuned = balanceStage(p, n, N5);
    if (n <= 20) { assert.deepEqual(tuned.stage, base.stage, `stage ${n}`); continue; }
    assert.deepEqual(tuned.stage.shipments, base.stage.shipments, `stage ${n} requests`);
    assert.deepEqual(tuned.stage.rating, base.stage.rating, `stage ${n} rating`);
    assert.deepEqual(tuned.stage.specimens.map(JSON.stringify).sort(), base.stage.specimens.map(JSON.stringify).sort(), `stage ${n} items`);
  }
});
test('a tuning order that does not fit the stage is refused', async () => {
  const p = balanceStage(await raw(12), 12, N5, { tuning: null });
  assert.throws(() => tuneStage(p, 12, { order: [0, 1, 2] }), RangeError);
  const order = p.stage.specimens.map((_, i) => i); order[1] = 0;
  assert.throws(() => tuneStage(p, 12, { order }), RangeError);
});
test('sample tuned stages clear with their stored solution on the real kernel', async () => {
  for (const n of [21, 60, 100, 160]) {
    const saved = JSON.parse(await readFile(new URL(`../qa/evidence/tuning/stage-${String(n).padStart(3, '0')}.json`, import.meta.url)));
    const p = await loadStage(n, { edition: N5 });
    const round = new SortingSession(p.stage, p.forms, {});
    for (const id of saved.solution) round.dispatch({ kind: 'collect', tokenId: id });
    assert.equal(round.inspect().phase, 'done', `stage ${n}`);
  }
});
test('neighborhood-4 round resumes unchanged after the tuning upgrade; restart selects the next edition', async () => {
  const seed = await new Playthrough({ loadStage, contentEdition: 'neighborhood-4' }).initialize(), record = seed.inspect();
  record.player.frontier = 160;
  const old = await new Playthrough({ record, loadStage, contentEdition: 'neighborhood-4' }).initialize();
  await old.start(21);
  const id = [...old.round.inspect().board].reverse().find(t => !old.round.isObstructed(t));
  await old.move({ kind: 'collect', tokenId: id });
  const checkpoint = old.inspect(), model = old.round.save(), payload = old.payload.stage;
  const fresh = await new Playthrough({ record: checkpoint, loadStage, contentEdition: N5 }).initialize();
  assert.equal(fresh.inspect().roundEdition, 'neighborhood-4');
  assert.deepEqual(fresh.payload.stage, payload);
  assert.deepEqual(fresh.round.save(), model);
  const energy = fresh.powerStatus().amount;
  assert.equal(await fresh.start(21), 'resumed');
  assert.equal(fresh.powerStatus().amount, energy);
  await fresh.start(21, { restart: true });
  assert.equal(fresh.inspect().roundEdition, N5);
  assert.notDeepEqual(fresh.payload.stage, payload);
});

// neighborhood-6 (2026-11-29): fewer items after stage 20, tuned stacking order.
test('neighborhood-6 is the campaign edition; stages 21-160 carry 124-160 items, 1-20 are unchanged', async () => {
  const { lateCount } = await import('../src/campaign.js');
  assert.equal(CAMPAIGN_EDITION, 'neighborhood-6');
  assert.deepEqual(tunedStages('neighborhood-6'), Array.from({ length: 140 }, (_, i) => i + 21));
  assert.equal(lateCount(21), 124); assert.equal(lateCount(160), 160);
  for (let n = 1; n <= 160; n++) {
    const p = await raw(n), cur = balanceStage(p, n);
    if (n <= 20) { assert.deepEqual(cur.stage, balanceStage(p, n, 'neighborhood-3').stage, `stage ${n}`); continue; }
    const count = cur.stage.specimens.length; // a few source stages hold slightly fewer items than the target
    assert.ok(count <= lateCount(n) && count >= 120, `stage ${n} count ${count}`);
    const have = new Map();
    for (const token of cur.stage.specimens) have.set(token.group, (have.get(token.group) ?? 0) + 1);
    assert.equal(cur.stage.shipments.reduce((sum, r) => sum + r.quantity, 0), count, `stage ${n}: every item is requested`);
    for (const request of cur.stage.shipments) assert.equal(have.get(request.group), request.quantity, `stage ${n} group ${request.group}`);
  }
});
test('neighborhood-6: every tuned stage clears with its stored solution on the real kernel', async () => {
  for (let n = 21; n <= 160; n++) {
    const saved = JSON.parse(await readFile(new URL(`../qa/evidence/tuning-6/stage-${String(n).padStart(3, '0')}.json`, import.meta.url)));
    const p = await loadStage(n, { edition: CAMPAIGN_EDITION });
    const round = new SortingSession(p.stage, p.forms, {});
    for (const id of saved.solution) round.dispatch({ kind: 'collect', tokenId: id });
    assert.equal(round.inspect().phase, 'done', `stage ${n}`);
  }
});
test('a neighborhood-5 round resumes unchanged after the neighborhood-6 upgrade; restart selects neighborhood-6', async () => {
  const seed = await new Playthrough({ loadStage, contentEdition: N5 }).initialize(), record = seed.inspect();
  record.player.frontier = 160;
  const old = await new Playthrough({ record, loadStage, contentEdition: N5 }).initialize();
  await old.start(21);
  const id = [...old.round.inspect().board].reverse().find(t => !old.round.isObstructed(t));
  await old.move({ kind: 'collect', tokenId: id });
  const checkpoint = old.inspect(), model = old.round.save(), payload = old.payload.stage;
  const fresh = await new Playthrough({ record: checkpoint, loadStage, contentEdition: CAMPAIGN_EDITION }).initialize();
  assert.equal(fresh.inspect().roundEdition, N5);
  assert.deepEqual(fresh.payload.stage, payload);
  assert.deepEqual(fresh.round.save(), model);
  await fresh.start(21, { restart: true });
  assert.equal(fresh.inspect().roundEdition, CAMPAIGN_EDITION);
  assert.equal(fresh.payload.stage.specimens.length, 124);
});
