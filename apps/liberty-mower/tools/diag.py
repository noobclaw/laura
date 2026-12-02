import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        for h in [0,1,0,1]:
            pg = await b.new_page(viewport={'width':390,'height':844})
            await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(1500)
            await pg.add_script_tag(path='sim.js')
            await pg.evaluate("(h)=>{STORE.hero=h; saveStore();}", h)
            await pg.click('#btnStart', force=True); await pg.wait_for_timeout(200)
            r = await pg.evaluate("""()=>{window.NORENDER=1; window.HS={}; window.BL=[]; const h0=hurtPlayer; hurtPlayer=function(d,t){ const hp=P.hp; h0(d,t); const lost=hp-P.hp; if(lost>0){ const st=(new Error().stack.split('\\n')[2]||'').trim().slice(3,40); HS[st]=(HS[st]||0)+lost; } };
              const u0=update; let lt=0; update=function(dt){ u0(dt); if(G.t-lt>10){lt=G.t; BL.push((G.t|0)+':'+bladeTotal()+'/'+(P.hp|0));} };
              SIM.run({policy:'smart',dur:200,cont:true,horn:true}); return [V2.hero.id, G.t|0, G.state, JSON.stringify(HS), BL.join(' ')]}""")
            print(r); await pg.close()
        await b.close()
asyncio.run(main())
