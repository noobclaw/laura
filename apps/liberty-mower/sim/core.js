'use strict';
// ================= utils =================
const TAU = Math.PI * 2;
const rnd = (a, b) => a + Math.random() * (b - a);
const rndi = (a, b) => Math.floor(rnd(a, b + 1));
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const lerp = (a, b, t) => a + (b - a) * t;
const $ = s => document.querySelector(s);
const pick = a => a[Math.floor(Math.random() * a.length)];
function hash2(x, y) { let h = (x * 374761393 + y * 668265263) | 0; h = (h ^ (h >>> 13)) * 1274126177 | 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
function mulberry(a) { return function () { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
let STORE = {};
try { STORE = JSON.parse(localStorage.getItem('lmo_save') || '{}') || {}; } catch (e) { STORE = {}; }
function saveStore() { try { localStorage.setItem('lmo_save', JSON.stringify(STORE)); } catch (e) {} }

// elements: 0 fire 1 frost 2 shock 3 star 4 none
const ELC = [[1, .45, .14], [.32, .84, 1], [1, .9, .28], [.8, .55, 1], [1, 1, 1]];
const ELHEX = ['#ff7a2a', '#5ad8ff', '#ffe14d', '#c78bff', '#ffffff'];
const ELN = ['火', '霜', '電', '星', ''];

// ================= Audio (all synthesized) =================
const AU = (() => {
  let ctx = null, master = null, sfxBus = null, musBus = null, on = STORE.snd !== false;
  const last = {};
  let noiseBuf = null;
  function init() {
    if (ctx) { if (ctx.state === 'suspended') ctx.resume(); return; }
    try { ctx = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) { return; }
    master = ctx.createGain(); master.gain.value = on ? 0.8 : 0; master.connect(ctx.destination);
    const comp = ctx.createDynamicsCompressor(); comp.threshold.value = -14; comp.ratio.value = 6; comp.connect(master);
    sfxBus = ctx.createGain(); sfxBus.gain.value = 0.7; sfxBus.connect(comp);
    musBus = ctx.createGain(); musBus.gain.value = 0.32; musBus.connect(comp);
    noiseBuf = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate);
    const d = noiseBuf.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  }
  function gate(k, ms) { const n = performance.now(); if (last[k] && n - last[k] < ms) return false; last[k] = n; return true; }
  function tone(f, dur, type, vol, slide, when, bus) {
    if (!ctx || !on) return; const t = when || ctx.currentTime;
    const o = ctx.createOscillator(), g = ctx.createGain();
    o.type = type || 'sine'; o.frequency.setValueAtTime(f, t);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(20, slide), t + dur);
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.006); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g); g.connect(bus || sfxBus); o.start(t); o.stop(t + dur + 0.02);
  }
  function noise(dur, vol, freq, q, type, when, bus, slideTo) {
    if (!ctx || !on) return; const t = when || ctx.currentTime;
    const s = ctx.createBufferSource(); s.buffer = noiseBuf; s.loop = true;
    const fl = ctx.createBiquadFilter(); fl.type = type || 'lowpass'; fl.frequency.setValueAtTime(freq, t); fl.Q.value = q || 1;
    if (slideTo) fl.frequency.exponentialRampToValueAtTime(slideTo, t + dur);
    const g = ctx.createGain(); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    s.connect(fl); fl.connect(g); g.connect(bus || sfxBus); s.start(t, Math.random()); s.stop(t + dur + 0.02);
  }
  const S = {
    hit() { if (gate('hit', 45)) { tone(rnd(900, 1300), 0.05, 'square', 0.045, 300); tone(170, 0.05, 'sine', 0.07, 90); } },
    kill(c) { if (gate('kill', 40)) { const st = typeof V2 !== 'undefined' ? V2.streak : c, f = 300 + Math.min(st, 90) * 9; tone(f, 0.09, 'triangle', 0.12, f * 0.5); noise(0.08, 0.12, 2400, 1, 'bandpass'); if (gate('thump', 90)) tone(120, 0.11, 'sine', 0.22, 55); } },
    streak(t) { if (!ctx || !on) return; const n = ctx.currentTime, b = [523, 587, 659, 784, 880, 1047][Math.min(5, t)]; [1, 1.25, 1.5, 2].forEach((m, i) => { tone(b * m, .16, 'square', .09, 0, n + i * .06); tone(b * m * 2, .12, 'sine', .05, 0, n + i * .06); }); tone(70, .45, 'sine', .4, 32, n); noise(.3, .18, 5000, 1, 'highpass', n + .2); },
    elite() { if (!ctx || !on) return; const n = ctx.currentTime; tone(90, .55, 'sine', .5, 28, n); noise(.5, .3, 1400, .7, 'lowpass', n, 0, 90); [784, 1047, 1568].forEach((f, i) => tone(f, .25, 'triangle', .08, 0, n + .08 + i * .07)); },
    warn() { if (!ctx || !on) return; const n = ctx.currentTime; for (let i = 0; i < 6; i++) { tone(i % 2 ? 440 : 660, .22, 'sawtooth', .16, 0, n + i * .25); } tone(55, 1.6, 'sawtooth', .3, 40, n); },
    pizza() { if (!ctx || !on) return; const n = ctx.currentTime; [659, 523, 659, 523].forEach((f, i) => tone(f, .14, 'square', .1, 0, n + i * .16)); },
    part(q) { if (!ctx || !on) return; const n = ctx.currentTime; for (let i = 0; i <= q + 1; i++) tone(440 * Math.pow(1.26, i), .18, 'square', .08, 0, n + i * .08); if (q >= 2) tone(80, .5, 'sine', .35, 35, n); },
    boom(s) { if (gate('boom' + (s > 1 ? 'b' : ''), s > 1 ? 60 : 70)) { tone(110 * (s > 1 ? 0.7 : 1), 0.35 * s, 'sine', 0.5, 35); noise(0.4 * s, 0.35, 1800, 0.7, 'lowpass', 0, 0, 120); } },
    zap() { if (gate('zap', 70)) { tone(rnd(1200, 1800), 0.08, 'sawtooth', 0.06, 200); noise(0.06, 0.08, 6000, 2, 'highpass'); } },
    whistle() { if (gate('wh', 90)) tone(rnd(700, 900), 0.45, 'sine', 0.06, 2400); },
    crackle() { if (!ctx || !on) return; for (let i = 0; i < 6; i++) noise(0.03, 0.12, 5000, 3, 'bandpass', ctx.currentTime + 0.25 + Math.random() * 0.5); },
    pickup() { if (gate('pk', 35)) tone(rnd(1400, 1700), 0.05, 'sine', 0.04, 2200); },
    level() { if (!ctx || !on) return; const t = ctx.currentTime;[523, 659, 784, 1047, 1319].forEach((f, i) => tone(f, 0.22, 'square', 0.07, 0, t + i * 0.07)); },
    dash() { noise(0.25, 0.25, 600, 1, 'bandpass', 0, 0, 3000); tone(180, 0.2, 'sawtooth', 0.08, 90); },
    hurt() { if (gate('hurt', 150)) { tone(220, 0.2, 'sawtooth', 0.18, 80); noise(0.15, 0.2, 900); } },
    chest() { if (!ctx || !on) return; const t = ctx.currentTime; for (let i = 0; i < 12; i++) tone(600 + i * 90, 0.06, 'square', 0.05, 0, t + i * 0.05); },
    evolve() { if (!ctx || !on) return; const t = ctx.currentTime;[392, 523, 659, 784, 1047, 1568].forEach((f, i) => { tone(f, 0.5, 'sawtooth', 0.06, 0, t + i * 0.09); tone(f * 1.5, 0.5, 'sine', 0.04, 0, t + i * 0.09); }); },
    react() { if (gate('re', 80)) { tone(rnd(300, 500), 0.25, 'sawtooth', 0.09, 1600); noise(0.2, 0.15, 3000, 4, 'bandpass'); } },
    click() { tone(1000, 0.04, 'square', 0.05); },
    honk() { if (!ctx || !on) return; const t = ctx.currentTime; [0, .17].forEach((o, i) => { tone(i ? 349 : 415, .16, 'square', .16, i ? 330 : 400, t + o); tone(i ? 440 : 523, .16, 'sawtooth', .07, 0, t + o); }); },
    loop(n) { if (!ctx || !on) return; const t = ctx.currentTime, k = Math.min(10, 3 + (n / 8 | 0)); for (let i = 0; i < k; i++) tone(600 + i * 80, .3, 'sine', .05, 2400, t + .05 * i); tone(90, .6, 'sine', .5, 30, t + .3); noise(.6, .35, 2000, .7, 'lowpass', t + .3, 0, 150); for (let i = 0; i < 8; i++) noise(.03, .1, 5000, 3, 'bandpass', t + .5 + Math.random() * .5); },
    drift() { if (gate('dr', 120)) { noise(.3, .18, 2400, 4, 'bandpass', 0, 0, 900); tone(520, .2, 'sawtooth', .05, 260); } },
    od() { if (!ctx || !on) return; const t = ctx.currentTime; tone(80, 1.2, 'sawtooth', 0.25, 30); noise(1.2, 0.3, 300, 1, 'lowpass', t, 0, 4000); }
  };
  // simple synthwave sequencer
  let seqTimer = null, step = 0, nextT = 0, intensity = 0;
  const bass = [45, 45, 57, 45, 48, 48, 60, 48, 43, 43, 55, 43, 41, 41, 53, 52];
  const arp = [69, 72, 76, 79, 72, 76, 79, 84];
  const mtof = m => 440 * Math.pow(2, (m - 69) / 12);
  function sched() {
    if (!ctx) return;
    const spb = 60 / 124 / 4;
    while (nextT < ctx.currentTime + 0.12) {
      const s = step % 16, bar = Math.floor(step / 16);
      if (s % 4 === 0) { tone(150, 0.18, 'sine', 0.55, 40, nextT, musBus); }
      if (s % 8 === 4 && intensity > 0.2) noise(0.12, 0.18, 1800, 0.8, 'bandpass', nextT, musBus);
      if (s % 2 === 1) noise(0.03, 0.06 + intensity * 0.05, 8000, 1, 'highpass', nextT, musBus);
      const bn = bass[(bar % 2) * 8 + Math.floor(s / 2)] || 45;
      if (s % 2 === 0) tone(mtof(bn - 12), spb * 1.8, 'sawtooth', 0.09, 0, nextT, musBus);
      if (intensity > 0.45) tone(mtof(arp[(step) % 8] + (bar % 4 === 3 ? -2 : 0)), spb * 0.9, 'square', 0.025 + intensity * 0.015, 0, nextT, musBus);
      nextT += spb; step++;
    }
  }
  return {
    init, S,
    get on() { return on; },
    set on(v) { on = v; STORE.snd = v; saveStore(); if (master) master.gain.value = v ? 0.8 : 0; },
    music(play) { if (!ctx) return; if (play && !seqTimer) { nextT = ctx.currentTime + 0.05; seqTimer = setInterval(sched, 30); } if (!play && seqTimer) { clearInterval(seqTimer); seqTimer = null; } },
    set intensity(v) { intensity = v; }
  };
})();
