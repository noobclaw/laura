// Claude QA (2026-11-28): win rate of the same simulated ordinary player (level-tuner.mjs) on any edition, for
// comparing neighborhood-4 (Codex repair) with neighborhood-5 (tuned). Usage: node qa/tools/edition-winrate.mjs <edition>
import { readFile, writeFile } from 'node:fs/promises';
import { applyAmericanArt } from '../../src/art.js';
import { balanceStage } from '../../src/campaign.js';
import { model, initial, pick, destination } from './mirror.mjs';
const edition = process.argv[2];
const GAMES = 60;
function rng(seed) {
  let x = seed >>> 0 || 1;
  return () => ((x = (Math.imul(x, 1664525) + 1013904223) >>> 0) / 2 ** 32);
}
function playout(m, rnd) {
  const s = initial(m), path = [];
  while (s.phase === 'live') {
    const free = [], deliver = [];
    for (let t = 0; t < m.N; t++) if (s.on[t] && !m.obstructed(t, s.on)) { free.push(t); if (destination(s, m.group[t]) >= 0) deliver.push(t); }
    if (!free.length) break;
    let t;
    if (deliver.length) {
      // People see the top of a pile first: 60% of the time take a copy that is lying on something, else any copy.
      const onTop = deliver.filter(id => m.over[id].some(u => s.on[u]));
      t = onTop.length && rnd() < 0.6 ? onTop[(rnd() * onTop.length) | 0] : deliver[(rnd() * deliver.length) | 0];
    } else {
      // Move what sits on top of an item the open requests or the next two requests need.
      const open = new Set([...s.bays.filter(b => b.open && b.group !== -1 && b.filled < b.required).map(b => b.group), ...m.schedule.slice(s.cursor, s.cursor + 2).map(x => x.group)]);
      const blockers = new Set();
      for (let u = 0; u < m.N; u++) if (s.on[u] && open.has(m.group[u]) && m.obstructed(u, s.on)) for (const o of m.occ[u]) if (s.on[o] && !m.obstructed(o, s.on)) blockers.add(o);
      if (blockers.size && rnd() < 0.85) { const b = [...blockers]; t = b[(rnd() * b.length) | 0]; pick(m, s, t); path.push(t); continue; }
      const upcoming = m.schedule.slice(s.cursor, s.cursor + 4).map(x => x.group);
      const soon = free.filter(id => upcoming.includes(m.group[id]));
      t = soon.length && rnd() < 0.8 ? soon[(rnd() * soon.length) | 0] : free[(rnd() * free.length) | 0];
    }
    pick(m, s, t);
    path.push(t);
  }
  return { win: s.phase === 'done', path };
}
function measure(p, games, seed) {
  const m = model(p);
  m.over = Array.from({ length: m.N }, () => []); // over[o] = items o lies on
  m.occ.forEach((list, u) => list.forEach(o => m.over[o].push(u)));
  const rnd = rng(seed);
  let wins = 0, path = null;
  for (let g = 0; g < games; g++) { const r = playout(m, rnd); if (r.win) { wins++; path ??= r.path; } }
  return { m, rate: wins / games, path };
}

const out = [];
for (let n = 1; n <= 160; n++) {
  const raw = JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url), 'utf8'));
  const r = measure(applyAmericanArt(balanceStage(raw, n, edition)), GAMES, n * 977);
  out.push({ n, winRate: r.rate });
}
await writeFile(new URL(`../evidence/tuning/winrate-${edition}.json`, import.meta.url), JSON.stringify({ edition, games: GAMES, stages: out }));
console.log(edition, 'done');
