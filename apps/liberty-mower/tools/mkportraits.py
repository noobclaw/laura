# 用遊戲本身把五個英雄拍成頭像，寫進 icons.js（PORTRAIT），選單裡用
import asyncio, base64, io, re, json
from playwright.async_api import async_playwright
from PIL import Image
async def main():
    out = {}
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        for h in range(5):
            pg = await b.new_page(viewport={'width':390,'height':844}, device_scale_factor=3)
            await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(1800)
            await pg.evaluate("()=>{window.__PR=3; window.dispatchEvent(new Event('resize'));}")
            await pg.evaluate("(h)=>{window.__ALLHERO=1; STORE.heroId=HERO[h].id; saveStore();}", h)
            await pg.click('#btnStart', force=True); await pg.wait_for_timeout(600)
            hid = await pg.evaluate("()=>{V2.seg=4; EN.forEach(e=>{e.alive=false}); PK.length=0; if(W.knife){W.knife.arr.length=0; W.knife.count=0;} V2.bank=0; P.face=-0.5; document.querySelector('#fx2d').style.display='none'; document.querySelectorAll('#hud, .hud, #horn, #blink, #sk2, #sk3, #shopBtn, #callout, #stage, #items').forEach(e=>e.style.visibility='hidden'); return V2.hero.id}")
            await pg.wait_for_timeout(2600)
            await pg.evaluate("()=>{EN.forEach(e=>{e.alive=false}); PK.length=0; if(W.knife) W.knife.arr.length=0;}"); await pg.wait_for_timeout(250)
            png = await pg.screenshot(clip={'x':195-85,'y':418-105,'width':170,'height':170})
            im = Image.open(io.BytesIO(png)).convert('RGB').resize((448,448), Image.LANCZOS); im.save(f'shots/por_{hid}.jpg', quality=86)
            bio = io.BytesIO(); im.save(bio, 'JPEG', quality=86); out[hid] = 'data:image/jpeg;base64,' + base64.b64encode(bio.getvalue()).decode(); await pg.close()
        await b.close()
    s = open('icons.js', encoding='utf-8').read(); blk = '/*PORTRAIT-BEGIN*/const PORTRAIT = ' + json.dumps(out) + ';/*PORTRAIT-END*/'
    s = re.sub(r"/\*PORTRAIT-BEGIN\*/.*?/\*PORTRAIT-END\*/", lambda m: blk, s, flags=re.S) if 'PORTRAIT-BEGIN' in s else s + '\n' + blk + '\n'
    open('icons.js', 'w', encoding='utf-8').write(s); print({k: len(v) // 1024 for k, v in out.items()})
    ims = [Image.open(f'shots/por_{k}.jpg') for k in out]; o = Image.new('RGB', (448 * 5, 448)); [o.paste(i, (n * 448, 0)) for n, i in enumerate(ims)]; o.save('shots/portraits.png')
asyncio.run(main())
