// Bridge from the web game to the native app shell (C-19): store, review prompt, share sheet.
// The shell exposes window.CozyNative.postMessage(json) and answers with a 'cozy-native-result' event.
// A finished purchase arrives as a 'cozy-native-purchase' event (also for purchases completed while the app was
// closed); the game grants it and then tells the shell to finish the transaction, so a paid item is never lost.
export function createNativeBridge(host = globalThis) {
  let serial = 0;
  const available = () => typeof host.CozyNative?.postMessage === 'function';
  function call(action, payload = {}, timeout = 120000) {
    if (!available()) return Promise.reject(Error('unavailable'));
    const id = String(++serial);
    return new Promise((resolve, reject) => {
      const done = event => {
        if (event.detail?.id !== id) return;
        cleanup();
        event.detail.ok ? resolve(event.detail.data ?? null) : reject(Error(event.detail.code ?? 'failed'));
      };
      const timer = host.setTimeout(() => { cleanup(); reject(Error('timeout')); }, timeout);
      function cleanup() { host.clearTimeout(timer); host.removeEventListener('cozy-native-result', done); }
      host.addEventListener('cozy-native-result', done);
      try { host.CozyNative.postMessage(JSON.stringify({ id, action, ...payload })); } catch (error) { cleanup(); reject(error); }
    });
  }
  return {
    available,
    // -> Map(productId -> { displayPrice, available })
    async products(ids) {
      const list = await call('products', { ids }, 30000);
      return new Map((list ?? []).filter(x => typeof x?.id === 'string' && typeof x.price === 'string' && x.price).map(x => [x.id, { displayPrice: x.price, available: true }]));
    },
    buy: productId => call('buy', { productId }, 600000),
    finish: transactionId => call('finish', { transactionId }, 30000),
    onPurchase(handler) {
      const listener = event => { const d = event.detail; if (typeof d?.productId === 'string' && typeof d?.transactionId === 'string' && d.transactionId) handler(d); };
      host.addEventListener('cozy-native-purchase', listener);
      return () => host.removeEventListener('cozy-native-purchase', listener);
    },
    review: () => call('review', {}, 15000),
    openStorePage: () => call('storePage', {}, 15000),
    share: text => call('share', { text: String(text).slice(0, 500) }, 60000),
  };
}
// When to show the system rating prompt: after a 3-star win from level 6 on, at most once every 30 days,
// never after a loss. No "do you like the game?" question first (store rules).
export const REVIEW_GAP_MS = 30 * 24 * 3600 * 1000;
export function shouldAskReview({ stars, number, lastAskedAt, now }) {
  return stars === 3 && number >= 6 && (!Number.isFinite(lastAskedAt) || now - lastAskedAt >= REVIEW_GAP_MS);
}
