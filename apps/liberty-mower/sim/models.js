// ================= procedural 3D models (facing +x, y up) =================
const C = s => hex3(s);
const COL = {
  red: C('#d81e34'), redD: C('#8e0c1f'), white: C('#f3efe6'), navy: C('#1d357f'), gold: C('#e8b43a'), chrome: C('#c9d2e2'),
  tire: C('#16141c'), gun: C('#3a4256'), skin: C('#e9a882'), jeans: C('#3f63b0'), boot: C('#6b3a1d'), brown: C('#5a3218'),
  leaf: C('#2f8f3c'), leafD: C('#17562a'), lime: C('#8be04a'), ink: C('#120c1c'),
};
function flagPart(mb, w, h, nx, ny, phase) {
  // waving flag in local XY plane (pole at x=0, extends -x), both sides
  const pts = [];
  for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) { const u = i / nx, v = j / ny; pts.push([-u * w, h - v * h, Math.sin(u * 7 + phase) * u * 3.5, u, v]); }
  const colAt = (u, v) => (u < .42 && v < .54) ? COL.navy : (Math.floor(v * 13) % 2 ? COL.white : COL.red);
  for (const side of [1, -1]) {
    const base = mb._begin();
    for (const p of pts) mb._v(p[0], p[1], p[2], 0, 0, side, colAt(p[3], p[4]));
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const a = base + j * (nx + 1) + i, b = a + 1, c = a + nx + 1, d = c + 1; side > 0 ? mb.idx.push(a, c, b, b, c, d) : mb.idx.push(a, b, c, b, d, c); }
  }
}
function plaidFn(x, y, z) { const a = (Math.floor((y + 3) * 3.2) % 3 === 0), b = (Math.floor((Math.atan2(z, x) + 4) * 2.2) % 3 === 0); return a && b ? C('#2a0a12') : (a || b) ? C('#6a0f1e') : COL.red; }

function buildDad(MC = COL.red, SC = C('#2f5fc0')) { // MC：割草機車身顏色；SC：上衣顏色（漢克是藍上衣、紅帽、紅車）
  const m = new MB();
  // ---- mower ----
  m.veh = 1; m.mat(COL.gun, .5).push().t(4, 9, 0).rbox(42, 4.5, 25, 3.5, 3).pop();
  m.mat(C('#232836'), .3).push().t(4, 5.5, 0).rbox(43, 1.5, 26, 1.5, 2).pop();
  for (const [x, z, R, r] of [[-22, 23, 11, 6.5], [-22, -23, 11, 6.5], [27, 19, 7, 4.2], [27, -19, 7, 4.2]]) {
    const y = R + r - 1;
    m.mat(COL.tire, .15, 0, .6).push().t(x, y, z).rx(Math.PI / 2).torus(R, r, 22, 10).pop();
    m.mat(COL.gold, .75).push().t(x, y, z).rx(Math.PI / 2).t(0, -2.5, 0).cyl(R * .82, 5, 18, 1).pop();
    m.mat(COL.chrome, .95).push().t(x, y, z + Math.sign(z) * 2.8).sphere(R * .28, 4).pop();
  }
  m.mat(MC, .8).push().t(-14, 25, 0).rbox(17, 9, 23, 6, 4).pop();
  m.mat(MC, .85).push().t(15, 24, 0).rbox(26, 10, 17, 8, 5).pop();
  m.mat(MC, .9).push().t(20, 31, 0).s(24, 7.5, 15).sphere(1, 8).pop();
  m.mat(COL.white, .6).push().t(20, 38.2, 0).rbox(23, .9, 3.2, .8, 2).pop();
  m.mat(COL.navy, .6).push().t(20, 38, 4.6).rbox(22, .8, 1.1, .5, 1).pop().push().t(20, 38, -4.6).rbox(22, .8, 1.1, .5, 1).pop();
  for (let i = 0; i < 4; i++) m.mat(C('#3a0610'), .3).push().t(4 + i * 5, 28, 17.4).rz(-.5).rbox(.9, 4, .6, .4, 1).pop().push().t(4 + i * 5, 28, -17.4).rz(-.5).rbox(.9, 4, .6, .4, 1).pop();
  m.mat(COL.chrome, .95).push().t(41, 25, 0).rbox(2.2, 7, 11, 1.5, 2).pop();
  m.mat(C('#fff2c0'), .9, 1.2).push().t(40, 33, 9).sphere(3, 5).pop().push().t(40, 33, -9).sphere(3, 5).pop();
  m.mat(COL.chrome, .95).push().t(-4, 34, -14).cyl(1.8, 16, 12, .5).pop();
  m.mat(C('#232836'), .4).push().t(-4, 50, -14).cyl(2.4, 2, 12).pop();
  m.mat(C('#1c1a24'), .35).push().t(-15, 37, 0).rbox(10, 3, 13, 2.5, 3).pop();
  m.mat(C('#1c1a24'), .35).push().t(-25, 48, 0).rz(.12).rbox(3, 12, 13, 2.5, 3).pop();
  m.mat(C('#2c2a38'), .6).tube([[16, 34, 0], [10, 46, 0], [6, 53, 0]], [1.4, 1.3, 1.2], 8);
  m.mat(C('#1c1a24'), .5).push().t(6, 54, 0).rz(.55).torus(6.5, 1.3, 20, 8).pop();
  // flag pole + flag
  m.mat(COL.chrome, .9).push().t(-32, 26, -18).cyl(.8, 62, 8).pop();
  m.mat(COL.gold, .8, .2).push().t(-32, 89, -18).sphere(1.8, 3).pop();
  m.mat(COL.white, .2, 0, 0).push().t(-32, 72, -18); flagPart(m, 26, 16, 12, 8, 0); m.pop(); m.veh = 0;
  // ---- Big Dale ----
  for (const s of [1, -1]) {
    m.mat(COL.jeans, .2, 0, 1, 6).tube([[-15, 43, 7 * s], [-4, 45, 8 * s], [7, 46, 8.5 * s]], [6, 5.6, 5.2], 12);
    m.mat(COL.jeans, .2, 0, 1, 6).tube([[7, 46, 8.5 * s], [11, 38, 9 * s], [13, 31, 9 * s]], [5.2, 4.6, 4.4], 12);
    m.mat(COL.boot, .45).push().t(16, 29, 9 * s).rbox(6.5, 3.2, 3.8, 2, 3).pop();
  }
  m.mat(SC, .25, 0, 1, 5).push().t(-15, 63, 0).s(13.5, 19, 15).sphere(1, 10).pop();
  m.mat(SC, .25, 0, 1, 5).push().t(-9, 56, 0).s(11, 12, 13).sphere(1, 10).pop();
  m.mat(C('#3a2414'), .4).push().t(-12, 47.5, 0).s(13, 2.5, 14).sphere(1, 6).pop();
  m.mat(COL.gold, .85).push().t(0.5, 47.5, 0).rbox(1, 2.5, 3.5, .8, 2).pop();
  for (const s of [1, -1]) {
    m.mat(COL.red, .25, 0, 1, 5).tube([[-14, 75, 14 * s], [-8, 68, 16.5 * s], [-2, 62, 16 * s]], [5, 4.8, 4.4], 12);
    m.mat(COL.white, .3).push().t(-1, 61.5, 15.5 * s).sphere(4.4, 5).pop();
    m.mat(COL.skin, .35).tube([[-1, 61, 15.5 * s], [3, 57, 11 * s], [6, 55, 7 * s]], [3.8, 3.4, 3.2], 10);
    m.mat(COL.skin, .35).push().t(6.5, 54.5, 6 * s).sphere(3.6, 5).pop();
  }
  m.mat(COL.skin, .35).push().t(-13, 78, 0).cyl(5.5, 7, 14).pop();
  m.mat(COL.skin, .4).push().t(-12, 90, 0).s(9.5, 10.5, 9.5).sphere(1, 10).pop();
  m.mat(COL.skin, .4).push().t(-8.5, 84.5, 0).s(7.5, 5, 8).sphere(1, 8).pop();
  m.mat(COL.skin, .5).push().t(-2.4, 89.5, 0).s(3.2, 2.6, 2.6).sphere(1, 5).pop();
  for (const s of [1, -1]) m.mat(COL.skin, .3).push().t(-14, 90, 9.4 * s).s(2.2, 3.2, 1.3).sphere(1, 4).pop();
  m.mat(COL.brown, .3).push().t(-2.6, 86.2, 0).rz(-.1).rbox(3, 2.2, 7.4, 1.8, 3).pop();
  m.mat(C('#0e0c1a'), .98, .15).push().t(-2.2, 92.6, 0).rbox(1.6, 2.6, 8.4, 1.2, 2).pop();
  m.mat(C('#3de0ff'), .98, .9, 0).push().t(-.5, 93.6, 3.5).rbox(.3, .5, 2.6, .2, 1).pop().push().t(-.5, 93.6, -3.5).rbox(.3, .5, 2.6, .2, 1).pop();
  m.mat(C('#ffd24a'), .9).push().t(-8, 93.5, 0).rbox(5, .4, 9.2, .3, 1).pop();
  m.mat(COL.red, .45).push().t(-12, 94.5, 0).lathe([[10.4, 0], [10.2, 3], [8.8, 6.5], [5.5, 9], [0, 10]], 22, true, (x) => x > 4 ? COL.white : COL.red).pop();
  m.mat(COL.redD, .5).push().t(-1.5, 95.3, 0).rz(-.08).rbox(8, .7, 7.2, .7, 2).pop();
  m.mat(COL.navy, .4).push().t(-2.2, 100, 0).rz(-.8).rbox(.4, 1.6, 1.6, .3, 1).pop();
  return m;
}
function buildWeed() {
  const m = new MB();
  m.mat(COL.leafD, .3);
  for (let i = 0; i < 4; i++) { const a = i / 4 * Math.PI * 2 + .4; m.tube([[Math.cos(a) * 6, 8, Math.sin(a) * 6], [Math.cos(a) * 12, 3, Math.sin(a) * 12], [Math.cos(a) * 18, 0.6, Math.sin(a) * 18]], [3, 2.2, 1.2], 8); }
  m.mat(COL.leaf, .45).lathe([[0, 4], [9, 6], [14, 13], [16, 22], [14.5, 32], [10, 40], [4, 45], [0, 46]], 22, true, (x, y, z) => { const t = y / 46; const base = [lerp(.02, .25, t), lerp(.12, .55, t), lerp(.03, .07, t)]; return x > 8 ? [base[0] * 1.25 + .05, base[1] * 1.15, base[2] * 1.4] : base; });
  for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2, y = 14 + (i % 3) * 8; m.mat(C('#d4f0a0'), .6).push().t(Math.cos(a) * 15, y, Math.sin(a) * 15).ry(-a).rz(-Math.PI / 2).cone(1.6, 5, 6).pop(); }
  m.mat(C('#3a0612'), .2).push().t(13.2, 22, 0).s(2.5, 6.5, 8.5).sphere(1, 6).pop();
  for (let i = 0; i < 6; i++) { const z = -6 + i * 2.4; m.mat(COL.white, .6).push().t(14.3, 27, z).rz(Math.PI).cone(1.1, 3.4, 5).pop().push().t(14.3, 17, z + 1.2).cone(1.1, 3.4, 5).pop(); }
  for (const s of [1, -1]) {
    m.mat(C('#eaff5a'), .9, 1.6, 0).push().t(12.4, 33.5, 5.2 * s).s(2, 2.6, 2.6).sphere(1, 4).pop();
    m.mat(COL.ink, .2).push().t(13.6, 37.5, 5.5 * s).rx(.5 * s).rbox(1, .9, 3.8, .6, 1).pop();
  }
  const leaves = [[0, 44, 0, 0, .15], [-4, 40, 9, .9, .5], [-4, 40, -9, -.9, .5], [2, 30, 15, 1.4, .9], [2, 30, -15, -1.4, .9]];
  for (const [x, y, z, a, tilt] of leaves) {
    m.mat(COL.leaf, .5).push().t(x, y, z).rx(a).rz(tilt * .3).t(0, 9, 0).s(2.2, 11, 5.5).sphere(1, 6, (lx, ly) => ly > .2 ? COL.lime : COL.leafD).pop();
    const tx = x, ty = y + Math.cos(a) * 20, tz = z + Math.sin(a) * -20 * -1;
    m.mat(C('#9bfff0'), .9, 2.2, 0).push().t(x, y, z).rx(a).t(0, 20.5, 0).sphere(1.6, 3).pop();
  }
  return m;
}
function buildGnome() {
  const m = new MB();
  for (const s of [1, -1]) m.mat(C('#4a2a16'), .5).push().t(2, 3, 5 * s).rbox(6, 3, 3.6, 1.6, 2).pop();
  m.mat(C('#2f5fd0'), .85).lathe([[0, 4], [13, 5], [14, 12], [12, 22], [8, 27], [0, 28]], 20, true);
  m.mat(C('#141428'), .5).push().t(0, 14, 0).torus(13.3, 1.6, 20, 6).pop();
  m.mat(COL.gold, .9).push().t(13.5, 14, 0).rbox(1, 2.4, 3, .5, 1).pop();
  m.mat(COL.white, .55).push().t(6.5, 24, 0).s(7, 11, 9.5).sphere(1, 8).pop();
  m.mat(C('#f0b896'), .85).push().t(1, 33, 0).sphere(8.5, 8).pop();
  m.mat(C('#ff8a8a'), .9).push().t(9, 31.5, 0).sphere(2.8, 4).pop();
  for (const s of [1, -1]) m.mat(C('#ff2030'), .9, 2, 0).push().t(8, 35, 3.6 * s).rx(.35 * s).rbox(.6, .8, 2.2, .4, 1).pop();
  m.mat(COL.red, .8).push().t(0, 38, 0).rz(-.18).lathe([[9.5, 0], [8.5, 6], [6, 14], [3, 21], [0, 26]], 18, true).pop();
  m.mat(C('#120c1c'), .3).push().t(-6, 18, 9).rz(.8).rbox(.4, 4, .3, .2, 1).pop().push().t(4, 34, -7).rz(-.6).rbox(.3, 3, .3, .2, 1).pop();
  m.mat(C('#7a5230'), .3).tube([[-2, 12, -13], [-2, 26, -14], [-2, 40, -14]], [1, 1, 1], 6);
  m.mat(COL.chrome, .95).push().t(-2, 8, -14).rbox(3.5, 4.5, .6, .8, 2).pop();
  return m;
}
function buildPuff() {
  const m = new MB();
  m.mat(C('#fff2a0'), .5, 1.2, 0).push().t(0, 24, 0).sphere(8, 6).pop();
  for (let i = 0; i < 26; i++) { const y0 = 1 - (i + .5) / 26 * 2, r0 = Math.sqrt(1 - y0 * y0), a = i * 2.399; const x = Math.cos(a) * r0, z = Math.sin(a) * r0; m.mat(C('#f7f4ea'), .3).push().t(x * 11, 24 + y0 * 11, z * 11).sphere(4.6, 3).pop(); m.mat(C('#ffffff'), .3, .4).tube([[x * 12, 24 + y0 * 12, z * 12], [x * 18, 24 + y0 * 18, z * 18]], [.4, .2], 4); }
  m.mat(COL.white, .9).push().t(11, 25, 0).sphere(5, 5).pop();
  m.mat(C('#1a0f30'), .95).push().t(15, 25.5, 0).sphere(2.4, 4).pop();
  m.mat(C('#ff3b8a'), .9, 1.5).push().t(16.5, 25.8, 0).sphere(.9, 2).pop();
  m.mat(COL.leafD, .3).tube([[0, 13, 0], [0, 6, 0], [2, 1, 0]], [1.6, 1.2, .8], 6);
  return m;
}
function buildTrap() {
  const m = new MB();
  m.mat(COL.leafD, .3).tube([[0, 0, 0], [-4, 20, 0], [0, 40, 0], [6, 52, 0]], [9, 8, 7, 6], 14);
  for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2; m.mat(COL.leaf, .4).push().ry(a).t(22, 4, 0).rz(-.25).s(22, 3, 9).sphere(1, 6, (x) => x > .3 ? COL.lime : COL.leafD).pop(); }
  // jaws
  const jaw = (up) => {
    m.push().t(8, 60, 0).rz(up ? .45 : -.25);
    m.mat(C('#3faa4a'), .55).push().s(26, up ? 16 : 13, 22).lathe([[0, 0], [.6, up ? .12 : -.12], [.92, up ? .4 : -.4], [1, up ? .8 : -.7], [.9, up ? 1 : -.9], [0, up ? 1.02 : -.92]].map(p => [p[0], p[1]]), 20, true, (x, y) => Math.abs(y) < .25 ? C('#c4152f') : (Math.abs(y) < .5 ? C('#7ac944') : COL.leaf)).pop();
    for (let i = 0; i < 12; i++) { const a = i / 12 * Math.PI * 2; m.mat(COL.white, .8).push().t(Math.cos(a) * 24, 0, Math.sin(a) * 20).rz(up ? Math.PI : 0).cone(1.6, 6, 5).pop(); }
    m.pop();
  };
  jaw(true); jaw(false);
  m.mat(C('#5a0d1e'), .3).push().t(10, 60, 0).s(20, 4, 17).sphere(1, 6).pop();
  for (const s of [1, -1]) { m.mat(COL.leafD, .3).tube([[0, 74, 8 * s], [-4, 86, 10 * s]], [1.6, 1.4], 6); m.mat(C('#fff36b'), .9, 2.2, 0).push().t(-4, 88, 10 * s).sphere(3.2, 4).pop(); }
  m.mat(COL.gold, .95, .6).push().t(4, 84, 0).rx(.2).torus(13, 1.6, 24, 6).pop();
  return m;
}
function buildUFO() {
  const m = new MB();
  m.mat(C('#c3cbe0'), .95).lathe([[0, -14], [40, -10], [96, 0], [118, 10], [96, 18], [50, 24], [0, 26]], 40, true, (x, y) => y > 9 && y < 12 ? C('#55607a') : C('#c3cbe0'));
  m.mat(C('#7dffb0'), .6, 1.4, 0).push().t(0, -13, 0).torus(32, 3, 32, 6).pop();
  for (let i = 0; i < 16; i++) { const a = i / 16 * Math.PI * 2, c = [COL.red, COL.white, C('#3d7bff')][i % 3]; m.mat(c, .9, 2, 0).push().t(Math.cos(a) * 104, 10, Math.sin(a) * 104).sphere(4.5, 3).pop(); }
  m.mat(C('#5fd2ff'), .98, .25).push().t(0, 24, 0).lathe([[46, 0], [44, 14], [34, 30], [18, 40], [0, 43]], 28, true).pop();
  m.mat(C('#62e05a'), .5).push().t(0, 40, 0).sphere(15, 6).pop();
  for (const s of [1, -1]) m.mat(C('#05040a'), .98).push().t(11, 44, 6 * s).s(3, 5.5, 3).sphere(1, 4).pop();
  return m;
}
function buildHouse(roofCol, sidingCol) {
  const m = new MB(); roofCol = roofCol || C('#3a4058'); sidingCol = sidingCol || C('#bcd0e6');
  const hw = 170, hd = 105, wh = 104;
  m.mat(C('#8a5a48'), .2, 0, 0, 3).push().t(0, 6, 0).rbox(hw + 6, 6, hd + 6, 2, 2).pop();
  m.mat(sidingCol, .25, 0, 0, 1).push().t(0, 12 + wh / 2, 0).rbox(hw, wh / 2, hd, 2, 2).pop();
  // gable roof as two thick slabs
  const pitch = .62, half = (hd + 22) / Math.cos(pitch), rise = Math.tan(pitch) * (hd + 22);
  for (const s of [1, -1]) m.mat(roofCol, .2, 0, 0, 2).push().t(0, 12 + wh + rise / 2 - 2, s * (hd + 22) / 2).rx(s * pitch).rbox(hw + 18, 3.5, half / 2 + 2, 1.5, 2).pop();
  for (const s of [1, -1]) m.mat(sidingCol, .2, 0, 0, 1).push().t(s * (hw - 1), 12 + wh, 0).ry(Math.PI / 2).extrude([[-hd, 0], [hd, 0], [0, rise - 4]], 2).pop();
  m.mat(C('#f3efe6'), .4, 0, 0).push().t(0, 12 + wh + 1, hd + 4).rbox(hw + 4, 2.5, 3, 1, 1).pop();
  m.mat(C('#8a3b2b'), .2, 0, 0, 3).push().t(hw * .55, 12 + wh + rise * .6, -20).rbox(13, 40, 13, 1.5, 2).pop();
  m.mat(C('#3a1f18'), .2, 0, 0).push().t(hw * .55, 12 + wh + rise * .6 + 40, -20).rbox(15, 2.5, 15, 1, 1).pop();
  // windows front & sides
  const win = (x, y, z, ry) => {
    m.push().t(x, y, z).ry(ry || 0);
    m.mat(C('#f3efe6'), .5, 0, 0).rbox(17, 21, 2.2, 1, 1);
    m.mat(C('#ffc76a'), .8, 1.1, 0).push().t(0, 0, 1.2).rbox(14, 18, 1.4, .5, 1).pop();
    m.mat(C('#f3efe6'), .5, 0, 0).push().t(0, 0, 2.6).rbox(1, 18, .6, .3, 1).pop().push().t(0, 0, 2.6).rbox(14, 1, .6, .3, 1).pop();
    m.mat(C('#23408f'), .4, 0, 0).push().t(-22, 0, 1.2).rbox(4.5, 21, 1.2, .6, 1).pop().push().t(22, 0, 1.2).rbox(4.5, 21, 1.2, .6, 1).pop();
    m.pop();
  };
  win(-110, 66, hd + 1); win(110, 66, hd + 1); win(-40, 66, hd + 1);
  // door + porch
  m.mat(C('#f3efe6'), .5, 0, 0).push().t(40, 46, hd + 1.5).rbox(19, 36, 2, 1, 1).pop();
  m.mat(COL.red, .8, 0, 0).push().t(40, 44, hd + 3).rbox(15, 32, 1.4, 1, 2).pop();
  m.mat(C('#ffc76a'), .8, 1, 0).push().t(40, 64, hd + 4.6).rbox(7, 6, .6, .4, 1).pop();
  m.mat(COL.gold, .9, 0, 0).push().t(50, 42, hd + 5).sphere(1.4, 2).pop();
  m.mat(C('#9c968c'), .2, 0, 0).push().t(40, 4, hd + 22).rbox(38, 4, 20, 1.5, 1).pop().push().t(40, 9, hd + 14).rbox(32, 3, 12, 1.5, 1).pop();
  m.mat(C('#f3efe6'), .4, 0, 0).push().t(40, 88, hd + 24).rbox(44, 3, 24, 1.5, 2).pop();
  for (const s of [1, -1]) m.mat(C('#f3efe6'), .4, 0, 0).push().t(40 + 38 * s, 12, hd + 40).cyl(3, 74, 12).pop();
  m.mat(C('#fff1b0'), .9, 2, 0).push().t(62, 70, hd + 5).sphere(2.6, 3).pop();
  // flag on porch post
  m.mat(COL.chrome, .9, 0, 0).push().t(78, 70, hd + 40).rz(.5).cyl(.6, 34, 6).pop();
  m.push().t(66, 100, hd + 40).rz(.5).ry(Math.PI / 2); m.mat(COL.white, .2, 0, 0); flagPart(m, 22, 13, 10, 7, 1.2); m.pop();
  return m;
}
function buildBulbs(hw, hd, wh) {
  const m = new MB(); hw = hw || 170; hd = hd || 105; wh = wh || 104;
  const n = 26;
  for (let i = 0; i <= n; i++) { const x = -hw - 10 + i / n * (hw * 2 + 20), y = 12 + wh - 3 - Math.sin(i / n * Math.PI * 6) * 2.5 - 2; const c = [COL.red, C('#ffffff'), C('#3d7bff')][i % 3]; m.mat(c, .9, 2.4, 0).push().t(x, y, hd + 22).sphere(1.8, 2).pop(); }
  return m;
}
function buildLamp() {
  const m = new MB();
  m.mat(C('#25222f'), .5, 0, .5).push().t(0, 0, 0).cyl(6, 6, 12, 1.5).pop();
  m.mat(C('#2c2940'), .6, 0, .5).push().t(0, 6, 0).cyl(2.2, 104, 10).pop();
  m.mat(C('#2c2940'), .6, 0, .5).push().t(0, 108, 0).lathe([[0, 0], [7, 0], [9, 12], [9, 12], [0, 20]], 4, false).pop();
  m.mat(C('#fff1b8'), .9, 2.2, 0).push().t(0, 114, 0).rbox(5.5, 5.5, 5.5, 1, 1).pop();
  return m;
}
function buildFence() {
  const m = new MB();
  m.mat(C('#ece6da'), .35, 0, .4).push().t(0, 14, 0).rbox(60, 1.5, 1, .4, 1).pop().push().t(0, 26, 0).rbox(60, 1.5, 1, .4, 1).pop();
  for (let i = 0; i < 9; i++) { const x = -56 + i * 14; m.mat(C('#f6f2ea'), .35, 0, .4).push().t(x, 17, 2).rbox(3.5, 17, 1, .5, 1).pop().push().t(x, 34, 2).ry(Math.PI / 4).cone(4.6, 6, 4).pop(); }
  return m;
}
function buildTree(seed) {
  const m = new MB(); let s = seed || 1; const r = () => (s = (s * 16807) % 2147483647) / 2147483647;
  m.mat(C('#4a2f1e'), .2, 0, .4, 8).tube([[0, 0, 0], [2, 40, 0], [-2, 80, 3], [0, 110, 0]], [13, 10, 8, 6], 12);
  m.mat(C('#4a2f1e'), .2, 0, .4).tube([[0, 70, 0], [26, 96, 8], [40, 112, 10]], [6, 4, 3], 8);
  for (let i = 0; i < 9; i++) { const a = r() * Math.PI * 2, d = 20 + r() * 40, y = 110 + r() * 50; const rr = 34 + r() * 18; const g = .7 + r() * .5; m.mat([.03 * g, .16 * g, .05 * g], .12, 0, .5, 7).push().t(Math.cos(a) * d, y, Math.sin(a) * d).s(rr, rr * .82, rr).sphere(1, 6).pop(); }
  return m;
}
function buildBush() {
  const m = new MB();
  for (const [x, z, r, g] of [[-14, 0, 15, .9], [12, 4, 14, .8], [0, -8, 17, 1.1], [2, 10, 13, 1]]) m.mat([.04 * g, .2 * g, .07 * g], .15, 0, .5, 7).push().t(x, r * .75, z).s(r, r * .8, r).sphere(1, 6).pop();
  for (let i = 0; i < 7; i++) { const a = i * 2.4; m.mat([COL.red, C('#ffffff'), C('#3d7bff')][i % 3], .5, .25, 0).push().t(Math.cos(a) * 16, 18 + (i % 3) * 3, Math.sin(a) * 12).sphere(2, 2).pop(); }
  return m;
}
function buildCrate() {
  const m = new MB();
  m.mat(COL.red, .55, 0, .6).push().t(0, 14, 0).rbox(15, 14, 15, 2.5, 3).pop();
  m.mat(COL.white, .4).push().t(0, 14, 0).rbox(15.4, 3.4, 15.4, 1, 1).pop();
  m.mat(COL.navy, .5).push().t(15.4, 14, 0).rz(Math.PI / 2).ry(Math.PI / 2).extrude([0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(i => { const a = -Math.PI / 2 + i * Math.PI / 5, rr = i % 2 ? 2.6 : 6; return [Math.cos(a) * rr, Math.sin(a) * rr]; }), 1).pop();
  m.mat(C('#3a2a18'), .2).tube([[4, 28, 4], [6, 34, 6], [10, 36, 4]], [.7, .6, .5], 5);
  m.mat(C('#fff3a8'), .9, 3, 0).push().t(10, 36.5, 4).sphere(1.4, 2).pop();
  return m;
}
function buildGrill() {
  const m = new MB();
  for (let i = 0; i < 3; i++) { const a = i / 3 * Math.PI * 2; m.mat(C('#2a2834'), .5).tube([[0, 26, 0], [Math.cos(a) * 12, 0, Math.sin(a) * 12]], [1, 1], 6); }
  m.mat(C('#18161f'), .85).push().t(0, 26, 0).lathe([[0, -12], [10, -10], [15, -4], [16, 0]], 18, true).pop();
  m.mat(C('#ff5a12'), .5, 2.5, 0).push().t(0, 26.5, 0).cyl(15, .6, 18).pop();
  m.mat(C('#24222e'), .9).push().t(-4, 31, 0).rz(.9).lathe([[16, 0], [15, 4], [10, 10], [0, 12]], 18, true).pop();
  return m;
}
function buildMailbox() {
  const m = new MB();
  m.mat(C('#5a4030'), .2).push().cyl(1.8, 26, 8).pop();
  m.mat(C('#2a4fae'), .8).push().t(0, 30, 0).rz(Math.PI / 2).ry(0).lathe([[0, -8], [5, -8], [5, -8], [5, 8], [5, 8], [0, 8]], 16, false, null, 0, Math.PI).pop();
  m.mat(C('#2a4fae'), .8).push().t(0, 27.5, 0).rbox(8, 2.5, 5, .5, 1).pop();
  m.mat(COL.red, .7).push().t(-2, 34, 5.6).rbox(.5, 4, .4, .2, 1).pop();
  return m;
}
// v2 英雄：聖誕老人（在老爸的車上改裝：聖誕帽、白鬍子、禮物袋、鹿角和紅鼻子）
function buildSanta() {
  const m = buildDad(C('#1f8a3c'), COL.red), W = C('#f6f3ea'); // 聖誕老人：綠色雪橇車、金色滑橇、紅衣
  m.veh = 1; for (const sd of [1, -1]) m.mat(COL.gold, .95, .35).tube([[-36, 3, 25 * sd], [28, 3, 25 * sd], [43, 9, 25 * sd], [47, 22, 25 * sd], [42, 30, 25 * sd]], [2.2, 2.2, 2.2, 1.8, 1.2], 8);
  m.mat(COL.gold, .9, .3).push().t(20, 38.6, 0).rbox(23.4, 1, 4, .8, 2).pop(); m.veh = 0;
  m.mat(COL.red, .5).push().t(-12, 96, 0).lathe([[11.5, 0], [10, 5], [7, 12], [3.5, 19], [0, 24]], 18, true).pop();
  m.mat(W, .3).push().t(-12, 96, 0).torus(11, 3.2, 18, 8).pop().push().t(-17, 121, 0).sphere(4.6, 6).pop();
  m.mat(W, .25).push().t(-5.5, 82, 0).s(7.5, 9.5, 9.5).sphere(1, 8).pop().push().t(-3, 87.5, 0).rbox(2.4, 1.6, 7, 1.4, 2).pop();
  m.mat(W, .3).push().t(-12, 50, 0).s(15.5, 3.4, 16.5).sphere(1, 8).pop();
  m.mat(C('#141018'), .7).push().t(-11, 55, 0).s(14.6, 2.6, 15.6).sphere(1, 8).pop(); m.mat(COL.gold, .9, .3).push().t(3.5, 55, 0).rbox(1.2, 3.4, 4.4, .8, 2).pop();
  m.veh = 1; m.mat(C('#7a4a22'), .3).push().t(-38, 46, 0).s(15, 19, 16).sphere(1, 9).pop(); m.mat(C('#5a3414'), .3).push().t(-36, 64, 0).cyl(5, 5, 10).pop();
  for (const [c, x, y, z] of [['#2fbf4a', -44, 68, 6], ['#ffd24a', -34, 70, -7], ['#3d7bff', -41, 72, -2]]) { m.mat(C(c), .7, .2).push().t(x, y, z).ry(.5).rbox(5, 5, 5, 1, 2).pop(); m.mat(W, .6).push().t(x, y + 5.2, z).rbox(5.2, .7, 1.1, .4, 1).pop(); }
  for (const s of [1, -1]) { m.mat(C('#8a5a2a'), .4).tube([[34, 36, 8 * s], [38, 50, 12 * s], [34, 62, 17 * s]], [1.8, 1.5, 1.1], 7).tube([[37, 48, 11 * s], [45, 55, 13 * s]], [1.3, .9], 6).tube([[36, 56, 15 * s], [43, 64, 20 * s]], [1.2, .8], 6); }
  m.mat(C('#ff2a2a'), .9, 1.8).push().t(45, 27, 0).sphere(4.6, 6).pop();
  for (let k = 0; k < 6; k++) m.mat(C(['#ff3b4e', '#2fbf4a', '#ffd24a'][k % 3]), .9, 1.6).push().t(-20 + k * 9, 16, 26.5).sphere(1.8, 4).pop().push().t(-20 + k * 9, 16, -26.5).sphere(1.8, 4).pop(); m.veh = 0;
  return m;
}
// v2 英雄：寶寶（三輪學步割草車、大頭、圍兜、奶嘴、奶瓶、氣球）
function buildBaby() {
  const m = new MB(), SK = COL.skin, PK = C('#ff9ec4'), BL = C('#7ecbff'), W = C('#f6f3ea');
  m.veh = 1; m.mat(BL, .7).push().t(0, 10, 0).rbox(30, 5, 21, 5, 4).pop(); m.mat(W, .6).push().t(0, 16, 0).torus(24, 3.4, 22, 8).pop();
  for (const [x, z, R] of [[24, 0, 9], [-20, 19, 8], [-20, -19, 8]]) { m.mat(COL.tire, .15, 0, .6).push().t(x, R, z).rx(Math.PI / 2).torus(R * .7, R * .42, 18, 8).pop(); m.mat(PK, .8).push().t(x, R, z).rx(Math.PI / 2).t(0, -2, 0).cyl(R * .55, 4, 14, 1).pop(); }
  m.mat(PK, .8).push().t(27, 22, 0).rbox(6, 6, 12, 4, 3).pop(); m.mat(C('#fff2c0'), .9, 1.2).push().t(33, 23, 0).sphere(3.4, 5).pop();
  m.mat(COL.chrome, .9).tube([[18, 18, 0], [16, 34, 0]], [1.5, 1.3], 8); m.mat(PK, .6).push().t(16, 35, 0).rx(Math.PI / 2).t(0, -9, 0).cyl(1.8, 18, 8).pop(); m.veh = 0;
  m.mat(W, .3).push().t(-4, 26, 0).s(12, 9, 12.5).sphere(1, 9).pop();
  m.mat(BL, .3, 0, 1).push().t(-4, 38, 0).s(11.5, 11, 12).sphere(1, 9).pop();
  m.mat(W, .4).push().t(2, 40, 0).s(5.5, 6.5, 8).sphere(1, 7).pop();
  for (const s of [1, -1]) { m.mat(SK, .35).tube([[-3, 42, 11 * s], [6, 39, 13 * s], [14, 36, 9 * s]], [3.6, 3.2, 3], 9); m.mat(SK, .35).tube([[-2, 24, 8 * s], [10, 21, 10 * s]], [4, 3.4], 9); m.mat(W, .4).push().t(12, 20, 10 * s).sphere(3.6, 5).pop(); }
  m.mat(SK, .4).push().t(-3, 62, 0).s(17, 16.5, 17).sphere(1, 12).pop();
  for (const s of [1, -1]) { m.mat(SK, .35).push().t(-4, 61, 16.5 * s).s(2.6, 4, 1.6).sphere(1, 5).pop(); m.mat(C('#ff8fa8'), .4).push().t(9.5, 57, 8.5 * s).s(1.2, 2.6, 3).sphere(1, 5).pop(); m.mat(C('#15131f'), .95, .2).push().t(11.6, 64, 6 * s).s(1.3, 2.8, 2.2).sphere(1, 6).pop(); m.mat(W, 1, 1).push().t(12.6, 65.2, 5.4 * s).sphere(.8, 3).pop(); }
  m.mat(C('#ffd24a'), .9, .3).push().t(14.5, 55.5, 0).rx(0).rz(Math.PI / 2).torus(3.6, 1.1, 14, 6).pop(); m.mat(C('#ff5a8a'), .8).push().t(13, 55.5, 0).sphere(2.6, 5).pop();
  m.mat(W, .4).push().t(-6, 72, 0).lathe([[17.5, 0], [16.5, 6], [12, 12], [5, 15.5], [0, 16.5]], 18, true).pop(); m.mat(PK, .5).push().t(-6, 72, 0).torus(17, 2.2, 20, 6).pop(); m.mat(PK, .6).push().t(-6, 89.5, 0).sphere(3.6, 5).pop();
  m.veh = 1; m.mat(W, .8).push().t(14, 30, 12).cyl(2.6, 9, 10).pop(); m.mat(C('#ffb347'), .7).push().t(14, 39, 12).cone(2.2, 4, 8).pop();
  m.mat(COL.chrome, .7).push().t(-24, 18, -14).cyl(.5, 66, 6).pop(); m.mat(C('#ff3b4e'), .9, .5, 1).push().t(-24, 94, -14).s(10, 12, 10).sphere(1, 10).pop(); m.mat(C('#ffffff'), 1, 1).push().t(-20, 99, -10).sphere(2, 4).pop(); m.veh = 0;
  return m;
}
// v2 英雄：厄爾爺爺（綠色老拖拉機、大後輪、草帽、白鬍子、吊帶褲、直立排氣管）
function buildEarl() {
  const m = new MB(), GR = C('#2f9a3c'), GD = C('#1d6a28'), YL = C('#ffd24a'), W = C('#f3f1ea'), DN = C('#3f66b8');
  m.veh = 1; for (const [x, z, R, r] of [[-20, 30, 22, 9], [-20, -30, 22, 9], [34, 22, 10, 5], [34, -22, 10, 5]]) { m.mat(COL.tire, .15, 0, .6).push().t(x, R + r - 2, z).rx(Math.PI / 2).torus(R, r, 22, 10).pop(); m.mat(YL, .8).push().t(x, R + r - 2, z).rx(Math.PI / 2).t(0, -3, 0).cyl(R * .7, 6, 16, 1).pop(); }
  m.mat(GR, .7).push().t(18, 34, 0).rbox(30, 13, 15, 5, 4).pop(); m.mat(GD, .6).push().t(-14, 30, 0).rbox(18, 8, 20, 4, 3).pop();
  m.mat(C('#232836'), .5).push().t(47, 34, 0).rbox(2, 11, 13, 1.5, 2).pop(); for (const z of [7, -7]) m.mat(C('#fff2c0'), .9, 1.3).push().t(49, 40, z).sphere(3.6, 5).pop();
  m.mat(C('#3a3f4a'), .8).push().t(30, 46, -9).cyl(3, 34, 10, .5).pop(); m.mat(C('#15161c'), .5).push().t(30, 80, -9).cyl(4.2, 5, 10).pop();
  m.mat(C('#1c1a24'), .4).push().t(-24, 42, 0).rbox(9, 3, 14, 2.5, 3).pop().push().t(-34, 54, 0).rz(.1).rbox(3, 13, 14, 2.5, 3).pop();
  m.mat(C('#2c2a38'), .6).tube([[2, 46, 0], [-4, 58, 0]], [1.5, 1.3], 8); m.mat(C('#1c1a24'), .5).push().t(-5, 60, 0).rz(.5).torus(7.5, 1.4, 18, 8).pop(); m.veh = 0;
  m.mat(DN, .3, 0, 1).push().t(-22, 62, 0).s(13, 17, 15).sphere(1, 10).pop(); m.mat(W, .3).push().t(-21, 72, 0).s(13.4, 9, 15.4).sphere(1, 9).pop();
  for (const s of [1, -1]) { m.mat(DN, .4).push().t(-14, 70, 7 * s).rz(-.2).rbox(1.2, 10, 2.2, 1, 1).pop(); m.mat(W, .3).tube([[-22, 78, 14 * s], [-14, 68, 17 * s], [-6, 62, 12 * s]], [5, 4.6, 4], 10); m.mat(COL.skin, .35).push().t(-5, 61, 10 * s).sphere(4, 5).pop(); m.mat(DN, .3).tube([[-24, 48, 8 * s], [-10, 48, 9 * s], [-2, 38, 9 * s]], [6, 5.4, 4.8], 10); m.mat(COL.boot, .45).push().t(1, 35, 9 * s).rbox(6.5, 3.4, 4, 2, 3).pop(); }
  m.mat(COL.skin, .4).push().t(-21, 92, 0).s(10, 11, 10).sphere(1, 10).pop(); m.mat(W, .25).push().t(-15, 84, 0).s(9, 12, 10.5).sphere(1, 8).pop(); m.mat(COL.skin, .5).push().t(-11, 92, 0).sphere(3, 5).pop();
  m.mat(C('#0e0c1a'), .9).push().t(-12, 95, 4).sphere(1.3, 4).pop().push().t(-12, 95, -4).sphere(1.3, 4).pop();
  m.mat(C('#e8c66a'), .4).push().t(-21, 99, 0).lathe([[24, 0], [23, 1.6], [11, 2.4], [10, 9], [6, 12], [0, 12.5]], 22, true).pop(); m.mat(C('#b0461f'), .5).push().t(-21, 101.6, 0).torus(10.6, 1.3, 18, 6).pop();
  m.veh = 1; m.mat(COL.chrome, .9).push().t(-38, 36, -16).cyl(.8, 60, 8).pop(); m.mat(COL.white, .2, 0, 0).push().t(-38, 82, -16); flagPart(m, 26, 16, 12, 8, 0); m.pop(); m.veh = 0;
  return m;
}
// v2 英雄：芭布（白頂高爾夫球車、粉色大遮陽帽、太陽眼鏡、車尾球桿袋）
function buildBarb() {
  const m = new MB(), WH = C('#f6f3ea'), TL = C('#2fb8a8'), PK = C('#ff7ab0'), SK = COL.skin;
  m.veh = 1; for (const [x, z] of [[-24, 20], [-24, -20], [26, 20], [26, -20]]) { m.mat(COL.tire, .15, 0, .6).push().t(x, 9, z).rx(Math.PI / 2).torus(7, 4, 18, 8).pop(); m.mat(WH, .8).push().t(x, 9, z).rx(Math.PI / 2).t(0, -2.5, 0).cyl(5, 5, 14, 1).pop(); }
  m.mat(WH, .8).push().t(0, 16, 0).rbox(40, 6, 21, 5, 4).pop(); m.mat(TL, .8).push().t(26, 24, 0).rbox(13, 7, 19, 5, 4).pop(); m.mat(TL, .7).push().t(0, 12, 0).rbox(41, 1.6, 22, 1.4, 2).pop();
  for (const z of [8, -8]) m.mat(C('#fff2c0'), .9, 1.2).push().t(39, 25, z).sphere(3, 5).pop();
  for (const [x, z] of [[22, 19], [22, -19], [-30, 19], [-30, -19]]) m.mat(COL.chrome, .9).push().t(x, 22, z).cyl(1.1, 62, 6).pop();
  m.mat(WH, .7).push().t(-4, 86, 0).rbox(34, 2.2, 23, 2, 3).pop(); m.mat(TL, .7).push().t(-4, 83.6, 0).rbox(35, .9, 24, .8, 2).pop();
  m.mat(C('#e9dcc0'), .4).push().t(-14, 27, 0).rbox(13, 3, 17, 2.5, 3).pop().push().t(-26, 40, 0).rz(.08).rbox(3, 12, 17, 2.5, 3).pop();
  m.mat(C('#2c2a38'), .6).tube([[14, 28, 0], [8, 44, 0]], [1.4, 1.2], 8); m.mat(C('#1c1a24'), .5).push().t(7, 46, 0).rz(.5).torus(6.5, 1.3, 18, 8).pop(); m.veh = 0;
  m.mat(PK, .3, 0, 1).push().t(-16, 46, 0).s(10.5, 14, 12).sphere(1, 10).pop(); m.mat(WH, .4).push().t(-15, 36, 0).s(11.5, 6, 13).sphere(1, 8).pop();
  for (const s of [1, -1]) { m.mat(PK, .3).tube([[-16, 56, 11 * s], [-8, 50, 14 * s]], [4, 3.6], 9); m.mat(SK, .35).tube([[-8, 50, 14 * s], [0, 47, 10 * s], [6, 46, 6 * s]], [3.2, 3, 2.8], 9); m.mat(WH, .6).push().t(6.5, 46, 6 * s).sphere(3.4, 5).pop(); m.mat(WH, .3).tube([[-16, 34, 7 * s], [-2, 34, 8 * s], [4, 24, 8 * s]], [5, 4.6, 4.2], 10); m.mat(WH, .5).push().t(7, 21, 8 * s).rbox(6, 3, 3.8, 2, 3).pop(); }
  m.mat(SK, .4).push().t(-15, 67, 0).s(9, 10, 9).sphere(1, 10).pop(); m.mat(C('#c9862a'), .4).push().t(-19, 66, 0).s(9, 10.5, 10).sphere(1, 8).pop();
  m.mat(C('#15131f'), .98, .2).push().t(-6.4, 69, 0).rbox(1.4, 2.6, 8, 1.2, 2).pop(); m.mat(C('#ff4a6a'), .7).push().t(-6.6, 63.4, 0).rbox(.9, 1, 2.8, .6, 1).pop();
  m.mat(PK, .5).push().t(-15, 74, 0).lathe([[22, 0], [21, 1.6], [9.5, 2.4], [9, 7], [5, 9.5], [0, 10]], 22, true).pop(); m.mat(WH, .6).push().t(-15, 76.6, 0).torus(9.6, 1.4, 18, 6).pop();
  m.veh = 1; m.mat(C('#b0461f'), .5).push().t(-38, 22, 0).rz(.12).cyl(8, 40, 12, 1).pop(); for (const [dz, c] of [[-4, '#c9d3e2'], [0, '#ffd24a'], [4, '#c9d3e2']]) { m.mat(COL.chrome, .9).push().t(-40, 60, dz).rz(.12).cyl(.9, 26, 6).pop(); m.mat(C(c), .95).push().t(-44, 87, dz).rbox(4, 2.4, 1.8, 1, 2).pop(); } m.veh = 0;
  return m;
}

// v2.31 車型：每台車的座位頂都在 (-12, 34)，英雄本人（riderOnly）平移過來坐上去
const SEAT = { dad: [-15, 40], santa: [-15, 40], baby: [-4, 17], earl: [-24, 45], barb: [-14, 30] }, CAR_SEAT = [-12, 34];
function riderOf(build, key) { const s = SEAT[key]; return build().riderOnly(CAR_SEAT[0] - s[0], CAR_SEAT[1] - s[1]); }
function carWheels(m, list, R, r, rim) { for (const [x, z] of list) { const y = R + r - 1; m.mat(COL.tire, .15, 0, .6).push().t(x, y, z).rx(Math.PI / 2).torus(R, r, 22, 10).pop(); m.mat(rim || COL.chrome, .8).push().t(x, y, z).rx(Math.PI / 2).t(0, -2.5, 0).cyl(R * .8, 5, 18, 1).pop(); } }
function carSeat(m, col) { m.mat(col || C('#1c1a24'), .35).push().t(-12, 31, 0).rbox(10, 3, 13, 2.5, 3).pop().push().t(-22, 42, 0).rz(.12).rbox(3, 12, 13, 2.5, 3).pop(); m.mat(C('#2c2a38'), .6).tube([[14, 32, 0], [9, 44, 0], [6, 50, 0]], [1.4, 1.3, 1.2], 8); m.mat(C('#1c1a24'), .5).push().t(6, 51, 0).rz(.55).torus(6.5, 1.3, 20, 8).pop(); }
function lamps(m, x, y, z) { m.mat(C('#fff2c0'), .9, 1.2).push().t(x, y, z).sphere(3, 5).pop().push().t(x, y, -z).sphere(3, 5).pop(); }
function buildCar(id) {
  const m = new MB();
  if (id === 'police') { const BK = C('#1b1d26'), WH = C('#f3f1ea');
    carWheels(m, [[-24, 24], [-24, -24], [28, 22], [28, -22]], 9, 5);
    m.mat(BK, .8).push().t(3, 18, 0).rbox(42, 8, 24, 5, 4).pop(); m.mat(WH, .8).push().t(-6, 21, 0).rbox(20, 6, 24.6, 3, 3).pop();
    m.mat(BK, .85).push().t(31, 26, 0).rbox(15, 4, 21, 4, 4).pop(); m.mat(C('#9ec8ff'), .95, .1).push().t(16, 33, 0).rz(-.5).rbox(1, 8, 20, .8, 2).pop();
    for (const s of [1, -1]) m.mat(COL.gold, .9, .3).push().t(-6, 22, 25 * s).sphere(3.6, 4).pop();
    m.mat(COL.chrome, .9).tube([[-30, 26, 22], [-30, 60, 22], [-30, 60, -22], [-30, 26, -22]], [1.6, 1.6, 1.6, 1.6], 8);
    m.mat(C('#ff2a3a'), .9, 2).push().t(-30, 63, 9).rbox(4, 2.6, 8, 1.5, 2).pop(); m.mat(C('#2a6bff'), .9, 2).push().t(-30, 63, -9).rbox(4, 2.6, 8, 1.5, 2).pop();
    m.mat(COL.chrome, .95).push().t(46, 19, 0).rbox(2, 5, 18, 1.5, 2).pop(); lamps(m, 45, 25, 13); carSeat(m); }
  else if (id === 'golf') { const WH = C('#f6f3ea'), TL = C('#3aa0ff');
    carWheels(m, [[-24, 21], [-24, -21], [26, 21], [26, -21]], 7, 4, WH);
    m.mat(WH, .8).push().t(0, 16, 0).rbox(40, 6, 22, 5, 4).pop(); m.mat(TL, .8).push().t(26, 24, 0).rbox(14, 7, 20, 5, 4).pop(); m.mat(TL, .7).push().t(0, 11, 0).rbox(41, 1.5, 22.6, 1.2, 2).pop();
    for (const [x, z] of [[20, 19], [20, -19], [-30, 19], [-30, -19]]) m.mat(COL.chrome, .9).push().t(x, 22, z).cyl(1.1, 76, 6).pop();
    m.mat(WH, .7).push().t(-5, 99, 0).rbox(30, 2, 23, 2, 3).pop(); m.mat(TL, .7).push().t(-5, 97, 0).rbox(31, .9, 24, .8, 2).pop();
    m.mat(C('#3a2a18'), .5).push().t(-38, 22, 0).rz(.12).cyl(8, 36, 12, 1).pop(); for (const [dz, c] of [[-4, '#c9d3e2'], [0, '#ffd24a'], [4, '#c9d3e2']]) m.mat(C(c), .9).push().t(-40, 60, dz).sphere(2.6, 4).pop();
    lamps(m, 40, 25, 9); carSeat(m, C('#e9dcc0')); }
  else if (id === 'bus') { const YL = C('#ffc21a'), BK = C('#1c1a24');
    carWheels(m, [[-26, 25], [-26, -25], [30, 25], [30, -25]], 9, 5);
    m.mat(YL, .75).push().t(0, 22, 0).rbox(46, 10, 25, 5, 4).pop(); m.mat(YL, .8).push().t(36, 28, 0).rbox(12, 6, 23, 5, 4).pop();
    for (const s of [1, -1]) { m.mat(BK, .5).push().t(0, 20, 25.2 * s).rbox(44, 1, .8, .5, 1).pop(); m.mat(BK, .5).push().t(0, 25, 25.2 * s).rbox(44, 1, .8, .5, 1).pop();
      for (let k = 0; k < 4; k++) m.mat(C('#2b3a5a'), .95, .1).push().t(-30 + k * 13, 36, 23 * s).rbox(5, 4, 1.5, 1, 2).pop(); }
    for (const s of [1, -1]) m.mat(YL, .7).push().t(-40, 34, 21 * s).rbox(6, 6, 3, 2, 2).pop();
    m.mat(C('#d21c2c'), .7, .3).push().t(14, 30, 27).rx(Math.PI / 2).cyl(6, 1.2, 8).pop(); m.mat(WH(), .5).push().t(14, 30, 28.4).rbox(3.6, 1, .3, .2, 1).pop();
    m.mat(COL.chrome, .95).push().t(48, 20, 0).rbox(2, 4, 22, 1.5, 2).pop(); lamps(m, 47, 26, 15); carSeat(m); }
  else if (id === 'ice') { const PK = C('#ff8fc4'), WH = C('#f6f3ea'), MN = C('#7fe6c8');
    carWheels(m, [[-24, 24], [-24, -24], [28, 22], [28, -22]], 8, 5);
    m.mat(PK, .8).push().t(2, 20, 0).rbox(42, 9, 24, 6, 4).pop(); m.mat(WH, .7).push().t(2, 28, 0).rbox(42.5, 2, 24.5, 1.5, 3).pop();
    for (let k = 0; k < 6; k++) m.mat(k % 2 ? WH : MN, .6).push().t(-30 + k * 9, 22, 24.8).rbox(4.4, 5, .6, .4, 1).pop().push().t(-30 + k * 9, 22, -24.8).rbox(4.4, 5, .6, .4, 1).pop();
    m.mat(C('#e2a65a'), .5).push().t(-32, 30, 0).rz(Math.PI).t(0, -34, 0).cone(9, 34, 12).pop();
    m.mat(PK, .6).push().t(-32, 70, 0).sphere(11, 8).pop(); m.mat(WH, .6).push().t(-32, 80, 0).sphere(8, 7).pop(); m.mat(C('#ff2a3a'), .9, .4).push().t(-32, 89, 0).sphere(3, 5).pop();
    lamps(m, 44, 24, 12); carSeat(m, C('#7a2a5a')); }
  else if (id === 'fire') { const RD = C('#d9202e'), CH = COL.chrome;
    carWheels(m, [[-26, 24], [-26, -24], [30, 23], [30, -23]], 9, 5);
    m.mat(RD, .8).push().t(2, 20, 0).rbox(46, 9, 24, 5, 4).pop(); m.mat(RD, .85).push().t(34, 28, 0).rbox(13, 6, 22, 5, 4).pop();
    m.mat(CH, .95).push().t(-26, 34, 0).rx(Math.PI / 2).t(0, -18, 0).cyl(6, 36, 14, 1).pop();
    for (const z of [14, -14]) m.mat(CH, .9).tube([[-44, 52, z], [22, 52, z]], [1.4, 1.4], 6); for (let k = 0; k < 8; k++) m.mat(CH, .9).push().t(-40 + k * 8.5, 52, 0).rx(Math.PI / 2).t(0, -14, 0).cyl(.9, 28, 6).pop();
    for (const [x, z] of [[-40, 14], [-40, -14], [18, 14], [18, -14]]) m.mat(CH, .9).push().t(x, 28, z).cyl(1.2, 24, 6).pop();
    m.mat(C('#ff2a3a'), .9, 2).push().t(26, 44, 0).rbox(4, 2.4, 14, 1.5, 2).pop(); m.mat(COL.gold, .9, .3).push().t(10, 22, 24.8).sphere(4, 5).pop().push().t(10, 22, -24.8).sphere(4, 5).pop();
    m.mat(CH, .95).push().t(48, 20, 0).rbox(2, 5, 20, 1.5, 2).pop(); lamps(m, 47, 27, 14); carSeat(m); }
  else if (id === 'monster') { const PU = C('#7b3cff'), OR = C('#ff8a1a');
    carWheels(m, [[-26, 26], [-26, -26], [28, 26], [28, -26]], 14, 8, C('#2a2a33'));
    m.mat(C('#3a3f4a'), .6).push().t(0, 24, 0).rbox(36, 3, 18, 2, 2).pop();
    m.mat(PU, .8).push().t(2, 28, 0).rbox(40, 6, 20, 5, 4).pop(); m.mat(PU, .85).push().t(28, 34, 0).rbox(14, 4, 18, 4, 4).pop();
    for (const s of [1, -1]) for (let k = 0; k < 3; k++) m.mat(OR, .7, .5).push().t(10 + k * 9, 28, 20.4 * s).rz(-.6).rbox(4.5, 1.6, .5, .4, 1).pop();
    m.mat(COL.chrome, .95).push().t(44, 28, 0).rbox(2, 4, 16, 1.5, 2).pop(); lamps(m, 42, 34, 10); carSeat(m); }
  return m;
}
const WH = () => C('#f3f1ea');
const CAR_IDS = ['police', 'golf', 'bus', 'ice', 'fire', 'monster'];
const MODELS = { r_dad: () => riderOf(buildDad, 'dad'), r_santa: () => riderOf(buildSanta, 'santa'), r_baby: () => riderOf(buildBaby, 'baby'), r_earl: () => riderOf(buildEarl, 'earl'), r_barb: () => riderOf(buildBarb, 'barb'), car_police: () => buildCar('police'), car_golf: () => buildCar('golf'), car_bus: () => buildCar('bus'), car_ice: () => buildCar('ice'), car_fire: () => buildCar('fire'), car_monster: () => buildCar('monster'), earl: buildEarl, barb: buildBarb, santa: buildSanta, baby: buildBaby, dad: buildDad, weed: buildWeed, gnome: buildGnome, puff: buildPuff, trap: buildTrap, ufo: buildUFO, house: buildHouse, bulbs: buildBulbs, lamp: buildLamp, fence: buildFence, tree: buildTree, bush: buildBush, crate: buildCrate, grill: buildGrill, mailbox: buildMailbox };
