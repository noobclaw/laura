import asyncio, io
from playwright.async_api import async_playwright
from PIL import Image, ImageEnhance
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        pg = await b.new_page(viewport={'width':600,'height':900}, device_scale_factor=3)
        await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(1800)
        await pg.evaluate("()=>{STORE.hero=0; saveStore();}")
        await pg.click('#btnStart', force=True); await pg.wait_for_timeout(600)
        await pg.evaluate("()=>{V2.seg=4; EN.forEach(e=>{e.alive=false}); PK.length=0; V2.tempTier=4; V2.tempT=999; for(let i=0;i<6;i++) W.knife.add(); P.face=-0.5; document.querySelector('#fx2d').style.display='none'; document.querySelectorAll('#hud, .hud, #horn, #blink, #sk2, #sk3, #shopBtn, #callout, #stage').forEach(e=>e.style.visibility='hidden');}")
        await pg.wait_for_timeout(2600)
        await pg.evaluate("()=>{EN.forEach(e=>{e.alive=false}); PK.length=0;}"); await pg.wait_for_timeout(300)
        png = await pg.screenshot(clip={'x':300-170,'y':432-170,'width':340,'height':340})
        im = Image.open(io.BytesIO(png)).convert('RGB').resize((1024,1024), Image.LANCZOS)
        im = ImageEnhance.Color(im).enhance(1.15); im = ImageEnhance.Contrast(im).enhance(1.06)
        im.save('shots/icon1024.png'); im.resize((320,320)).save('shots/icon_preview.png'); await b.close()
asyncio.run(main())
