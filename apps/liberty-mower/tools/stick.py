import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        pg = await b.new_page(viewport={'width':900,'height':600}); errs=[]
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(1500)
        await pg.click('#btnStart', force=True); await pg.wait_for_timeout(1500)
        await pg.mouse.move(300,300); await pg.mouse.down(); await pg.mouse.move(380,300); await pg.wait_for_timeout(400)
        # 拖著搖桿時跳出升級畫面，在升級畫面上放開滑鼠
        await pg.evaluate("()=>{ G.state='levelup'; show('#levelup', true); }"); await pg.wait_for_timeout(300)
        await pg.mouse.up(); await pg.evaluate("()=>{ show('#levelup', false); G.state='play'; }"); await pg.wait_for_timeout(400)
        x0 = await pg.evaluate("()=>P.x"); await pg.wait_for_timeout(1500); x1 = await pg.evaluate("()=>P.x")
        await pg.keyboard.down('KeyA'); await pg.wait_for_timeout(1500); await pg.keyboard.up('KeyA'); x2 = await pg.evaluate("()=>P.x")
        print('drift after overlay', round(x1-x0), 'keyA moved', round(x2-x1), errs[:3]); await b.close()
asyncio.run(main())
