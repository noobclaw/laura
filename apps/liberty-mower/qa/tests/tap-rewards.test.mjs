// node --test apps/liberty-mower/qa/tests
import test from 'node:test';
import assert from 'node:assert/strict';
import { AD_RULES, SHOP_KEYS, TAP_DAILY, adState, adsLeft, claimAd, shopGift, doubleGift, questExtra, maxShopPerDay, validWatchId } from '../../src/platform/tap-rewards.js';

const D1 = '2026-12-04', D2 = '2026-12-05', D0 = '2026-12-03';
const id = n => 'watch-' + String(n).padStart(6, '0');

test('every placement has a positive daily cap', () => {
  for (const k of ['revive', 'double', 'coins', 'xbooks', 'books', 'card']) assert.ok(AD_RULES[k].daily > 0, k);
});

test('cap: the (cap+1)th video of a day is refused, the next day opens again', () => {
  for (const k of Object.keys(AD_RULES)) {
    const S = {}; const cap = AD_RULES[k].daily;
    for (let i = 0; i < cap; i++) assert.equal(claimAd(S, D1, k, id(i)).ok, true, `${k} #${i}`);
    assert.deepEqual(claimAd(S, D1, k, id(99)), { ok: false, why: 'cap' });
    assert.equal(adsLeft(S, D1, k), 0);
    assert.equal(adsLeft(S, D2, k), cap);
    assert.equal(claimAd(S, D2, k, id(100)).ok, true);
  }
});

test('a watch id is paid once (repeated callback or double tap)', () => {
  const S = {};
  assert.equal(claimAd(S, D1, 'coins', id(1)).ok, true);
  assert.deepEqual(claimAd(S, D1, 'coins', id(1)), { ok: false, why: 'dup' });
  assert.equal(S.tapAds.n.coins, 1);
  // the same id on another placement is a different receipt
  assert.equal(claimAd(S, D1, 'card', id(1)).ok, true);
});

test('turning the clock back does not reopen the caps', () => {
  const S = {}; const cap = AD_RULES.coins.daily;
  for (let i = 0; i < cap; i++) claimAd(S, D1, 'coins', id(i));
  assert.equal(adsLeft(S, D0, 'coins'), 0);
  assert.deepEqual(claimAd(S, D0, 'coins', id(50)), { ok: false, why: 'cap' });
});

test('bad input is refused, broken records are repaired', () => {
  assert.equal(claimAd({}, 'yesterday', 'coins', id(1)).why, 'day');
  assert.equal(claimAd({}, D1, 'nope', id(1)).why, 'rule');
  assert.equal(claimAd({}, D1, 'coins', 'x').why, 'id');
  assert.equal(validWatchId('a b c d e f g h'), false);
  const S = { tapAds: { day: 7, n: { coins: -3, card: 'x', books: 1 }, rc: 'no' } };
  const s = adState(S);
  assert.deepEqual(s.n, { books: 1 }); assert.deepEqual(s.rc, []); assert.equal(s.day, '');
  assert.equal(adState({ tapAds: [] }).rc.length, 0);
});

test('receipts stay bounded', () => {
  const S = {};
  for (let d = 1; d <= 60; d++) { const day = `2027-01-${String(d % 28 + 1).padStart(2, '0')}`; S.tapAds && (S.tapAds.day = ''); for (let i = 0; i < 6; i++) claimAd(S, day, 'coins', id(d * 10 + i)); }
  assert.ok(S.tapAds.rc.length <= 200);
});

test('shop gifts: coins grow with the best stage and stop at 40 stages', () => {
  assert.deepEqual(shopGift('coins', 0), { coins: 1500 });
  assert.deepEqual(shopGift('coins', 10), { coins: 5500 });
  assert.deepEqual(shopGift('coins', 99), shopGift('coins', 40));
  assert.deepEqual(shopGift('coins', 'x'), { coins: 1500 });
  assert.deepEqual(shopGift('xbooks', 3), { xbooks: 2 });
  assert.deepEqual(shopGift('books', 3), { books: 1 });
  assert.deepEqual(shopGift('card', 3), { cards: 1 });
  assert.equal(shopGift('starter', 3), null);
  for (const k of SHOP_KEYS) assert.ok(AD_RULES[k], k);
});

test('results double gives the run coins once, nothing for an empty run', () => {
  assert.deepEqual(doubleGift(1234.7), { coins: 1234 });
  assert.equal(doubleGift(0), null); assert.equal(doubleGift(-5), null); assert.equal(doubleGift(NaN), null);
});

test('free week and quests cover every item the App Store used to sell', () => {
  const got = { coins: 0, xbooks: 0, books: 0, cards: 0 };
  for (const R of TAP_DAILY) for (const k in got) got[k] += R[k] || 0;
  assert.equal(TAP_DAILY.length, 7);
  assert.ok(got.coins > 0 && got.xbooks > 0 && got.books > 0 && got.cards > 0, JSON.stringify(got));
  assert.deepEqual(questExtra('boss'), { xbooks: 1, books: 1 });
  assert.deepEqual(questExtra('mini'), { xbooks: 1 });
});

test('a day of shop videos stays a top-up (upper bound at stage 20)', () => {
  const m = maxShopPerDay(20);
  assert.deepEqual(m, { coins: 6 * 9500, xbooks: 6, books: 2, cards: 2 });
  // the last 10 blade tiers cost 250k-2M each (8.43M together): a full day of coin videos is under 7% of that
  assert.ok(m.coins < 0.07 * 8430000);
});
