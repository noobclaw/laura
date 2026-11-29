// C-19: store / review / share bridge and purchase delivery.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createNativeBridge, shouldAskReview, REVIEW_GAP_MS } from '../src/native-bridge.js';
import { PlayerJournal } from '../src/progress.js';

function fakeHost(reply) {
  const host = new EventTarget();
  host.setTimeout = setTimeout; host.clearTimeout = clearTimeout;
  host.sent = [];
  host.CozyNative = { postMessage(raw) { const m = JSON.parse(raw); host.sent.push(m); const r = reply(m); if (r) queueMicrotask(() => host.dispatchEvent(Object.assign(new Event('cozy-native-result'), { detail: { id: m.id, ...r } }))); } };
  return host;
}
test('bridge is unavailable outside the app shell', async () => {
  const bridge = createNativeBridge({});
  assert.equal(bridge.available(), false);
  await assert.rejects(bridge.buy('cozy.energy.refill'), /unavailable/);
});
test('products keeps only entries with a store price', async () => {
  const host = fakeHost(m => ({ ok: true, data: [{ id: 'cozy.energy.refill', price: 'NT$30' }, { id: 'cozy.space.bundle', price: '' }, { nope: 1 }] }));
  const map = await createNativeBridge(host).products(['cozy.energy.refill', 'cozy.space.bundle']);
  assert.deepEqual([...map], [['cozy.energy.refill', { displayPrice: 'NT$30', available: true }]]);
  assert.equal(host.sent[0].action, 'products');
});
test('a cancelled purchase rejects with the shell code', async () => {
  const host = fakeHost(() => ({ ok: false, code: 'cancelled' }));
  await assert.rejects(createNativeBridge(host).buy('cozy.energy.refill'), /cancelled/);
});
test('purchase events reach the handler; malformed ones are ignored', () => {
  const host = fakeHost(() => null), seen = [];
  const off = createNativeBridge(host).onPurchase(d => seen.push(d.transactionId));
  host.dispatchEvent(Object.assign(new Event('cozy-native-purchase'), { detail: { productId: 'cozy.energy.refill', transactionId: 't1' } }));
  host.dispatchEvent(Object.assign(new Event('cozy-native-purchase'), { detail: { productId: 'cozy.energy.refill' } }));
  off();
  host.dispatchEvent(Object.assign(new Event('cozy-native-purchase'), { detail: { productId: 'cozy.energy.refill', transactionId: 't2' } }));
  assert.deepEqual(seen, ['t1']);
});
test('grantProduct grants every item once per transaction and never clips paid energy', async () => {
  const saved = [];
  const journal = new PlayerJournal({ clock: () => Date.UTC(2026, 0, 2), persist: async r => { saved.push(r); } });
  assert.equal(await journal.grantProduct('store:t1', { sweep: 2, return: 2, scan: 3, rub: 1 }), 'granted');
  assert.equal(await journal.grantProduct('store:t1', { sweep: 2, return: 2, scan: 3, rub: 1 }), 'duplicate');
  const s = journal.inspect();
  assert.deepEqual([s.credits.sweep, s.credits.return, s.credits.scan, s.credits.rub], [2, 2, 3, 1]);
  const before = journal.powerStatus().amount;
  assert.equal(await journal.grantProduct('store:t2', { stamina: 5 }), 'granted');
  assert.equal(journal.powerStatus().amount, before + 5);
  assert.equal(await journal.grantProduct('store:t3', { gold: 5 }), 'invalid');
  assert.equal(await journal.grantProduct('', { sweep: 1 }), 'invalid');
  const reloaded = new PlayerJournal({ clock: () => Date.UTC(2026, 0, 2), record: saved.at(-1) });
  assert.equal(reloaded.powerStatus().amount, before + 5);
});
test('review prompt: 3-star wins from level 6, at most every 30 days', () => {
  const now = Date.UTC(2026, 10, 29);
  assert.equal(shouldAskReview({ stars: 3, number: 6, lastAskedAt: NaN, now }), true);
  assert.equal(shouldAskReview({ stars: 2, number: 20, lastAskedAt: NaN, now }), false);
  assert.equal(shouldAskReview({ stars: 3, number: 5, lastAskedAt: NaN, now }), false);
  assert.equal(shouldAskReview({ stars: 3, number: 9, lastAskedAt: now - REVIEW_GAP_MS + 1, now }), false);
  assert.equal(shouldAskReview({ stars: 3, number: 9, lastAskedAt: now - REVIEW_GAP_MS, now }), true);
});
