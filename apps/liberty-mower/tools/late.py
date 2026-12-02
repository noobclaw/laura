import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        pg = await b.new_page(viewport={'width':1240,'height':740}); errs=[]
        pg.on('pageerror', lambda e: errs.append(str(e))); pg.on('console', lambda m: errs.append(m.text) if m.type=='error' else None)
        await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(1500)
        await pg.add_script_tag(path='sim.js')
        await pg.evaluate("()=>{STORE.hero=2; saveStore();}")
        await pg.click('#btnStart', force=True); await pg.wait_for_timeout(200)
        r = await pg.evaluate("""()=>{window.NORENDER=1; SIM.run({policy:'smart',dur:330,cont:true,horn:true}); const o=[G.t|0,G.state,stageNo(),bladeTotal(),P.lv,EN.length, PK.length, V2.pools.length, V2.fires.length, V2.shots.length];
          if(G.state!=='result'){G.state='play'; ['#levelup','#boxov','#reviveov'].forEach(x=>show(x,false));} V2.bank=330; P.hp=P.maxHp=99999;
          let t0=performance.now(); for(let i=0;i<120;i++) update(1/60); o.push('upd ms/step '+((performance.now()-t0)/120).toFixed(2)); window.NORENDER=0; return o;}""")
        print(r)
        await pg.wait_for_timeout(3000)
        for key in ['KeyD','KeyA','KeyW','KeyS']:
            p0 = await pg.evaluate("()=>[P.x|0,P.y|0,G.t.toFixed(2)]")
            await pg.keyboard.down(key); await pg.wait_for_timeout(2500); await pg.keyboard.up(key)
            p1 = await pg.evaluate("()=>[P.x|0,P.y|0,G.t.toFixed(2),G.state,V2.slowT>0,V2.pools.length,P.move|0,HB, document.activeElement.tagName]")
            print(key,p0,p1)
        fr = await pg.evaluate("()=>new Promise(r=>{let n=0,t=performance.now(); (function f(){n++; if(performance.now()-t>4000) r(n/4); else requestAnimationFrame(f)})()})")
        print('fps',fr,'ERR',errs[:5]); await pg.screenshot(path='shots/late.png'); await b.close()
asyncio.run(main())
