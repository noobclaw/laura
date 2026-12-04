// Immediate-mode UI frame for the canvas: every frame the screens draw themselves and register tap regions; touches
// are matched against the regions of the last frame. Layers: 0 is the screen, each open dialog adds one; only the
// top layer receives taps. Also: scroll areas with inertia, a drag area (the zoomed board), toast and short-lived
// effects (flying items, rings, praise, confetti).
import { inside, roundRect, text, COLORS, wrap, font } from './kit.js';

const TAP_SLOP = 9;

export function createUI({ g, width, height }) {
  let hits = [], scrolls = [], drags = [], layer = 0;
  let pressed = null, touch = null, toastState = null;
  const offsets = new Map();
  const velocity = new Map();
  const effects = [];

  const ui = {
    g, width, height,
    get layer() { return layer; },
    resize(w, h) { ui.width = w; ui.height = h; },
    beginFrame() { hits = []; scrolls = []; drags = []; layer = 0; },
    pushLayer() { layer++; return layer; },
    // Tap region. id keeps the pressed look across frames.
    hit(rect, onTap, id = null) { hits.push({ rect: { ...rect }, onTap, layer, id }); },
    pressed: id => pressed?.id != null && pressed.id === id && touch && !touch.moved,
    // Scroll area: draws content (draw(offsetY)) clipped to rect. Returns the clamped offset.
    scroll(id, rect, contentHeight, draw) {
      const max = Math.max(0, contentHeight - rect.h);
      let offset = Math.max(0, Math.min(max, offsets.get(id) ?? 0));
      offsets.set(id, offset);
      scrolls.push({ id, rect: { ...rect }, max, layer });
      g.save();
      g.beginPath();
      g.rect(rect.x, rect.y, rect.w, rect.h);
      g.clip();
      const before = hits.length;
      draw(offset);
      // Taps outside the visible window of the scroll area do not count.
      for (let i = before; i < hits.length; i++) {
        const r = hits[i].rect;
        const top = Math.max(r.y, rect.y), bottom = Math.min(r.y + r.h, rect.y + rect.h);
        if (bottom <= top) { hits.splice(i, 1); i--; continue; }
        hits[i].rect = { x: r.x, y: top, w: r.w, h: bottom - top };
      }
      g.restore();
      if (max > 0) {
        const barH = Math.max(30, rect.h * rect.h / contentHeight), barY = rect.y + (rect.h - barH) * offset / max;
        g.fillStyle = '#a5814e55';
        roundRect(g, rect.x + rect.w - 4, barY, 3, barH, 2);
        g.fill();
      }
      return offset;
    },
    setScroll(id, value) { offsets.set(id, value); velocity.delete(id); },
    // Drag area with its own tap: used by the board (tap picks an item; drag pans when zoomed).
    drag(rect, { onTap, onDrag }) { drags.push({ rect: { ...rect }, onTap, onDrag, layer }); },

    touch(phase, p) {
      if (phase === 'start') {
        if (touch) return; // one finger at a time
        const top = Math.max(layer, ...hits.map(h => h.layer), ...scrolls.map(s => s.layer), ...drags.map(d => d.layer));
        const hit = [...hits].reverse().find(h => h.layer === top && inside(p, h.rect)) ?? null;
        const scroll = [...scrolls].reverse().find(s => s.layer === top && inside(p, s.rect)) ?? null;
        const drag = hit ? null : [...drags].reverse().find(d => d.layer === top && inside(p, d.rect)) ?? null;
        touch = { id: p.id, x0: p.x, y0: p.y, x: p.x, y: p.y, moved: false, scroll, drag, top, at: Date.now() };
        pressed = hit;
        if (scroll) velocity.delete(scroll.id);
        return;
      }
      if (!touch || p.id !== touch.id) return;
      if (phase === 'move') {
        const dx = p.x - touch.x, dy = p.y - touch.y;
        if (!touch.moved && Math.hypot(p.x - touch.x0, p.y - touch.y0) > TAP_SLOP) touch.moved = true;
        if (touch.moved && touch.scroll) {
          const s = touch.scroll, now = Date.now();
          offsets.set(s.id, Math.max(0, Math.min(s.max, (offsets.get(s.id) ?? 0) - dy)));
          const dt = Math.max(1, now - (touch.lastMove ?? touch.at));
          velocity.set(s.id, { v: -dy / dt, at: now, max: s.max });
          touch.lastMove = now;
        } else if (touch.moved && touch.drag) touch.drag.onDrag?.(dx, dy);
        touch.x = p.x; touch.y = p.y;
        return;
      }
      const t = touch;
      touch = null;
      const hit = pressed;
      pressed = null;
      if (phase !== 'end' || t.moved) return;
      if (hit && inside(p, hit.rect)) hit.onTap?.(p);
      else if (t.drag && inside(p, t.drag.rect)) t.drag.onTap?.(p);
    },

    // Inertia for scroll areas; call once per frame.
    step() {
      const now = Date.now();
      for (const [id, item] of velocity) {
        if (touch?.scroll?.id === id) continue;
        const dt = Math.min(50, now - item.at);
        item.at = now;
        item.v *= Math.pow(0.94, dt / 16);
        if (Math.abs(item.v) < 0.02) { velocity.delete(id); continue; }
        offsets.set(id, Math.max(0, Math.min(item.max, (offsets.get(id) ?? 0) + item.v * dt)));
      }
    },
    busy: () => effects.length > 0 || velocity.size > 0 || Boolean(toastState),

    toast(message, ms = 3200) { toastState = { message: String(message), at: Date.now(), ms }; },
    drawToast(bottom) {
      if (!toastState) return;
      const age = Date.now() - toastState.at;
      if (age > toastState.ms) { toastState = null; return; }
      const fade = Math.min(1, age / 160, (toastState.ms - age) / 220);
      const maxW = Math.min(ui.width - 48, 420);
      const lines = wrap(g, toastState.message, maxW - 36, 14, 700);
      g.font = font(14, 700);
      const w = Math.min(maxW, Math.max(...lines.map(l => g.measureText(l).width)) + 40), h = lines.length * 21 + 22;
      const x = (ui.width - w) / 2, y = bottom - h - (1 - fade) * 12;
      g.save();
      g.globalAlpha = fade;
      roundRect(g, x, y + 3, w, h, 20); g.fillStyle = '#24362d40'; g.fill();
      roundRect(g, x, y, w, h, 20); g.fillStyle = '#4d6d4df2'; g.fill();
      g.lineWidth = 2; g.strokeStyle = '#d1c58f'; g.stroke();
      lines.forEach((line, i) => text(g, line, ui.width / 2, y + 11 + 21 * (i + 0.5), { size: 14, weight: 700, color: '#fff8de' }));
      g.restore();
    },

    // effect: { start, duration, draw(g, t 0..1, now) }
    effect(effect) { effects.push({ start: Date.now(), ...effect }); },
    drawEffects() {
      const now = Date.now();
      for (let i = 0; i < effects.length; i++) {
        const e = effects[i], t = (now - e.start - (e.delay ?? 0)) / e.duration;
        if (t < 0) continue;
        if (t >= 1) { effects.splice(i--, 1); e.done?.(); continue; }
        g.save();
        try { e.draw(g, t, now); } finally { g.restore(); }
      }
    },
    clearEffects() { effects.length = 0; },
    // For the test harness: the tap regions of the last frame.
    regions: () => hits.map(h => ({ id: h.id, rect: h.rect, layer: h.layer })),
  };
  return ui;
}

export { COLORS };
