// headless bot: fixed-step update, auto UI
window.SIM = {
  run(o) {
    const pol = o.policy || 'medium', dur = o.dur || 1200, dt = 1 / 60;
    if (!o.cont) startRun(); G.state = 'play';
    const log = { lv: [], deaths: [], hpMin: 100, boxes: [], kps: [], enAt: [], knives: [], firstKill: null, revives: 0, nukes: 0, pots: 0, picks: {}, maxEn: 0 };
    let react = 0, tgt = [0, 0], lastK = 0, wander = Math.random() * TAU;
    const steps = Math.round(dur / dt);
    for (let i = 0; i < steps; i++) {
      // policy
      if (G.state === 'play') {
        react -= dt;
        if (react <= 0) {
          react = pol === 'good' ? .1 : pol === 'medium' ? .35 : .5;
          // 原版打法：刀片半徑 375，要主動貼近怪群（約 250），但別讓怪碰到車身（90）
          let nx = 0, ny = 0, nd = 1e9, ne = null, fx = 0, fy = 0;
          for (const e of EN) { const dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy); const tot = e.kn.length + (e.kres || 0), keep = tot ? (tot > bladeTotal() * 1.1 ? 620 : 200) : e.elite ? 200 : 230; if (d < nd) { nd = d; ne = e; } if (d < keep) { const w = (keep - d) / keep; fx -= dx / (d || 1) * w * 2.5; fy -= dy / (d || 1) * w * 2.5; } }
          let best = null, bd = 1e12;
          for (const b of BOXES) { const d = (b.x - P.x) ** 2 + (b.y - P.y) ** 2; if (d < bd) { bd = d; best = b; } }
          if (!best) for (const p of PK) { if (p.k > 11) continue; const d = (p.x - P.x) ** 2 + (p.y - P.y) ** 2; if (d < bd && d < (p.k === 8 || p.spd ? 1600 * 1600 : 700 * 700)) { bd = d; best = p; } }
          let gx = 0, gy = 0;
          if (best) { const l = Math.sqrt(bd) || 1; gx = (best.x - P.x) / l; gy = (best.y - P.y) / l; }
          else if (ne && nd > 260) { gx = (ne.x - P.x) / nd; gy = (ne.y - P.y) / nd; }
          if (V2.altar && !V2.boss && pol !== 'random' && pol !== 'idle' && P.hp / P.maxHp > .6 && (o.altarAt === undefined || G.t >= o.altarAt)) { const ax = V2.altar.x - P.x, ay = V2.altar.y - P.y, al = Math.hypot(ax, ay) || 1; gx = ax / al * 2; gy = ay / al * 2; }
          if (V2.boss && o.flee && P.hp / P.maxHp < .3) { bossFlee(); log.flees = (log.flees || 0) + 1; }
          wander += (Math.random() - .5) * .8;
          if (pol === 'random') tgt = [Math.cos(wander), Math.sin(wander)];
          else if (pol === 'idle') tgt = [0, 0];
          else { tgt = [fx + gx, fy + gy]; if (Math.hypot(tgt[0], tgt[1]) < .2) tgt = [Math.cos(wander) * .5, Math.sin(wander) * .5]; if (pol === 'medium') { tgt[0] += (Math.random() - .5) * .9; tgt[1] += (Math.random() - .5) * .9; } }
        }
        INPUT.x = tgt[0]; INPUT.y = tgt[1];
      }
      if (G.state === 'play' && pol !== 'idle' && o.horn !== false && P.hornCd <= 0) { let c = 0; for (const e of EN) if ((e.x - P.x) ** 2 + (e.y - P.y) ** 2 < 420 * 420) c++; if (c >= 10) honk(); }
      const prev = G.state;
      update(dt);
      while (FXQ.length) FXQ.shift();
      if (G.state !== prev) {
        if (G.state === 'level') {
          let c = G.choices; let id = c[0];
          if (pol === 'good') { const w = c.filter(x => x > 200); id = w.length ? w[0] : c[0]; } else id = pick(c);
          selectSkill(id); levelUpEnd(); log.lv.push([G.t, P.lv, id]);
        }
        if (G.state === 'box') { const d = boxReward(G.boxLv); const got = d.idx.map(i => d.items[i]); for (const it of got) selectSkill(it.id, it.c); if (d.evo) { evolve(d.evo); log.evos = (log.evos || []).concat([[Math.round(G.t), d.evo]]); } log.boxes.push([Math.round(G.t), G.boxLv, got.map(x => x.id)]); G.state = 'play'; }
        if (G.state === 'revive') { log.revives++; log.deaths.push(G.t); reviveAccept(); }
        if (G.state === 'nuke') log.nukes++;
        if (G.state === 'path' || V2.pathPend) { pathPick(Math.floor(Math.random() * 3)); log.paths = (log.paths || 0) + 1; }
        if (G.state === 'retreat') { const go = o.home === 'always' || (o.home !== 'never' && P.hp / P.maxHp < .5) || (o.maxStage && V2.seg >= o.maxStage); log.retreats = (log.retreats || []).concat([[Math.round(G.t), go ? 'home' : 'stay', Math.round(coverage() * 100)]]); retreatChoose(go); if (G.state === 'result') break; }
        if (G.state === 'result') break;
      }
      if (P.kills && log.firstKill === null) log.firstKill = G.t;
      log.hpMin = Math.min(log.hpMin, P.hp / P.maxHp * 100);
      log.maxEn = Math.max(log.maxEn, EN.length);
      if (i % 3600 === 0) (log.tierAt = log.tierAt || []).push(bladeTier());
      if (i % 600 === 0) { log.kps.push(Math.round((P.kills - lastK) / 10)); lastK = P.kills; log.enAt.push(EN.length); log.knives.push(W.knife ? W.knife.arr.length : 0); }
    }
    { const R = v2Result(); log.cov = Math.round(R.cov * 100); log.star = R.star; log.mult = R.mult; log.maxStreak = V2.maxStreak; log.honks = V2.honks; log.hornHit = V2.hornHit; log.home = V2.home; log.calls = V2.calls.length; log.maxTier = V2.maxTier; log.stage = V2.seg; log.bossKills = V2.bossKills; log.ults = V2.ultN; log.blocks = V2.blocks; log.bladeKills = V2.bladeKills; log.picked = V2.picked; log.temper = V2.temper; log.picked = V2.picked; log.btier = bladeTier(); }
    log.t = G.t; log.state = G.state; log.won = !!G.won; log.kills = P.kills; log.level = P.lv; log.sk = [...P.sk.entries()]; log.coins = P.coins; log.pellets = P.pellets;
    log.dmgBy = P.dmgBy; log.deathT = G.state === 'result' && !G.won ? G.t : null;
    return log;
  }
};
