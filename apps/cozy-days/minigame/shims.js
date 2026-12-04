// Small stand-ins for browser APIs the shared game code expects but a mini-game runtime (Douyin `tt`, WeChat `wx`)
// may lack. The runtime is a bare JavaScript engine plus the platform object: no DOM, no structuredClone, and on some
// Android builds no Intl. Each shim is installed only when the real thing is missing, so behaviour on a full engine
// (and in the Node test harness) is unchanged.
const root = globalThis;

if (typeof root.structuredClone !== 'function') {
  const clone = (value, seen) => {
    if (value === null || typeof value !== 'object') return value;
    if (seen.has(value)) return seen.get(value);
    let copy;
    if (Array.isArray(value)) {
      copy = new Array(value.length);
      seen.set(value, copy);
      for (let i = 0; i < value.length; i++) copy[i] = clone(value[i], seen);
      return copy;
    }
    if (value instanceof Date) return new Date(value.getTime());
    if (value instanceof Map) {
      copy = new Map();
      seen.set(value, copy);
      for (const [k, v] of value) copy.set(clone(k, seen), clone(v, seen));
      return copy;
    }
    if (value instanceof Set) {
      copy = new Set();
      seen.set(value, copy);
      for (const v of value) copy.add(clone(v, seen));
      return copy;
    }
    if (ArrayBuffer.isView(value)) return value.slice();
    if (value instanceof ArrayBuffer) return value.slice(0);
    copy = {};
    seen.set(value, copy);
    for (const key of Object.keys(value)) copy[key] = clone(value[key], seen);
    return copy;
  };
  root.structuredClone = value => clone(value, new Map());
}

if (!root.crypto) root.crypto = {};
if (typeof root.crypto.randomUUID !== 'function') {
  // Ids for rounds and rewarded-video receipts; uniqueness matters, secrecy does not.
  root.crypto.randomUUID = () => {
    const bytes = new Uint8Array(16);
    if (typeof root.crypto.getRandomValues === 'function') root.crypto.getRandomValues(bytes);
    else for (let i = 0; i < 16; i++) bytes[i] = Math.floor(Math.random() * 256);
    bytes[6] = bytes[6] & 15 | 64;
    bytes[8] = bytes[8] & 63 | 128;
    const hex = Array.from(bytes, b => (b + 256).toString(16).slice(1)).join('');
    return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
  };
}

if (typeof root.atob !== 'function') {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  root.atob = text => {
    const input = String(text).replace(/[\s=]+/g, '');
    let output = '', buffer = 0, bits = 0;
    for (const char of input) {
      const value = alphabet.indexOf(char);
      if (value < 0) throw new Error('Invalid base64');
      buffer = buffer << 6 | value;
      bits += 6;
      if (bits >= 8) {
        bits -= 8;
        output += String.fromCharCode(buffer >> bits & 255);
      }
    }
    return output;
  };
}

if (!root.performance) root.performance = {};
if (typeof root.performance.now !== 'function') {
  const start = Date.now();
  root.performance.now = () => Date.now() - start;
}

// Intl: the game uses NumberFormat (plain digits, no grouping) and DateTimeFormat for the player's time zone. Without
// Intl the time zone is passed as a fixed offset instead (see zoneForCalendar in platform.js), so only the bits
// below are needed.
if (typeof root.Intl !== 'object' || typeof root.Intl?.NumberFormat !== 'function') {
  class NumberFormat {
    constructor(_locale, options = {}) { this.grouping = options.useGrouping !== false; }
    format(n) {
      const text = String(n);
      return this.grouping ? text.replace(/\B(?=(\d{3})+(?!\d))/g, ',') : text;
    }
  }
  class DateTimeFormat {
    resolvedOptions() { return { timeZone: undefined }; }
  }
  root.Intl = { ...(root.Intl ?? {}), NumberFormat, DateTimeFormat };
}

// Is Intl able to convert to a named time zone? (Some trimmed engines ship Intl without time zone data.)
export function intlTimeZones() {
  try {
    const zone = Intl.DateTimeFormat().resolvedOptions().timeZone;
    if (!zone) return null;
    const parts = new Intl.DateTimeFormat('en-GB', { timeZone: zone, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' }).formatToParts(0);
    return parts.some(part => part.type === 'year') ? zone : null;
  } catch {
    return null;
  }
}
