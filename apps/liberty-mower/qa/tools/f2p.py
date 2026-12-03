# 不花錢玩家的真實成長：機器人每天玩 RUNS 局真遊戲（無渲染），局後照遊戲本身的規則領金幣、開零件箱，
# 再把金幣花在「每枚金幣換到最多戰力」的升級上。每一關記下：用時、你的刀數 vs 精英/小首領/首領的刀數、最低血量、用掉的復活卡。
# 用法：python3 qa/f2p.py <天數> <每天局數> <標籤> [付費腳本]
#   付費腳本：starter@1（第 1 天買新手包）、books10@1、hero_baby@2 … 用逗號分開
import asyncio, json, sys, time
from playwright.async_api import async_playwright
DAYS, RUNS, TAG = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
PAY = [p.split('@') for p in sys.argv[4].split(',')] if len(sys.argv) > 4 and sys.argv[4] else []

PROBE = r"""
() => {
  window.NORENDER = 1;
  if (!window.__probe) {
    window.__probe = true;
    const pp = pathPick; pathPick = function (i) { pp(i); for (let k = 0; k < 2; k++) { if (refillOk() && STORE.coins >= refillCost() + 2000) refill(); if (forgeOk() && STORE.coins >= forgeCost() + 2000) forge(); } }; // 過關整備：真人會補刀、鍛造
    const ra = reviveAccept; reviveAccept = function () { const ok = ra(); if (!ok && G.state === 'revive') { G.state = 'result'; } return ok; };
      const h0 = hitEnemy; hitEnemy = function (e, d, src, ...rest) { const T = window.__T; if (T && e && (e.boss || (e.elite && !e.mini))) { const k = (e.boss ? 'B:' : 'E:') + (src === 'sk' ? 'skill' : typeof src === 'number' ? (src === 201 ? 'blade' : 'weapon') : String(src || '?')); T.dm = T.dm || {}; T.dm[k] = (T.dm[k] || 0) + Math.min(d, e.hp + (e.shd !== undefined ? 0 : 0)); } return h0.call(this, e, d, src, ...rest); };
  const u0 = update;
    update = function (dt) {
      u0(dt); const T = window.__T; if (!T || G.state === 'title') return;
      const s = V2.seg || 0; let r = T.st[s]; if (!r) r = T.st[s] = { s, t0: G.t, myBl: [], elite: 0, eliteBl: 0, eliteMax: 0, miniBl: 0, myAtMini: 0, bossBl: 0, myAtBoss: 0, bossT: 0, hpMin: 1, rev: 0, pow: myPower(), need: stagePower(s) };
      r.t1 = G.t; r.hpMin = Math.min(r.hpMin, P.hp / P.maxHp);
      if ((T.k++ % 120) === 0) r.myBl.push(bladeTotal());
      let ne = 0; for (const e of EN) { if (!e.alive) continue; const b = e.kn.length + (e.kres || 0);
        if (e.elite && !e.boss && !e.mini) { ne++; if (!e.__seen) { e.__seen = 1; e.__t0 = G.t; (T.el || (T.el = [])).push(e); r.elite++; r.eliteBl += e._kn || b; r.eliteMax = Math.max(r.eliteMax, e._kn || b); r.eliteMy = (r.eliteMy || 0) + bladeTotal(); } }
        if (e.mini && !e.__seen) { e.__seen = 1; r.miniBl = b; r.myAtMini = bladeTotal(); }
        if (e.boss && !e.__seen) { e.__seen = 1; r.bossBl = b; r.myAtBoss = bladeTotal(); r.bossT0 = G.t; }
        if (e.boss) r.bossT = G.t - r.bossT0; }
      r.eliteAtOnce = Math.max(r.eliteAtOnce || 0, ne);
      if (T.el) for (let i = T.el.length - 1; i >= 0; i--) { const e = T.el[i]; if (!e.alive) { (r.eTTK || (r.eTTK = [])).push(Math.round(G.t - e.__t0)); T.el.splice(i, 1); } }
      if (G.state === 'revive') r.rev = 1;
    };
  }
}
"""

RUN = r"""
(dur) => {
  window.__T = { st: {}, k: 0 };
  startRun(); STORE.run = null;
  const L = SIM.run({ policy: 'smart', dur, cont: true, horn: true }) || {}; const END = [G.state, G.won, !!V2.home, V2.downN || 0, V2.revN || 0, (L.deaths || []).map(Math.round), L.retreats || null, Math.round(P.hp), P.maxHp];
  if (G.state !== 'result') { V2.home = true; }
  // 照 showResult 的規則入帳
  const l = G.t, s = runBoxes();
  const R = v2Result(), sm = Math.floor(s * R.mult), cm = Math.floor(P.coins * R.mult) + R.covCoin + (V2.banked || 0);
  STORE.coins = (STORE.coins || 0) + cm; meta().opens += sm;
  let o = openPart(); while (o) { if (o.val > o.cur) equipPart(o); else scrapPart(o); o = openPart(); }
  const st = Object.values(window.__T.st).map(r => { const a = r.myBl; r.myAvg = a.length ? Math.round(a.reduce((x, y) => x + y, 0) / a.length) : 0; r.eliteMy = r.elite ? Math.round(r.eliteMy / r.elite) : 0; r.eTTK = r.eTTK && r.eTTK.length ? Math.round(r.eTTK.reduce((x, y) => x + y, 0) / r.eTTK.length) : 0; r.eliteBl = r.elite ? Math.round(r.eliteBl / r.elite) : 0; delete r.myBl; r.dur = Math.round(r.t1 - r.t0); r.hpMin = Math.round(r.hpMin * 100); r.bossT = Math.round(r.bossT || 0); delete r.t0; delete r.t1; delete r.bossT0; return r; });
  const out = { dm: window.__T.dm || {}, end: END, t: Math.round(G.t), cleared: V2.seg || 0, coins: cm, boxes: sm, cards: cardN(), st };
  G.state = 'title';
  return out;
}
"""

SPEND = r"""
() => {
  // 每枚金幣換最多戰力；英雄（目前用的）、割草機 7 項、目前英雄的 4 個技能
  const H = hero(), keys = ['h_' + H.id, 'forge', ...MOW_KEYS, ...[0, 1, 2, 3].map(i => skKey(i, H))]; const bought = [];
  for (let guard = 0; guard < 200; guard++) {
    const p0 = myPower(); let best = null, bv = 0;
    for (const k of keys) { if (!upOk(k)) continue; const c = mowCost(k);
      STORE.mow = STORE.mow || {}; STORE.mow[k] = mowRaw(k) + 1; const d = myPower() - p0; STORE.mow[k]--; const v = (d + 1) / c; if (v > bv) { bv = v; best = k; } }
    if (!best) break; if (/^k\d_/.test(best)) skBuy(best); else mowBuy(best); bought.push(best);
  }
  return { pow: myPower(), coins: STORE.coins, lv: meta().lv, bought: bought.length, mow: JSON.stringify(STORE.mow || {}) };
}
"""

PAYJS = {
  'starter': "()=>{ give({cards:5, items:{leg:3,mag:3,shd:3,bomb:3}, coins:30000}); }",
  'books10': "()=>{ STORE.books=(STORE.books||0)+10; saveStore(); }",
  'books3': "()=>{ STORE.books=(STORE.books||0)+3; saveStore(); }",
  'xbooks20': "()=>{ STORE.xbooks=(STORE.xbooks||0)+20; saveStore(); }",
  'revive20': "()=>{ STORE.cards=(STORE.cards||0)+20; saveStore(); }",
  'hero_baby': "()=>{ STORE.own=[...(STORE.own||[]),'baby']; STORE.heroId='baby'; saveStore(); }",
  'hero_santa': "()=>{ STORE.own=[...(STORE.own||[]),'santa']; STORE.heroId='santa'; saveStore(); }",
}

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        pg = await b.new_page(viewport={'width': 844, 'height': 390})
        await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(2500)
        await pg.add_script_tag(path='/home/claude/lm4/sim.js')
        await pg.evaluate("()=>{ for (const k of Object.keys(STORE)) delete STORE[k]; STORE.cards=3; saveStore(); window.NORENDER=1; document.querySelector('#btnStart').click(); }")
        await pg.wait_for_timeout(1500); await pg.evaluate(PROBE)
        days = []; t0 = time.time()
        for d in range(1, DAYS + 1):
            for kind, day in PAY:
                if int(day) == d: await pg.evaluate(PAYJS[kind])
            await pg.evaluate("(d)=>{ const r=DAILY[(d-1)%7]; give(r); }", d)
            runs = []
            for r in range(RUNS):
                res = await pg.evaluate(RUN, 1200)
                runs.append(res)
                print(res['end'], f"d{d} r{r+1} cleared {res['cleared']} t {res['t']} +{res['coins']} cards {res['cards']} ({time.time()-t0:.0f}s)", flush=True)
            sp = await pg.evaluate(SPEND) if TAG.find('noup') < 0 else await pg.evaluate("()=>({pow: myPower(), coins: STORE.coins, lv: meta().lv, bought: 0, mow: JSON.stringify(STORE.mow || {})})")
            days.append({'day': d, 'runs': runs, 'after': sp})
            print(f"  day {d} spend -> {sp}", flush=True)
            json.dump(days, open(f'/home/claude/lm4/qa/f2p_{TAG}.json', 'w'), ensure_ascii=False)
        await b.close()

asyncio.run(main())
