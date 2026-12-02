// ================= 換皮新增模型（原版物件 → 美式題材） =================
(() => {
  const H = hex3, M = WB;
  // 割草刀片（原版屠龍刀）：長 375×U，寬 48×U，從中心往外
  // v2：7 階刀片，形狀、顏色、材質各不相同
  const mkBlade = o => () => { const m = new MB(), N = o.N || 10, Ls = o.L || 1;
    const C = t => [16 + 124 * Ls * t, -(o.curve) * t * t + (o.wave ? Math.sin(t * 15) * o.wave * (1 - t * .5) : 0)];
    const Wd = t => { let w = o.w * Math.pow(1 - t, o.taper) + 1.2; if (o.saw) w *= .55 + .9 * Math.abs(((t * o.saw) % 1) - .5) * 2; if (o.flame) w *= .7 + .6 * Math.abs(Math.sin(t * 11)); return w; };
    const Pt = t => { const a = C(t), b = C(Math.min(1, t + .01)), dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1; return [a, [-dy / l, dx / l], Wd(t)]; };
    m.push().rx(-Math.PI / 2);
    for (let k = 0; k < N; k++) { const [a, na, wa] = Pt(k / N), [b, nb, wb] = Pt((k + 1) / N), e = o.edgeW;
      m.mat(H(o.cols[k % o.cols.length]), o.gloss, o.em, o.rim).extrude([[a[0] - na[0] * wa, a[1] - na[1] * wa], [b[0] - nb[0] * wb, b[1] - nb[1] * wb], [b[0] + nb[0] * wb * e, b[1] + nb[1] * wb * e], [a[0] + na[0] * wa * e, a[1] + na[1] * wa * e]], o.thick);
      m.mat(H(o.edge), 1, o.edgeEm, .8).extrude([[a[0] + na[0] * wa * e, a[1] + na[1] * wa * e], [b[0] + nb[0] * wb * e, b[1] + nb[1] * wb * e], [b[0] + nb[0] * wb, b[1] + nb[1] * wb], [a[0] + na[0] * wa, a[1] + na[1] * wa]], o.thick * .55); }
    m.pop();
    if (o.studs) for (let k = 0; k < 4; k++) { const [a] = Pt(.18 + k * .18); m.mat(H(o.studs), 1, 1.2).push().t(a[0], 2.2, -a[1]).sphere(2.6, 5).pop(); }
    m.mat(H(o.hub), .6, o.hubEm || 0).push().t(16, 0, 0).rbox(9, 2.8, 12, 1.6, 2).pop();
    m.mat(H(o.hub2 || '#3d6fd8'), .6).push().t(4, 1, 0).cyl(7, 5, 14, 1).pop(); return m; };
  const BL = [
    { curve: 30, w: 13, taper: .7, cols: ['#8f9bb0', '#a4afc2'], gloss: .5, em: 0, rim: .3, edge: '#e8eef8', edgeEm: .5, edgeW: .55, thick: 2.6, hub: '#6b7486' },                                   // 鐵刃：灰、霧面、彎月
    { curve: 10, w: 8, taper: .45, L: 1.06, cols: ['#2f62d8', '#4a86ff'], gloss: 1, em: .25, rim: .9, edge: '#cfe6ff', edgeEm: 1.4, edgeW: .5, thick: 2.2, hub: '#16327a', N: 8 },                    // 藍鋼刃：細長直刃、鏡面
    { curve: 22, w: 15, taper: .5, saw: 5, cols: ['#7a3fe0', '#b77bff', '#e2c4ff'], gloss: 1, em: .7, rim: 1, edge: '#f6e6ff', edgeEm: 1.6, edgeW: .4, thick: 4.2, hub: '#4a1f9a', N: 15 },         // 紫晶刃：鋸齒水晶、自發光
    { curve: 26, w: 15, taper: .6, wave: 9, flame: 1, cols: ['#ff3d14', '#ff7a1a', '#ffb02e'], gloss: .6, em: 1.3, rim: 1, edge: '#fff3a8', edgeEm: 2.2, edgeW: .45, thick: 3, hub: '#7a1a05', hubEm: .6, N: 16 }, // 烈焰刃：火舌形、熾熱
    { curve: 16, w: 20, taper: .28, cols: ['#d99a0c', '#ffd24a'], gloss: 1, em: .45, rim: 1, edge: '#fff8d0', edgeEm: 1.5, edgeW: .7, thick: 3.4, hub: '#8a5a00', studs: '#ff3b4e', N: 8 },          // 黃金刃：寬厚大刀、鑲紅寶石
    { curve: 20, w: 15, taper: .4, cols: ['#e23a48', '#f4f1e8'], gloss: .8, em: .5, rim: .8, edge: '#ffffff', edgeEm: 1.6, edgeW: .6, thick: 3, hub: '#1f3f9e', hub2: '#f4f1e8', studs: '#ffffff', N: 12 }, // 星條刃：紅白條紋、藍柄白星
    { curve: 5, w: 9, taper: .2, L: 1.2, cols: ['#ffffff', '#cfefff'], gloss: 1, em: 2.4, rim: 1, edge: '#9fe0ff', edgeEm: 2.6, edgeW: .35, thick: 3.6, hub: '#ffd24a', hubEm: .8, hub2: '#ffd24a', N: 8 }, // 自由之刃：光劍
  ];
  BL.forEach((o, i) => { M['blade' + i] = mkBlade(o); }); M.blade = M.blade0;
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
