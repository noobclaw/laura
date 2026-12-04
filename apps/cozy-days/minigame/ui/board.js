// The round's board, drawn on the mini-game screen canvas. Same picture as web/board-2d.js (the TapTap 2D board):
// the same camera frame (playFrameFor + viewTransform), room fitting (roomFrame), soft offset shadows, stacking by
// token id, yellow/white hint outline and touch radius. Differences: it draws into a rectangle of the shared screen
// canvas instead of its own DOM canvas, and the static layer (room, furniture, items) is cached in an offscreen
// canvas and only redrawn when the items, zoom or pan change, so a still board costs one drawImage per frame.
import { playFrameFor, viewTransform, worldToScreen, screenToWorld } from '../../src/view.js';
import { resolvePose } from '../../src/poses.js';
import { roomFrame } from '../../src/room-frame.js';

const SHADOW_TINT = '#263a40';
const TOUCH_RADIUS = 22;

export function createBoard({ payload, pictures, currentRound, offscreen, dpr, motion }) {
  const background = pictures.get(payload.scene.background);
  const quietFloor = !payload.scene.background.includes('/polish-20261129/');
  const bridge = { frame: playFrameFor(payload), magnification: 1, pan: [0, 0] };
  const sparks = [];
  const shadows = new Map();
  let rect = { x: 0, y: 0, w: 1, h: 1 }, cache = null, cacheKey = '', pulseStart = Date.now();

  const floor = (() => {
    if (!background) return '#c49b65';
    try {
      const c = offscreen(16, 4), g = c.getContext('2d');
      g.drawImage(background, 0, background.height * 0.96, background.width, background.height * 0.04, 0, 0, 16, 4);
      const d = g.getImageData(0, 0, 16, 4).data;
      let r = 0, gr = 0, b = 0;
      for (let i = 0; i < d.length; i += 4) { r += d[i]; gr += d[i + 1]; b += d[i + 2]; }
      const n = d.length / 4;
      return `rgb(${Math.round(r / n)},${Math.round(gr / n)},${Math.round(b / n)})`;
    } catch {
      return '#c49b65';
    }
  })();

  function silhouette(image) {
    if (!image) return null;
    if (shadows.has(image)) return shadows.get(image);
    let canvas = null;
    try {
      const w = Math.max(1, Math.min(128, image.width)), h = Math.max(1, Math.round(w * image.height / Math.max(1, image.width)));
      canvas = offscreen(w, h);
      const g = canvas.getContext('2d');
      g.drawImage(image, 0, 0, w, h);
      g.globalCompositeOperation = 'source-in';
      g.fillStyle = SHADOW_TINT;
      g.fillRect(0, 0, w, h);
    } catch { canvas = null; }
    shadows.set(image, canvas);
    return canvas;
  }

  const view = () => viewTransform(bridge.frame, rect.w, rect.h, bridge.magnification, bridge.pan);

  function plane(g, image, at, extent, v, { stretch = [1, 1], heading = 0, alpha = 1 } = {}) {
    if (!image) return;
    const [x, y] = worldToScreen(at, v, rect.w, rect.h);
    g.save();
    g.globalAlpha = alpha;
    g.translate(x, y);
    g.rotate(-heading * Math.PI / 180);
    g.scale(stretch[0] * v.zoom, stretch[1] * v.zoom);
    g.drawImage(image, -extent[0] / 2, -extent[1] / 2, extent[0], extent[1]);
    g.restore();
  }

  function drawRoom(g, v) {
    g.fillStyle = floor;
    g.fillRect(0, 0, rect.w, rect.h);
    if (!background) return;
    const [width, height] = payload.scene.extent;
    const viewExtent = [rect.w / v.zoom, rect.h / v.zoom];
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
    plane(g, background, at, [width * scale[0], height * scale[1]], v);
  }

  const tokenPose = id => {
    const raw = payload.stage.specimens[id], form = payload.forms[raw.form];
    return { token: resolvePose(raw, form, id), form };
  };

  function drawStatic(g, v, ids) {
    drawRoom(g, v);
    for (const prop of payload.scene.decorations ?? []) {
      const image = pictures.get(prop.path);
      plane(g, silhouette(image), [prop.at[0] + prop.extent[0] * 0.018, prop.at[1] - prop.extent[1] * 0.025], prop.extent, v, { alpha: 0.19 });
      plane(g, image, prop.at, prop.extent, v);
    }
    for (const id of ids) {
      const { token, form } = tokenPose(id);
      const image = pictures.get(payload.scene.sprites[token.form]);
      const span = Math.max(form.extent[0] * Math.abs(token.stretch[0]), form.extent[1] * Math.abs(token.stretch[1]));
      plane(g, silhouette(image), [token.at[0] + span * 0.038, token.at[1] - span * 0.052], form.extent, v, { stretch: token.stretch, heading: token.heading, alpha: 0.29 });
      plane(g, image, token.at, form.extent, v, { stretch: token.stretch, heading: token.heading });
    }
  }

  function outline(g, token, form, v, focused) {
    const [x, y] = worldToScreen(token.at, v, rect.w, rect.h);
    g.save();
    g.translate(rect.x + x, rect.y + y);
    g.rotate(-token.heading * Math.PI / 180);
    const sx = token.stretch[0] * v.zoom, sy = token.stretch[1] * v.zoom;
    g.beginPath();
    form.outline.forEach(([ox, oy], i) => g[i ? 'lineTo' : 'moveTo'](ox * sx, -oy * sy));
    g.closePath();
    g.lineJoin = 'round';
    g.strokeStyle = '#174d57';
    g.lineWidth = 5;
    g.stroke();
    g.globalAlpha = motion() ? 0.82 + 0.18 * Math.sin((Date.now() - pulseStart) / 250) : 1;
    g.strokeStyle = focused ? '#ffffff' : '#fff36b';
    g.lineWidth = 2.5;
    g.stroke();
    g.restore();
  }

  function drawSparks(g, v, now) {
    for (let i = sparks.length - 1; i >= 0; i--) {
      const spark = sparks[i], age = (now - spark.start) / (spark.large ? 700 : 450);
      if (age >= 1) { sparks.splice(i, 1); continue; }
      const [x, y] = worldToScreen([spark.x, spark.y], v, rect.w, rect.h);
      const count = spark.large ? 18 : 9, reach = (spark.large ? 70 : 40) * (0.3 + age);
      g.save();
      g.globalAlpha = 1 - age;
      for (let k = 0; k < count; k++) {
        const angle = k / count * Math.PI * 2 + spark.spin;
        g.fillStyle = k % 3 ? '#ffe27a' : '#ffffff';
        g.beginPath();
        g.arc(rect.x + x + Math.cos(angle) * reach, rect.y + y + Math.sin(angle) * reach, (spark.large ? 4 : 3) * (1 - age * 0.6), 0, Math.PI * 2);
        g.fill();
      }
      g.restore();
    }
  }

  // Draws the board into rect (screen px) of the screen context g.
  function draw(g, now = Date.now(), state = currentRound()?.inspect()) {
    if (!state) return;
    const ids = [...state.board].sort((a, b) => a - b);
    const v = view();
    const key = `${rect.w}x${rect.h}|${v.zoom.toFixed(4)}|${v.center[0].toFixed(2)},${v.center[1].toFixed(2)}|${ids.length}:${ids[0]}:${ids[ids.length - 1]}:${ids.reduce((s, id) => (s * 31 + id) % 1e9, 7)}`;
    const pw = Math.round(rect.w * dpr), ph = Math.round(rect.h * dpr);
    if (!cache || cache.width !== pw || cache.height !== ph) { cache = offscreen(pw, ph); cacheKey = ''; }
    if (key !== cacheKey) {
      const c = cache.getContext('2d');
      c.setTransform(dpr, 0, 0, dpr, 0, 0);
      c.imageSmoothingEnabled = true;
      drawStatic(c, v, ids);
      cacheKey = key;
    }
    g.drawImage(cache, rect.x, rect.y, rect.w, rect.h);
    g.save();
    g.beginPath();
    g.rect(rect.x, rect.y, rect.w, rect.h);
    g.clip();
    for (const id of ids) {
      if (state.promptToken === id || state.scanTokens.includes(id)) {
        const { token, form } = tokenPose(id);
        outline(g, token, form, v, false);
      }
    }
    drawSparks(g, v, now);
    g.restore();
  }

  return {
    setRect(next) { rect = { ...next }; },
    get rect() { return rect; },
    draw,
    // Screen point → world point and the touch radius in world units.
    pick(point) {
      const v = view();
      return { point: screenToWorld([point.x - rect.x, point.y - rect.y], v, rect.w, rect.h), radius: TOUCH_RADIUS / v.zoom };
    },
    zoomed: () => bridge.magnification > 1,
    toggleZoom() {
      bridge.magnification = bridge.magnification === 1 ? 1.6 : 1;
      bridge.pan = [0, 0];
      return bridge.magnification;
    },
    // Drag to look around while zoomed (screen px delta).
    panBy(dx, dy) {
      if (bridge.magnification === 1) return;
      const v = view();
      bridge.pan = v.center.map((x, i) => x - bridge.frame.center[i]);
      const pan = [bridge.pan[0] - dx / v.zoom, bridge.pan[1] + dy / v.zoom];
      const bounded = viewTransform(bridge.frame, rect.w, rect.h, bridge.magnification, pan);
      bridge.pan = bounded.center.map((x, i) => x - bridge.frame.center[i]);
    },
    // Where a token sits on screen: centre, size and turn (for flying it to a bay or the tray).
    project(tokenId) {
      if (!payload.stage.specimens[tokenId]) return null;
      const { token, form } = tokenPose(tokenId);
      const v = view();
      const [x, y] = worldToScreen(token.at, v, rect.w, rect.h);
      const width = form.extent[0] * Math.abs(token.stretch[0]) * v.zoom, height = form.extent[1] * Math.abs(token.stretch[1]) * v.zoom;
      return { x: rect.x + x, y: rect.y + y, width, height, rotation: -token.heading, size: Math.max(width, height), sprite: payload.scene.sprites[token.form] };
    },
    burst(tokenId, large = false) {
      if (!motion()) return;
      const raw = payload.stage.specimens[tokenId];
      if (!raw) return;
      const { token } = tokenPose(tokenId);
      sparks.push({ x: token.at[0], y: token.at[1], large, start: Date.now(), spin: Math.random() * Math.PI });
    },
    busy: () => sparks.length > 0,
    dispose() { cache = null; shadows.clear(); },
  };
}
