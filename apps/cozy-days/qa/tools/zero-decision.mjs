// Claude QA round 3: which stages clear by only ever tapping an item an open order needs (no tray, no choice)?
// A stage that passes this needs zero decisions. Real kernel, current campaign edition, no tools.
import { readFile, writeFile } from 'node:fs/promises';
import { SortingSession } from '../../src/session.js';
import { applyAmericanArt } from '../../src/art.js';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';
import { REPAIRED_STAGES } from '../../src/stage-repair.js';
const out = [];
for (let n = 1; n <= 160; n++) {
  const p = applyAmericanArt(balanceStage(JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url), 'utf8')), n, CAMPAIGN_EDITION));
  // Two fixed rules: take the first needed item in board order, or the last (topmost-drawn) one.
  const run = topmost => {
    const g = new SortingSession(p.stage, p.forms, {});
    for (;;) {
      const s = g.inspect();
      if (s.phase !== 'live') break;
      const list = topmost ? [...s.board].reverse() : s.board;
      const id = list.find(t => s.bays.some(b => b.available && b.group === g.tokenInfo(t).group && b.filled < b.required) && !g.isObstructed(t));
      if (id === undefined) break;
      g.dispatch({ kind: 'collect', tokenId: id });
    }
    return g.inspect().phase === 'done';
  };
  const first = run(false), top = run(true);
  out.push({ n, repaired: REPAIRED_STAGES.includes(n), firstRule: first, topmostRule: top, zeroDecision: first && top });
}
await writeFile(new URL('../evidence/zero-decision.json', import.meta.url), JSON.stringify({ edition: CAMPAIGN_EDITION, stages: out }));
const c = f => out.filter(f).length;
console.log(JSON.stringify({ edition: CAMPAIGN_EDITION, bothRules: c(x => x.zeroDecision), topmostOnly: c(x => x.topmostRule && !x.firstRule), firstOnly: c(x => x.firstRule && !x.topmostRule), neither: c(x => !x.firstRule && !x.topmostRule),
  repaired: { total: REPAIRED_STAGES.length, topmostClears: c(x => x.repaired && x.topmostRule), firstClears: c(x => x.repaired && x.firstRule) },
  unrepaired: { total: 160 - REPAIRED_STAGES.length, topmostClears: c(x => !x.repaired && x.topmostRule), firstClears: c(x => !x.repaired && x.firstRule) } }));
