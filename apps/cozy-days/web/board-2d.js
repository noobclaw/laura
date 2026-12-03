// 2D canvas board for the TapTap H5 mini-game (2026-12-02).
//
// The round is flat sprites on a room picture, so the TapTap package draws it with a plain 2D canvas instead of
// three.js + React + Rapier (web/scenes.jsx). That keeps about 3 MB of script, the WebGL start-up and the texture
// uploads out of the package. The build swaps this module in for scenes.jsx (web/build-taptap.mjs), so it exports
// the same names with the same contract as scenes.jsx: attachThreeBoard(host, options) → { draw, project, burst,
// toggleZoom, metrics, dispose }, and attachPacking (the home toy box, which the TapTap light tier never shows).
//
// Layout follows scenes.jsx: same camera frame (playFrameFor + viewTransform with magnification and pan), the room
// fitted like RoomBackdrop/roomFrame, furniture and sprites with the same soft offset shadows, sprites stacked by
// id, the yellow/white hint outline, and pointer picking with the same touch radii. Sparks are a simple 2D burst.
import { playFrameFor, viewTransform, worldToScreen, screenToWorld } from '../src/view.js';
import { resolvePose } from '../src/poses.js';
import { roomFrame } from '../src/room-frame.js';

const SHADOW_TINT = '#263a40';
const motionAllowed = () => !matchMedia('(prefers-reduced-motion: reduce)').matches && document.documentElement.dataset.motion !== 'off';

// One tinted silhouette per picture, reused for every shadow drawn from it.
function silhouettes() {
  const cache = new Map();
  return image => {
    if (!image) return null;
    let canvas = cache.get(image);
    if (!canvas) {
      canvas = document.createElement('canvas');
      canvas.width = Math.max(1, Math.min(128, image.naturalWidth || image.width)); // shadows are soft and offset: 128 px is plenty and keeps the first frame cheap
      canvas.height = Math.max(1, Math.round(canvas.width * (image.naturalHeight || image.height) / (image.naturalWidth || image.width || 1)));
      const g = canvas.getContext('2d');
      g.drawImage(image, 0, 0, canvas.width, canvas.height);
      g.globalCompositeOperation = 'source-in';
      g.fillStyle = SHADOW_TINT;
      g.fillRect(0, 0, canvas.width, canvas.height);
      cache.set(image, canvas);
    }
    return canvas;
  };
}

// Average colour of the bottom rows of the room picture: fills the floor beyond the picture's edges.
function floorColour(image) {
  try {
    const c = document.createElement('canvas');
    c.width = 16; c.height = 4;
    const g = c.getContext('2d', { willReadFrequently: true });
    const h = image.naturalHeight || image.height;
    g.drawImage(image, 0, h * 0.96, image.naturalWidth || image.width, h * 0.04, 0, 0, 16, 4);
    const d = g.getImageData(0, 0, 16, 4).data;
    let r = 0, gr = 0, b = 0;
    for (let i = 0; i < d.length; i += 4) { r += d[i]; gr += d[i + 1]; b += d[i + 2]; }
    const n = d.length / 4;
    return `rgb(${Math.round(r / n)},${Math.round(gr / n)},${Math.round(b / n)})`;
  } catch {
    return '#c49b65';
  }
}

export function attachThreeBoard(host, { payload, pictures, currentRound, onPick, label }) {
  const canvas = document.createElement('canvas');
  canvas.className = 'board-2d';
  canvas.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;display:block;touch-action:none';
  if (getComputedStyle(host).position === 'static') host.style.position = 'relative';
  host.append(canvas);
  const paint = canvas.getContext('2d');
  const shadowOf = silhouettes();
  const background = pictures.get(payload.scene.background);
  const floor = background ? floorColour(background) : '#c49b65';
  const quietFloor = !payload.scene.background.includes('/polish-20261129/');
  const bridge = { frame: playFrameFor(payload), magnification: 1, pan: [0, 0] };
  const sparks = [];
  let focusToken = null, frameRequest = 0, disposed = false, pulseStart = performance.now();

  const size = () => {
    const r = host.getBoundingClientRect();
    return { width: r.width, height: r.height, left: r.left, top: r.top };
  };
  const view = (w, h) => viewTransform(bridge.frame, w, h, bridge.magnification, bridge.pan);

  // Draws one picture centred at world point `at`, size `extent`, mirrored/scaled by `stretch`, turned by `heading`.
  function plane(image, at, extent, v, w, h, { stretch = [1, 1], heading = 0, alpha = 1 } = {}) {
    if (!image) return;
    const [x, y] = worldToScreen(at, v, w, h);
    paint.save();
    paint.globalAlpha = alpha;
    paint.translate(x, y);
    paint.rotate(-heading * Math.PI / 180);
    paint.scale(stretch[0] * v.zoom, stretch[1] * v.zoom);
    paint.drawImage(image, -extent[0] / 2, -extent[1] / 2, extent[0], extent[1]);
    paint.restore();
  }

  function drawRoom(v, w, h) {
    paint.fillStyle = floor;
    paint.fillRect(0, 0, w, h);
    if (!background) return;
    const [width, height] = payload.scene.extent;
    const viewExtent = [w / v.zoom, h / v.zoom];
    let scale, at;
    if (!quietFloor && Number.isFinite(payload.scene.floorTop) && payload.scene.floorBoundary > 0) {
      const pose = roomFrame({ extent: [width, height], center: v.center, viewExtent, floorTop: payload.scene.floorTop, floorBoundary: payload.scene.floorBoundary, clearance: 12 / v.zoom });
      scale = pose.scale; at = pose.at;
    } else {
      const visibleRight = Math.abs(v.center[0]) + viewExtent[0] / 2;
      const top = Math.max(height / 2, v.center[1] + viewExtent[1] / 2);
      const extraHeight = top - height / 2;
      scale = [Math.max(1, visibleRight * 2 / width), 1 + extraHeight / height];
      at = [0, extraHeight / 2 + (quietFloor ? 0 : height * 0.08)];
    }
    plane(background, at, [width * scale[0], height * scale[1]], v, w, h);
  }

  function drawOutline(token, form, v, w, h, focused) {
    const [x, y] = worldToScreen(token.at, v, w, h);
    paint.save();
    paint.translate(x, y);
    paint.rotate(-token.heading * Math.PI / 180);
    paint.scale(token.stretch[0] * v.zoom, token.stretch[1] * v.zoom);
    paint.beginPath();
    form.outline.forEach(([ox, oy], i) => paint[i ? 'lineTo' : 'moveTo'](ox, -oy));
    paint.closePath();
    paint.setTransform(1, 0, 0, 1, 0, 0);
    const dpr = canvas.width / Math.max(1, w);
    paint.scale(dpr, dpr);
    paint.lineJoin = 'round';
    paint.strokeStyle = '#174d57';
    paint.lineWidth = 5;
    paint.stroke();
    const pulse = motionAllowed() ? 0.82 + 0.18 * Math.sin((performance.now() - pulseStart) / 250) : 1;
    paint.globalAlpha = pulse;
    paint.strokeStyle = focused ? '#ffffff' : '#fff36b';
    paint.lineWidth = 2.5;
    paint.stroke();
    paint.restore();
  }

  function drawSparks(v, w, h, now) {
    for (let i = sparks.length - 1; i >= 0; i--) {
      const spark = sparks[i], age = (now - spark.start) / (spark.large ? 700 : 450);
      if (age >= 1) { sparks.splice(i, 1); continue; }
      const [x, y] = worldToScreen([spark.x, spark.y], v, w, h);
      const count = spark.large ? 18 : 9, reach = (spark.large ? 70 : 40) * (0.3 + age);
      paint.save();
      paint.globalAlpha = 1 - age;
      for (let k = 0; k < count; k++) {
        const angle = k / count * Math.PI * 2 + spark.spin;
        paint.fillStyle = k % 3 ? '#ffe27a' : '#ffffff';
        paint.beginPath();
        paint.arc(x + Math.cos(angle) * reach, y + Math.sin(angle) * reach, (spark.large ? 4 : 3) * (1 - age * 0.6), 0, Math.PI * 2);
        paint.fill();
      }
      paint.restore();
    }
  }

  function render() {
    frameRequest = 0;
    const round = currentRound();
    if (disposed || !round || !host.isConnected) return;
    const { width: w, height: h } = size();
    if (!w || !h) return;
    const dpr = Math.min(2, devicePixelRatio || 1);
    if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) {
      canvas.width = Math.round(w * dpr);
      canvas.height = Math.round(h * dpr);
    }
    paint.setTransform(dpr, 0, 0, dpr, 0, 0);
    paint.imageSmoothingQuality = 'high';
    const v = view(w, h), now = performance.now(), t0 = now;
    drawRoom(v, w, h);
    const t1 = performance.now();
    for (const prop of payload.scene.decorations ?? []) {
      const image = pictures.get(prop.path);
      plane(shadowOf(image), [prop.at[0] + prop.extent[0] * 0.018, prop.at[1] - prop.extent[1] * 0.025], prop.extent, v, w, h, { alpha: 0.19 });
      plane(image, prop.at, prop.extent, v, w, h);
    }
    const t2 = performance.now();
    const state = round.inspect();
    const ids = [...state.board].sort((a, b) => a - b);
    const marked = [];
    for (const id of ids) {
      const raw = payload.stage.specimens[id], form = payload.forms[raw.form], token = resolvePose(raw, form, id);
      const image = pictures.get(payload.scene.sprites[token.form]);
      const span = Math.max(form.extent[0] * Math.abs(token.stretch[0]), form.extent[1] * Math.abs(token.stretch[1]));
      plane(shadowOf(image), [token.at[0] + span * 0.038, token.at[1] - span * 0.052], form.extent, v, w, h, { stretch: token.stretch, heading: token.heading, alpha: 0.29 });
      plane(image, token.at, form.extent, v, w, h, { stretch: token.stretch, heading: token.heading });
      if (state.promptToken === id || state.scanTokens.includes(id) || focusToken === id) marked.push([token, form, focusToken === id]);
    }
    const t3 = performance.now();
    for (const [token, form, focused] of marked) drawOutline(token, form, v, w, h, focused);
    // Timings of the first frame (read by qa/tools/taptap-perf.mjs and the settings load report).
    if (!host.dataset.firstFrame) host.dataset.firstFrame = `room ${Math.round(t1 - t0)} · furniture ${Math.round(t2 - t1)} · items ${Math.round(t3 - t2)} · ${ids.length} items ${canvas.width}x${canvas.height}`;
    drawSparks(v, w, h, now);
    // Keep animating only while something moves: sparks, or a pulsing hint outline.
    if (sparks.length || (marked.length && motionAllowed())) schedule();
  }
  const schedule = () => { if (!frameRequest && !disposed) frameRequest = requestAnimationFrame(render); };
  const draw = () => schedule();

  let drag;
  const down = event => {
    if (event.button !== 0) return;
    const r = size(), v = view(r.width, r.height);
    bridge.pan = v.center.map((x, i) => x - bridge.frame.center[i]);
    drag = { x: event.clientX, y: event.clientY, lastX: event.clientX, lastY: event.clientY, moved: false };
    host.setPointerCapture?.(event.pointerId);
  };
  const move = event => {
    if (!drag || bridge.magnification === 1) return;
    if (Math.hypot(event.clientX - drag.x, event.clientY - drag.y) > 6) drag.moved = true;
    if (!drag.moved) return;
    const r = size(), v = view(r.width, r.height);
    const pan = [bridge.pan[0] - (event.clientX - drag.lastX) / v.zoom, bridge.pan[1] + (event.clientY - drag.lastY) / v.zoom];
    const bounded = viewTransform(bridge.frame, r.width, r.height, bridge.magnification, pan);
    bridge.pan = bounded.center.map((x, i) => x - bridge.frame.center[i]);
    drag.lastX = event.clientX; drag.lastY = event.clientY;
    schedule();
  };
  const up = event => {
    if (!drag) return;
    const moved = drag.moved;
    drag = null;
    if (moved) return;
    const r = size(), v = view(r.width, r.height);
    onPick(screenToWorld([event.clientX - r.left, event.clientY - r.top], v, r.width, r.height), (event.pointerType === 'touch' ? 22 : event.pointerType === 'pen' ? 16 : 12) / v.zoom);
  };
  const cancel = () => { drag = null; };
  const keyboard = event => {
    const round = currentRound();
    if (!round || !['ArrowRight', 'ArrowLeft', 'ArrowUp', 'ArrowDown', 'Enter', ' '].includes(event.key)) return;
    event.preventDefault();
    const choices = round.inspect().board.filter(id => !round.isObstructed(id));
    if (!choices.length) return;
    if (['Enter', ' '].includes(event.key)) {
      const id = choices.includes(focusToken) ? focusToken : choices[0];
      onPick(round.tokenInfo(id).at, 0, id);
    } else {
      const step = ['ArrowLeft', 'ArrowUp'].includes(event.key) ? -1 : 1, index = choices.indexOf(focusToken);
      focusToken = choices[index < 0 ? (step > 0 ? 0 : choices.length - 1) : (index + step + choices.length) % choices.length];
      host.setAttribute('aria-label', `${label} · ${choices.indexOf(focusToken) + 1}/${choices.length}`);
    }
    schedule();
  };
  host.addEventListener('pointerdown', down);
  host.addEventListener('pointermove', move);
  host.addEventListener('pointerup', up);
  host.addEventListener('pointercancel', cancel);
  host.addEventListener('keydown', keyboard);
  const observer = new ResizeObserver(schedule);
  observer.observe(host);
  host.dataset.renderer = '2d';
  render();

  const project = tokenId => {
    const raw = payload.stage.specimens[tokenId];
    if (!raw) return null;
    const token = resolvePose(raw, payload.forms[raw.form], tokenId);
    const r = size(), v = view(r.width, r.height);
    const [x, y] = worldToScreen(token.at, v, r.width, r.height);
    const form = payload.forms[token.form];
    const width = form.extent[0] * Math.abs(token.stretch[0]) * v.zoom, height = form.extent[1] * Math.abs(token.stretch[1]) * v.zoom;
    return { x: r.left + x, y: r.top + y, width, height, rotation: -token.heading, size: Math.max(width, height) };
  };
  return {
    draw,
    project,
    metrics: () => ({ renderer: '2d', sparks: sparks.length }),
    toggleZoom: () => {
      bridge.magnification = bridge.magnification === 1 ? 1.6 : 1;
      bridge.pan = [0, 0];
      host.dataset.magnification = bridge.magnification;
      schedule();
      return bridge.magnification;
    },
    burst: (tokenId, large = false) => {
      if (!motionAllowed()) return;
      const raw = payload.stage.specimens[tokenId];
      const at = raw && resolvePose(raw, payload.forms[raw.form], tokenId).at;
      if (!at) return;
      sparks.push({ x: at[0], y: at[1], large, start: performance.now(), spin: Math.random() * Math.PI });
      schedule();
    },
    dispose: () => {
      disposed = true;
      if (frameRequest) cancelAnimationFrame(frameRequest);
      observer.disconnect();
      host.removeEventListener('pointerdown', down);
      host.removeEventListener('pointermove', move);
      host.removeEventListener('pointerup', up);
      host.removeEventListener('pointercancel', cancel);
      host.removeEventListener('keydown', keyboard);
      canvas.remove();
    },
  };
}

// The home toy box is 3D physics; the TapTap light tier never shows it. Kept so imports resolve.
export function attachPacking() {
  return { dispose() {}, metrics: () => ({}) };
}
