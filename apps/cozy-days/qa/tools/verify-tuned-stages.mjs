// Claude QA: verify a tuned edition end to end on the real kernel (default: the current campaign edition).
// Every stage 1-160: the tuned stage holds exactly the items/requests/rating of the untuned base (order only);
// tuned stages clear with the stored solution (qa/evidence/<dir>/stage-NNN.json), stages 1-20 with the
// "topmost needed item" route. Writes summary.json next to the solutions.
// Usage: node qa/tools/verify-tuned-stages.mjs [neighborhood-6|neighborhood-5]
import { readFile, writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';
import { tunedStages, tuningFor } from '../../src/stage-tuning.js';
import { applyAmericanArt } from '../../src/art.js';
import { SortingSession } from '../../src/session.js';
const edition = process.argv[2] ?? CAMPAIGN_EDITION;
const dir = edition === 'neighborhood-5' ? 'tuning' : 'tuning-6';
const tunedList = tunedStages(edition), out = [];
for (let n = 1; n <= 160; n++) {
  const raw = JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url)));
  const base = balanceStage(raw, n, edition, { tuning: null }), cur = balanceStage(raw, n, edition);
  assert.deepEqual(cur.stage.shipments, base.stage.shipments);
  assert.deepEqual(cur.stage.rating, base.stage.rating);
  assert.deepEqual(cur.stage.specimens.map(JSON.stringify).sort(), base.stage.specimens.map(JSON.stringify).sort());
  const p = applyAmericanArt(cur), round = new SortingSession(p.stage, p.forms, {});
  let rec = null;
  if (tunedList.includes(n)) {
    rec = JSON.parse(await readFile(new URL(`../evidence/${dir}/stage-${String(n).padStart(3, '0')}.json`, import.meta.url)));
    assert.deepEqual(rec.order, tuningFor(n, edition).order, `stage ${n}: stored order differs from the data file`);
    for (const id of rec.solution) round.dispatch({ kind: 'collect', tokenId: id });
  } else {
    while (round.inspect().phase === 'live') {
      const s = round.inspect();
      const id = [...s.board].reverse().find(t => s.bays.some(b => b.available && b.group === round.tokenInfo(t).group && b.filled < b.required) && !round.isObstructed(t));
      if (id === undefined) break;
      round.dispatch({ kind: 'collect', tokenId: id });
    }
  }
  assert.equal(round.inspect().phase, 'done', `stage ${n} does not clear`);
  out.push({ n, tuned: !!rec, target: rec?.target ?? null, winRate: rec?.winRate ?? null, d: rec?.d ?? null, items: p.stage.specimens.length, orders: p.stage.shipments.length });
}
await writeFile(new URL(`../evidence/${dir}/summary.json`, import.meta.url), JSON.stringify({ edition, stages: out }, null, 1));
const tuned = out.filter(x => x.tuned), gap = tuned.map(x => Math.abs(x.winRate - x.target));
console.log(JSON.stringify({ edition, cleared: out.length, tuned: tuned.length, within10: gap.filter(g => g <= 0.1).length, within20: gap.filter(g => g <= 0.2).length, farOff: tuned.filter(x => Math.abs(x.winRate - x.target) > 0.2).map(x => `${x.n}:${x.winRate.toFixed(2)}/${x.target}`) }));
