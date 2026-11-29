import table5 from '../data/stage-tuning-5.json' with { type: 'json' };
import table6 from '../data/stage-tuning-6.json' with { type: 'json' };
// One table per content edition: a round saved on neighborhood-5 keeps its own stacking order.
const tables = { 'neighborhood-5': table5, 'neighborhood-6': table6 };
// Difficulty tuning for the neighborhood-5 campaign (Claude QA, 2026-11-28). Stages 21-160; 1-20 keep the tutorial
// layout from balanceStage (every one clears by taking the topmost needed item).
// Only the stacking order changes: every placement, category, request and rating stays as balanceStage made it.
// data/stage-tuning-<edition>.json holds, per stage, the drawing order (indexes into the balanced specimen list, bottom first)
// chosen offline by qa/tools/level-tuner.mjs against a target win-rate curve. The order is checked against the
// stage's item count at load; if a stage file changes, re-run the tuner (the checker cannot see same-size edits).
// Every tuned stage has a solution replayed on the real kernel (qa/evidence/tuning/ for neighborhood-5, tuning-6/ for neighborhood-6).
export const tunedStages = edition => Object.freeze(Object.keys(tables[edition] ?? {}).map(Number).sort((a, b) => a - b));
export const TUNED_STAGES = tunedStages('neighborhood-6');
export function tuningFor(number, edition = 'neighborhood-6') {
  return tables[edition]?.[number] ?? null;
}
export function tuneStage(payload, number, entry = tuningFor(number)) {
  if (!entry) return payload;
  const { specimens } = payload.stage;
  const order = entry.order;
  if (order.length !== specimens.length || new Set(order).size !== order.length || order.some(i => !Number.isInteger(i) || i < 0 || i >= specimens.length)) throw new RangeError(`Stage ${number}: tuning order does not match the stage`);
  return { ...payload, stage: { ...payload.stage, specimens: order.map(id => structuredClone(specimens[id])) } };
}
