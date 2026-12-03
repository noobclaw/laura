# v2.31 用遊戲本身把七款車型拍成縮圖，寫進 icons.js（CARPIC），升級頁的車型清單用
import asyncio, base64, io, re, json
from playwright.async_api import async_playwright
from PIL import Image
async def main():
    out = {}
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        for car in ['mower','police','golf','bus','ice','fire','monster']:
            pg = await b.new_page(viewport={'width':390,'height':844}, device_scale_factor=3)
            await pg.goto('file:///home/claude/lm4/lm4.html'); await pg.wait_for_timeout(1800)
            await pg.evaluate("()=>{window.__PR=3; window.dispatchEvent(new Event('resize'));}")
            await pg.evaluate("(c)=>{window.__ALLHERO=1; STORE.heroId='hank'; STORE.cars=['police','golf','bus','ice','fire','monster']; STORE.car=c; saveStore();}", car)
            await pg.click('#btnStart', force=True); await pg.wait_for_timeout(600)
            hid = await pg.evaluate("()=>{V2.seg=4; EN.forEach(e=>{e.alive=false}); PK.length=0; if(W.knife){W.knife.arr.length=0; W.knife.count=0;} V2.bank=0; P.face=-0.5; document.querySelector('#fx2d').style.display='none'; document.querySelectorAll('#hud, .hud, #horn, #blink, #sk2, #sk3, #shopBtn, #callout, #stage, #items').forEach(e=>e.style.visibility='hidden'); return V2.hero.id}")
            await pg.wait_for_timeout(2600)
            await pg.evaluate("()=>{EN.forEach(e=>{e.alive=false}); PK.length=0; if(W.knife) W.knife.arr.length=0;}"); await pg.wait_for_timeout(250)
            png = await pg.screenshot(clip={'x':195-85,'y':418-105,'width':170,'height':170})
            im = Image.open(io.BytesIO(png)).convert('RGB').resize((256,256), Image.LANCZOS); hid = car; im.save(f'shots/car_{hid}.jpg', quality=84)
            bio = io.BytesIO(); im.save(bio, 'JPEG', quality=80); out[hid] = 'data:image/jpeg;base64,' + base64.b64encode(bio.getvalue()).decode(); await pg.close()
        await b.close()
    s = open('icons.js', encoding='utf-8').read(); blk = '/*CARPIC-BEGIN*/const CARPIC = ' + json.dumps(out) + ';/*CARPIC-END*/'
    s = re.sub(r"/\*CARPIC-BEGIN\*/.*?/\*CARPIC-END\*/", lambda m: blk, s, flags=re.S) if 'CARPIC-BEGIN' in s else s + '\n' + blk + '\n'
    open('icons.js', 'w', encoding='utf-8').write(s); print({k: len(v) // 1024 for k, v in out.items()})
    ims = [Image.open(f'shots/car_{k}.jpg') for k in out]; o = Image.new('RGB', (256 * len(ims), 256)); [o.paste(i, (n * 256, 0)) for n, i in enumerate(ims)]; o.save('shots/cars.png')
asyncio.run(main())
