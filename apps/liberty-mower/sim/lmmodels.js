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
  M.blade19 = () => { const m = new MB(); flat(m, () => { m.mat(H('#7fe3ff'), 1, 2.2, 1); quadX(m, 26, 176, 8.5, 4, 0, 0, 2.4); m.mat(H('#ffffff'), 1, 3.2, 1); quadX(m, 26, 180, 3.6, 1.6, 0, 0, 4.4); m.mat(H('#ffd24a'), 1, 1.2, 1); quadX(m, 18, 27, 20, 20, 0, 0, 4.4); starPoly(m, 22, 0, 9, 4, 5.6); }); hub(m, '#ffd24a', '#b37d00', .6); return m; };
  // v2.38：四系刀各自的外形（火焰波浪刃／冰晶串／閃電鋸齒／毒牙彎刃），每系 4 級越高越長、越華麗；鋼系沿用原本 7 階刀
  const famBlade = (f, g) => () => { const m = new MB(), L = 96 + 16 * g; flat(m, () => {
    if (f === 0) { const N = 8; for (let k = 0; k < N; k++) { const t0 = k / N, t1 = (k + 1) / N, c = t => Math.sin(t * 8) * 6 * (1 - t * .5), w = t => (9 + g) * (1 - t) + 1.2; m.mat(H(['#ff3a0a', '#ff6a1a', '#ff9a2a', '#ffd24a'][Math.min(3, Math.floor(t0 * 4))]), 1, 1 + .4 * g, 1); quadX(m, 20 + L * t0, 20 + L * t1, w(t0), w(t1), c(t0), c(t1), 3); }
      for (let j = 0; j < g - 1; j++) { const x0 = 40 + j * 22, s = j % 2 ? 1 : -1; m.mat(H('#ffb347'), 1, 1.6, 1).extrude([[x0, 0], [x0 + 14, 8 * s], [x0 + 26, 22 * s], [x0 + 10, 6 * s]], 2.6); } }
    else if (f === 1) { const n = 3 + g; let x = 22; for (let k = 0; k < n; k++) { const len = 14 + k * (L - 30) / n / 1.6, w = 6 + k * 1.6 + g; m.mat(H(k % 2 ? '#d8f6ff' : '#7ee3ff'), 1, 1 + .3 * g, 1).extrude([[x, 0], [x + len * .4, -w], [x + len, 0], [x + len * .4, w]], 3.2); x += len * .82; }
      if (g >= 3) { m.mat(H('#ffffff'), 1, 2.4, 1).extrude([[x - 6, 0], [x + 10, -4], [x + 22, 0], [x + 10, 4]], 3.6); } }
    else if (f === 2) { const pts = [], z = 6 + g; const n = 5 + g; for (let k = 0; k <= n; k++) pts.push([20 + L * k / n, (k % 2 ? z : -z) * (1 - k / n * .4)]); for (let k = 0; k < n; k++) { const [x0, y0] = pts[k], [x1, y1] = pts[k + 1]; m.mat(H(k % 2 ? '#fff6a0' : '#ffe14d'), 1, 1.4 + .4 * g, 1); quadX(m, x0, x1, 3.4, 3, y0, y1, 3); }
      if (g >= 2) { m.mat(H('#ffffff'), 1, 3, 1); for (let k = 0; k < n; k++) { const [x0, y0] = pts[k], [x1, y1] = pts[k + 1]; quadX(m, x0, x1, 1, 1, y0, y1, 3.8); } } if (g >= 4) m.mat(H('#ffe14d'), 1, 2.6, 1).extrude([[L + 14, 0], [L + 26, -10], [L + 40, 0], [L + 26, 10]], 3); }
    else { const N = 8; for (let k = 0; k < N; k++) { const t0 = k / N, t1 = (k + 1) / N, c = t => 30 * t * t, w = t => (10 + g) * (1 - t * .9) + 1; m.mat(H(k % 2 ? '#7dff6a' : '#3fbf3a'), .8, .6 + .3 * g, .9); quadX(m, 20 + L * t0, 20 + L * t1, w(t0), w(t1), c(t0), c(t1), 3); }
      m.mat(H('#b04ad0'), .9, 1.2); for (let k = 0; k < g + 1; k++) { const t = .3 + k * .15, x = 20 + L * t; m.push().t(x, 30 * t * t - (10 + g) * (1 - t * .9), 0).sphere(2.2 + .3 * g, 4).pop(); } }
  }); hub(m, ['#7a1a0a', '#1a4a7a', '#7a6a0a', '#2a5a1a'][f], ['#3a0a04', '#0a2440', '#40360a', '#14300a'][f], .4); return m; };
  for (let f = 0; f < 4; f++) for (let g = 1; g <= 4; g++) M['bf' + f + g] = famBlade(f, g);
  // v2.38：第 7～19 種刀（第 20 種是原本的激光劍 blade19）
  const strip = (m, N, x0, L, w, c, cols, th) => { for (let k = 0; k < N; k++) { const t0 = k / N, t1 = (k + 1) / N; m.mat(H(cols[k % cols.length][0]), cols[k % cols.length][1], cols[k % cols.length][2], 1); quadX(m, x0 + L * t0, x0 + L * t1, w(t0), w(t1), c(t0), c(t1), th || 3); } };
  M.blade6 = () => { const m = new MB(); flat(m, () => { // 鋸齒獵刃：長刀，一邊整排鋸齒
    strip(m, 6, 20, 128, t => 9 * (1 - t * .6) + 2, t => 0, [['#9aa6b8', .9, .3], ['#b8c4d6', .9, .4]]); m.mat(H('#e8eef8'), 1, .6, 1); for (let k = 0; k < 9; k++) { const x = 30 + k * 13; m.extrude([[x, 7], [x + 6, 15], [x + 10, 7]], 3); } m.mat(H('#ff3b4e'), 1, 1.4); quadX(m, 20, 146, 1, .6, 0, 0, 3.6); }); hub(m, '#3a4256', '#1a2030'); return m; };
  M.blade7 = () => { const m = new MB(); flat(m, () => { // 彎月刃：大彎月，銀藍
    const N = 10; for (let k = 0; k < N; k++) { const a0 = -1.1 + k / N * 2.2, a1 = -1.1 + (k + 1) / N * 2.2, R = 70, cx = 60; const p = a => [cx + Math.cos(a) * R, Math.sin(a) * R], q = a => [cx + Math.cos(a) * (R - 16 * Math.cos(a * .9)), Math.sin(a) * (R - 16 * Math.cos(a * .9))]; m.mat(H(k % 2 ? '#bfe0ff' : '#8fb8ff'), 1, 1, 1).extrude([p(a0), p(a1), q(a1), q(a0)], 3); }
    m.mat(H('#5a6a9a'), .8, .4); quadX(m, 18, 62, 3.4, 3.4, 0, 0, 3.4); }); hub(m, '#2a3a6a', '#16234a'); return m; };
  M.blade8 = () => { const m = new MB(); flat(m, () => { // 三叉戟刃：長柄＋三叉，金藍
    m.mat(H('#c9a24a'), 1, .6); quadX(m, 18, 120, 3.2, 3.2, 0, 0, 3.4); m.mat(H('#ffd24a'), 1, .8); quadX(m, 112, 122, 18, 18, 0, 0, 3.6);
    for (const y of [-15, 0, 15]) { m.mat(H('#7ee3ff'), 1, 1.4, 1); quadX(m, 120, y ? 156 : 166, 3.4, 1, y, y * 1.15, 3); m.extrude([[156 + (y ? 0 : 10), y * 1.15 - 5], [168 + (y ? 0 : 10), y * 1.15], [156 + (y ? 0 : 10), y * 1.15 + 5]], 3); } }); hub(m, '#7a5a1a', '#4a3410'); return m; };
  M.blade9 = () => { const m = new MB(); flat(m, () => { // 龍牙刃：彎牙，紅光
    strip(m, 8, 20, 130, t => 13 * (1 - t) + 1.4, t => -36 * t * t, [['#f4ead2', .8, .3], ['#e6d6b0', .8, .3]], 3.4); m.mat(H('#ff2a1a'), 1, 2.4, 1); for (let k = 0; k < 5; k++) { const t = .15 + k * .15; m.push().t(20 + 130 * t, -36 * t * t + 4, 0).sphere(1.8, 4).pop(); } }); hub(m, '#7a1a0a', '#3a0a04', .6); return m; };
  M.blade10 = () => { const m = new MB(); flat(m, () => { // 鳳羽刃：燃燒的羽毛
    m.mat(H('#ffd24a'), 1, 1.2); quadX(m, 18, 150, 1.6, .6, 0, -8, 3.6); for (let k = 0; k < 12; k++) { const x = 30 + k * 10, s = k % 2 ? 1 : -1, l = 20 - k * .9; m.mat(H(k < 4 ? '#ff6a1a' : k < 8 ? '#ff9a2a' : '#ffe36a'), 1, 1.6, 1).extrude([[x, -k * .6], [x + 8, s * l - k * .6], [x + 12, s * (l - 4) - k * .6], [x + 10, -k * .6]], 2.6); } }); hub(m, '#a8320a', '#5a1a04', .5); return m; };
  M.blade11 = () => { const m = new MB(); flat(m, () => { // 隕鐵巨刃：黑色厚刃、熔岩裂紋
    strip(m, 6, 20, 120, t => 16 * (1 - t * .5) + 2, t => 0, [['#2a2622', .4, 0], ['#3a3430', .4, 0]], 5); m.mat(H('#ff6a1a'), 1, 2.6, 1); for (const [x0, x1, y0, y1] of [[30, 60, -6, 4], [60, 92, 4, -5], [92, 130, -5, 2]]) quadX(m, x0, x1, 1.1, 1.1, y0, y1, 5.6); m.mat(H('#ffb347'), 1, 2, 1).extrude([[136, -9], [152, 0], [136, 9]], 5); }); hub(m, '#1a1614', '#0a0806'); return m; };
  M.blade12 = () => { const m = new MB(); flat(m, () => { // 寒冥刃：暗藍冰刺
    strip(m, 6, 20, 120, t => 7 * (1 - t) + 1.5, t => 0, [['#1a2a5a', .9, .6], ['#2a4a8a', .9, .8]]); for (let k = 0; k < 7; k++) { const x = 34 + k * 16, s = k % 2 ? 1 : -1; m.mat(H(k % 2 ? '#bff0ff' : '#7ec8ff'), 1, 1.6, 1).extrude([[x, 0], [x + 6, s * (16 - k)], [x + 10, 0]], 3.2); } m.mat(H('#ffffff'), 1, 2.4, 1).extrude([[140, -5], [160, 0], [140, 5]], 3.6); }); hub(m, '#0a1a3a', '#050d20', .5); return m; };
  M.blade13 = () => { const m = new MB(); flat(m, () => { // 雷神錘刃：長柄刀尖一顆雷錘
    m.mat(H('#6a6a7a'), .9, .3); quadX(m, 18, 120, 4, 3, 0, 0, 3.4); m.mat(H('#c9d3e2'), 1, .6, 1); quadX(m, 116, 150, 20, 20, 0, 0, 7); m.mat(H('#ffe14d'), 1, 3, 1); for (const y of [-12, 0, 12]) quadX(m, 118, 148, 1, 1, y, y, 7.6);
    m.mat(H('#ffe14d'), 1, 2.6, 1).extrude([[60, 6], [72, 14], [68, 6], [80, 12], [74, 3]], 3); }); hub(m, '#4a4a5a', '#2a2a36'); return m; };
  M.blade14 = () => { const m = new MB(); flat(m, () => { // 毒蠍尾刃：一節節＋毒針
    for (let k = 0; k < 7; k++) { const x = 20 + k * 17, y = -18 * Math.sin(k / 6 * 1.6), r = 9 - k * .6; m.mat(H(k % 2 ? '#3a2a1a' : '#5a3a22'), .7, .2).push().t(x, y, 0).s(1.1, 1, .5).sphere(r, 6).pop(); } m.mat(H('#7dff6a'), 1, 2.2, 1).extrude([[134, -20], [158, -34], [140, -14]], 4); m.mat(H('#b6ff3c'), 1, 2.4).push().t(150, -28, 0).sphere(3, 4).pop(); }); hub(m, '#3a2a1a', '#1a120a'); return m; };
  M.blade15 = () => { const m = new MB(); flat(m, () => { // 星河刃：紫色刀身灑滿星點
    strip(m, 6, 20, 140, t => 10 * (1 - t * .7) + 1.5, t => -8 * t, [['#3a1a7a', 1, 1.2], ['#5a2aa8', 1, 1.4]]); m.mat(H('#ffffff'), 1, 3, 1); for (let k = 0; k < 12; k++) { const t = .08 + k * .075, x = 20 + 140 * t; m.push().t(x, -8 * t + ((k * 37) % 9 - 4), 0).sphere(1 + (k % 3) * .5, 4).pop(); } starPoly(m, 160, -8, 9, 4, 3.6); }); hub(m, '#2a1a5a', '#140a30', .6); return m; };
  M.blade16 = () => { const m = new MB(); flat(m, () => { // 黑曜魔刃：黑曜石鋸齒＋紫符文
    const P = [[20, -8], [50, -14], [62, -6], [90, -18], [104, -6], [132, -16], [162, 0], [132, 12], [104, 6], [90, 16], [62, 6], [50, 13], [20, 8]]; m.mat(H('#140c1c'), 1, .3, 1).extrude(P, 4); m.mat(H('#c78bff'), 1, 2.8, 1); for (const x of [40, 74, 112]) m.push().t(x, 0, 0).rz(.785).rbox(3, 3, 2.6, .6, 1).pop(); quadX(m, 24, 150, .8, .4, 0, 0, 4.6); }); hub(m, '#2a1640', '#140a20', .6); return m; };
  M.blade17 = () => { const m = new MB(); flat(m, () => { // 黃金鷹刃：金色鷹翅
    for (let k = 0; k < 9; k++) { const x = 22 + k * 14, l = 26 - k * 2.2; m.mat(H(k % 2 ? '#ffd24a' : '#f0b020'), 1, 1.1, 1).extrude([[x, 2], [x + 16, -l * .3], [x + 22, -l], [x + 12, 2]], 3); } m.mat(H('#fff3a0'), 1, 2, 1); quadX(m, 20, 156, 3, 1, 4, -6, 3.6); m.mat(H('#ffffff'), 1, 1.4, 1).extrude([[150, -10], [170, -4], [152, 2]], 3.4); }); hub(m, '#b37d00', '#6a4800', .6); return m; };
  M.blade18 = () => { const m = new MB(); flat(m, () => { // 天使聖刃：白金十字聖劍、光翼護手
    m.mat(H('#f4f8ff'), 1, 1.6, 1); quadX(m, 34, 168, 8, 2, 0, 0, 3.4); m.mat(H('#ffd24a'), 1, 1.8, 1); quadX(m, 34, 168, 1.4, .5, 0, 0, 4); quadX(m, 24, 34, 4, 4, 0, 0, 4.4);
    for (const s of [1, -1]) for (let k = 0; k < 4; k++) m.mat(H('#ffffff'), 1, 2.2, 1).extrude([[28, s * 4], [24 - k * 3, s * (12 + k * 5)], [32 - k * 2, s * (10 + k * 4)]], 3); m.mat(H('#7fe3ff'), 1, 3).push().t(29, 0, 0).sphere(3.4, 5).pop(); }); hub(m, '#ffd24a', '#b37d00', .8); return m; };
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
  // v2.38：第 9～20 關的 12 個新首領（面向 +x，高約 60–100）
  M.b8 = () => { const m = new MB(); // 熔岩工頭：熔岩裂紋岩石身、燒紅安全帽、冒火大鏟
    m.mat(H('#5a3a30'), .3, 0, .6).lathe([[0, 2], [18, 3], [19, 16], [16, 32], [10, 38], [0, 39]], 12, true); for (const [y, a] of [[10, .3], [20, 2.1], [28, 4.2], [16, 5.3]]) m.mat(H('#ff6a1a'), 1, 2.8).push().t(0, y, 0).ry(a).t(17.5, 0, 0).s(1.4, 7, 3).sphere(1, 4).pop();
    m.mat(H('#6a4436'), .3).push().t(2, 46, 0).sphere(12, 7).pop(); eyes(m, 10, 49, 4.6, 2.6, 1); m.mat(H('#ff3a0a'), 1, 1.6).push().t(1, 53, 0).lathe([[15, 0], [14.5, 1.6], [11.5, 2], [10.5, 8], [6, 12], [0, 13]], 20, true).pop(); m.mat(H('#ffe14d'), 1, 2).push().t(1, 60, 0).rbox(9, 1.2, 1.6, 1, 2).pop();
    m.mat(H('#2a1a14'), .3).tube([[4, 4, -21], [4, 42, -22], [4, 72, -22]], [2, 2, 2], 8); m.mat(H('#ff8a2a'), 1, 2.2).push().t(4, 82, -22).s(1.8, 13, 9).sphere(1, 8).pop(); for (let i = 0; i < 4; i++) m.mat(H('#ffd24a'), 1, 3).push().t(4 + (i % 2) * 3, 94 + i * 4, -22 + (i - 1.5) * 3).cone(2.4 - i * .4, 6, 6).pop();
    for (const s of [1, -1]) m.mat(H('#2a1a14'), .4).push().t(4, 3, 9 * s).rbox(10, 3.4, 5, 2, 3).pop(); return m; };
  M.b9 = () => { const m = new MB(); // 冰晶女巫：冰晶尖帽、冰藍長袍、漂浮冰晶、雪花權杖
    m.mat(H('#7ec8ff'), .8, .4, .9).lathe([[0, 0], [24, 1], [19, 14], [12, 30], [8, 40], [0, 41]], 22, true); m.mat(H('#d8f2ff'), .9, .6).push().t(0, 2, 0).torus(23, 2.2, 22, 6).pop();
    m.mat(H('#e9f6ff'), .6).push().t(2, 48, 0).sphere(10, 9).pop(); eyes(m, 9, 50, 4, 2.4, 1); m.mat(H('#3a6ad0'), .8, .3).push().t(0, 54, 0).lathe([[16, 0], [15, 2], [9, 6], [3, 26], [0, 30]], 18, true).pop();
    for (let i = 0; i < 5; i++) { const a = i / 5 * 6.2832; m.mat(H('#bff0ff'), 1, 1.8).push().t(Math.cos(a) * 22, 74 + (i % 2) * 6, Math.sin(a) * 22).s(2.4, 6, 2.4).sphere(1, 4).pop(); }
    m.mat(H('#9ab8d8'), .7).tube([[12, 0, 20], [12, 40, 20], [12, 70, 20]], [1.3, 1.3, 1.3], 6); for (let i = 0; i < 6; i++) m.mat(H('#ffffff'), 1, 2.2).push().t(12, 76, 20).rx(i * 1.047).t(0, 6, 0).rbox(1, 6, 1, .5, 1).pop(); return m; };
  M.b10 = () => { const m = new MB(); // 鐵刺騎士：全身鐵甲、肩頭盔鐵刺、長槍圓盾
    const I = H('#8a93a6'), D = H('#4a5264'); m.mat(D, .7, 0, .8).push().t(0, 3, 0).rbox(14, 3, 10, 2, 2).pop(); m.mat(I, .9, .2, 1).lathe([[0, 6], [15, 7], [17, 20], [16, 36], [10, 42], [0, 43]], 16, true);
    m.mat(I, .95, .2).push().t(1, 52, 0).lathe([[11, 0], [12, 6], [11, 12], [6, 17], [0, 18]], 14, true).pop(); m.mat(H('#141820'), .9).push().t(11, 55, 0).rbox(1, 1.6, 7, .6, 2).pop(); m.mat(H('#ff3b4e'), 1, 2.4).push().t(11.6, 55, 0).rbox(.6, .8, 5, .4, 1).pop();
    for (let i = 0; i < 5; i++) m.mat(H('#c9d3e2'), 1, .3).push().t(-2 + i * 2, 70, 0).rz(-.2 + i * .1).cone(2, 9, 6).pop(); for (const s of [1, -1]) { m.mat(D, .8).push().t(0, 40, 15 * s).sphere(7, 6).pop(); for (let i = 0; i < 3; i++) m.mat(H('#c9d3e2'), 1, .3).push().t(-3 + i * 3, 46, 15 * s).cone(1.8, 8, 6).pop(); }
    m.mat(H('#6a4a2a'), .4).tube([[10, 10, 20], [14, 50, 20], [18, 92, 20]], [1.4, 1.4, 1.4], 6); m.mat(H('#dfe6f2'), 1, .6).push().t(18, 96, 20).cone(3.6, 12, 8).pop();
    m.mat(D, .8).push().t(8, 30, -20).rz(Math.PI / 2).cyl(15, 3, 20, 1).pop(); m.mat(H('#ffd24a'), 1, .8).push().t(11.4, 30, -20).sphere(4, 6).pop(); return m; };
  M.b11 = () => { const m = new MB(); // 食人花王：粉紅大花頭、尖牙、藤蔓觸手、花冠
    m.mat(H('#2f8a3a'), .4).tube([[0, 0, 0], [-6, 20, 0], [2, 40, 0]], [8, 7, 6], 10); for (let k = 0; k < 4; k++) { const a = k * 1.571 + .4; m.mat(H('#1d6a28'), .4).tube([[0, 6, 0], [Math.cos(a) * 18, 12, Math.sin(a) * 18], [Math.cos(a) * 30, 4, Math.sin(a) * 30]], [3, 2.4, 1.6], 6); }
    m.push().t(8, 56, 0).rz(-1.2); m.mat(H('#e0408a'), .7, .3).push().s(1, .55, 1).sphere(22, 12).pop(); m.mat(H('#ffd0e4'), .7).push().t(0, -3, 0).s(1, .3, 1).sphere(18, 10).pop(); m.mat(H('#5a0d1e'), .4).push().t(0, 6, 0).s(1, .2, 1).sphere(15, 10).pop();
    for (let i = 0; i < 12; i++) m.mat(H('#ffffff'), .9).push().ry(i / 12 * 6.2832).t(14, 6, 0).rz(Math.PI).cone(2, 5, 5).pop(); m.pop();
    for (let i = 0; i < 6; i++) m.mat(H('#ffd24a'), .8, .8).push().t(-2, 74, 0).ry(i * 1.047).t(8, 0, 0).cone(2.4, 8, 5).pop(); eyes(m, 6, 70, 9, 3, 1); return m; };
  M.b12 = () => { const m = new MB(); // 雷電南瓜：鬼臉南瓜、裂縫電光、頭頂避雷針
    m.push().t(0, 32, 0); for (let i = 0; i < 8; i++) m.mat(H(i % 2 ? '#ff8a1a' : '#f07010'), .6, .2).push().ry(i / 8 * 6.2832).t(9, 0, 0).s(16, 28, 15).sphere(1, 9).pop(); m.pop();
    for (const sz of [1, -1]) m.mat(H('#ffe14d'), 1, 3).push().t(24, 40, 6 * sz).rz(.2).rbox(1.2, 3.6, 3.2, .6, 1).pop(); m.mat(H('#ffe14d'), 1, 3).push().t(24, 24, -9).rbox(1, 2, 9, .6, 1).pop();
    for (const [y, a] of [[44, .6], [20, 2.4], [36, 3.9]]) m.mat(H('#fff6a0'), 1, 3).tube([[Math.cos(a) * 22, y, Math.sin(a) * 22], [Math.cos(a + .2) * 23, y - 6, Math.sin(a + .2) * 23], [Math.cos(a) * 22, y - 12, Math.sin(a) * 22]], [.8, .8, .8], 4);
    m.mat(H('#3a6a1a'), .4).push().t(0, 58, 0).cyl(3.4, 8, 8, 1).pop(); m.mat(H('#c9d3e2'), 1, .4).tube([[0, 64, 0], [0, 84, 0]], [1, .6], 6); m.mat(H('#ffe14d'), 1, 3).push().t(0, 88, 0).sphere(3.4, 6).pop(); return m; };
  M.b13 = () => { const m = new MB(); // 巨石魔像：大石塊疊成人形、青苔、符文眼
    const S = H('#7a7468'), SD = H('#565048'); m.mat(SD, .2).push().t(0, 12, 0).rbox(18, 12, 16, 4, 2).pop(); m.mat(S, .2, 0, .4).push().t(0, 38, 0).rbox(20, 14, 18, 5, 2).pop(); m.mat(SD, .2).push().t(4, 60, 0).rbox(11, 9, 11, 4, 2).pop();
    for (const s of [1, -1]) { m.mat(S, .2).push().t(0, 44, 26 * s).rbox(8, 8, 8, 3, 2).pop(); m.mat(SD, .2).push().t(4, 26, 28 * s).rbox(9, 10, 9, 3, 2).pop(); }
    for (const s of [1, -1]) m.mat(H('#7ee3ff'), 1, 3).push().t(15, 62, 4.6 * s).rbox(.8, 2.2, 2.2, .6, 1).pop(); m.mat(H('#7ee3ff'), 1, 2.4).push().t(20.4, 40, 0).rx(.785).rbox(.8, 4, 4, .4, 1).pop();
    for (const [x, y, z, r] of [[-12, 52, 10, 6], [6, 70, -6, 5], [-8, 20, -14, 6], [12, 4, 12, 5]]) m.mat(H('#4f9a3a'), .2).push().t(x, y, z).s(1, .5, 1).sphere(r, 5).pop(); return m; };
  M.b14 = () => { const m = new MB(); // 蜂后：黃黑條紋胖身、透明翅膀、小皇冠、尾針
    m.push().t(-8, 30, 0).rz(.35); for (let i = 0; i < 5; i++) m.mat(H(i % 2 ? '#1a1408' : '#ffcc1a'), .6, .3).push().t(-i * 7, 0, 0).s(1, 1 - i * .08, 1 - i * .08).rz(Math.PI / 2).cyl(15 - i * .6, 7, 18, 1).pop(); m.mat(H('#1a1408'), .7).push().t(-38, 0, 0).rz(Math.PI / 2).cone(4, 10, 8).pop(); m.pop();
    m.mat(H('#1a1408'), .6).push().t(12, 40, 0).sphere(12, 9).pop(); eyes(m, 20, 44, 5, 3, 1); for (const s of [1, -1]) { m.mat(H('#1a1408'), .5).tube([[16, 50, 4 * s], [20, 60, 8 * s], [24, 64, 10 * s]], [.8, .7, .6], 4); m.mat(H('#ffcc1a'), .8, .6).push().t(24, 64, 10 * s).sphere(2, 4).pop(); }
    for (const s of [1, -1]) for (const k of [0, 1]) m.mat(H('#dff4ff'), 1, .9, 1).push().t(-6 - k * 8, 50 + k * 2, 8 * s).rx(.5 * s).ry(.3).s(18 - k * 4, 1, 9 - k * 2).sphere(1, 8).pop();
    m.mat(H('#ffd24a'), 1, .8).push().t(10, 52, 0).lathe([[7, 0], [7.4, 4], [5, 4], [4, 7], [0, 8]], 10, true).pop(); for (let i = 0; i < 5; i++) m.mat(H('#ff3b4e'), 1, 1.2).push().t(10, 56, 0).ry(i * 1.257).t(6, 0, 0).sphere(1.4, 4).pop(); return m; };
  M.b15 = () => { const m = new MB(); // 暗影女皇：黑紫斗篷、霧狀下襬、紫眼、尖角王冠
    m.mat(H('#1c1028'), .6, 0, 1.2).lathe([[0, 0], [28, 0], [26, 8], [18, 24], [10, 44], [0, 48]], 22, true); for (let i = 0; i < 9; i++) { const a = i / 9 * 6.2832; m.mat(H('#6a3aa8'), .4, .6).push().t(Math.cos(a) * 26, 2, Math.sin(a) * 26).s(6, 3, 6).sphere(1, 5).pop(); }
    m.mat(H('#2a1640'), .7).push().t(2, 56, 0).sphere(11, 9).pop(); for (const s of [1, -1]) m.mat(H('#c78bff'), 1, 3).push().t(11, 58, 4 * s).s(1, .6, 1.4).sphere(2.2, 5).pop();
    for (let i = 0; i < 5; i++) m.mat(H('#b77bff'), 1, 1.4).push().t(0, 66, 0).ry((i - 2) * .5 + Math.PI).t(8, 0, 0).rz(.25).cone(2.4, 12 + (i === 2 ? 6 : 0), 6).pop();
    for (const s of [1, -1]) m.mat(H('#1c1028'), .6).push().t(-6, 40, 20 * s).rx(.6 * s).s(4, 22, 12).sphere(1, 8).pop(); m.mat(H('#c78bff'), 1, 2.2).push().t(14, 36, 18).sphere(5, 6).pop(); return m; };
  M.b16 = () => { const m = new MB(); // 機械割草魔：機器人割草機、四輪、正面兩個刀盤、紅感應眼
    m.mat(H('#c43a2a'), .8, .2).push().t(0, 18, 0).rbox(24, 9, 18, 4, 3).pop(); m.mat(H('#2a2e38'), .7).push().t(-4, 32, 0).rbox(14, 6, 12, 3, 2).pop();
    for (const sx of [1, -1]) for (const sz of [1, -1]) m.mat(H('#16141c'), .4).push().t(14 * sx, 8, 18 * sz).rx(Math.PI / 2).cyl(8, 5, 14, 1).pop();
    for (const sz of [1, -1]) { m.mat(H('#c9d3e2'), 1, .5).push().t(26, 14, 9 * sz).rz(Math.PI / 2).cyl(10, 2, 18, 1).pop(); for (let i = 0; i < 4; i++) m.mat(H('#ffffff'), 1, 1).push().t(28, 14, 9 * sz).rx(i * .785).rbox(.8, 11, 1.6, .4, 1).pop(); }
    m.mat(H('#2a2e38'), .8).push().t(4, 44, 0).rbox(9, 7, 9, 3, 2).pop(); m.mat(H('#ff2a1a'), 1, 3).push().t(13.4, 45, 0).rbox(.8, 2, 7, .5, 1).pop(); m.mat(H('#c9d3e2'), 1).tube([[0, 51, 0], [-2, 62, 0]], [.8, .6], 4); m.mat(H('#ff2a1a'), 1, 3).push().t(-2, 64, 0).sphere(2.4, 5).pop();
    m.mat(H('#4a5264'), .8).tube([[-18, 24, 10], [-28, 46, 12], [-30, 60, 12]], [1.4, 1.2, 1.2], 6); m.mat(H('#4a5264'), .8).tube([[-18, 24, -10], [-28, 46, -12], [-30, 60, -12]], [1.4, 1.2, 1.2], 6); m.mat(H('#16141c'), .6).push().t(-30, 60, 0).rbox(1.6, 1.6, 13, .8, 1).pop(); return m; };
  M.b17 = () => { const m = new MB(); // 腐沼巨蛙：綠褐大蟾蜍、背上毒囊、長舌、泥巴
    m.mat(H('#5a7a32'), .4, 0, .6).push().t(0, 22, 0).s(1.3, .85, 1.1).sphere(22, 12).pop(); m.mat(H('#c9c07a'), .3).push().t(10, 16, 0).s(1, .7, .9).sphere(16, 10).pop();
    for (const [x, y, z, r] of [[-8, 40, 8, 5], [-14, 36, -8, 6], [0, 42, -2, 4], [-18, 30, 12, 4]]) { m.mat(H('#8aff4a'), .9, 1.6).push().t(x, y, z).sphere(r, 6).pop(); }
    for (const s of [1, -1]) { m.mat(H('#5a7a32'), .4).push().t(14, 38, 9 * s).sphere(6.4, 7).pop(); m.mat(H('#ffd24a'), 1, .8).push().t(18, 40, 9 * s).sphere(3.4, 6).pop(); m.mat(H('#1a0f30'), 1).push().t(20.6, 40, 9 * s).s(.6, 2.2, .8).sphere(1, 4).pop(); }
    m.mat(H('#3a2a1a'), .5).push().t(26, 22, 0).s(1, .25, 1).rbox(6, 4, 14, 2, 2).pop(); m.mat(H('#ff5a8a'), .8, .4).tube([[26, 22, 0], [38, 18, 0], [48, 12, 0]], [3, 2.6, 2.2], 6); m.mat(H('#ff5a8a'), .8, .4).push().t(49, 12, 0).sphere(4, 6).pop();
    for (const s of [1, -1]) m.mat(H('#4a6a28'), .4).push().t(4, 4, 22 * s).s(12, 3, 8).sphere(1, 6).pop(); for (const [x, z] of [[-14, 18], [6, -20], [-20, -6]]) m.mat(H('#4a3a22'), .2).push().t(x, 1, z).s(8, 1, 6).sphere(1, 6).pop(); return m; };
  M.b18 = () => { const m = new MB(); // 星條巨像：紅白條紋鎧甲、藍胸甲白星、大盾（原創）
    for (let i = 0; i < 6; i++) m.mat(H(i % 2 ? '#f4f1e8' : '#d0283c'), .8, .2).push().t(0, 4 + i * 6, 0).cyl(17 - i * .5, 6, 18, 1).pop();
    m.mat(H('#1f3f9e'), .9, .2).push().t(0, 46, 0).rbox(18, 10, 15, 4, 3).pop(); m.mat(H('#ffffff'), 1, 1.2); m.push().t(18.6, 46, 0).ry(Math.PI / 2); starPoly(m, 0, 0, 8, 3.4, 2); m.pop();
    m.mat(H('#e9c7a0'), .5).push().t(2, 64, 0).sphere(9, 8).pop(); eyes(m, 9, 66, 3.6, 2.2, 1); m.mat(H('#1f3f9e'), .9).push().t(1, 70, 0).lathe([[11, 0], [11, 5], [8, 9], [0, 11]], 16, true).pop(); for (let i = 0; i < 3; i++) m.mat(H('#ffffff'), 1, .8).push().t(0, 82 + i * 3, 0).cone(1.6, 4, 6).pop();
    for (const s of [1, -1]) m.mat(H('#d0283c'), .8).push().t(0, 50, 22 * s).sphere(7, 7).pop(); m.mat(H('#c9d3e2'), 1, .3).push().t(10, 34, -26).rz(Math.PI / 2).cyl(17, 3, 22, 1).pop(); m.mat(H('#d0283c'), 1, .4).push().t(13.6, 34, -26).rz(Math.PI / 2).cyl(11, 1, 22, 1).pop(); m.push().t(14.8, 34, -26).ry(Math.PI / 2); m.mat(H('#ffffff'), 1, 1.2); starPoly(m, 0, 0, 6, 2.6, 2); m.pop();
    m.mat(H('#ffd24a'), 1, .6).tube([[8, 10, 26], [10, 60, 26], [12, 94, 26]], [1.4, 1.4, 1.4], 6); m.mat(H('#ffffff'), .6).push().t(4, 84, 26).rbox(9, 6, .6, .4, 1).pop(); return m; };
  M.b19 = () => { const m = new MB(); // 外星母艦：漂浮飛碟、青色燈環、中央眼睛艙、藤蔓觸手（最終首領）
    m.mat(H('#9aa8c4'), 1, .3, 1).push().t(0, 40, 0).s(1, .26, 1).sphere(36, 18).pop(); m.mat(H('#5a6680'), .9).push().t(0, 34, 0).s(1, .2, 1).sphere(30, 16).pop();
    for (let i = 0; i < 14; i++) { const a = i / 14 * 6.2832; m.mat(H('#7ffcff'), 1, 3).push().t(Math.cos(a) * 31, 37, Math.sin(a) * 31).sphere(2.4, 5).pop(); }
    m.mat(H('#bff8ff'), 1, 1.2, 1).push().t(0, 48, 0).s(1, .8, 1).sphere(15, 12).pop(); m.mat(H('#ffffff'), .9, .4).push().t(10, 52, 0).sphere(6.4, 8).pop(); m.mat(H('#1a8a3a'), 1, 1.6).push().t(14.6, 52, 0).sphere(3.4, 6).pop(); m.mat(H('#0a0a14'), 1).push().t(17, 52, 0).sphere(1.6, 4).pop();
    for (let k = 0; k < 6; k++) { const a = k / 6 * 6.2832 + .3; m.mat(H('#2f8a3a'), .5, .2).tube([[Math.cos(a) * 14, 30, Math.sin(a) * 14], [Math.cos(a) * 20, 18, Math.sin(a) * 20], [Math.cos(a + .4) * 16, 6, Math.sin(a + .4) * 16], [Math.cos(a + .8) * 22, 0, Math.sin(a + .8) * 22]], [2.6, 2.2, 1.6, 1], 6); }
    m.mat(H('#7ffcff'), 1, 2, .2).push().t(0, 24, 0).cone(14, 10, 16).pop(); return m; };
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
