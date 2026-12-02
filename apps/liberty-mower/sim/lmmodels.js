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
