// ================= 換皮新增模型（原版物件 → 美式題材） =================
(() => {
  const H = hex3, M = WB;
  // 割草刀片（原版屠龍刀）：長 375×U，寬 48×U，從中心往外
  M.blade = () => { const m = new MB(); // v2：彎月形割草刀——刀身向後彎、由寬到尖，前緣一道發亮的刃口
    const N = 9, C = t => [16 + 124 * t, -30 * t * t], Wd = t => 13 * Math.pow(1 - t, .7) + 1.2;
    const P = t => { const a = C(t), b = C(Math.min(1, t + .01)), dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1; return [a, [-dy / l, dx / l], Wd(t)]; };
    m.push().rx(-Math.PI / 2);
    for (let k = 0; k < N; k++) { const [a, na, wa] = P(k / N), [b, nb, wb] = P((k + 1) / N);
      m.mat(H(k % 2 ? '#aeb9cc' : '#c4cede'), .9, 0, .5).extrude([[a[0] - na[0] * wa, a[1] - na[1] * wa], [b[0] - nb[0] * wb, b[1] - nb[1] * wb], [b[0] + nb[0] * wb * .55, b[1] + nb[1] * wb * .55], [a[0] + na[0] * wa * .55, a[1] + na[1] * wa * .55]], 2.6);
      m.mat(H('#ffffff'), 1, 1.1, .8).extrude([[a[0] + na[0] * wa * .55, a[1] + na[1] * wa * .55], [b[0] + nb[0] * wb * .55, b[1] + nb[1] * wb * .55], [b[0] + nb[0] * wb, b[1] + nb[1] * wb], [a[0] + na[0] * wa, a[1] + na[1] * wa]], 1.4); }
    m.pop();
    m.mat(H('#e23a48'), .6).push().t(16, 0, 0).rbox(9, 2.8, 12, 1.6, 2).pop();
    m.mat(H('#3d6fd8'), .6).push().t(4, 1, 0).cyl(7, 5, 14, 1).pop(); return m; };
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
