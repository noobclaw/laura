// TapTap H5 mini-game edition: rewarded-video rules, journal grants, tap storage and the ad wrapper.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { PlayerJournal } from '../src/progress.js';
import { AD_PLACEMENTS, adContents, adsLeft, adReceipt } from '../src/ad-rewards.js';
import { createTapStorage, createRewardedVideo, hydrateLocalStorage } from '../src/platform/host-taptap.js';
import { createPlatform as createWebPlatform } from '../src/platform/host.js';

const clockAt = start => {
  let now = start;
  const clock = () => now;
  clock.add = ms => { now += ms; };
  return clock;
};
const watchId = n => `watch-${String(n).padStart(4, '0')}`;

test('ad rules: contents per placement, unknown kinds grant nothing', () => {
  assert.deepEqual(adContents('energy'), { stamina: 1 });
  assert.deepEqual(adContents('tool', 'scan'), { scan: 1 });
  assert.deepEqual(adContents('tool', 'tray'), { tray: 1 });
  assert.equal(adContents('tool', 'stamina'), null);
  assert.equal(adContents('tool', 'previewForever'), null);
  assert.equal(adContents('coins'), null);
  const receipts = [adReceipt('2026-12-01', 'tool', watchId(1)), adReceipt('2026-12-02', 'tool', watchId(2))];
  assert.equal(adsLeft(receipts, '2026-12-02', 'tool'), AD_PLACEMENTS.tool.daily - 1);
  assert.equal(adsLeft(receipts, '2026-12-02', 'energy'), AD_PLACEMENTS.energy.daily);
});

test('journal: a finished video grants once, respects the daily cap, and energy is not clipped', async () => {
  const journal = new PlayerJournal({ clock: clockAt(Date.UTC(2026, 11, 2)) });
  const day = '2026-12-02';
  assert.equal(journal.powerStatus().amount, 5);
  assert.equal(await journal.grantAdReward(day, 'energy', null, watchId(1)), 'granted');
  assert.equal(journal.powerStatus().amount, 6, 'video energy is added above the cap, like paid energy');
  assert.equal(await journal.grantAdReward(day, 'energy', null, watchId(1)), 'duplicate');
  for (let n = 2; n <= AD_PLACEMENTS.energy.daily; n++) assert.equal(await journal.grantAdReward(day, 'energy', null, watchId(n)), 'granted');
  assert.equal(await journal.grantAdReward(day, 'energy', null, watchId(99)), 'limit');
  assert.equal(journal.adStatus(day, 'energy').left, 0);
  assert.equal(journal.adStatus(day, 'tool').left, AD_PLACEMENTS.tool.daily, 'placements are counted separately');
  assert.equal(await journal.grantAdReward(day, 'tool', 'return', watchId(5)), 'granted');
  assert.equal(journal.inspect().credits.return, 1);
  assert.equal(journal.inspect().acquired.return, true);
});

test('journal: invalid requests change nothing; old ad receipts are dropped on the next video', async () => {
  const journal = new PlayerJournal({ clock: clockAt(Date.UTC(2026, 11, 2)) });
  const before = JSON.stringify(journal.inspect());
  assert.equal(await journal.grantAdReward('2026-12-02', 'tool', 'stamina', watchId(1)), 'invalid');
  assert.equal(await journal.grantAdReward('yesterday', 'energy', null, watchId(1)), 'invalid');
  assert.equal(await journal.grantAdReward('2026-12-02', 'energy', null, 'x'), 'invalid');
  assert.equal(JSON.stringify(journal.inspect()), before);
  for (let n = 1; n <= 3; n++) await journal.grantAdReward('2026-12-01', 'tool', 'scan', watchId(n));
  await journal.claimDaily('2026-12-01');
  assert.equal(journal.inspect().receipts.length, 4);
  await journal.grantAdReward('2026-12-02', 'tool', 'scan', watchId(10));
  const receipts = journal.inspect().receipts;
  assert.deepEqual(receipts, ['daily:2026-12-01', adReceipt('2026-12-02', 'tool', watchId(10))], 'only today\'s ad receipts stay; other receipts are kept');
  assert.equal(journal.inspect().credits.scan, 5, '3 + 1 from videos, 1 from the day-1 check-in');
});

function fakeTap({ failWrites = false, keys = {} } = {}) {
  const data = new Map(Object.entries(keys));
  return {
    data,
    getStorageSync: key => data.get(key) ?? '',
    setStorageSync: (key, value) => { if (!failWrites) data.set(key, value); },
    removeStorageSync: key => data.delete(key),
    getStorageInfoSync: () => ({ keys: [...data.keys()] }),
  };
}
function fakeLocal() {
  const data = new Map();
  return { data, getItem: k => data.has(k) ? data.get(k) : null, setItem: (k, v) => data.set(k, String(v)), removeItem: k => data.delete(k) };
}

test('tap storage: writes to both, reads tap first, falls back when tap refuses or the value is too large', () => {
  const host = { tap: fakeTap(), localStorage: fakeLocal() };
  const store = createTapStorage(host);
  store.setItem('sorting-playthrough-v1', '{"a":1}');
  assert.equal(host.tap.data.get('sorting-playthrough-v1'), '{"a":1}');
  assert.equal(host.localStorage.data.get('sorting-playthrough-v1'), '{"a":1}');
  host.localStorage.data.clear(); // a WebView that lost localStorage
  assert.equal(store.getItem('sorting-playthrough-v1'), '{"a":1}');
  assert.equal(store.getItem('missing'), null);

  const big = 'x'.repeat(1_000_000);
  store.setItem('sorting-playthrough-v1', big);
  assert.equal(host.tap.data.has('sorting-playthrough-v1'), false, 'an older tap copy must not shadow the newer value');
  assert.equal(store.getItem('sorting-playthrough-v1'), big);

  const refusing = { tap: fakeTap({ failWrites: true }), localStorage: fakeLocal() };
  const fallback = createTapStorage(refusing);
  fallback.setItem('k', 'v');
  assert.equal(fallback.getItem('k'), 'v');

  const plainBrowser = createTapStorage({ localStorage: fakeLocal() });
  plainBrowser.setItem('k', 'v');
  assert.equal(plainBrowser.getItem('k'), 'v');
  plainBrowser.removeItem('k');
  assert.equal(plainBrowser.getItem('k'), null);
});

test('tap storage: launch copies the game keys back into localStorage', () => {
  const host = { tap: fakeTap({ keys: { 'sorting-sound': 'off', 'other-app': '1' } }), localStorage: fakeLocal() };
  hydrateLocalStorage(host);
  assert.equal(host.localStorage.getItem('sorting-sound'), 'off');
  assert.equal(host.localStorage.getItem('other-app'), null);
});

function fakeVideoHost({ unit = 'unit-portrait', showFails = 0 } = {}) {
  const handlers = {};
  let shows = 0, created = 0;
  const ad = {
    onLoad: fn => { handlers.load = fn; },
    onError: fn => { handlers.error = fn; },
    onClose: fn => { handlers.close = fn; },
    load: () => Promise.resolve(),
    show: () => { shows++; return shows <= showFails ? Promise.reject(new Error('not ready')) : Promise.resolve(); },
  };
  const host = {
    innerWidth: 390, innerHeight: 844,
    setTimeout: () => 0,
    tap: { createRewardedVideoAd: options => { created++; host.options = options; return ad; } },
  };
  return { host, handlers, units: { portrait: unit, landscape: '' }, counts: () => ({ shows, created }) };
}

test('rewarded video: only isEnded grants; early close, no fill and missing tap do not', async () => {
  const { host, handlers, units, counts } = fakeVideoHost({ showFails: 1 });
  const video = createRewardedVideo({ host, units });
  assert.equal(video.available(), true);
  const first = video.watch();
  assert.equal(await video.watch(), 'busy', 'a second tap while a video is open does nothing');
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(counts().shows, 2, 'a show that was not ready reloads and retries once');
  assert.deepEqual(host.options, { adUnitId: 'unit-portrait', orientation: 'portrait' });
  handlers.close({ isEnded: true });
  assert.equal(await first, 'rewarded');

  const second = video.watch();
  handlers.close({ isEnded: false });
  assert.equal(await second, 'closed');

  const third = video.watch();
  handlers.error({ errCode: 1004 });
  assert.equal(await third, 'unavailable');
  assert.equal(counts().created, 1, 'the ad is a singleton');

  assert.equal(createRewardedVideo({ host: {}, units }).available(), false);
  assert.equal(await createRewardedVideo({ host: {}, units }).watch(), 'unavailable');
  const noUnit = fakeVideoHost({ unit: '' });
  assert.equal(createRewardedVideo({ host: noUnit.host, units: noUnit.units }).available(), false, 'no unit id configured: no video buttons');
});

test('web and native builds keep plain storage and no ads', async () => {
  const local = fakeLocal();
  const platform = createWebPlatform({ localStorage: local });
  assert.equal(platform.storage, local);
  assert.equal(platform.ads, null);
  const source = (await readFile(new URL('../src/platform/host.js', import.meta.url), 'utf8')).replace(/^\s*\/\/.*$/gm, '');
  assert.doesNotMatch(source, /\bimport\b|\btap\b|rewarded/i, 'the default host must not pull in any ad code');
});

test('video-paid packs: progress across days, pack granted at the count, once-only pack not twice', async () => {
  const { SHOP_PRODUCTS } = await import('../src/shop.js');
  const { AD_PACK_COST } = await import('../src/ad-rewards.js');
  const welcome = SHOP_PRODUCTS.find(p => p.id === 'cozy.toolbox.welcome');
  const helpers = SHOP_PRODUCTS.find(p => p.id === 'cozy.toolbox.helpers');
  for (const p of SHOP_PRODUCTS) assert.ok(AD_PACK_COST[p.id] > 0, `every shop pack has a video price: ${p.id}`);
  const journal = new PlayerJournal({ clock: clockAt(Date.UTC(2026, 11, 2)) });
  const step = (day, product, n) => journal.grantAdPackStep(day, product.id, product.contents, Boolean(product.once), watchId(n));
  assert.deepEqual(await step('2026-12-02', welcome, 1), { status: 'progress', progress: 1, cost: 3 });
  assert.equal(await step('2026-12-02', welcome, 1), 'duplicate');
  assert.deepEqual(await step('2026-12-03', welcome, 2), { status: 'progress', progress: 2, cost: 3 }, 'progress survives a new day');
  assert.deepEqual(await step('2026-12-03', welcome, 3), { status: 'granted', cost: 3 });
  const credits = journal.inspect().credits;
  assert.deepEqual({ sweep: credits.sweep, return: credits.return, scan: credits.scan, rub: credits.rub }, welcome.contents);
  assert.equal(await step('2026-12-03', welcome, 4), 'owned', 'the welcome pack is once only');
  assert.equal(journal.adPackStatus(welcome.id).progress, 0);
  // Daily cap is shared by all packs: 12 shop videos a day.
  let granted = 0, n = 10;
  for (let i = 0; i < 20; i++) {
    const r = await step('2026-12-04', helpers, n++);
    if (r === 'limit') break;
    if (r.status === 'granted') granted++;
  }
  assert.equal(journal.adStatus('2026-12-04', 'shop').left, 0);
  assert.equal(granted, 1, '12 videos buy one 10-video helpers pack');
  assert.equal(journal.adPackStatus(helpers.id).progress, 2);
  assert.equal(await journal.grantAdPackStep('2026-12-04', 'cozy.unknown', { sweep: 1 }, false, watchId(90)), 'invalid');
});
