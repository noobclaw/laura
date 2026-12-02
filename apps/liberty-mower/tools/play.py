import asyncio, json, sys
from playwright.async_api import async_playwright
FF=int(sys.argv[4]) if len(sys.argv)>4 else 0; HERO=int(sys.argv[1]); SECS=int(sys.argv[2]); TAG=sys.argv[3]
CTRL = r"""
(() => { const held = new Set(); const set = (c, on) => { if (on && !held.has(c)) { held.add(c); dispatchEvent(new KeyboardEvent('keydown', { code: c })); } if (!on && held.has(c)) { held.delete(c); dispatchEvent(new KeyboardEvent('keyup', { code: c })); } };
  const tap = c => { dispatchEvent(new KeyboardEvent('keydown', { code: c })); dispatchEvent(new KeyboardEvent('keyup', { code: c })); };
  window.PLOG = []; window.FR = 0; (function f() { FR++; requestAnimationFrame(f); })(); let lastFR = 0, lastLog = 0, mode = '';
  setInterval(() => { const now = performance.now();
    if (now - lastLog > 5000) { const fps = (FR - lastFR) / ((now - lastLog) / 1000); lastFR = FR; lastLog = now; PLOG.push({ w: Math.round(now / 1000), gt: G.t | 0, st: G.state, fps: +fps.toFixed(1), stage: P ? stageNo() : 0, cov: P ? Math.round(coverage() * 100) : 0, hp: P ? Math.round(P.hp / P.maxHp * 100) : 0, blades: P ? bladeTotal() : 0, lv: P ? P.lv : 0, en: EN.length, mode, boss: V2.boss ? Math.round(V2.boss.hp / V2.boss.maxhp * 100) + '%/' + (V2.boss.kn.length + V2.boss.kres) : (V2.altar ? 'altar' : ''), mini: V2.miniKills, coins: P ? P.coins | 0 : 0, blinks: V2.blinks, sk: V2.skUse | 0, slow: V2.slowT > 0 }); }
    const vis = s => { const e = document.querySelector(s); return e && !e.classList.contains('hidden'); };
    if (vis('#levelup')) { const c = document.querySelector('#cards > *'); if (c) c.click(); return; }
    if (vis('#boxov')) { const b = document.querySelector('#rwOk'); if (b && !b.classList.contains('hidden')) b.click(); else { const g = document.querySelector('#bgrid'); g && g.click(); } return; }
    if (vis('#reviveov')) { const b = document.querySelector('#btnRevive'); if (b) b.click(); return; }
    if (G.state !== 'play' || !P) { for (const c of [...held]) set(c, false); return; }
    const mine = bladeTotal(); let tx = null, ty = null, flee = null;
    for (const e of EN) { if (!e.alive) continue; const tot = e.kn.length + (e.kres || 0), d = Math.hypot(e.x - P.x, e.y - P.y); if ((e.elite || e.capt || e.mini || e.boss) && tot > mine * 1.15 && d < 560) { if (!flee || d < flee.d) flee = { e, d }; } }
    if (flee && P.hp < P.maxHp * .9) { mode = 'flee'; tx = P.x - (flee.e.x - P.x); ty = P.y - (flee.e.y - P.y); if (V2.blinkCd <= 0 && flee.d < 320) setTimeout(() => tap('KeyE'), 150); }
    else if (V2.boss) { mode = 'boss'; const b = V2.boss, d = Math.hypot(b.x - P.x, b.y - P.y), a = Math.atan2(b.y - P.y, b.x - P.x) + (d < 380 ? 1.9 : .5); tx = P.x + Math.cos(a) * 300; ty = P.y + Math.sin(a) * 300; }
    else if (V2.altar) { mode = 'altar'; tx = V2.altar.x; ty = V2.altar.y; }
    else { let best = 1e9; for (const p of PK) if (p.k === 8) { const d = Math.hypot(p.x - P.x, p.y - P.y); if (d < best && d < 1400) { best = d; tx = p.x; ty = p.y; mode = 'bubble'; } }
      if (tx === null) { mode = 'mow'; const cs = COVS / COVN; let bd = 1e9; for (let k = 0; k < 400; k++) { const i = Math.floor(Math.random() * COVN), j = Math.floor(Math.random() * COVN); if (V2.cov[j * COVN + i]) continue; let x = i * cs, y = j * cs; if (x > COVS / 2) x -= COVS; if (y > COVS / 2) y -= COVS; const d = Math.hypot(x - P.x, y - P.y); if (d < bd && d > 150) { bd = d; tx = x; ty = y; } } if (window._mt && Math.hypot(_mt[0] - P.x, _mt[1] - P.y) > 200 && !V2.cov[_mt[2]]) { tx = _mt[0]; ty = _mt[1]; } else if (tx !== null) { let i = Math.floor(((tx % COVS) + COVS) % COVS / cs), j = Math.floor(((ty % COVS) + COVS) % COVS / cs); window._mt = [tx, ty, j * COVN + i]; } } }
    if (tx !== null) { const dx = tx - P.x, dy = ty - P.y; set('KeyD', dx > 60); set('KeyA', dx < -60); set('KeyW', dy > 60); set('KeyS', dy < -60); }
    let near = 0; for (const e of EN) if (e.alive && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 < 420 * 420) near++;
    if (near > 14 && P.hornCd <= 0) tap('Space'); if (near > 10 && V2.skCd[0] <= 0) tap('KeyQ'); if ((V2.boss || near > 25 || P.hp < P.maxHp * .4) && V2.skCd[1] <= 0) tap('KeyR');
    if (P.hp < P.maxHp * .3 && V2.blinkCd <= 0) tap('KeyE');
  }, 180); })();
"""
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--autoplay-policy=no-user-gesture-required'])
        pg = await b.new_page(viewport={'width':390,'height':844}); errs=[]
        pg.on('pageerror', lambda e: errs.append(str(e))); pg.on('console', lambda m: errs.append(m.text) if m.type=='error' else None)
        await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(2500)
        await pg.screenshot(path=f'shots/p2/{TAG}_000_title.png')
        await pg.evaluate("(h)=>{STORE.hero=h; saveStore();}", HERO)
        await pg.click('#btnStart', force=True); await pg.wait_for_timeout(500)
        await pg.add_script_tag(path='sim.js'); await pg.evaluate("(n)=>{ if(n>0){window.NORENDER=1; SIM.run({policy:'smart',dur:n,cont:true,horn:true}); window.NORENDER=0; if(G.state!=='result'){G.state='play'; ['#levelup','#boxov','#reviveov'].forEach(x=>show(x,false));}} }", FF)
        await pg.evaluate(CTRL)
        n=0
        for s in range(0, SECS, 6):
            await pg.wait_for_timeout(6000); n+=1
            await pg.screenshot(path=f'shots/p2/{TAG}_{n:03d}.png')
            st = await pg.evaluate("()=>G.state")
            if st=='result': break
        log = await pg.evaluate("()=>PLOG")
        res = await pg.evaluate("()=>document.querySelector('#result') && !document.querySelector('#result').classList.contains('hidden') ? document.querySelector('#result').innerText.slice(0,400) : ''")
        json.dump({'log':log,'errs':errs[:10],'res':res}, open(f'shots/p2/{TAG}.json','w'), ensure_ascii=False)
        for r in log: print(r)
        print('ERR', errs[:5]); print('RES', res.replace('\n',' | ')[:300])
        await b.close()
asyncio.run(main())
