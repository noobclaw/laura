// ================= WHITEBOX models: simple primitives, colour = role =================
// Facing +x, y up. Art pass will replace these with MODELS from models.js.
const WB = (() => {
  const H = hex3;
  const eyes = (m, x, y, z, r, col) => { m.mat(H(col || '#ffef5a'), .9, 2.2, 0); m.push().t(x, y, z).sphere(r, 3).pop().push().t(x, y, -z).sphere(r, 3).pop(); };
  const M = {};
  M.player = () => {
    const m = new MB();
    m.mat(H('#2a3040'), .3).push().t(2, 8, 0).rbox(40, 4, 25, 3, 2).pop();
    for (const [x, z, r] of [[-22, 22, 13], [-22, -22, 13], [26, 19, 8], [26, -19, 8]]) m.mat(H('#15151c'), .2, 0, .5).push().t(x, r, z).rx(Math.PI / 2).t(0, -5, 0).cyl(r, 10, 16, 2).pop();
    m.mat(H('#e23a48'), .7).push().t(4, 24, 0).rbox(34, 10, 20, 6, 3).pop();
    m.mat(H('#e23a48'), .7).push().t(30, 22, 0).rbox(12, 8, 16, 5, 3).pop();
    m.mat(H('#fff4c0'), .9, 1.6, 0).push().t(42, 26, 9).sphere(3, 3).pop().push().t(42, 26, -9).sphere(3, 3).pop();
    m.mat(H('#1c1c26'), .3).push().t(-16, 38, 0).rbox(9, 3, 12, 2, 2).pop().push().t(-24, 48, 0).rbox(3, 11, 12, 2, 2).pop();
    m.mat(H('#e8ecf5'), .3).push().t(-12, 58, 0).s(11, 15, 13).sphere(1, 6).pop();
    m.mat(H('#f0b48e'), .3).push().t(-10, 80, 0).sphere(9, 6).pop();
    m.mat(H('#e23a48'), .4).push().t(-10, 86, 0).lathe([[9.4, 0], [8, 5], [0, 7]], 14, true).pop().push().t(0, 86, 0).rbox(7, .8, 7, .6, 1).pop();
    m.mat(H('#3d6fd8'), .3).push().t(-2, 48, 0).tube([[0, 0, 9], [12, -4, 9]], [4, 4], 6).pop().push().t(-2, 48, 0).tube([[0, 0, -9], [12, -4, -9]], [4, 4], 6).pop();
    m.mat(H('#c9d2e2'), .9).push().t(-32, 20, -16).cyl(.8, 58, 6).pop();
    m.mat(H('#ffffff'), .2, .2, 0).push().t(-44, 70, -16).rbox(12, 7, .4, .3, 1).pop();
    return m;
  };
  M.weed = () => { const m = new MB(); m.mat(H('#58b54a'), .35).lathe([[0, 2], [11, 4], [15, 16], [14, 30], [9, 40], [0, 43]], 14, true); m.mat(H('#2f7a32'), .3); for (const s of [1, -1]) m.push().t(0, 30, 13 * s).rx(-.9 * s).t(0, 8, 0).s(2.5, 10, 4).sphere(1, 4).pop(); eyes(m, 12.5, 30, 5, 2.4); m.mat(H('#4a0c18'), .2).push().t(13.5, 20, 0).s(1.5, 3.5, 6).sphere(1, 3).pop(); return m; };
  M.puff = () => { const m = new MB(); m.mat(H('#f5eeb8'), .3, .15).push().t(0, 22, 0).sphere(12, 6).pop(); m.mat(H('#ffffff'), .3); for (let i = 0; i < 10; i++) { const a = i * 2.4, y = Math.cos(i * 1.3); m.push().t(Math.cos(a) * 12 * Math.sqrt(1 - y * y), 22 + y * 12, Math.sin(a) * 12 * Math.sqrt(1 - y * y)).sphere(4, 2).pop(); } eyes(m, 11, 23, 0, 3.4, '#ff3b8a'); return m; };
  M.gnome = () => { const m = new MB(); m.mat(H('#3a5fd0'), .6).lathe([[0, 0], [12, 1], [12, 18], [8, 24], [0, 25]], 12, true); m.mat(H('#f2efe6'), .3).push().t(6, 22, 0).s(6, 9, 8).sphere(1, 4).pop(); m.mat(H('#f0b48e'), .5).push().t(0, 31, 0).sphere(7.5, 5).pop(); m.mat(H('#d83a3a'), .5).push().t(-1, 36, 0).rz(-.15).cone(8.5, 22, 12).pop(); eyes(m, 6.5, 32.5, 3, 1.6, '#ff2030'); return m; };
  M.thorn = () => { const m = new MB(); m.mat(H('#8c4a32'), .3).push().t(0, 18, 0).sphere(14, 5).pop(); m.mat(H('#e0d2b0'), .5); for (let i = 0; i < 14; i++) { const y = 1 - (i + .5) / 14 * 2, r = Math.sqrt(1 - y * y), a = i * 2.4; const d = [Math.cos(a) * r, y, Math.sin(a) * r]; m.push().t(d[0] * 13, 18 + d[1] * 13, d[2] * 13).apply(alignY(d)).cone(2.6, 9, 5).pop(); } eyes(m, 12.5, 21, 4.5, 2, '#ffb02e'); return m; };
  M.spitter = () => { const m = new MB(); m.mat(H('#9a4ad0'), .5).lathe([[0, 0], [12, 2], [14, 14], [10, 26], [12, 32], [0, 33]], 14, true); m.mat(H('#ff5ab0'), .7, 1.4, 0).push().t(10, 28, 0).rz(-Math.PI / 2).torus(5, 1.8, 12, 6).pop(); eyes(m, 11, 18, 5, 2, '#ffffff'); return m; };
  M.brute = () => { const m = new MB(); m.mat(H('#e08a2a'), .45).push().t(0, 34, 0).rbox(34, 32, 32, 12, 4).pop(); m.mat(H('#a35a14'), .4).push().t(26, 30, 0).rbox(12, 22, 26, 8, 3).pop(); m.mat(H('#ffffff'), .6); for (let i = 0; i < 6; i++) m.push().t(38, 26 + (i % 2) * 8, -15 + i * 6).rz(-Math.PI / 2).cone(2.5, 7, 4).pop(); eyes(m, 30, 52, 12, 4.5, '#fff36b'); m.mat(H('#ffd24a'), .9, 1.2, 0).push().t(0, 72, 0).torus(16, 2, 18, 6).pop(); return m; };
  M.boss = () => { const m = new MB(); m.mat(H('#c3cbe0'), .9).lathe([[0, -14], [60, -6], [118, 8], [60, 22], [0, 26]], 32, true); m.mat(H('#7de6ff'), .95, .4).push().t(0, 22, 0).lathe([[44, 0], [36, 22], [0, 38]], 20, true).pop(); for (let i = 0; i < 12; i++) { const a = i / 12 * Math.PI * 2; m.mat(H(['#ff3b4e', '#ffffff', '#3d7bff'][i % 3]), .9, 2, 0).push().t(Math.cos(a) * 100, 8, Math.sin(a) * 100).sphere(5, 2).pop(); } m.mat(H('#7dffb0'), .6, 1.4, 0).push().t(0, -13, 0).torus(30, 3, 24, 6).pop(); return m; };
  M.beacon = () => { const m = new MB(); m.mat(H('#3a4050'), .5).cyl(18, 10, 6, 2); m.mat(H('#58ff8a'), .9, 1.8, 0).push().t(0, 10, 0).cyl(6, 50, 6).pop(); for (const y of [20, 38]) m.push().t(0, y, 0).torus(12, 1.6, 6, 4).pop(); return m; };
  // world
  M.house = () => { const m = new MB(); m.mat(H('#b8bec9'), .2, 0, 0, 1).push().t(0, 56, 0).rbox(170, 52, 105, 2, 1).pop(); m.mat(H('#5a6070'), .2, 0, 0, 2); const pitch = .62, rise = Math.tan(pitch) * 127; for (const s of [1, -1]) m.push().t(0, 108 + rise / 2 - 2, s * 63).rx(s * pitch).rbox(188, 3.5, 82, 1.5, 1).pop(); m.mat(H('#b8bec9'), .2, 0, 0, 1); for (const s of [1, -1]) m.push().t(s * 169, 108, 0).ry(Math.PI / 2).extrude([[-105, 0], [105, 0], [0, rise - 4]], 2).pop(); m.mat(H('#ffc76a'), .7, 1.2, 0); for (const x of [-110, -40, 110]) m.push().t(x, 64, 106).rbox(15, 18, 1, .5, 1).pop(); m.mat(H('#d83a3a'), .6, 0, 0).push().t(40, 42, 106).rbox(14, 30, 1.2, .8, 1).pop(); return m; };
  M.bulbs = () => { const m = new MB(); for (let i = 0; i <= 24; i++) { m.mat(H(['#ff3b4e', '#ffffff', '#3d7bff'][i % 3]), .9, 2.4, 0).push().t(-180 + i * 15, 104, 128).sphere(1.8, 2).pop(); } return m; };
  M.lamp = () => { const m = new MB(); m.mat(H('#2c2c38'), .5, 0, .5).cyl(2.2, 110, 8); m.mat(H('#fff1b8'), .9, 1, 0).push().t(0, 114, 0).rbox(5.5, 5.5, 5.5, 1, 1).pop(); return m; };
  M.tree = () => { const m = new MB(); m.mat(H('#5a4636'), .2, 0, .3).cyl(9, 90, 10); m.mat(H('#3f6a42'), .1, 0, .4, 7); for (const [x, y, z, r] of [[0, 120, 0, 46], [30, 100, 14, 32], [-28, 104, -10, 34], [6, 150, -6, 30]]) m.push().t(x, y, z).sphere(r, 5).pop(); return m; };
  M.bush = () => { const m = new MB(); m.mat(H('#3f6a42'), .1, 0, .4, 7); for (const [x, z, r] of [[-12, 0, 15], [12, 4, 14], [0, -8, 16]]) m.push().t(x, r * .7, z).sphere(r, 4).pop(); return m; };
  M.crate = () => { const m = new MB(); m.mat(H('#d83a3a'), .5, 0, .5).push().t(0, 14, 0).rbox(15, 14, 15, 2, 2).pop(); m.mat(H('#f3efe6'), .3).push().t(0, 14, 0).rbox(15.4, 3, 15.4, 1, 1).pop(); m.mat(H('#fff3a8'), .9, 3, 0).push().t(8, 32, 6).sphere(1.6, 2).pop(); return m; };
  M.grill = () => { const m = new MB(); m.mat(H('#22222c'), .8).push().t(0, 26, 0).lathe([[0, -12], [12, -9], [16, 0]], 14, true).pop(); for (let i = 0; i < 3; i++) { const a = i / 3 * Math.PI * 2; m.tube([[0, 20, 0], [Math.cos(a) * 12, 0, Math.sin(a) * 12]], [1, 1], 4); } m.mat(H('#ff5a12'), .5, 2.4, 0).push().t(0, 26.5, 0).cyl(15, .6, 14).pop(); return m; };
  M.mailbox = () => { const m = new MB(); m.mat(H('#5a4636'), .2).cyl(1.6, 26, 6); m.mat(H('#3a5fd0'), .7).push().t(0, 30, 0).rbox(8, 4.5, 5, 2.5, 2).pop(); return m; };
  M.flagpole = () => { const m = new MB(); m.mat(H('#c9d2e2'), .9, 0, .4).cyl(1.2, 90, 6); m.mat(H('#ffffff'), .3, .1, 0).push().t(-14, 78, 0).rbox(14, 8, .5, .3, 1).pop(); m.mat(H('#d83a3a'), .3, .1, 0).push().t(-14, 74, .6).rbox(14, 1.4, .2, .1, 1).pop().push().t(-14, 79, .6).rbox(14, 1.4, .2, .1, 1).pop(); m.mat(H('#2a4fae'), .3, .1, 0).push().t(-6, 82, .7).rbox(6, 4, .2, .1, 1).pop(); return m; };
  M.pool = () => { const m = new MB(); m.mat(H('#e8ecf0'), .4, 0, 0).push().t(0, 2, 0).rbox(110, 2, 72, 6, 2).pop(); m.mat(H('#2a8fd8'), .95, .35, 0).push().t(0, 3.2, 0).rbox(100, 1, 62, 4, 2).pop(); return m; };
  // weapons / projectiles
  M.saw = () => { const m = new MB(); m.mat(H('#dfe6f2'), .95).push().t(0, -1.5, 0).cyl(13, 3, 16).pop(); m.mat(H('#dfe6f2'), .95); for (let i = 0; i < 10; i++) { const a = i / 10 * Math.PI * 2; m.push().t(Math.cos(a) * 13, 0, Math.sin(a) * 13).ry(-a).rz(-Math.PI / 2).cone(2.6, 6, 3).pop(); } m.mat(H('#e23a48'), .8).push().t(0, 1.6, 0).cyl(4, 1, 10).pop(); return m; };
  M.rocket = () => { const m = new MB(); m.mat(H('#f3efe6'), .6).push().rz(-Math.PI / 2).t(0, -9, 0).cyl(3, 14, 10).pop(); m.mat(H('#e23a48'), .6).push().t(5, 0, 0).rz(-Math.PI / 2).cone(3, 7, 10).pop(); m.mat(H('#3d6fd8'), .5); for (const s of [1, -1]) m.push().t(-8, 0, 4 * s).rbox(3, 2.5, .5, .3, 1).pop(); return m; };
  M.golf = () => { const m = new MB(); m.mat(H('#ffffff'), .6).sphere(6, 4); return m; };
  M.football = () => { const m = new MB(); m.mat(H('#8a4a22'), .5).push().s(1.6, 1, 1).sphere(14, 6).pop(); m.mat(H('#ffffff'), .4).push().t(0, 13.5, 0).rbox(10, .6, 1, .3, 1).pop(); return m; };
  // pickups
  const gem = (c) => () => { const m = new MB(); m.mat(H(c), .95, .9).lathe([[0, -8], [5, 0], [0, 8]], 4, false); return m; };
  M.gemB = gem('#4aa8ff'); M.gemG = gem('#4dff7a'); M.gemR = gem('#ff4a6a');
  M.chest = () => { const m = new MB(); m.mat(H('#2a4fae'), .6).push().t(0, 12, 0).rbox(18, 12, 13, 3, 2).pop(); m.mat(H('#ffd24a'), .9, .3).push().t(0, 12, 0).rbox(18.4, 2, 13.4, 1, 1).pop().push().t(0, 12, 0).rbox(3, 12.4, 13.4, 1, 1).pop(); return m; };
  M.burger = () => { const m = new MB(); m.mat(H('#e8a040'), .5).push().t(0, 4, 0).cyl(10, 4, 14, 1.5).pop(); m.mat(H('#5a2a14'), .3).push().t(0, 8, 0).cyl(10.5, 3, 14).pop(); m.mat(H('#4dbf4a'), .3).push().t(0, 11, 0).cyl(11, 1, 14).pop(); m.mat(H('#e8a040'), .5).push().t(0, 12, 0).lathe([[10, 0], [9, 4], [0, 7]], 14, true).pop(); return m; };
  M.magnet = () => { const m = new MB(); m.mat(H('#e23a48'), .6).push().t(0, 12, 0).rx(Math.PI / 2).torus(8, 3, 12, 6).pop(); m.mat(H('#c9d2e2'), .9).push().t(-4, 4, 8).rbox(3, 3, 3, 1, 1).pop(); return m; };
  M.bomb = () => { const m = new MB(); m.mat(H('#e23a48'), .6).push().cyl(5, 18, 12, 1).pop(); m.mat(H('#fff3a8'), .9, 3, 0).push().t(0, 22, 0).sphere(1.6, 2).pop(); return m; };
  M.coin = () => { const m = new MB(); m.mat(H('#ffd24a'), .95, .5).push().rx(Math.PI / 2).t(0, -1, 0).cyl(8, 2, 16).pop(); return m; };
  function alignY(d) { // rotation taking +y to direction d
    const y = [0, 1, 0], ax = [y[1] * d[2] - y[2] * d[1], y[2] * d[0] - y[0] * d[2], y[0] * d[1] - y[1] * d[0]]; const s = Math.hypot(...ax), c = d[1];
    if (s < 1e-5) return c > 0 ? M4.id() : M4.RX(Math.PI);
    const k = ax.map(v => v / s), a = Math.atan2(s, c), ca = Math.cos(a), sa = Math.sin(a), t = 1 - ca; const [x, yy, z] = k; const R = M4.id();
    R[0] = t * x * x + ca; R[1] = t * x * yy + sa * z; R[2] = t * x * z - sa * yy; R[4] = t * x * yy - sa * z; R[5] = t * yy * yy + ca; R[6] = t * yy * z + sa * x; R[8] = t * x * z + sa * yy; R[9] = t * yy * z - sa * x; R[10] = t * z * z + ca; return R;
  }
  return M;
})();
