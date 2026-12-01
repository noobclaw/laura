const test = require('node:test');
const assert = require('node:assert/strict');
const {sanitizeWindowState, visibleOn, isFullscreenShortcut, DEFAULT_STATE} = require('../window-state.cjs');

test('bad or missing window state falls back to defaults', () => {
  for (const raw of [null, 'x', {}, {width: NaN, height: 900}, {width: 100, height: 100}, {width: 1e9, height: 800}])
    assert.deepEqual(sanitizeWindowState(raw), {...DEFAULT_STATE});
});
test('valid state is kept and rounded; position needs both axes', () => {
  assert.deepEqual(sanitizeWindowState({width: 1600.4, height: 900, x: 10, y: 20, fullscreen: true}), {width: 1600, height: 900, x: 10, y: 20, fullscreen: true});
  assert.equal('x' in sanitizeWindowState({width: 1600, height: 900, x: 10}), false);
  assert.equal(sanitizeWindowState({fullscreen: 'yes'}).fullscreen, false);
});
test('saved position on a disconnected monitor is not reused', () => {
  const displays = [{x: 0, y: 0, width: 1920, height: 1040}];
  assert.equal(visibleOn({x: 100, y: 100}, displays), true);
  assert.equal(visibleOn({x: 2500, y: 100}, displays), false);
  assert.equal(visibleOn({x: 100, y: -300}, displays), false);
  assert.equal(visibleOn({width: 1, height: 1}, displays), false);
});
test('F11 and Alt+Enter toggle full screen on Windows only', () => {
  const key = (k, extra = {}) => ({type: 'keyDown', key: k, alt: false, control: false, meta: false, ...extra});
  assert.equal(isFullscreenShortcut(key('F11'), 'win32'), true);
  assert.equal(isFullscreenShortcut(key('Enter', {alt: true}), 'win32'), true);
  assert.equal(isFullscreenShortcut(key('Enter'), 'win32'), false);
  assert.equal(isFullscreenShortcut({...key('F11'), type: 'keyUp'}, 'win32'), false);
  assert.equal(isFullscreenShortcut(key('F11'), 'darwin'), false);
});
