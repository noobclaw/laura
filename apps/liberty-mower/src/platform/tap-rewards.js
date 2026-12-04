// TapTap mini-game edition: rewarded-video rules and the free sources that replace the App Store items.
// Pure data and checks, no DOM and no `tap`: host-taptap.js and the node tests import this file.
//
// Every video is opt-in (the player taps a "watch" button), pays only when the host reports the video was watched to
// the end, and has a per-day cap. The cap check, the grant and the receipt happen in one save, so a repeated callback
// or a second tap cannot grant twice. Days are local calendar days (YYYY-MM-DD), the same calendar as daily check-in.

export const AD_RULES = Object.freeze({
  revive: Object.freeze({ daily: 3 }),   // hero down: revive once per run without a card
  double: Object.freeze({ daily: 5 }),   // results: the coins of this run once more
  coins: Object.freeze({ daily: 6 }),    // shop: coins, amount grows with the best stage
  xbooks: Object.freeze({ daily: 3 }),   // shop: 2 hero XP books
  books: Object.freeze({ daily: 2 }),    // shop: 1 skill book
  card: Object.freeze({ daily: 2 }),     // shop: 1 revive card
});

// What a shop video gives. Coins: 1,500 + 400 per stage of the best run, at most 40 stages counted (17,500).
export function shopGift(key, best) {
  const b = Math.max(0, Math.min(40, Math.floor(Number(best) || 0)));
  if (key === 'coins') return { coins: 1500 + 400 * b };
  if (key === 'xbooks') return { xbooks: 2 };
  if (key === 'books') return { books: 1 };
  if (key === 'card') return { cards: 1 };
  return null;
}
export const SHOP_KEYS = Object.freeze(['coins', 'xbooks', 'books', 'card']);

// Daily check-in on TapTap: the App Store edition's week plus what the paid packs used to give
// (XP books on days 2 and 6, a skill book on day 4, a second revive card on day 7).
export const TAP_DAILY = Object.freeze([
  { coins: 1000 },
  { items: { leg: 2 }, xbooks: 2 },
  { coins: 2000 },
  { items: { shd: 1, mag: 1 }, books: 1 },
  { coins: 3000 },
  { items: { bomb: 1, leg: 2 }, xbooks: 2 },
  { cards: 2 },
]);

// Quests on TapTap: each claim also gives XP books; boss quests also give a skill book.
export function questExtra(k) { return k === 'boss' ? { xbooks: 1, books: 1 } : { xbooks: 1 }; }

export const validDay = d => typeof d === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(d);
export const validWatchId = id => typeof id === 'string' && /^[A-Za-z0-9-]{8,64}$/.test(id);

// The ad record kept in the save (STORE.tapAds). Repairs a missing or broken record instead of throwing.
export function adState(store) {
  let s = store.tapAds;
  if (!s || typeof s !== 'object' || Array.isArray(s)) s = store.tapAds = {};
  if (!validDay(s.day)) s.day = '';
  if (!s.n || typeof s.n !== 'object') s.n = {};
  if (!Array.isArray(s.rc)) s.rc = [];
  for (const k of Object.keys(s.n)) if (!(Number.isInteger(s.n[k]) && s.n[k] >= 0)) delete s.n[k];
  return s;
}

// Counts reset when the calendar day moves forward. A clock moved backwards keeps the later day's counts,
// so turning the clock back cannot reopen today's caps.
function roll(s, day) { if (day > s.day) { s.day = day; s.n = {}; } }

export function adsLeft(store, day, key) {
  const rule = AD_RULES[key]; if (!rule || !validDay(day)) return 0;
  const s = adState(store); roll(s, day);
  return Math.max(0, rule.daily - (s.n[key] || 0));
}

// Record one finished video. Returns { ok: true } or { ok: false, why: 'rule' | 'day' | 'id' | 'cap' | 'dup' }.
// The caller grants the reward only when ok is true, and saves once after both.
export function claimAd(store, day, key, watchId) {
  const rule = AD_RULES[key]; if (!rule) return { ok: false, why: 'rule' };
  if (!validDay(day)) return { ok: false, why: 'day' };
  if (!validWatchId(watchId)) return { ok: false, why: 'id' };
  const s = adState(store); roll(s, day);
  const receipt = key + ':' + watchId;
  if (s.rc.includes(receipt)) return { ok: false, why: 'dup' };
  if ((s.n[key] || 0) >= rule.daily) return { ok: false, why: 'cap' };
  s.n[key] = (s.n[key] || 0) + 1;
  s.rc.push(receipt); if (s.rc.length > 200) s.rc.splice(0, s.rc.length - 200);
  return { ok: true };
}

// Reward of the results video: the coins this run put in the wallet, once per results screen.
export function doubleGift(coins) { const c = Math.max(0, Math.floor(Number(coins) || 0)); return c > 0 ? { coins: c } : null; }

// Upper bound of what one day of videos can give at a given best stage (used by tests and the economy sim).
export function maxShopPerDay(best) {
  const out = { coins: 0, xbooks: 0, books: 0, cards: 0 };
  for (const k of SHOP_KEYS) { const g = shopGift(k, best); for (const r in g) out[r] += g[r] * AD_RULES[k].daily; }
  return out;
}
