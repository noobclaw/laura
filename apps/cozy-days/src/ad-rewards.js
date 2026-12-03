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
});

export const AD_RECEIPT_PREFIX = 'ad:';

export function adContents(placement, kind) {
  if (placement === 'energy') return { stamina: 1 };
  if (placement === 'tool' && AD_TOOL_KINDS.includes(kind)) return { [kind]: 1 };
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
