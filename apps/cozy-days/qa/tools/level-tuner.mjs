// Claude QA (2026-11-28): tune stacking order of stages 21-160 to a difficulty curve (neighborhood-5).
// (Stages 11-20 were tuned first, then left out to keep the tutorial layout; results kept in tuning/unused-11-20/.)
// For each stage: try knob values d (how deep requested items may sink) x seeds; measure the win rate of a
// simulated ordinary player over K games; keep the candidate closest to the target curve that has a winning game.
// The winning game is replayed on the real kernel (src/session.js) and stored as the stage's solution.
// The ordinary player: taps a reachable item an open request needs if there is one (60%: a copy lying on top of
// something, else any copy); otherwise moves an item that covers something the open or next two requests need (85%);
// failing that parks an uncovered item in the tray, usually one wanted by the next few requests (80%), else any.
// Win rate of this player is a difficulty measure, not a prediction of human completion.
// Usage: node qa/tools/level-tuner.mjs --out qa/evidence/tuning/ 11 12 ... | --range 11 160
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { applyAmericanArt } from '../../src/art.js';
import { balanceStage, CAMPAIGN_EDITION } from '../../src/campaign.js';
import { tuneStage } from '../../src/stage-tuning.js';
import { SortingSession, model, initial, pick, destination, playoutCheck } from './mirror.mjs';

const argv = process.argv.slice(2);
const opt = (name, fallback) => (argv.includes(name) ? argv[argv.indexOf(name) + 1] : fallback);
const OUT = opt('--out', new URL('../evidence/tuning-6/', import.meta.url).pathname);
const K = Number(opt('--games', 30));
const stages = argv.filter((a, i) => /^\d+$/.test(a) && !['--out', '--games', '--d'].includes(argv[i - 1])).map(Number);

// Target win rate of the ordinary player. Gentle start after the tutorial (1-10), steady climb,
// x5 stages are breathers (+0.08), x0 stages are challenges (-0.10).
export function target(n) {
  let t = 0.95 - 0.5 * (n - 11) / 149;
  if (n % 10 === 5) t += 0.08;
  if (n % 10 === 0) t -= 0.1;
  return Math.max(0.3, Math.min(0.98, t));
}
const D = argv.includes('--d') ? opt('--d').split(',').map(Number) : [0, 4, 8, 12, 16, 20, 25, 30, 40, 50, 60, 80];
const SEEDS = [1, 2, 3];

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
// Build a drawing order (bottom first) for knob d and seed s.
// Isolated copies (few overlaps) are assigned to the earliest request of their category and pile copies to later
// ones. Later-request items sit lower, so pile copies stay covered until their turn and the player cannot strand an
// early copy on top of the next request by taking a different one.
// Each requested item may then sink up to d/10 requests deeper (seeded); items no request wants stay at the bottom.
function buildOrder(base, overlap, d, s) {
  const { specimens, shipments } = base.stage;
  const degree = specimens.map((_, i) => overlap[i].size);
  const pool = new Map();
  specimens.forEach((tok, id) => { if (!pool.has(tok.group)) pool.set(tok.group, []); pool.get(tok.group).push(id); });
  for (const ids of pool.values()) ids.sort((a, b) => degree[b] - degree[a] || a - b); // pop() = least overlapping
  const rank = new Map();
  shipments.forEach((req, wave) => { const ids = pool.get(req.group) ?? []; for (let i = 0; i < req.quantity && ids.length; i++) rank.set(ids.pop(), wave); });
  const rnd = rng(s * 2654435761);
  const bottom = (shipments.length + 1) * 10;
  const key = specimens.map((_, id) => (rank.has(id) ? rank.get(id) * 10 + Math.floor(rnd() * (d + 1)) : bottom));
  return specimens.map((_, id) => id).sort((a, b) => key[b] - key[a] || degree[a] - degree[b] || a - b);
}
function overlaps(base) {
  const m = model(applyAmericanArt(base));
  const o = Array.from({ length: m.N }, () => new Set());
  m.occ.forEach((list, t) => list.forEach(u => { o[t].add(u); o[u].add(t); }));
  return o;
}
const raw = async n => JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3, '0')}.json`, import.meta.url), 'utf8'));

async function tune(n) {
  const base = balanceStage(await raw(n), n, CAMPAIGN_EDITION, { tuning: null });
  const overlap = overlaps(base);
  const goal = target(n);
  const tried = [];
  let best = null;
  for (const d of D) {
    let hardest = 1;
    for (const s of SEEDS) {
      const order = buildOrder(base, overlap, d, s);
      const payload = applyAmericanArt(tuneStage(base, n, { order }));
      const r = measure(payload, K, n * 31 + d * 7 + s);
      tried.push({ d, s, rate: r.rate });
      hardest = Math.min(hardest, r.rate);
      if (r.path && (!best || Math.abs(r.rate - goal) < Math.abs(best.rate - goal))) best = { d, s, rate: r.rate, order };
    }
    if (hardest < goal - 0.2) break; // deeper only gets harder
  }
  best ??= { d: 0, s: 1, rate: 0, order: buildOrder(base, overlap, 0, 1) };
  // Still too hard at the easiest setting: hill-climb. Move one requested item a few places up the stack and keep the
  // change if the win rate (same random games each time) does not drop. Stops at the target, after 60 tries, or after
  // 25 tries in a row without improvement.
  let climbed = 0;
  if (best.rate < goal - 0.08) {
    let order = best.order, rate = measure(applyAmericanArt(tuneStage(base, n, { order })), K, 4242).rate;
    const rnd = rng(n * 131);
    const needed = order.filter(id => base.stage.shipments.some(x => x.group === base.stage.specimens[id].group));
    let stale = 0;
    for (let i = 0; i < 60 && rate < goal && stale < 25; i++) {
      const id = needed[(rnd() * needed.length) | 0], at = order.indexOf(id), to = Math.min(order.length - 1, at + 1 + ((rnd() * 20) | 0));
      const next = order.slice(); next.splice(at, 1); next.splice(to, 0, id);
      const r = measure(applyAmericanArt(tuneStage(base, n, { order: next })), K, 4242);
      if (r.rate >= rate && r.path) { stale = r.rate > rate ? 0 : stale + 1; order = next; rate = r.rate; climbed++; } else stale++;
    }
    best = { ...best, order, rate, climbed };
  }
  // Final: more games for the record, mirror check, and a solution replayed on the real kernel.
  const order = best.order;
  const payload = applyAmericanArt(tuneStage(base, n, { order }));
  const fin = measure(payload, K * 3, n * 977);
  const check = playoutCheck(fin.m, payload, 5, n * 7919);
  let solution = fin.path, replay = false;
  if (solution) {
    const real = new SortingSession(payload.stage, payload.forms, {});
    for (const id of solution) real.dispatch({ kind: 'collect', tokenId: id });
    replay = real.inspect().phase === 'done';
  }
  return { n, edition: CAMPAIGN_EDITION, target: +goal.toFixed(3), d: best.d, s: best.s, climbed, order, winRate: fin.rate, games: K * 3, mirrorCheck: check.ok, replayed: replay, items: payload.stage.specimens.length, orders: payload.stage.shipments.length, tried, solution };
}

await mkdir(OUT, { recursive: true });
for (const n of stages) {
  const r = await tune(n);
  await writeFile(`${OUT}stage-${String(n).padStart(3, '0')}.json`, JSON.stringify(r));
  const { solution, tried, order, ...brief } = r;
  console.log(JSON.stringify(brief));
}
