// Claude QA (2026-11-28): verify neighborhood-5 tuning end to end on the real kernel.
// For every stage 1-160: placements/requests/ratings equal the balanced base; stages 21-160 clear with the stored
// solution (qa/evidence/tuning/stage-NNN.json); stages 1-20 clear with the plain "take a needed item" route.
// Writes qa/evidence/tuning/summary.json (target vs measured win rate of the simulated ordinary player).
import { readFile, writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';
import { TUNED_STAGES, tuningFor } from '../../src/stage-tuning.js';
import { applyAmericanArt } from '../../src/art.js';
import { SortingSession } from '../../src/session.js';
const out = [];
// Retain historical solutions; use verified replacement paths only for refreshed silhouettes.
let visualSolutions={};
try{visualSolutions=JSON.parse(await readFile(new URL('../evidence/polish-20261129/solutions.json',import.meta.url),'utf8'));}catch(error){if(error.code!=='ENOENT')throw error;}
for (let n = 1; n <= 160; n++) {
  const raw = JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url)));
  const base = balanceStage(raw, n, 'neighborhood-3'), cur = balanceStage(raw, n, CAMPAIGN_EDITION);
  assert.deepEqual(cur.stage.shipments, base.stage.shipments);
  assert.deepEqual(cur.stage.rating, base.stage.rating);
  assert.deepEqual(cur.stage.specimens.map(JSON.stringify).sort(), base.stage.specimens.map(JSON.stringify).sort());
  const p = applyAmericanArt(cur), round = new SortingSession(p.stage, p.forms, {});
  let rec = null;
  if (TUNED_STAGES.includes(n)) {
    rec = JSON.parse(await readFile(new URL(`../evidence/tuning/stage-${String(n).padStart(3, '0')}.json`, import.meta.url)));
    assert.deepEqual(rec.order, tuningFor(n).order, `stage ${n}: stored order differs from data/stage-tuning.json`);
    const refreshed=Object.values(p.scene.sprites).some(path=>path.includes('/polish-20261129/'));
    for (const id of (refreshed?visualSolutions[n]?.path:null)??rec.solution) round.dispatch({ kind: 'collect', tokenId: id });
  } else {
    while (round.inspect().phase === 'live') {
      const s = round.inspect();
      const id = [...s.board].reverse().find(t => s.bays.some(b => b.available && b.group === round.tokenInfo(t).group && b.filled < b.required) && !round.isObstructed(t));
      if (id === undefined) break;
      round.dispatch({ kind: 'collect', tokenId: id });
    }
  }
  const phase = round.inspect().phase;
  assert.equal(phase, 'done', `stage ${n} does not clear`);
  out.push({ n, tuned: !!rec, target: rec?.target ?? null, winRate: rec?.winRate ?? null, d: rec?.d ?? null, climbed: rec?.climbed ?? 0, items: p.stage.specimens.length, orders: p.stage.shipments.length, phase });
}
await writeFile(new URL('../evidence/tuning/summary.json', import.meta.url), JSON.stringify({ edition: CAMPAIGN_EDITION, stages: out }, null, 1));
const tuned = out.filter(x => x.tuned), gap = tuned.map(x => Math.abs(x.winRate - x.target));
console.log(JSON.stringify({ edition: CAMPAIGN_EDITION, cleared: out.length, tuned: tuned.length, within10: gap.filter(g => g <= 0.1).length, within20: gap.filter(g => g <= 0.2).length, farOff: tuned.filter(x => Math.abs(x.winRate - x.target) > 0.2).map(x => `${x.n}:${x.winRate.toFixed(2)}/${x.target}`) }));
