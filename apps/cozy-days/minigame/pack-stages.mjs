// Build-time half of minigame/data.js: slims each stage file to what the game reads and writes the deflated packs.
import { readFile } from 'node:fs/promises';
import { deflateRawSync } from 'node:zlib';
import { STAGES_PER_PACK, packName } from './data.js';

// Keep each form's extent only; drop the old outline/grid (replaced by the art manifest, see data.js) and the old
// sprite paths (replaced by applyAmericanArt).
export function slimStage(payload) {
  const forms = Object.fromEntries(Object.entries(payload.forms).map(([id, form]) => [id, { extent: form.extent }]));
  const { sprites, ...scene } = payload.scene;
  return { ...payload, forms, scene: { ...scene, sprites: {} } };
}

export async function readFullStage(number, dir = 'data') {
  return JSON.parse(await readFile(`${dir}/stage-${String(number).padStart(3, '0')}.json`, 'utf8'));
}

// → Map(fileName → Buffer)
export async function buildPacks(dir = 'data') {
  const packs = new Map();
  for (let first = 1; first <= 160; first += STAGES_PER_PACK) {
    const stages = {};
    for (let number = first; number < first + STAGES_PER_PACK && number <= 160; number++) stages[number] = slimStage(await readFullStage(number, dir));
    packs.set(packName(first), deflateRawSync(Buffer.from(JSON.stringify(stages)), { level: 9 }));
  }
  return packs;
}
