import test from 'node:test';
import assert from 'node:assert/strict';
import { KEYS, CHUNK, tapRead, tapWrite, restore, mirror } from '../../src/platform/tap-storage.js';

function fakeTap(opts = {}) {
  const store = new Map(); let writes = 0;
  return {
    store, get writes() { return writes; },
    getStorageSync: k => store.has(k) ? store.get(k) : '',
    setStorageSync: (k, v) => { writes++; if (opts.fail) throw new Error('full'); if (opts.limit && String(v).length > opts.limit) throw new Error('too big'); store.set(k, opts.corrupt ? String(v).slice(1) : String(v)); },
    removeStorageSync: k => store.delete(k),
  };
}
class FakeStorage { constructor() { this.m = new Map(); } getItem(k) { return this.m.has(k) ? this.m.get(k) : null; } setItem(k, v) { this.m.set(k, String(v)); } removeItem(k) { this.m.delete(k); } }

test('write then read back', () => {
  const t = fakeTap();
  assert.equal(tapWrite(t, 'lmo_save', '{"coins":5}'), true);
  assert.equal(tapRead(t, 'lmo_save'), '{"coins":5}');
  assert.equal(tapRead(t, 'missing'), '');
});

test('a big save (many slots) is split into chunks under the per-key limit and joined back', () => {
  const t = fakeTap({ limit: CHUNK });
  const saves = Array.from({ length: 6 }, (_, i) => ({ id: i + 1, seg: i, blob: 'x'.repeat(400 * 1024) }));
  const v = JSON.stringify({ coins: 1, saves });
  assert.ok(v.length > 2 * CHUNK);
  assert.equal(tapWrite(t, 'lmo_save', v), true);
  for (const [k, val] of t.store) assert.ok(val.length <= CHUNK, k);
  assert.equal(JSON.parse(tapRead(t, 'lmo_save')).saves.length, 6);
});

test('a write the host loses or changes is reported as failed', () => {
  assert.equal(tapWrite(fakeTap({ fail: true }), 'lmo_save', 'abc'), false);
  assert.equal(tapWrite(fakeTap({ corrupt: true }), 'lmo_save', 'abc'), false);
});

test('restore: tap copy comes back after the WebView lost localStorage', () => {
  const t = fakeTap(); tapWrite(t, 'lmo_save', '{"coins":77,"saves":[{"id":1},{"id":2}]}'); tapWrite(t, 'spin_lang', 'zh-Hans');
  const ls = new FakeStorage();
  const r = restore(t, ls);
  assert.deepEqual(r.restored.sort(), ['lmo_save', 'spin_lang']);
  assert.equal(JSON.parse(ls.getItem('lmo_save')).saves.length, 2);
});

test('restore: a save that only exists in localStorage moves into tap storage', () => {
  const t = fakeTap(), ls = new FakeStorage(); ls.setItem('lmo_save', '{"coins":9}');
  const r = restore(t, ls);
  assert.deepEqual(r.migrated, ['lmo_save']);
  assert.equal(tapRead(t, 'lmo_save'), '{"coins":9}');
});

test('restore: after a failed mirror write, the newer local copy wins over the old tap copy', () => {
  const t = fakeTap(), ls = new FakeStorage(), proto = FakeStorage.prototype;
  tapWrite(t, 'lmo_save', '{"coins":1}'); ls.setItem('lmo_save', '{"coins":1}');
  t.setStorageSync = () => { throw new Error('quota'); };
  const undo = mirror(t, ls, proto); ls.setItem('lmo_save', '{"coins":2}'); undo();
  assert.match(ls.getItem('spin_tap_dirty'), /lmo_save/);
  const ok = fakeTap(); ok.store = t.store; ok.getStorageSync = k => t.store.has(k) ? t.store.get(k) : ''; ok.setStorageSync = (k, v) => t.store.set(k, v);
  const r = restore(ok, ls);
  assert.deepEqual(r.migrated, ['lmo_save']);
  assert.equal(tapRead(ok, 'lmo_save'), '{"coins":2}');
  assert.equal(ls.getItem('spin_tap_dirty'), null);
});

test('mirror: every save write reaches tap storage, other keys do not', () => {
  const t = fakeTap(), ls = new FakeStorage(), proto = FakeStorage.prototype;
  const undo = mirror(t, ls, proto);
  ls.setItem('lmo_save', '{"coins":3}'); ls.setItem('other', 'x'); ls.removeItem('spin_lang');
  undo();
  assert.equal(tapRead(t, 'lmo_save'), '{"coins":3}');
  assert.equal(t.store.has('other'), false);
  assert.deepEqual([...KEYS], ['lmo_save', 'spin_lang']);
});

test('no tap host: restore is a no-op', () => {
  assert.deepEqual(restore(undefined, new FakeStorage()), { restored: [], migrated: [], kept: [], failed: [] });
});
