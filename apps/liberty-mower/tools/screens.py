"""Fast-forward with the bot, then screenshot. Usage: python3 tools/screens.py '[390,844]' '[20,95,200]' TAG"""
import asyncio, sys, json, pathlib, os
from playwright.async_api import async_playwright
VW = json.loads(sys.argv[1]); TIMES = json.loads(sys.argv[2]); TAG = sys.argv[3]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path=os.environ.get('CHROME') or None, args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        pg = await b.new_page(viewport={'width':VW[0],'height':VW[1]})
        errs=[]; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(pathlib.Path(__file__).resolve().parent.parent.joinpath('index.html').as_uri()); await pg.wait_for_timeout(2500)
        await pg.add_script_tag(path=str(pathlib.Path(__file__).resolve().parent/'sim.js'))
        await pg.click('#btnStart', force=True); await pg.wait_for_timeout(300)
        prev=0
        for i,t in enumerate(TIMES):
            await pg.evaluate("()=>{window.NORENDER=1}")
            await pg.evaluate("d => SIM.run({policy:'good',dur:d,cont:true})", t-prev); prev=t
            await pg.evaluate("()=>{window.NORENDER=0; G.state='play'; ['#levelup','#boxov','#reviveov'].forEach(s=>show(s,false));}")
            keys=['KeyD','KeyW','KeyA','KeyS']
            await pg.keyboard.down(keys[i%4]); await pg.wait_for_timeout(1800)
            await pg.screenshot(path=f'qa/shots/{TAG}_{i}_{t}.png'); await pg.keyboard.up(keys[i%4])
            print(t, await pg.evaluate("()=>({t:Math.round(G.t),st:G.state,en:EN.length,lv:P.lv,kn:W.knife.arr.length,sk:[...P.sk.entries()].join(' ')})"))
        print('ERR',errs[:3])
        await b.close()
asyncio.run(main())
