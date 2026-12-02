// ================= 換皮新增模型（原版物件 → 美式題材） =================
(() => {
  const H = hex3, M = WB;
  // 割草刀片（原版屠龍刀）：長 375×U，寬 48×U，從中心往外
  // v2：7 階刀片。每一階是不同的武器輪廓，在遊戲鏡頭距離下也要一眼分得出
  const quadX = (m, x0, x1, w0, w1, y0, y1, th) => m.extrude([[x0, y0 - w0], [x1, y1 - w1], [x1, y1 + w1], [x0, y0 + w0]], th); // 沿 x 的一段，寬 w0→w1，中心線 y0→y1
  const starPoly = (m, cx, cy, R, r, th) => { for (let k = 0; k < 5; k++) { const a = k * 1.2566 - 1.5708, b = a + .6283, c = a - .6283; m.extrude([[cx, cy], [cx + Math.cos(c) * r, cy + Math.sin(c) * r], [cx + Math.cos(a) * R, cy + Math.sin(a) * R], [cx + Math.cos(b) * r, cy + Math.sin(b) * r]], th); } };
  const hub = (m, c1, c2, em) => { m.mat(H(c1), .6, em || 0).push().t(14, 0, 0).rbox(10, 3.2, 10, 1.6, 2).pop(); m.mat(H(c2), .6).push().t(4, 1, 0).cyl(8, 6, 14, 1).pop(); };
  const flat = (m, f) => { m.push().rx(-Math.PI / 2); f(); m.pop(); };
  // 0 鐵刃：短鐮刀，霧面灰
  M.blade0 = () => { const m = new MB(); flat(m, () => { const N = 7; for (let k = 0; k < N; k++) { const t0 = k / N, t1 = (k + 1) / N, c = t => -34 * t * t, w = t => 11 * (1 - t) + 1.5; m.mat(H(k % 2 ? '#7d8798' : '#8f99aa'), .3, 0, .2); quadX(m, 18 + 92 * t0, 18 + 92 * t1, w(t0), w(t1), c(t0), c(t1), 2.6); } }); hub(m, '#5c6474', '#3d4656'); return m; };
  // 1 藍鋼刃：細長武士刀，鏡面藍，刀背一道亮線
  M.blade1 = () => { const m = new MB(); flat(m, () => { m.mat(H('#1f5cff'), 1, .9, 1); quadX(m, 20, 150, 5, 2.2, 0, -6, 2.4); m.mat(H('#bfe0ff'), 1, 2, 1); quadX(m, 20, 152, 1.3, .6, 4.6, -3.6, 3); m.mat(H('#ffd24a'), 1, .6); quadX(m, 16, 22, 9, 9, 0, 0, 3.4); }); hub(m, '#0f2a70', '#16327a'); return m; };
  // 2 紫晶刃：一串稜形水晶，越往外越大
  M.blade2 = () => { const m = new MB(); flat(m, () => { const xs = [22, 46, 74, 106, 140], ws = [9, 13, 17, 21, 0]; for (let k = 0; k < 4; k++) { const x0 = xs[k], x1 = xs[k + 1], mid = (x0 + x1) / 2, w = ws[k]; m.mat(H(['#8a4be0', '#b77bff', '#9a5cf0', '#d6a8ff'][k]), 1, 1.1, 1).extrude([[x0, 0], [mid, -w], [x1 + 6, 0], [mid, w]], 5 + k); m.mat(H('#f6e6ff'), 1, 2.2, 1).extrude([[mid - 5, 0], [mid, -w * .35], [mid + 5, 0], [mid, w * .35]], 6.4 + k); } }); hub(m, '#4a1f9a', '#2a0f6a', .5); return m; };
  // 3 烈焰刃：三叉火舌，橘紅到黃白
  M.blade3 = () => { const m = new MB(); flat(m, () => { const tongue = (len, off, w, cols) => { const N = 6; for (let k = 0; k < N; k++) { const t0 = k / N, t1 = (k + 1) / N, c = t => off * t + Math.sin(t * 9) * 7 * (1 - t), ww = t => w * (1 - t) * (.75 + .35 * Math.sin(t * 12 + 1)) + .8; m.mat(H(cols[Math.min(cols.length - 1, k >> 1)]), .6, 1.9, 1); quadX(m, 20 + len * t0, 20 + len * t1, ww(t0), ww(t1), c(t0), c(t1), 3.2); } }; tongue(126, -8, 15, ['#ff2a0a', '#ff7a1a', '#ffc23a']); tongue(96, 26, 10, ['#ff4a12', '#ff9a2a', '#ffe07a']); tongue(88, -34, 9, ['#ff4a12', '#ff9a2a', '#ffe07a']); m.mat(H('#fff6c8'), 1, 2.6, 1); quadX(m, 22, 96, 4.5, .8, 0, -4, 3.8); }); hub(m, '#7a1a05', '#3a0c02', .8); return m; };
  // 4 黃金刃：雙刃大斧，寬斧頭在刀尖
  M.blade4 = () => { const m = new MB(); flat(m, () => { m.mat(H('#8a5a00'), .8, .2); quadX(m, 18, 104, 4, 4, 0, 0, 3.2); m.mat(H('#ffd24a'), 1, .9, 1).extrude([[92, -6], [112, -44], [142, -34], [150, 0], [142, 34], [112, 44], [92, 6]], 4.2); m.mat(H('#fff3a0'), 1, 1.8, 1).extrude([[136, -30], [144, -30], [153, 0], [144, 30], [136, 30], [143, 0]].slice(0, 5), 4.8); m.mat(H('#ff3b4e'), 1, 1.6).extrude([[108, -9], [117, 0], [108, 9], [99, 0]], 5.4); }); hub(m, '#d99a0c', '#8a5a00', .3); return m; };
  // 5 星條刃：紅白條紋旗桿，刀尖一顆大白星，藍色星區
  M.blade5 = () => { const m = new MB(); flat(m, () => { const N = 8; for (let k = 0; k < N; k++) { m.mat(H(k % 2 ? '#f4f1e8' : '#e2283c'), .8, .7, .8); quadX(m, 44 + k * 9.5, 44 + (k + 1) * 9.5, 11, 11, 0, 0, 3); } m.mat(H('#1f3f9e'), .8, .6); quadX(m, 20, 44, 11, 11, 0, 0, 3.4); m.mat(H('#ffffff'), 1, 2.4, 1); starPoly(m, 132, 0, 26, 11, 4.6); starPoly(m, 32, 0, 8, 3.4, 4.2); }); hub(m, '#1f3f9e', '#f4f1e8'); return m; };
  // 6 自由之刃：超長光劍，白芯青邊，金色十字護手
  M.blade6 = () => { const m = new MB(); flat(m, () => { m.mat(H('#7fe3ff'), 1, 2.2, 1); quadX(m, 26, 176, 8.5, 4, 0, 0, 2.4); m.mat(H('#ffffff'), 1, 3.2, 1); quadX(m, 26, 180, 3.6, 1.6, 0, 0, 4.4); m.mat(H('#ffd24a'), 1, 1.2, 1); quadX(m, 18, 27, 20, 20, 0, 0, 4.4); starPoly(m, 22, 0, 9, 4, 5.6); }); hub(m, '#ffd24a', '#b37d00', .6); return m; };
  M.blade = M.blade0;
  // v2.3：八個首領各自的模型（面向 +x，高約 60–90）
  const eyes = (m, x, y, dz, r, angry) => { for (const s of [1, -1]) { m.mat(H('#ffffff'), .9).push().t(x, y, dz * s).sphere(r, 6).pop(); m.mat(H('#1a0f30'), .95).push().t(x + r * .6, y, dz * s).sphere(r * .5, 4).pop(); if (angry) m.mat(H('#1a0f30'), .4).push().t(x + r * .4, y + r * 1.1, dz * s).rx(.5 * s).rbox(.8, .9, r * 1.3, .5, 1).pop(); } };
  M.b0 = () => { const m = new MB(); // 地精工頭：橘色安全帽、反光背心、大鏟子
    m.mat(H('#3a3f4a'), .6).lathe([[0, 2], [16, 3], [17, 14], [14, 30], [9, 36], [0, 37]], 20, true); m.mat(H('#ffe01a'), .8, .5).push().t(0, 16, 0).torus(16.6, 2.2, 20, 6).pop().push().t(0, 25, 0).torus(15.2, 2.2, 20, 6).pop();
    m.mat(H('#f0b896'), .85).push().t(2, 44, 0).sphere(11, 9).pop(); m.mat(H('#ffffff'), .5).push().t(8, 36, 0).s(8, 13, 11).sphere(1, 8).pop(); m.mat(H('#ff8a8a'), .9).push().t(13, 43, 0).sphere(3.4, 5).pop(); eyes(m, 10, 48, 4.6, 2.4, 1);
    m.mat(H('#ff8a1a'), .9).push().t(1, 51, 0).lathe([[15, 0], [14.5, 1.6], [11.5, 2], [10.5, 8], [6, 12], [0, 13]], 20, true).pop(); m.mat(H('#ffffff'), .9).push().t(1, 58, 0).rbox(9, 1.2, 1.6, 1, 2).pop();
    m.mat(H('#7a5230'), .3).tube([[4, 4, -20], [4, 40, -21], [4, 70, -21]], [1.8, 1.8, 1.8], 8); m.mat(H('#c9d3e2'), .95, .2).push().t(4, 80, -21).s(1.6, 13, 9).sphere(1, 8).pop();
    for (const s of [1, -1]) m.mat(H('#4a2a16'), .5).push().t(4, 3, 8 * s).rbox(9, 3.4, 5, 2, 3).pop(); return m; };
  M.b1 = () => { const m = new MB(); // 毒菇婆婆：紫斑大菇傘、披肩、拐杖
    m.mat(H('#efe6cf'), .4).lathe([[0, 0], [15, 1], [13, 14], [11, 30], [12, 40], [0, 42]], 20, true); m.mat(H('#7a3fd0'), .7, .25).push().t(0, 38, 0).lathe([[36, 0], [35, 5], [28, 15], [16, 23], [0, 26]], 26, true).pop(); m.mat(H('#e9dcc0'), .3).push().t(0, 37, 0).lathe([[0, 0], [35, 1.5]], 26).pop();
    for (let i = 0; i < 9; i++) { const a = i * 2.4, r = 10 + (i % 3) * 9; m.mat(H('#b6ff3c'), .9, 1.4).push().t(Math.cos(a) * r, 60 - r * .42, Math.sin(a) * r).s(1, .45, 1).sphere(3.6 + (i % 2) * 1.6, 5).pop(); }
    eyes(m, 12, 26, 5, 2.8, 1); m.mat(H('#5a0d1e'), .4).push().t(13, 17, 0).rbox(1.2, 1.2, 5, .8, 2).pop(); m.mat(H('#c4409a'), .4).push().t(0, 9, 0).torus(15, 3.4, 20, 6).pop();
    m.mat(H('#4a2a16'), .3).tube([[14, 0, 18], [15, 26, 19], [18, 34, 16]], [1.5, 1.4, 1.2], 6); m.mat(H('#b6ff3c'), .9, 2).push().t(18, 36, 16).sphere(3.2, 5).pop(); return m; };
  M.b2 = () => { const m = new MB(); // 荊棘將軍：尖刺鐵球、將軍盔、紅披風
    m.mat(H('#3d2a5c'), .8, 0, 1).push().t(0, 30, 0).sphere(24, 12).pop(); for (let i = 0; i < 30; i++) { const y0 = 1 - (i + .5) / 30 * 2, r0 = Math.sqrt(1 - y0 * y0), a = i * 2.399; m.mat(H('#c9d3e2'), .95, .15).push().t(Math.cos(a) * r0 * 22, 30 + y0 * 22, Math.sin(a) * r0 * 22).rz(-Math.acos(y0) * Math.cos(a)).rx(Math.acos(y0) * Math.sin(a)).cone(3.4, 13, 6).pop(); }
    eyes(m, 20, 34, 7, 3.4, 1); m.mat(H('#ff3b4e'), .9, 1.6).push().t(23, 24, 0).rbox(1, 1.4, 7, .8, 2).pop();
    m.mat(H('#ffd24a'), .95, .3).push().t(-2, 50, 0).lathe([[17, 0], [16, 4], [11, 9], [0, 11]], 18, true).pop(); m.mat(H('#ff3b4e'), .6).push().t(-4, 60, 0).s(13, 7, 2.4).sphere(1, 8).pop();
    m.mat(H('#b01226'), .4).push().t(-22, 26, 0).rz(.25).s(3, 26, 22).sphere(1, 8).pop(); return m; };
  M.b3 = () => { const m = new MB(); // 巨藤：三股纏繞的粗藤、大葉、頂端花苞
    for (let k = 0; k < 3; k++) { const pts = [], rs = []; for (let i = 0; i <= 8; i++) { const a = k * 2.094 + i * .8, r = 13 - i * .9; pts.push([Math.cos(a) * r, i * 10, Math.sin(a) * r]); rs.push(8 - i * .6); } m.mat(H(k === 1 ? '#2f8a3a' : '#1d6a28'), .45, 0, .6).tube(pts, rs, 10); }
    for (let i = 0; i < 7; i++) { const a = i * 1.9; m.mat(H(i % 2 ? '#56c94a' : '#3faa4a'), .5).push().t(0, 12 + i * 9, 0).ry(a).t(20, 0, 0).rz(-.3).s(16, 2, 8).sphere(1, 6).pop(); }
    m.mat(H('#ff5aa0'), .7, .5).push().t(4, 86, 0).lathe([[0, 0], [10, 3], [13, 11], [8, 20], [0, 24]], 14, true).pop(); for (let i = 0; i < 6; i++) m.mat(H('#ff9ac6'), .6).push().t(4, 88, 0).ry(i * 1.047).t(14, 0, 0).rz(.5).s(10, 2, 6).sphere(1, 6).pop();
    eyes(m, 14, 62, 5, 3.2, 1); return m; };
  M.b4 = () => { const m = new MB(); // 吐籽怪：向日葵臉、圓炮管嘴
    m.mat(H('#2f8a3a'), .4).tube([[0, 0, 0], [-4, 22, 0], [0, 44, 0]], [7, 6, 5], 10); for (const s of [1, -1]) m.mat(H('#3faa4a'), .5).push().t(-2, 18, 14 * s).rx(.4 * s).s(7, 2, 14).sphere(1, 6).pop();
    m.push().t(4, 58, 0).rz(-Math.PI / 2); for (let i = 0; i < 14; i++) m.mat(H(i % 2 ? '#ffd24a' : '#ff9a1a'), .7, .3).push().ry(i / 14 * 6.2832).t(27, 0, 0).s(11, 2, 5.4).sphere(1, 6).pop(); m.mat(H('#5a3416'), .4).push().s(1, .45, 1).sphere(21, 12).pop(); m.mat(H('#2a1808'), .5).push().t(0, 8, 0).cyl(8.5, 12, 14, 1).pop(); m.mat(H('#ff3b4e'), .9, 1.6).push().t(0, 19, 0).torus(8, 1.6, 14, 6).pop(); m.pop();
    eyes(m, 14, 70, 9, 3.2, 1); return m; };
  M.b5 = () => { const m = new MB(); // 石像地精：灰石、裂縫、青苔、發光紅眼
    const S = H('#8a8f9a'), SD = H('#5c616c'); m.mat(SD, .2).push().t(0, 3, 0).rbox(20, 3, 20, 2, 2).pop(); m.mat(S, .25, 0, .4).lathe([[0, 6], [17, 7], [18, 18], [15, 34], [10, 40], [0, 41]], 8, true);
    m.mat(S, .25).push().t(2, 48, 0).sphere(12, 5).pop(); m.mat(SD, .25).push().t(9, 40, 0).s(8, 13, 11).sphere(1, 5).pop(); m.mat(S, .25).push().t(0, 56, 0).rz(-.12).lathe([[13, 0], [11, 9], [7, 20], [0, 34]], 7, true).pop();
    for (const s of [1, -1]) m.mat(H('#ff2a1a'), 1, 3).push().t(12, 51, 4.6 * s).sphere(2, 4).pop(); for (const [x, y, z, r] of [[-10, 34, 9, 6], [6, 20, -14, 7], [-4, 60, 6, 5], [12, 10, 10, 5]]) m.mat(H('#4f9a3a'), .2).push().t(x, y, z).s(1, .6, 1).sphere(r, 5).pop();
    m.mat(H('#22242c'), .2).tube([[14, 36, -5], [16, 28, -2], [15, 20, -6], [17, 12, -3]], [.9, .9, .9, .9], 4); return m; };
  M.b6 = () => { const m = new MB(); // 蒲公英隊長：超大絨球、隊長帽、圍巾
    m.mat(H('#2f8a3a'), .4).tube([[0, 0, 0], [3, 12, 0], [0, 24, 0]], [4, 3.4, 3], 8); m.mat(H('#fff2a0'), .5, .8).push().t(0, 46, 0).sphere(13, 8).pop();
    for (let i = 0; i < 44; i++) { const y0 = 1 - (i + .5) / 44 * 2, r0 = Math.sqrt(1 - y0 * y0), a = i * 2.399, x = Math.cos(a) * r0, z = Math.sin(a) * r0; if (x > .55 && Math.abs(y0) < .45) continue; m.mat(H('#ffffff'), .3, .5).tube([[x * 13, 46 + y0 * 13, z * 13], [x * 27, 46 + y0 * 27, z * 27]], [.8, .5], 4); m.mat(H('#f7f4ea'), .3, .3).push().t(x * 29, 46 + y0 * 29, z * 29).sphere(4.4, 4).pop(); }
    eyes(m, 12, 48, 5, 3, 1); m.mat(H('#ff3b4e'), .5).push().t(0, 31, 0).torus(6, 2.6, 14, 6).pop(); m.mat(H('#ff3b4e'), .5).push().t(-4, 24, 6).rz(.3).rbox(2, 8, 1.2, 1, 2).pop();
    m.mat(H('#1b2a6b'), .6).push().t(-1, 60, 0).lathe([[10, 0], [11, 5], [9, 8], [0, 9]], 16, true).pop(); m.mat(H('#15131f'), .9).push().t(8, 60, 0).s(9, 1.2, 9).sphere(1, 8).pop(); m.mat(H('#ffd24a'), 1, .8).push().t(9.5, 65, 0).sphere(2.4, 5).pop(); return m; };
  M.b7 = () => { const m = new MB(); // 葛藤女皇：藤蔓長裙、花瓣高領、權杖
    m.mat(H('#5a1d7a'), .5, 0, .8).lathe([[0, 0], [30, 1], [24, 12], [14, 28], [9, 40], [0, 42]], 24, true); for (let i = 0; i < 10; i++) { const a = i / 10 * 6.2832; m.mat(H('#2f8a3a'), .4).tube([[Math.cos(a) * 9, 40, Math.sin(a) * 9], [Math.cos(a + .5) * 20, 20, Math.sin(a + .5) * 20], [Math.cos(a + 1) * 31, 2, Math.sin(a + 1) * 31]], [1.6, 1.8, 2.2], 6); m.mat(H('#ff5aa0'), .8, .8).push().t(Math.cos(a + .5) * 21, 21, Math.sin(a + .5) * 21).sphere(2.6, 4).pop(); }
    m.mat(H('#7ac944'), .5).push().t(1, 54, 0).s(9, 11, 9).sphere(1, 10).pop(); for (let i = 0; i < 7; i++) { const a = (i - 3) * .42 + Math.PI; m.mat(H(i % 2 ? '#ff5aa0' : '#c4409a'), .6, .2).push().t(-2, 46, 0).ry(a).t(13, 8, 0).rz(1.05).s(15, 2, 6).sphere(1, 6).pop(); }
    eyes(m, 8, 56, 3.8, 2.4, 1); m.mat(H('#b01226'), .9).push().t(9.6, 50, 0).rbox(.8, 1, 3.4, .6, 2).pop();
    m.mat(H('#ffd24a'), 1, .4).tube([[10, 0, 22], [10, 40, 22], [10, 76, 22]], [1.4, 1.4, 1.4], 6); m.mat(H('#b6ff3c'), 1, 2.4).push().t(10, 82, 22).sphere(6, 6).pop(); m.mat(H('#ffd24a'), 1, .5).push().t(10, 82, 22).torus(7.4, 1.2, 14, 5).pop(); return m; };
  // v2.4：敵人的刀，六種材質（長 90，沿 +x，平放）
  M.eb0 = () => { const m = new MB(); m.mat(H('#7a4a2a'), .25).push().t(48, 0, 0).rbox(40, 2.2, 9, 1.5, 2).pop(); m.mat(H('#c46a2a'), .15).push().t(30, 1.6, 3).s(9, 1.2, 4).sphere(1, 5).pop().push().t(64, 1.6, -2).s(11, 1.2, 4).sphere(1, 5).pop(); m.mat(H('#3a2a20'), .3).push().t(4, 0, 0).rbox(6, 3, 4, 1.5, 2).pop(); m.mat(H('#b0b6c0'), .8).push().t(50, 0, 8.4).rbox(38, 1, 1.2, .6, 1).pop(); return m; };
  M.eb1 = () => { const m = new MB(); m.mat(H('#efe6cf'), .45).push().t(46, 0, 0).rbox(42, 2.4, 6, 2, 3).pop(); m.mat(H('#fff8e0'), .5).push().t(2, 0, 0).sphere(6.5, 6).pop().push().t(90, 0, 0).sphere(5, 6).pop(); for (let i = 0; i < 9; i++) m.mat(H('#ffffff'), .7).push().t(12 + i * 9, 0, 6).rx(Math.PI / 2).cone(3.4, 9, 4).pop(); return m; };
  M.eb2 = () => { const m = new MB(); for (const [z, L] of [[-8, 70], [0, 90], [8, 74]]) { m.mat(H('#1c1418'), .7).push().t(0, 0, z).rz(-Math.PI / 2).cone(6, L, 6).pop(); m.mat(H('#ff7a1a'), 1, 2.6, 0).push().t(L * .55, 0, z).rz(-Math.PI / 2).cone(2.6, L * .45, 5).pop(); } m.mat(H('#ff4a1a'), 1, 2).push().t(4, 0, 0).sphere(8, 6).pop(); return m; };
  M.eb3 = () => { const m = new MB(); m.mat(H('#9fe8ff'), 1, .9, 1).push().t(0, 0, 0).rz(-Math.PI / 2).s(1, 1, .45).cone(11, 92, 5).pop(); m.mat(H('#e8fbff'), 1, 1.4).push().t(20, 0, 9).rz(-Math.PI / 2).ry(.5).cone(4, 30, 4).pop().push().t(34, 0, -9).rz(-Math.PI / 2).ry(-.5).cone(4, 26, 4).pop(); m.mat(H('#3d9bff'), 1, .6).push().t(4, 0, 0).sphere(7, 5).pop(); return m; };
  M.eb4 = () => { const m = new MB(); m.mat(H('#e9f0c8'), .7).tube([[0, 0, 0], [30, 0, 8], [62, 0, 8], [90, 0, -4]], [7, 6, 4, .8], 8); m.mat(H('#7dff3c'), 1, 2.4, 0).push().t(88, 0, -4).sphere(3.6, 5).pop().push().t(70, -2, 10).sphere(2.6, 4).pop().push().t(46, -2, 12).sphere(2, 4).pop(); m.mat(H('#3a7a2a'), .4).push().t(2, 0, 0).sphere(8, 6).pop(); return m; };
  M.eb5 = () => { const m = new MB(); m.mat(H('#241a34'), .7).push().t(40, 0, 0).rz(-Math.PI / 2).t(0, -40, 0).cyl(2.4, 80, 6).pop(); m.mat(H('#15101f'), .95, .2, 1); m.push().t(70, 0, 0).rx(-Math.PI / 2).extrude([[-14, 0], [0, 26], [20, 30], [34, 18], [18, 20], [4, 12], [-4, -6]], 3).pop(); m.mat(H('#d05cff'), 1, 2.6, 0).tube([[58, 2, -22], [80, 2, -28], [100, 2, -18]], [1.2, 1.4, .6], 5); return m; };
  // v2：首領頭上的王冠
  M.crown = () => { const m = new MB(); m.mat(H('#ffd24a'), 1, .8, 1).push().torus(16, 3.4, 20, 8).pop(); for (let k = 0; k < 6; k++) { const a = k / 6 * 6.2832; m.mat(H('#ffd24a'), 1, .9, 1).push().t(Math.cos(a) * 16, 2, Math.sin(a) * 16).cone(4.6, 16, 6).pop(); m.mat(H(k % 2 ? '#ff3b4e' : '#3d7bff'), 1, 1.6).push().t(Math.cos(a) * 16, 19, Math.sin(a) * 16).sphere(2.6, 4).pop(); } return m; };
  // v2：外圈齒輪小鋸片（繞著大刀片外側公轉，自己高速自轉）
  M.gear = () => { const m = new MB(); m.mat(H('#c9d3e2'), 1, .5, 1).push().cyl(24, 4, 18, 1).pop(); for (let k = 0; k < 10; k++) { const a = k / 10 * 6.2832; m.mat(H('#ffffff'), 1, 1.4, 1).push().ry(a).t(28, 2, 0).ry(.5).rbox(7, 1.8, 4.5, .8, 1).pop(); } m.mat(H('#e23a48'), .8, .6).push().t(0, 3, 0).cyl(9, 3, 12, 1).pop(); m.mat(H('#ffd24a'), 1, 1).push().t(0, 5, 0).cyl(4, 2, 8, 1).pop(); return m; };
  // 精英身上的荊棘刀（原版 enemy_knife）：長 239×U
  M.eblade = () => { const m = new MB(); const L = 90;
    m.mat(H('#6a2a8a'), .6, .25).push().t(L / 2, 0, 0).s(L / 2, 3, 7).sphere(1, 5).pop();
    m.mat(H('#e8ffb0'), .7, .6); for (let i = 0; i < 5; i++) m.push().t(10 + i * 17, 0, (i % 2 ? 1 : -1) * 6).rx((i % 2 ? -1 : 1) * Math.PI / 2).cone(2.5, 9, 6).pop();
    m.mat(H('#ff5ab0'), .8, 1.2, 0).push().t(L, 0, 0).rz(-Math.PI / 2).cone(4, 12, 8).pop(); return m; };
  // 高爾夫球桿（原版召喚劍）：長 320×U ≈ 120，沿 +x
  M.club = () => { const m = new MB();
    m.mat(H('#c9d2e2'), .95, 0, .6).push().rz(-Math.PI / 2).t(0, -55, 0).cyl(1.6, 108, 8).pop();
    m.mat(H('#1c1c26'), .4).push().rz(-Math.PI / 2).t(0, -60, 0).cyl(2.6, 22, 8).pop();
    m.mat(H('#f0f4ff'), .98, .2).push().t(56, 0, 4).rbox(7, 4, 9, 3, 2).pop(); return m; };
  // 白頭鷹（原版游龍）
  M.eagle = () => { const m = new MB();
    m.mat(H('#5a3a22'), .4).push().s(1.6, .8, .8).sphere(9, 5).pop();
    m.mat(H('#f7f5ee'), .5).push().t(14, 4, 0).sphere(6.5, 5).pop();
    m.mat(H('#ffc23a'), .7).push().t(20, 3, 0).rz(-Math.PI / 2).cone(3, 7, 8).pop();
    m.mat(H('#1c1c26'), .9).push().t(17, 6, 3).sphere(1.1, 2).pop().push().t(17, 6, -3).sphere(1.1, 2).pop();
    m.mat(H('#4a2e1a'), .3); for (const s of [1, -1]) { m.push().t(0, 2, 14 * s).s(10, 1.6, 16).sphere(1, 4).pop(); m.push().t(-4, 2, 30 * s).s(8, 1.2, 9).sphere(1, 4).pop(); }
    m.mat(H('#f7f5ee'), .4).push().t(-16, 1, 0).s(8, 1.5, 7).sphere(1, 4).pop(); return m; };
  // 垃圾桶（原版罐子）
  M.trash = () => { const m = new MB();
    m.mat(H('#7a8594'), .8, 0, .5).lathe([[0, 0], [14, 0], [16, 30], [0, 30]], 18, false);
    m.mat(H('#9aa6b5'), .85).push().t(0, 30, 0).lathe([[17, 0], [17, 2], [10, 6], [0, 7]], 18, false).pop();
    m.mat(H('#c9d2e2'), .9).push().t(0, 37, 0).rbox(5, 1.5, 1.5, 1, 1).pop();
    m.mat(H('#5a6474'), .5); for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2; m.push().t(Math.cos(a) * 15, 15, Math.sin(a) * 15).rbox(1, 13, 1, .6, 1).pop(); } return m; };
  // 烤火雞（原版燒雞）
  M.turkey = () => { const m = new MB();
    m.mat(H('#f4f7ff'), .6).push().t(0, 1, 0).cyl(16, 2, 18, 1).pop();
    m.mat(H('#b8642a'), .7, .1).push().t(0, 10, 0).s(13, 9, 10).sphere(1, 6).pop();
    m.mat(H('#9a4e1c'), .6); for (const s of [1, -1]) m.push().t(8, 12, 7 * s).rz(-.6).s(6, 3.5, 3.5).sphere(1, 4).pop();
    m.mat(H('#f7f5ee'), .5); for (const s of [1, -1]) m.push().t(15, 16, 7 * s).sphere(2.2, 3).pop(); return m; };
  // 星星徽章（原版修煉丹）
  M.star = () => { const m = new MB(); const p = []; for (let i = 0; i < 10; i++) { const a = Math.PI / 2 + i * Math.PI / 5, r = i % 2 ? 4.5 : 10; p.push([Math.cos(a) * r, Math.sin(a) * r]); }
    m.mat(H('#ffd24a'), .95, .5).push().t(0, 10, 0).extrude(p, 3).pop(); m.mat(H('#3d6fd8'), .8).push().t(0, 10, 0).sphere(2.5, 3).pop(); return m; };
  // 備用刀片掉落（原版飛刀掉落）
  M.bladeDrop = () => { const m = new MB(); m.mat(H('#c8d0dc'), .95, .3).push().t(0, 8, 0).rbox(14, 1.6, 4, 1, 2).pop(); m.mat(H('#e23a48'), .7).push().t(-8, 8, 0).rbox(5, 2.2, 4.5, 1.5, 2).pop(); return m; };
  // 煙火核彈
  M.nuke = () => { const m = new MB(); m.mat(H('#e23a48'), .7).push().t(0, 4, 0).cyl(7, 22, 14, 2).pop(); m.mat(H('#f4f7ff'), .6).push().t(0, 26, 0).cone(7, 10, 14).pop();
    m.mat(H('#3d6fd8'), .6).push().t(0, 12, 0).cyl(7.3, 4, 14).pop(); m.mat(H('#fff3a8'), .9, 3, 0).push().t(0, 37, 0).sphere(1.6, 2).pop(); return m; };
})();
