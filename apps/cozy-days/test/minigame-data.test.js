// Mini-game stage packs (minigame/data.js, minigame/pack-stages.mjs): every slim stage must give exactly the same
// balanced, art-applied payload as the full stage file the web and iOS builds use.
import test from 'node:test';
import assert from 'node:assert/strict';
import { buildPacks, readFullStage } from '../minigame/pack-stages.mjs';
import { createStageLoader } from '../minigame/data.js';
import { balanceStage, CAMPAIGN_EDITION } from '../src/campaign.js';
import { applyAmericanArt } from '../src/art.js';

test('slim stage packs load the same payload as the full stage files, all 160 stages', async () => {
  const packs = await buildPacks();
  const total = [...packs.values()].reduce((n, b) => n + b.length, 0);
  assert.ok(total < 3 * 1024 * 1024, `packs are ${total} bytes`);
  const loadStage = createStageLoader(async name => {
    const bytes = packs.get(name);
    if (!bytes) throw new Error(`no pack ${name}`);
    return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.length);
  });
  for (let number = 1; number <= 160; number++) {
    const expected = applyAmericanArt(balanceStage(await readFullStage(number), number, CAMPAIGN_EDITION));
    const actual = await loadStage(number);
    assert.deepEqual(actual, expected, `stage ${number}`);
  }
});
