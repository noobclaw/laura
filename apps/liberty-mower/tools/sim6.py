import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        for h in range(5):
            pg = await b.new_page(viewport={'width':390,'height':844}); errs=[]
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(1500)
            await pg.add_script_tag(path='sim.js')
            await pg.evaluate("(h)=>{STORE.hero=h; saveStore();}", h)
            await pg.click('#btnStart', force=True); await pg.wait_for_timeout(200)
            r = await pg.evaluate("()=>{window.NORENDER=1; SIM.run({policy:'smart',dur:540,cont:true,horn:true}); return [V2.hero.id, G.t|0, G.state, V2.seg, (coverage()*100)|0, P.hp|0, P.lv, bladeTotal(), bladeTier(), V2.miniKills, 'bossT '+V2.bossTimes.join(',')+' at '+JSON.stringify(V2.bossAt), V2.boss ? 'boss '+Math.round(V2.boss.hp/V2.boss.maxhp*100)+'%' : !!V2.altar]}")
            print(r, errs[:3]); await pg.close()
        await b.close()
asyncio.run(main())
