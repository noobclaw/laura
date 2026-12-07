// Fallbacks for older Android WebViews (TapTap on phones whose system WebView is Chrome < 98).
// Imported first by examples/play.js; every fallback is installed only when the browser lacks the feature.
// Missing structuredClone stopped the game at boot ("structuredClone is not defined" on the loading screen).

const g = globalThis;

if (typeof g.structuredClone !== 'function') {
  const clone = (value, seen) => {
    if (value === null || typeof value !== 'object') return value;
    if (seen.has(value)) return seen.get(value);
    if (value instanceof Date) return new Date(value.getTime());
    if (value instanceof RegExp) return new RegExp(value.source, value.flags);
    if (ArrayBuffer.isView(value)) return value.slice();
    if (value instanceof ArrayBuffer) return value.slice(0);
    if (value instanceof Map) {
      const out = new Map(); seen.set(value, out);
      value.forEach((v, k) => out.set(clone(k, seen), clone(v, seen)));
      return out;
    }
    if (value instanceof Set) {
      const out = new Set(); seen.set(value, out);
      value.forEach(v => out.add(clone(v, seen)));
      return out;
    }
    const out = Array.isArray(value) ? [] : {};
    seen.set(value, out);
    for (const key of Object.keys(value)) out[key] = clone(value[key], seen);
    return out;
  };
  g.structuredClone = value => clone(value, new Map());
}

if (g.crypto && typeof g.crypto.randomUUID !== 'function') {
  // randomUUID also needs a secure context; the H5 container may serve the page over plain http.
  const uuid = () => {
    const b = new Uint8Array(16);
    if (typeof g.crypto.getRandomValues === 'function') g.crypto.getRandomValues(b);
    else for (let i = 0; i < 16; i++) b[i] = Math.floor(Math.random() * 256);
    b[6] = (b[6] & 0x0f) | 0x40; b[8] = (b[8] & 0x3f) | 0x80;
    const h = [...b].map(x => x.toString(16).padStart(2, '0')).join('');
    return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
  };
  try { Object.defineProperty(g.crypto, 'randomUUID', { value: uuid, configurable: true }); } catch { /* read-only crypto */ }
}

if (typeof Object.hasOwn !== 'function')
  Object.defineProperty(Object, 'hasOwn', { value: (o, k) => Object.prototype.hasOwnProperty.call(o, k), configurable: true, writable: true });

for (const C of [Array, String, Int8Array, Uint8Array, Uint8ClampedArray, Int16Array, Uint16Array, Int32Array, Uint32Array, Float32Array, Float64Array])
  if (C && typeof C.prototype.at !== 'function')
    Object.defineProperty(C.prototype, 'at', {
      value(n) { n = Math.trunc(n) || 0; if (n < 0) n += this.length; return n < 0 || n >= this.length ? undefined : this[n]; },
      configurable: true, writable: true,
    });

if (typeof g.requestIdleCallback !== 'function')
  g.requestIdleCallback = fn => setTimeout(() => fn({ didTimeout: false, timeRemaining: () => 0 }), 1);
