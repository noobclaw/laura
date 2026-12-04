// Stage data for the mini-game editions.
//
// The web build fetches data/stage-NNN.json (63 MB for 160 stages). Most of that is each stage's own outline and
// hit-mask grid per form, which the game never reads: applyAmericanArt (src/art.js) replaces every form with the
// American art's form from the manifest and only looks at the old form's extent. minigame/build.mjs therefore keeps
// just `extent` per form and stores the stages deflated, STAGES_PER_PACK per file, in the asset subpackage
// (about 2 MB in all, raw DEFLATE decoded by minigame/inflate.js). test/minigame-data.test.js checks that every slim stage gives the same balanced, art-applied
// payload as the full file.
import { inflateRaw, utf8 } from './inflate.js';
import { balanceStage, isNeighborhood, CAMPAIGN_EDITION } from '../src/campaign.js';
import { applyAmericanArt } from '../src/art.js';

export const STAGES_PER_PACK = 10;
export const packName = number => `p${String(Math.floor((number - 1) / STAGES_PER_PACK)).padStart(2, '0')}.bin`;

// Turns one pack's bytes into its stages: { [number]: payload }.
export function unpack(bytes) {
  return JSON.parse(utf8(inflateRaw(new Uint8Array(bytes))));
}

// readBinary(name) → ArrayBuffer of a pack file. Returns loadStage(number, {edition}) for Playthrough.
export function createStageLoader(readBinary) {
  const packs = new Map(), stages = new Map();
  const pack = name => {
    if (!packs.has(name)) packs.set(name, readBinary(name).then(unpack).catch(error => { packs.delete(name); throw error; }));
    return packs.get(name);
  };
  return async function loadStage(number, { edition = CAMPAIGN_EDITION } = {}) {
    if (!Number.isInteger(number) || number < 1 || number > 160) throw new RangeError('Unknown stage');
    const key = `${edition}:${number}`;
    if (!stages.has(key)) {
      const raw = (await pack(packName(number)))[number];
      if (!raw) throw new Error('Stage data unavailable');
      // Each call works on its own copy: balanceStage and applyAmericanArt build new objects but share leaves.
      const payload = structuredClone(raw);
      stages.set(key, applyAmericanArt(isNeighborhood(edition) ? balanceStage(payload, number, edition) : payload));
    }
    return stages.get(key);
  };
}
