// Playwright browser function shared by the Python launcher and Stage 1.
(n, checkFrame) => { const G = SG.game, R = SG.room, P = R.platforms, b = R.bounds, H = SG.ROOM.H * SG.WS; G.noRender = true; G.noContain = !!window.NOCONTAIN; let travel = 0; G.settings.dogs = 1; G.start('cat');
  let me = G.me; let rs = 12345; const rnd = () => (rs = (rs * 16807) % 2147483647) / 2147483647;
  function solid(x, y, z) { for (const p of P) if (x > p.x0 && x < p.x1 && z > p.z0 && z < p.z1 && y > p.y0 && y < p.y1) return p; return null; }
  function bad(e) { const h = e.h || 0.3; if (!(e.x > b.x0 - 0.2 && e.x < b.x1 + 0.2 && e.z > b.z0 - 0.2 && e.z < b.z1 + 0.2)) return 'outside';
    let ceil = false; for (const p of P) if (e.x > p.x0 && e.x < p.x1 && e.z > p.z0 && e.z < p.z1 && p.y0 >= e.y + (e.cling ? -0.05 : 0.05)) { ceil = true; break; }
    if (!ceil && e.y > H - 0.3) return 'above ceiling'; if (!e.cling && solid(e.x, e.y + Math.max(0.08, h * 0.5), e.z)) return 'inside solid'; const er = G.embedRatio(e); out.maxEmbed = Math.max(out.maxEmbed || 0, er); if (er > 0.36) out.deepRun = (out.deepRun || 0) + 1; else out.deepRun = 0; if (er > 0.36 && out.deepRun < 6) { out.blips = (out.blips || 0) + 1; return null; } /* a frame or two while a pose settles is not a body pushed in */
    if (er > 0.36) { if (!out.deep) out.deep = [e.x, e.y, e.z, e.cling ? e.cling.n.join() : '-', e.c.pose, !!e.c.climb, +er.toFixed(2)]; return 'more than a third in'; } return null; }
  const out = { maxEmbed: 0, trials: 0, steps: 0, bad: {}, placementRollbacks: [], contained0: G.contained || 0, maxY: 0 };
  for (let t = 0; t < n; t++) {
    let x, z, y, k = 0; do { x = b.x0 + rnd() * (b.x1 - b.x0); z = b.z0 + rnd() * (b.z1 - b.z0); y = R.groundAt(x, z, 8, 0); k++; } while ((solid(x, y + 0.3, z) || y > H - 0.5) && k < 200);
    if (G.state) G.state.left = 999; G.place('you', x, y, z, rnd() * 6.28); me.c.setPose(t % 2 ? ['pancake', 'bolster', 'tall', 'stretch', 'loaf'][t % 5] : 'stand'); G.cam.yaw = me.yaw + Math.PI; G.keys.w = true; out.trials++;
    for (let s = 0; s < 240; s++) { G.keys[' '] = (s % 50) < 3 || (s > 120 && rnd() < 0.1); { const px = me.x, pz = me.z; const before = G.contained || 0;
      G.step(1 / 60);
      if (checkFrame) checkFrame('stress');
      if (!s && (G.contained || 0) > before) out.placementRollbacks.push({trial:t, xyz:[x,y,z], blocked:!!R.blocked(x,z,y,me.rad,me.step,me.h)});
      else travel += Math.hypot(me.x - px, me.z - pz); } out.steps++; out.maxY = Math.max(out.maxY, me.y); const r = bad(me); if (r) out.bad[r] = (out.bad[r] || 0) + 1; if (s % 60 === 0) G.cam.yaw += (rnd() - 0.5) * 2; }
    G.keys.w = false; G.keys[' '] = false;
  }
  // climbing: stand in front of every tall wall face, jump onto it and keep climbing (W + space) for 7 s
  out.climbs = 0; out.clung = 0; out.reachedTop = 0; out.touchedCeiling = 0;
  const walls = P.filter(p => p.wall && p.y1 > 2.5 && p.y0 < 0.1);
  for (const w of walls) for (const side of [-1, 1]) {
    const alongX = (w.x1 - w.x0) > (w.z1 - w.z0), cx = (w.x0 + w.x1) / 2, cz = (w.z0 + w.z1) / 2;
    let x = alongX ? cx + (rnd() - 0.5) * (w.x1 - w.x0) * 0.6 : (side < 0 ? w.x0 : w.x1) + side * 0.4, z = alongX ? (side < 0 ? w.z0 : w.z1) + side * 0.4 : cz + (rnd() - 0.5) * (w.z1 - w.z0) * 0.6;
    if (!(x > b.x0 && x < b.x1 && z > b.z0 && z < b.z1)) continue; const y = R.groundAt(x, z, 1.5, 0); if (solid(x, y + 0.3, z) || y > 1) continue;
    const yaw = alongX ? (side < 0 ? 0 : Math.PI) : (side < 0 ? Math.PI / 2 : -Math.PI / 2);
    if (G.state) G.state.left = 999; G.place('you', x, y + 1.0, z, yaw); me.c.setPose('stand'); G.cam.yaw = yaw + Math.PI; out.climbs++; let touched=false, clung = !!G.tryAttach(me, 0, 0, [[alongX ? 2 : 0, -side]]);
    G.keys.w = true; for (let s = 0; s < 420; s++) { G.keys[' '] = s < 4 || (s > 30 && s < 34) || (me.cling && true); G.step(1 / 60); if(checkFrame) checkFrame('stress'); out.steps++; if (me.cling) clung = true; if (me.cling && me.cling.n[1]===-1 && Math.abs(me.y-H)<0.001) touched=true; out.maxY = Math.max(out.maxY, me.y); const r = bad(me); if (r) { out.bad[r] = (out.bad[r] || 0) + 1; if (!out.sample) out.sample = [me.x, me.y, me.z, b.x0, b.x1, b.z0, b.z1, !!me.cling, G.mode, me.out, G.contained || 0]; } }
    G.keys.w = false; G.keys[' '] = false; if (clung) out.clung++; if(touched) out.touchedCeiling++; if (me.y > 2.5) out.reachedTop++;
  }
  out.contained = (G.contained || 0) - out.contained0; out.otherRollbacks = out.contained - out.placementRollbacks.length; out.H = H; out.why = G.containWhy; out.travel = +travel.toFixed(1); out.at = G.containAt; return out; }
