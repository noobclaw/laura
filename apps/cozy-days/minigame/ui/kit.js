// Canvas drawing kit for the mini-game editions: shapes, text, vector glyphs, the picture-icon atlas, hit regions,
// easing. The look follows examples/game.css (cream panels, wood trim, green primary buttons, soft drop edges), drawn
// with plain 2D canvas calls that both Douyin and WeChat support (no Path2D, no roundRect, no filters).

export const FONT = '"PingFang SC","Hiragino Sans GB","Microsoft YaHei","Noto Sans CJK SC",sans-serif';
export const COLORS = Object.freeze({
  ink: '#4c382a', brown: '#785734', wood: '#8e552b', cream: '#fff8df', creamDeep: '#f1dfb9', gold: '#efbf4f',
  green: '#369b73', greenDark: '#2b644e', muted: '#8a765b', red: '#ee6e59',
});

export const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
export const ease = {
  out: t => 1 - (1 - t) ** 3,
  in: t => t * t * t,
  inOut: t => (t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2),
  back: t => { const c = 1.70158, d = c + 1; return 1 + d * (t - 1) ** 3 + c * (t - 1) ** 2; },
};
export const inside = (p, r) => p.x >= r.x && p.y >= r.y && p.x <= r.x + r.w && p.y <= r.y + r.h;

export function roundRect(g, x, y, w, h, r) {
  const radius = Math.max(0, Math.min(r, w / 2, h / 2));
  g.beginPath();
  g.moveTo(x + radius, y);
  g.lineTo(x + w - radius, y);
  g.arc(x + w - radius, y + radius, radius, -Math.PI / 2, 0);
  g.lineTo(x + w, y + h - radius);
  g.arc(x + w - radius, y + h - radius, radius, 0, Math.PI / 2);
  g.lineTo(x + radius, y + h);
  g.arc(x + radius, y + h - radius, radius, Math.PI / 2, Math.PI);
  g.lineTo(x, y + radius);
  g.arc(x + radius, y + radius, radius, Math.PI, Math.PI * 1.5);
  g.closePath();
}

export function vertical(g, y0, y1, stops) {
  const gradient = g.createLinearGradient(0, y0, 0, y1);
  for (const [at, color] of stops) gradient.addColorStop(at, color);
  return gradient;
}

// A raised plate: drop edge below, gradient face, light border. The shared shape of buttons, pills, cards.
export function plate(g, x, y, w, h, { radius = 14, top = '#fff9e6', bottom = '#edd6ac', edge = '#b39463', depth = 4, border = '#fff3cc', borderWidth = 2, shadow = '#573d2f30', pressed = false } = {}) {
  const lift = pressed ? Math.max(0, depth - 2) : 0;
  y += lift;
  depth -= lift;
  if (shadow) {
    roundRect(g, x, y + depth + 2, w, h, radius);
    g.fillStyle = shadow;
    g.fill();
  }
  if (depth > 0) {
    roundRect(g, x, y + depth, w, h, radius);
    g.fillStyle = edge;
    g.fill();
  }
  roundRect(g, x, y, w, h, radius);
  g.fillStyle = Array.isArray(top) ? vertical(g, y, y + h, top) : vertical(g, y, y + h, [[0, top], [1, bottom]]);
  g.fill();
  if (border && borderWidth) {
    roundRect(g, x + borderWidth / 2, y + borderWidth / 2, w - borderWidth, h - borderWidth, Math.max(0, radius - borderWidth / 2));
    g.lineWidth = borderWidth;
    g.strokeStyle = border;
    g.stroke();
  }
  return lift;
}

export const STYLES = Object.freeze({
  primary: { top: [[0, '#8ad66a'], [0.49, '#54b64e'], [0.51, '#3da444'], [1, '#53b84b']], edge: '#2b7b3f', border: '#ffffda', color: '#fffde8', textShadow: '#357f33' },
  teal: { top: '#68bba0', bottom: '#39876a', edge: '#2b644e', border: '#fff3cc', color: '#fff8df', textShadow: '#2b644e' },
  secondary: { top: '#fff9e6', bottom: '#edd6ac', edge: '#b39463', border: '#fff3cc', color: '#795735', textShadow: null },
  disabled: { top: '#e9dcc0', bottom: '#d9c8a2', edge: '#ae9670', border: '#f6ecd5', color: '#ae9368', textShadow: null },
  round: { top: '#fff6da', bottom: '#e8d3a0', edge: '#a17c44', border: '#fff3ce', color: '#755438', textShadow: null },
});

// ---------------------------------------------------------------- text
// Only 'bold' and 'normal': numeric weights are not parsed by every mini-game canvas (an unknown value can make the
// whole font string invalid).
export const font = (size, weight = 800) => `${weight >= 600 ? 'bold' : 'normal'} ${Math.round(size)}px ${FONT}`;

export function text(g, value, x, y, { size = 14, weight = 800, color = COLORS.ink, align = 'center', baseline = 'middle', maxWidth = 0, stroke = null, strokeWidth = 0, shadow = null, shadowY = 2, minSize = 9 } = {}) {
  value = String(value);
  let s = size;
  g.font = font(s, weight);
  if (maxWidth > 0) {
    while (s > minSize && g.measureText(value).width > maxWidth) { s -= 1; g.font = font(s, weight); }
  }
  g.textAlign = align;
  g.textBaseline = baseline;
  if (shadow) {
    g.fillStyle = shadow;
    g.fillText(value, x, y + shadowY);
  }
  if (stroke && strokeWidth) {
    g.lineJoin = 'round';
    g.lineWidth = strokeWidth;
    g.strokeStyle = stroke;
    g.strokeText(value, x, y);
  }
  g.fillStyle = color;
  g.fillText(value, x, y);
  return s;
}

// Line breaking that works for Chinese (any character) and keeps Latin words and numbers together.
export function wrap(g, value, maxWidth, size, weight = 700) {
  g.font = font(size, weight);
  const lines = [];
  for (const paragraph of String(value).split('\n')) {
    const pieces = paragraph.match(/[A-Za-z0-9_.,:%/+\-'’]+|\s+|./gu) ?? [];
    let line = '';
    for (const piece of pieces) {
      const next = line + piece;
      if (line && g.measureText(next).width > maxWidth) {
        // Keep closing punctuation on the line it closes.
        if (/^[，。！？、；：）」』,.!?;:)]$/.test(piece)) { lines.push(next); line = ''; continue; }
        lines.push(line.trimEnd());
        line = piece.trimStart();
      } else line = next;
    }
    lines.push(line.trimEnd());
  }
  return lines;
}

export function paragraph(g, value, x, y, maxWidth, { size = 13, weight = 700, color = COLORS.muted, lineHeight = 1.6, align = 'center' } = {}) {
  const lines = wrap(g, value, maxWidth, size, weight);
  const step = size * lineHeight;
  lines.forEach((line, i) => text(g, line, align === 'center' ? x + maxWidth / 2 : x, y + step * (i + 0.5), { size, weight, color, align }));
  return lines.length * step;
}

// ---------------------------------------------------------------- vector glyphs
// The icon paths of examples/icons.js, drawn with a small SVG path interpreter (M L H V C Q A Z, absolute and
// relative), because Path2D is not available in every mini-game runtime.
export const GLYPHS = Object.freeze({
  heart: ['M12 20.8C9 18.7 3 14.2 3 8.8 3 3.7 8.8 2.6 12 7c3.2-4.4 9-3.3 9 1.8 0 5.4-6 9.9-9 12Z', 'fill'],
  star: ['M12 2.2 15 8.5l6.8.9-5 4.8 1.3 6.8-6.1-3.4-6.1 3.4 1.3-6.8-5-4.8 6.8-.9Z', 'fill'],
  play: ['M7 4.5q0-1 1-.4l12 7.3q1 .6 0 1.2L8 20q-1 .6-1-.4Z', 'fill'],
  lock: ['M5.5 10h13v10.5h-13Zm3 0V7a3.5 3.5 0 0 1 7 0v3M12 14v3', 'stroke'],
  gear: ['M9.5 2.5h5l.8 3 2.3 1.3 3-.8 2.4 4.3-2.2 2.1v2.7l2.2 2.1-2.4 4.3-3-.8-2.3 1.3-.8 3h-5l-.8-3-2.3-1.3-3 .8L1 17.2l2.2-2.1v-2.7L1 10.3 3.4 6l3 .8L8.7 5.5Zm2.5 6.8a3.7 3.7 0 1 0 0 7.4 3.7 3.7 0 0 0 0-7.4', 'fill'],
  map: ['M3 5.5 8.5 3 15.5 5.5 21 3v15.5L15.5 21l-7-2.5L3 21Zm5.5-2.5v15.5m7-13v15.5', 'stroke'],
  pause: ['M6.5 4h3v16h-3Zm8 0h3v16h-3Z', 'fill'],
  back: ['M15.5 5 8 12l7.5 7M8 12h12', 'stroke'],
  close: ['M6 6 18 18M18 6 6 18', 'stroke'],
  sound: ['M4 9h3.5L13 5v14l-5.5-4H4Zm12-.8q3.5 3.8 0 7.6m3-10.2q5.8 6.4 0 12.8', 'stroke'],
  check: ['m5 12 4.5 4.5L19 7', 'stroke'],
  plus: ['M12 5v14M5 12h14', 'stroke'],
  gift: ['M4 10h16v10H4Zm-1-4h18v4H3Zm9 0v14M12 6c-2-4-7-4-6-1s6 1 6 1c2-4 7-4 6-1s-6 1-6 1', 'stroke'],
  hand: ['M24 34V10c0-7 10-7 10 0v20c4-6 10-4 11 1 6-3 11 0 11 6 7 0 8 6 6 14L53 68H29L13 47c-5-7 3-14 8-7l3 3', 'fill'],
});

const tokenize = d => d.match(/[a-zA-Z]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?/g) ?? [];
const parsed = new Map();
function commands(d) {
  if (parsed.has(d)) return parsed.get(d);
  const tokens = tokenize(d), list = [];
  let i = 0, command = null;
  const arity = { M: 2, L: 2, H: 1, V: 1, C: 6, Q: 4, A: 7, Z: 0, S: 4, T: 2 };
  while (i < tokens.length) {
    if (/[a-zA-Z]/.test(tokens[i])) command = tokens[i++];
    const n = arity[command.toUpperCase()];
    const args = tokens.slice(i, i + n).map(Number);
    i += n;
    list.push([command, args]);
    if (command === 'M') command = 'L';
    else if (command === 'm') command = 'l';
    if (n === 0) command = null;
    if (!command && i < tokens.length && !/[a-zA-Z]/.test(tokens[i])) break;
  }
  parsed.set(d, list);
  return list;
}

// SVG endpoint arc → canvas arc (circles and axis-aligned ellipses, enough for the icon set).
function arcTo(g, x0, y0, rx, ry, angle, large, sweep, x, y) {
  if (!rx || !ry) { g.lineTo(x, y); return; }
  const phi = angle * Math.PI / 180, cos = Math.cos(phi), sin = Math.sin(phi);
  const dx = (x0 - x) / 2, dy = (y0 - y) / 2;
  const x1 = cos * dx + sin * dy, y1 = -sin * dx + cos * dy;
  rx = Math.abs(rx); ry = Math.abs(ry);
  const lambda = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry);
  if (lambda > 1) { rx *= Math.sqrt(lambda); ry *= Math.sqrt(lambda); }
  const sign = large === sweep ? -1 : 1;
  const num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1;
  const coef = sign * Math.sqrt(Math.max(0, num / (rx * rx * y1 * y1 + ry * ry * x1 * x1)));
  const cx1 = coef * rx * y1 / ry, cy1 = -coef * ry * x1 / rx;
  const cx = cos * cx1 - sin * cy1 + (x0 + x) / 2, cy = sin * cx1 + cos * cy1 + (y0 + y) / 2;
  const a0 = Math.atan2((y1 - cy1) / ry, (x1 - cx1) / rx), a1 = Math.atan2((-y1 - cy1) / ry, (-x1 - cx1) / rx);
  g.save();
  g.translate(cx, cy);
  g.rotate(phi);
  g.scale(rx, ry);
  g.arc(0, 0, 1, a0, a1, !sweep);
  g.restore();
}

export function tracePath(g, d) {
  let x = 0, y = 0, sx = 0, sy = 0;
  g.beginPath();
  for (const [command, a] of commands(d)) {
    const rel = command === command.toLowerCase();
    const ox = rel ? x : 0, oy = rel ? y : 0;
    switch (command.toUpperCase()) {
      case 'M': x = ox + a[0]; y = oy + a[1]; sx = x; sy = y; g.moveTo(x, y); break;
      case 'L': x = ox + a[0]; y = oy + a[1]; g.lineTo(x, y); break;
      case 'H': x = (rel ? x : 0) + a[0]; g.lineTo(x, y); break;
      case 'V': y = (rel ? y : 0) + a[0]; g.lineTo(x, y); break;
      case 'C': g.bezierCurveTo(ox + a[0], oy + a[1], ox + a[2], oy + a[3], ox + a[4], oy + a[5]); x = ox + a[4]; y = oy + a[5]; break;
      case 'Q': g.quadraticCurveTo(ox + a[0], oy + a[1], ox + a[2], oy + a[3]); x = ox + a[2]; y = oy + a[3]; break;
      case 'A': { const nx = ox + a[5], ny = oy + a[6]; arcTo(g, x, y, a[0], a[1], a[2], a[3], a[4], nx, ny); x = nx; y = ny; break; }
      case 'Z': g.closePath(); x = sx; y = sy; break;
      default: break;
    }
  }
}

// Draws a glyph centred at (x, y), `size` px across (the 24-unit icon box; the hand uses a 64-unit box).
export function glyph(g, name, x, y, size, color, { width = 2.5, outline = null, outlineWidth = 0, shadow = null, shadowY = 2 } = {}) {
  const [d, mode] = GLYPHS[name] ?? GLYPHS.star;
  const box = name === 'hand' ? 64 : 24;
  const draw = (fill, dy, extra = 0) => {
    g.save();
    g.translate(x - size / 2, y - size / 2 + dy);
    g.scale(size / box, size / box);
    tracePath(g, d);
    g.lineJoin = 'round';
    g.lineCap = 'round';
    if (mode === 'fill' && name !== 'gear') {
      if (extra) { g.lineWidth = extra * box / size; g.strokeStyle = fill; g.stroke(); }
      g.fillStyle = fill; g.fill();
    } else if (mode === 'fill') {
      g.fillStyle = fill; g.fill('evenodd');
    } else {
      g.lineWidth = (width + extra) * (box / 24);
      g.strokeStyle = fill; g.stroke();
    }
    g.restore();
  };
  if (shadow) draw(shadow, shadowY, outlineWidth);
  if (outline && outlineWidth) draw(outline, 0, outlineWidth);
  draw(color, 0);
}

// ---------------------------------------------------------------- picture icons (presentation/american-v1/ui-icons.webp)
export const ATLAS = Object.freeze({ home: 0, album: 1, merits: 2, events: 3, ranking: 4, sweep: 5, return: 6, scan: 7, rub: 8 });
export function atlasIcon(g, atlas, name, x, y, size, alpha = 1) {
  if (!atlas || !(name in ATLAS)) return;
  const index = ATLAS[name], cell = atlas.width / 3;
  g.save();
  g.globalAlpha *= alpha;
  g.drawImage(atlas, (index % 3) * cell, Math.floor(index / 3) * cell, cell, cell, x - size / 2, y - size / 2, size, size);
  g.restore();
}

// Draws an image to cover (or contain) a rectangle.
export function picture(g, image, x, y, w, h, { mode = 'cover', alignX = 0.5, alignY = 0.5 } = {}) {
  if (!image) return;
  const iw = image.width, ih = image.height;
  const scale = mode === 'cover' ? Math.max(w / iw, h / ih) : Math.min(w / iw, h / ih);
  const dw = iw * scale, dh = ih * scale;
  g.drawImage(image, x + (w - dw) * alignX, y + (h - dh) * alignY, dw, dh);
}
