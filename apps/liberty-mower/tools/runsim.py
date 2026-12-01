"""Bot balance run (headless Chromium via Playwright). Usage: python3 tools/runsim.py '[{"policy":"medium","dur":300}]'  policies: good|medium|random|idle"""
import asyncio, json, sys, os, pathlib
from playwright.async_api import async_playwright
CFG = json.loads(sys.argv[1])
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path=os.environ.get('CHROME') or None, args=['--use-gl=swiftshader','--enable-unsafe-swiftshader'])
        pg = await b.new_page(viewport={'width':390,'height':844})
        errs=[]; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(pathlib.Path(__file__).resolve().parent.parent.joinpath('index.html').as_uri()); await pg.wait_for_timeout(1000)
        await pg.wait_for_timeout(1500); await pg.evaluate("window.NORENDER=1")
        await pg.add_script_tag(path=str(pathlib.Path(__file__).resolve().parent/'sim.js'))
        for c in CFG:
            r = await pg.evaluate("c => SIM.run(c)", c)
            lv=r['lv']; iv=[round(lv[i][0]-lv[i-1][0],1) for i in range(1,len(lv))]
            print(f"== {c} -> {'WIN' if r['won'] else r['state']} t={r['t']:.0f} kills={r['kills']} lv={r['level']} firstKill={r['firstKill'] and round(r['firstKill'],1)} hpMin={r['hpMin']:.0f} revives={r['revives']} deaths={[round(x) for x in r['deaths']]} nukes={r['nukes']} maxEn={r['maxEn']}")
            print('   lvTimes', [round(x[0]) for x in lv][:40])
            print('   boxes', r['boxes'][:12])
            print('   kps/10s', r['kps']); print('   en', r['enAt']); print('   knives', r['knives'])
            print('   sk', r['sk'], 'coins', r['coins'], 'pellets', r['pellets'])
            print('   dmg', {k: round(v) for k,v in r['dmgBy'].items()})
        if errs: print('ERR', errs[:5])
        await b.close()
asyncio.run(main())
