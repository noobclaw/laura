// Pure helpers for the desktop shell, kept free of Electron so `node --test` can cover them.
const DEFAULT_STATE = Object.freeze({ width: 1280, height: 800, fullscreen: false });
const MIN = Object.freeze({ width: 540, height: 600 });

function sanitizeWindowState(raw) {
  const state = { ...DEFAULT_STATE };
  if (!raw || typeof raw !== 'object') return state;
  const size = (value, min) => Number.isFinite(value) && value >= min && value <= 16384 ? Math.round(value) : null;
  const width = size(raw.width, MIN.width), height = size(raw.height, MIN.height);
  if (width && height) Object.assign(state, { width, height });
  for (const axis of ['x', 'y']) if (Number.isFinite(raw[axis]) && Math.abs(raw[axis]) <= 32768) state[axis] = Math.round(raw[axis]);
  if (!('x' in state) || !('y' in state)) { delete state.x; delete state.y; }
  state.fullscreen = raw.fullscreen === true;
  return state;
}

// A saved position is only reused when the window title bar would land on a connected display.
function visibleOn(state, displays) {
  if (!('x' in state)) return false;
  return displays.some(({ x, y, width, height }) =>
    state.x + 80 > x && state.x < x + width - 80 && state.y >= y && state.y < y + height - 40);
}

function isFullscreenShortcut(input, platform) {
  if (input.type !== 'keyDown') return false;
  if (input.key === 'F11' && platform !== 'darwin') return true;
  return input.key === 'Enter' && input.alt && !input.control && !input.meta && platform !== 'darwin';
}

module.exports = { DEFAULT_STATE, MIN, sanitizeWindowState, visibleOn, isFullscreenShortcut };
