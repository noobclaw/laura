// Rewarded-video rules for the TapTap mini-game edition (H5). Pure data and checks, no platform code, so the
// native app and web preview can import it without pulling in anything ad related.
//
// Every reward is opt-in: the player taps a button, watches to the end, then gets a small grant. Daily caps keep
// videos a top-up, not the main way to play. Counting is per local date, the same calendar as daily check-in.
export const AD_TOOL_KINDS = Object.freeze(['sweep', 'return', 'scan', 'rub', 'bay', 'tray']);

export const AD_PLACEMENTS = Object.freeze({
  // Out of energy on the level map: one energy per video.
  energy: Object.freeze({ daily: 5 }),
  // A tool (or a lost-round rescue) with an empty wallet: one of that tool per video.
  tool: Object.freeze({ daily: 6 }),
  // Videos toward a supply pack in the shop (see AD_PACK_COST).
  shop: Object.freeze({ daily: 12 }),
  // Douyin mini-game: opening the game from the Douyin sidebar (侧边栏复访) once a day. Not a video; it shares
  // the receipt and daily-cap bookkeeping so a repeated launch event grants nothing.
  sidebar: Object.freeze({ daily: 1 }),
});

export const AD_RECEIPT_PREFIX = 'ad:';
// Daily gift for entering from the Douyin sidebar: small, like one day of check-in.
export const SIDEBAR_REWARD = Object.freeze({ stamina: 1, scan: 1 });

export function adContents(placement, kind) {
  if (placement === 'energy') return { stamina: 1 };
  if (placement === 'tool' && AD_TOOL_KINDS.includes(kind)) return { [kind]: 1 };
  if (placement === 'sidebar') return { ...SIDEBAR_REWARD };
  return null;
}

// Receipt for one finished video. watchId must be unique per video so a repeated callback grants nothing.
export function adReceipt(dateKey, placement, watchId) {
  return `${AD_RECEIPT_PREFIX}${dateKey}:${placement}:${watchId}`;
}

export function adsWatched(receipts, dateKey, placement) {
  const prefix = `${AD_RECEIPT_PREFIX}${dateKey}:${placement}:`;
  return (receipts ?? []).filter(receipt => receipt.startsWith(prefix)).length;
}

export function adsLeft(receipts, dateKey, placement) {
  const rule = AD_PLACEMENTS[placement];
  return rule ? Math.max(0, rule.daily - adsWatched(receipts, dateKey, placement)) : 0;
}

export const validDateKey = key => typeof key === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(key);
export const validWatchId = id => typeof id === 'string' && /^[A-Za-z0-9-]{8,64}$/.test(id);

// Supply packs paid with videos (TapTap edition, 2026-12): the App Store packs, but each costs a number of
// finished videos instead of money. Progress is kept per pack and never expires, so a pack can be earned over
// several days; shop videos still have their own daily cap. Per video the packs give about 2–3 items, more than
// the 1 item of a single tool video, so saving up is worth it. Space items (bay, tray) are the strongest, so
// that pack is the dearest per item.
export const AD_PACK_COST = Object.freeze({
  'cozy.toolbox.welcome': 3, // 8 tools, once
  'cozy.toolbox.helpers': 10, // 29 tools
  'cozy.space.bundle': 4, // 3 + 3 space items
  'cozy.energy.refill': 3, // 5 energy
});
export const adPackCost = productId => AD_PACK_COST[productId] ?? 0;
export function adPackProgress(record, productId) {
  const n = record?.adPacks?.[productId];
  return Number.isInteger(n) && n >= 0 && n < adPackCost(productId) ? n : 0;
}
