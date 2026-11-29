export const SHOP_PRODUCTS = Object.freeze([
  Object.freeze({
    id: 'cozy.toolbox.welcome',
    unlock: 5,
    kind: 'starter',
    once: true, // a one-time welcome offer (C-21)
    contents: Object.freeze({
      sweep: 2,
      return: 2,
      scan: 3,
      rub: 1
    })
  }),
  Object.freeze({
    id: 'cozy.toolbox.helpers',
    unlock: 9,
    kind: 'helpers',
    contents: Object.freeze({
      // C-21: 29 tools, so the larger pack is cheaper per tool than the welcome pack (was 5/5/5/3).
      sweep: 8,
      return: 8,
      scan: 8,
      rub: 5
    })
  }),
  Object.freeze({
    id: 'cozy.space.bundle',
    unlock: 5, // C-21: the lost-round rescue offers a tray slot from level 5
    kind: 'spacePack',
    contents: Object.freeze({
      bay: 3,
      tray: 3
    })
  }),
  Object.freeze({
    id: 'cozy.energy.refill',
    unlock: 8,
    kind: 'energyPack',
    contents: Object.freeze({
      stamina: 5
    })
  })
]);
export const ownedMark = id => `product:${id}`;
// receipts: the player's receipt list; a one-time product that was bought is no longer offered.
export function shopProducts(frontier, kind, receipts = []) {
  return SHOP_PRODUCTS.filter(product => frontier >= product.unlock && (!kind || (product.contents[kind] ?? 0) > 0) && !(product.once && receipts.includes(ownedMark(product.id))));
}
// The Web preview has no payment gateway. Only a connected storefront may supply localized prices.
export function productPresentation(product, storefront) {
  const offer = storefront?.get(product.id);
  return {
    ...product,
    displayPrice: offer?.displayPrice ?? null,
    purchasable: Boolean(offer?.available && offer?.displayPrice)
  };
}

// Free tools (C-21): the first clear of every fifth level from level 10 gives one tool, in rotation.
// Hints come up twice as often; Erase is not part of the level gifts.
const GIFT_ROTATION = ['scan', 'return', 'scan', 'sweep'];
export function stageGift(number) {
  return Number.isInteger(number) && number >= 10 && number % 5 === 0 ? GIFT_ROTATION[(number / 5) % GIFT_ROTATION.length] : null;
}

// Daily check-in (C-22): a seven-day cycle. A missed day does not reset anything; the next visit continues the cycle.
// Kept small on purpose so free gifts give a taste without replacing purchases: 4 tools and 4 energy a week,
// mostly hints; Erase and the tray/request slots (the rescue items) are never given away here.
export const DAILY_REWARDS = Object.freeze([
  Object.freeze({ scan: 1 }),
  Object.freeze({ stamina: 1 }),
  Object.freeze({ return: 1 }),
  Object.freeze({ stamina: 1 }),
  Object.freeze({ scan: 1 }),
  Object.freeze({ stamina: 2 }),
  Object.freeze({ sweep: 1 })
]);
// Completing an album page (6 photos) gives one tool, in rotation.
const ALBUM_ROTATION = ['rub', 'sweep', 'return', 'scan'];
export const albumGift = photo => Number.isInteger(photo) && photo > 0 && photo % 6 === 0 ? ALBUM_ROTATION[(photo / 6) % ALBUM_ROTATION.length] : null;
