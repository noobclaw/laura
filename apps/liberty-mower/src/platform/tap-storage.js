// TapTap mini-game edition: the save lives in tap storage (tap.setStorageSync / getStorageSync) and is mirrored in
// localStorage, because a WebView can lose localStorage. No DOM: host boot code and the node tests import this file.
//
// - Every write goes to localStorage and to tap storage; the tap copy is read back and compared. A failed or
//   different read-back is retried once; if it still fails, the key is marked dirty in localStorage so the next start
//   trusts the local copy instead of an older tap copy.
// - One tap key holds at most CHUNK characters (the host allows about 1 MB per key; 900 KB leaves room). A larger
//   value (many save slots) is split into `<key>#0`, `<key>#1`, … and `<key>` holds a small header.
// - On start, restore() copies tap storage back into localStorage before the game reads its save, and moves a save
//   that exists only in localStorage (played before the mirror existed) into tap storage. Save slots live inside the
//   one save (STORE.saves), so every slot moves with it.

export const KEYS = Object.freeze(['lmo_save', 'spin_lang']);
export const CHUNK = 900 * 1024;
const DIRTY = 'spin_tap_dirty';
const HEAD = '\u0001chunks:';

function tget(tap, k) { try { const v = tap.getStorageSync(k); return typeof v === 'string' ? v : v == null ? '' : String(v); } catch (e) { return null; } }
function tset(tap, k, v) { try { tap.setStorageSync(k, v); return true; } catch (e) { return false; } }
function tdel(tap, k) { try { if (tap.removeStorageSync) tap.removeStorageSync(k); } catch (e) { } }

// Read a key back from tap storage, joining chunks. '' when missing, null when the host failed.
export function tapRead(tap, k) {
  const v = tget(tap, k); if (v === null) return null;
  if (!v.startsWith(HEAD)) return v;
  const n = parseInt(v.slice(HEAD.length), 10); if (!(n > 0 && n < 64)) return null;
  let out = ''; for (let i = 0; i < n; i++) { const c = tget(tap, k + '#' + i); if (c === null || c === '') return null; out += c; }
  return out;
}

// Write a key to tap storage and verify it by reading back. Returns true when the read-back matches.
export function tapWrite(tap, k, v) {
  v = String(v);
  const once = () => {
    if (v.length <= CHUNK) { if (!tset(tap, k, v)) return false; }
    else {
      const n = Math.ceil(v.length / CHUNK);
      for (let i = 0; i < n; i++) if (!tset(tap, k + '#' + i, v.slice(i * CHUNK, (i + 1) * CHUNK))) return false;
      if (!tset(tap, k, HEAD + n)) return false;
    }
    return tapRead(tap, k) === v;
  };
  return once() || once();
}

function dirtyList(ls) { try { return JSON.parse(ls.getItem(DIRTY) || '[]') || []; } catch (e) { return []; } }
function setDirty(ls, k, on) { const d = dirtyList(ls).filter(x => x !== k); if (on) d.push(k); try { d.length ? ls.setItem(DIRTY, JSON.stringify(d)) : ls.removeItem(DIRTY); } catch (e) { } }

// Start of the game, before anything reads localStorage. Returns a report for the smoke test.
export function restore(tap, ls) {
  const rep = { restored: [], migrated: [], kept: [], failed: [] };
  if (!tap || typeof tap.getStorageSync !== 'function') return rep;
  const dirty = dirtyList(ls);
  for (const k of KEYS) {
    const local = ls.getItem(k), remote = tapRead(tap, k);
    if (local !== null && dirty.includes(k)) { if (tapWrite(tap, k, local)) { setDirty(ls, k, false); rep.migrated.push(k); } else rep.failed.push(k); continue; }
    if (remote) { if (remote !== local) { ls.setItem(k, remote); rep.restored.push(k); } else rep.kept.push(k); continue; }
    if (local !== null) { if (tapWrite(tap, k, local)) rep.migrated.push(k); else { setDirty(ls, k, true); rep.failed.push(k); } }
  }
  return rep;
}

// Mirror every later write of KEYS into tap storage. `proto` is Storage.prototype (or a fake in tests).
export function mirror(tap, ls, proto, onFail) {
  const rawSet = proto.setItem, rawRemove = proto.removeItem;
  proto.setItem = function (k, v) {
    rawSet.call(this, k, v);
    if (this === ls && KEYS.includes(k) && tap && tap.setStorageSync) {
      const ok = tapWrite(tap, k, v); setDirty(ls, k, !ok); if (!ok && onFail) onFail(k);
    }
  };
  proto.removeItem = function (k) {
    rawRemove.call(this, k);
    if (this === ls && KEYS.includes(k) && tap) { const head = tget(tap, k); if (head && head.startsWith(HEAD)) { const n = parseInt(head.slice(HEAD.length), 10); for (let i = 0; i < n; i++) tdel(tap, k + '#' + i); } tdel(tap, k); }
  };
  return () => { proto.setItem = rawSet; proto.removeItem = rawRemove; };
}
