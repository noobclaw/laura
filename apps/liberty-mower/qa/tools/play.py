# 實玩驗收：真的開頁面、真的渲染、用真的點擊和按鍵走完一個玩家會走的流程。
# 每一步做三件事：截圖、檢查「這個狀態該出現哪些畫面」、檢查按鈕有沒有被擋住／互相重疊／跑出畫面。
# 用法：python3 qa/play.py <寬> <高> <標籤> [app]
import asyncio, json, sys, os
from playwright.async_api import async_playwright

W, H, TAG = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
APP = len(sys.argv) > 4 and sys.argv[4] == 'app'
ROOT = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(ROOT, 'shots')
FAKE = open(os.path.join(ROOT, '..', 'func17.py')).read().split('FAKE = """')[1].split('"""')[0].replace("[P+'starter']:'$1.99'}", "[P+'starter']:'$1.99',[P+'books3']:'$0.99',[P+'books10']:'$2.99'}")

# 每個遊戲狀態允許出現的畫面（其餘出現就是疊圖）
ALLOW = {
    'title': {'title', 'setSheet', 'dailySheet', 'howSheet', 'heroov', 'shopov', 'partov', 'boxov'},
    'play': set(), 'dying': set(), 'clear': set(), 'nuke': set(), 'bossin': set(),
    'level': {'levelup'}, 'box': {'boxov'},
    'pause': {'pause', 'rshopov', 'guideov', 'setSheet'},
    'path': {'pathov', 'trainSheet', 'forgeSheet', 'shopov', 'heroov'},
    'revive': {'reviveov'}, 'result': {'result'}, 'retreat': {'retreatov'},
}

AUDIT_JS = r"""
() => {
  const W = innerWidth, H = innerHeight;
  const nm = e => e.id ? '#' + e.id : (e.className && typeof e.className === 'string' ? '.' + e.className.split(' ')[0] : e.tagName) + (e.textContent ? '「' + e.textContent.trim().slice(0, 8) + '」' : '');
  const shown = e => { for (let n = e; n && n !== document.documentElement; n = n.parentElement) { const s = getComputedStyle(n); if (s.display === 'none' || s.visibility === 'hidden' || +s.opacity < .05) return false; } const r = e.getBoundingClientRect(); return r.width > 2 && r.height > 2; };
  const ovs = [...document.querySelectorAll('.ov,.sheet')].filter(shown).map(e => e.id);
  const issues = [];
  const scrolls = e => { for (let n = e.parentElement; n; n = n.parentElement) { const s = getComputedStyle(n); if (/(auto|scroll)/.test(s.overflowY + s.overflowX) && (n.scrollHeight > n.clientHeight + 2 || n.scrollWidth > n.clientWidth + 2)) return true; } return false; };
  const btns = [...document.querySelectorAll('button')].filter(shown).filter(b => getComputedStyle(b).pointerEvents !== 'none');
  const live = [];
  for (const b of btns) {
    const r = b.getBoundingClientRect();
    if (r.right < 1 || r.bottom < 1 || r.left > W - 1 || r.top > H - 1 || r.left < -2 || r.top < -2 || r.right > W + 2 || r.bottom > H + 2) { if (!scrolls(b)) issues.push('出畫面 ' + nm(b) + ' ' + [r.left, r.top, r.right, r.bottom].map(Math.round)); continue; }
    const cx = (r.left + r.right) / 2, cy = (r.top + r.bottom) / 2, t = document.elementFromPoint(cx, cy);
    if (!t) continue;
    if (b === t || b.contains(t)) live.push([b, r]);
    else if (!t.contains(b)) { const lay = e => e.closest('.ov,.sheet,.shade'), lt = lay(t), lb = lay(b); if (lt && lt !== lb) continue; /* 被上層視窗蓋住是正常的 */ issues.push('被擋住 ' + nm(b) + ' ← ' + nm(t.closest('button,#toast,#callout') || t)); }
  }
  for (let i = 0; i < live.length; i++) for (let j = i + 1; j < live.length; j++) {
    const [a, ra] = live[i], [b, rb] = live[j]; if (a.contains(b) || b.contains(a)) continue;
    const w = Math.min(ra.right, rb.right) - Math.max(ra.left, rb.left), h = Math.min(ra.bottom, rb.bottom) - Math.max(ra.top, rb.top);
    const round = e => parseFloat(getComputedStyle(e).borderRadius) >= Math.min(e.offsetWidth, e.offsetHeight) / 2 - 1; if (round(a) && round(b)) { const d = Math.hypot((ra.left + ra.right - rb.left - rb.right) / 2, (ra.top + ra.bottom - rb.top - rb.bottom) / 2); if (d < (ra.width + rb.width) / 2 - 2) issues.push('圓鈕重疊 ' + nm(a) + ' × ' + nm(b) + ' 距離 ' + Math.round(d)); continue; } if (w > 3 && h > 3 && w * h > .12 * Math.min(ra.width * ra.height, rb.width * rb.height)) issues.push('按鈕重疊 ' + nm(a) + ' × ' + nm(b));
  }
  // 局內：非按鈕的常駐資訊和小地圖也不能互相蓋住
  if (G.state === 'play') {
    const land = W > H, S = land ? Math.max(84, Math.min(112, Math.round(H * .25))) : 96;
    const sr = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--sr')) || 0, st = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--st')) || 0;
    const boxes = [['小地圖', { left: W - S - 12 - sr - 4, right: W - 12 - sr + 4, top: (land ? 58 : 110) + st - 4, bottom: (land ? 58 : 110) + st + S + 4 }]];
    const shrink = (r, k) => ({ left: r.left + k, right: r.right - k, top: r.top + k, bottom: r.bottom - k }); for (const q of ['#pauseBtn', '#shopBtn', '#sos', '#hpTxt', '#goal', '#streak', '#timer', '#stage', '#bossbar', '.xpw', '#slots .btier', '#items', '#team', '.cnt']) for (const e of document.querySelectorAll(q)) if (shown(e)) boxes.push([q, shrink(e.getBoundingClientRect(), q === '#timer' || q === '#stage' || q === '#streak' ? 7 : 0)]); for (const q of ['#horn', '#sk2', '#sk3', '#sk4', '#blink']) { const e = document.querySelector(q); if (e && shown(e)) boxes.push([q, shrink(e.getBoundingClientRect(), e.offsetWidth * .15)]); }
    for (let i = 0; i < boxes.length; i++) for (let j = i + 1; j < boxes.length; j++) { const [a, ra] = boxes[i], [b, rb] = boxes[j]; const w = Math.min(ra.right, rb.right) - Math.max(ra.left, rb.left), h = Math.min(ra.bottom, rb.bottom) - Math.max(ra.top, rb.top); if (w > 4 && h > 4) issues.push('局內重疊 ' + a + ' × ' + b + ' ' + Math.round(w) + 'x' + Math.round(h)); }
    for (const [a, r] of boxes) if (r.left < -2 || r.top < -2 || r.right > W + 2 || r.bottom > H + 2) issues.push('局內出畫面 ' + a);
  }
  // 文字溢出：按鈕裡的字比按鈕寬
  for (const [b] of live) if (b.scrollWidth > b.clientWidth + 6 && getComputedStyle(b).overflow !== 'visible') issues.push('字溢出 ' + nm(b));
  return { state: G.state, ovs, issues, t: Math.round(G.t || 0), seg: V2.seg || 0 };
}
"""

BOT_JS = r"""
() => { window.__bot = {
  dir() { if (this.idle) return [0, 0]; let fx = 0, fy = 0, nd = 1e9, ne = null; const mine = bladeTotal();
    for (const e of EN) { if (!e.alive) continue; const dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy) || 1, tot = e.kn.length + (e.kres || 0), keep = tot ? (tot > mine * 1.1 ? 620 : 200) : 230; if (d < nd) { nd = d; ne = e; } if (d < keep) { const w = (keep - d) / keep; fx -= dx / d * w * 2.5; fy -= dy / d * w * 2.5; } }
    let best = null, bd = 1e12; for (const b of BOXES) { const d = (b.x - P.x) ** 2 + (b.y - P.y) ** 2; if (d < bd) { bd = d; best = b; } }
    if (!best) for (const p of PK) { if (p.k > 11) continue; const d = (p.x - P.x) ** 2 + (p.y - P.y) ** 2; if (d < bd && d < 1500 * 1500) { bd = d; best = p; } }
    let gx = 0, gy = 0; if (best) { const l = Math.sqrt(bd) || 1; gx = (best.x - P.x) / l; gy = (best.y - P.y) / l; } else if (ne && nd > 260) { gx = (ne.x - P.x) / nd; gy = (ne.y - P.y) / nd; }
    if (V2.altar && !V2.boss && P.hp / P.maxHp > .6) { const ax = V2.altar.x - P.x, ay = V2.altar.y - P.y, al = Math.hypot(ax, ay) || 1; gx = ax / al * 2; gy = ay / al * 2; }
    return [fx + gx, fy + gy]; },
  // 快轉：規則照跑、只是不等畫面。方向用上面的走法，技能照冷卻放
  ff(steps, noSkill) { let i = 0; for (; i < steps && G.state === 'play'; i++) { if (i % 6 === 0) { const d = this.dir(); INPUT.x = d[0]; INPUT.y = d[1]; window.__INPUT = d; if (!noSkill && !this.idle) { let c = 0; for (const e of EN) if (e.alive && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 < 420 * 420) c++; if (c >= 8 || V2.boss) { honk(); heroSkill(0); heroSkill(2); if (V2.boss || c >= 20) heroSkill(1); } } } window.__INPUT = [INPUT.x, INPUT.y]; window.__frameStep(.05); while (FXQ.length > 40) FXQ.shift(); } for (let k = 0; k < 80 && G.state === 'dying'; k++) window.__frameStep(.05); window.__INPUT = null; return [G.state, i, Math.round(G.t), V2.seg || 0, Math.ceil(P.hp)]; } }; }
"""

ISSUES, SEEN, LOG = [], set(), []

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        pg = await b.new_page(viewport={'width': W, 'height': H}, device_scale_factor=1, has_touch=True, is_mobile=True)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)[:200]))
        pg.on('console', lambda m: errs.append('console: ' + m.text[:160]) if m.type == 'error' else None)
        if APP: await pg.add_init_script(FAKE)
        await pg.goto('file://' + os.path.join(ROOT, '..', 'lm4.html')); await pg.wait_for_timeout(3500)
        await pg.evaluate("()=>{window.__PR=1;}"); await pg.evaluate(BOT_JS)
        n = [0]

        async def audit(step, expect=None, shot=True):
            a = await pg.evaluate(AUDIT_JS); n[0] += 1
            name = f'{TAG}_{n[0]:02d}_{step}'
            if shot: await pg.screenshot(path=os.path.join(SHOTS, name + '.png'))
            bad = [o for o in a['ovs'] if o not in ALLOW.get(a['state'], set())]
            if bad: a['issues'].append(f"疊圖：狀態 {a['state']} 不該出現 {bad}")
            if expect and expect not in a['ovs'] and expect != a['state']: a['issues'].append(f"該出現 {expect} 卻沒有（狀態 {a['state']}，畫面 {a['ovs']}）")
            for i in a['issues']:
                k = step + '|' + i
                if k not in SEEN: SEEN.add(k); ISSUES.append((step, i))
            LOG.append((n[0], step, a['state'], a['ovs'], len(a['issues'])))
            return a

        async def tap(sel, wait=350):
            el = await pg.query_selector(sel)
            if not el: ISSUES.append(('tap', '找不到 ' + sel)); return False
            bx = await el.bounding_box()
            if not bx: ISSUES.append(('tap', '看不到 ' + sel)); return False
            x, y = bx['x'] + bx['width'] / 2, bx['y'] + bx['height'] / 2
            top = await pg.evaluate("([x,y,s])=>{const t=document.elementFromPoint(x,y), b=document.querySelector(s); return !!t && (b===t||b.contains(t));}", [x, y, sel])
            if not top: ISSUES.append(('tap', '點不到（被別的東西蓋住）' + sel)); return False
            await pg.touchscreen.tap(x, y); await pg.wait_for_timeout(wait); return True

        # ---------- 1. 第一次打開 ----------
        await audit('首頁', 'title')
        for i in range(5):
            await tap('#carR', 250)
            if i in (1, 2): await audit(f'首頁_英雄{i+1}')
        for sel, ov, close in [('#btnUp', 'heroov', '#heroClose'), ('#btnDaily', 'dailySheet', '#dailyClose'), ('#btnShop', 'shopov', '#shClose'), ('#btnSet', 'setSheet', '#setClose'), ('#btnSet', 'setSheet', None)]:
            if await tap(sel, 500):
                await audit('首頁_' + sel[4:], ov)
                if sel == '#btnDaily': await tap('#dailyGet', 400); await audit('首頁_簽到領取')
                if close: await tap(close, 300)
                else: await tap('#optHow', 400); await audit('首頁_設定_玩法', 'howSheet'); await tap('#howClose', 300)
        a = await audit('首頁_全關掉', 'title')

        # ---------- 2. 開局 ----------
        await tap('#btnStart', 3000)
        a = await audit('開局', 'play')
        # 真的按鍵走 12 秒、真的點每一顆技能
        for k in range(8):
            d = await pg.evaluate("()=>window.__bot.dir()")
            keys = (['KeyD'] if d[0] > .2 else ['KeyA'] if d[0] < -.2 else []) + (['KeyW'] if d[1] > .2 else ['KeyS'] if d[1] < -.2 else [])
            for kk in keys: await pg.keyboard.down(kk)
            await pg.wait_for_timeout(1300)
            for kk in keys: await pg.keyboard.up(kk)
            st = await pg.evaluate("()=>G.state")
            if st == 'level': await audit('升級三選一', 'levelup'); await tap('#cards .card', 500)
            if k == 2:
                await pg.evaluate("()=>window.__bot.ff(500, true)")
                if await pg.evaluate("()=>G.state") == 'level': await tap('#cards .card', 500)
                for s in ['#horn', '#sk2', '#sk4', '#sk3', '#blink']:
                    if await pg.evaluate("()=>G.state") == 'level': await tap('#cards .card', 500)
                    await tap(s, 250)
                await pg.wait_for_timeout(900); await audit('放完技能')
            if k == 4: await tap('#items .itm', 300); await audit('用道具')
        a = await audit('打了一陣', None)

        # ---------- 3. 暫停、局內商店、指南、設定 ----------
        st = await pg.evaluate("()=>G.state")
        if st == 'level': await tap('#cards .card', 500)
        await ensure_play(); await tap('#pauseBtn', 400); await audit('暫停', 'pause')
        await tap('#btnPShop', 400); await audit('暫停_商店', 'rshopov'); await tap('#rshopClose', 300)
        await tap('#btnPGuide', 400); await audit('暫停_指南', 'guideov'); await tap('#guideClose', 300)
        await tap('#btnPSet', 400); await audit('暫停_設定', 'setSheet'); await tap('#setClose', 300)
        await audit('暫停_回到選單', 'pause'); await tap('#btnResume', 400); await audit('繼續後', 'play')
        await tap('#shopBtn', 400); await audit('局內商店鈕', 'rshopov'); await tap('#rshopClose', 400); await audit('商店關掉後', 'play')

        # ---------- 4. 快轉打到過關，中途每種畫面都驗一次 ----------
        async def ensure_play():
            # 煙火彈過場、升級選卡這些狀態下不能暫停：先把它們走完（慢機器上過場會拖很久，這是測試環境的問題）
            for _ in range(10):
                st = await pg.evaluate("()=>{ for(let k=0;k<400 && /nuke|lvwait|bossin|dying/.test(G.state);k++) window.__frameStep(.05); return G.state; }")
                if st == 'play': return True
                await pg.wait_for_timeout(400)
                if st == 'level': await tap('#cards .card', 400)
                elif st == 'box':
                    await pg.evaluate("()=>{const b=document.querySelector('#boxOpen'); b&&b.click();}")
                    for _ in range(140):
                        if await pg.evaluate("()=>{const b=document.querySelector('#rwOk'); return !b.classList.contains('hidden') && b.getBoundingClientRect().width>60}"): break
                        await pg.touchscreen.tap(W / 2, H * .3); await pg.wait_for_timeout(250)
                    await tap('#rwOk', 400)
            return False
        async def play_until(pred, max_rounds=260, label=''):
            seen = set()
            for r in range(max_rounds):
                res = await pg.evaluate("()=>window.__bot.ff(240)")
                st = res[0]
                if st in ('revive', 'result'):
                    await pg.wait_for_timeout(1300); await audit(label + ('倒下' if st == 'revive' else '結算'), 'reviveov' if st == 'revive' else 'result'); return res
                if await pg.evaluate(pred): return res
                if st == 'play': continue
                await pg.wait_for_timeout(350)
                first = st not in seen; seen.add(st)
                if st == 'level':
                    if first: await audit(label + '升級')
                    if not await tap('#cards .card', 350): await pg.evaluate("()=>{const c=document.querySelector('#cards .card'); c&&c.click();}")
                elif st == 'box':
                    await pg.wait_for_timeout(600)
                    if first: await audit(label + '開箱', 'boxov')
                    if await pg.evaluate("()=>{const b=document.querySelector('#boxOpen'); const r=b.getBoundingClientRect(); return !b.classList.contains('hidden') && r.width>40 && getComputedStyle(b).visibility!=='hidden' && +getComputedStyle(b).opacity>.5}"): await tap('#boxOpen', 300)
                    for _ in range(140):
                        if await pg.evaluate("()=>{const b=document.querySelector('#rwOk'); return !b.classList.contains('hidden') && b.getBoundingClientRect().width>60}"): break
                        await pg.touchscreen.tap(W / 2, H * .3); await pg.wait_for_timeout(250)
                    if first: await audit(label + '開箱獎勵')
                    await tap('#rwOk', 400)
                elif st == 'revive':
                    await pg.wait_for_timeout(700); await audit(label + '倒下', 'reviveov'); return res
                elif st == 'result':
                    await pg.wait_for_timeout(1200); await audit(label + '結算', 'result'); return res
                elif st == 'retreat':
                    await audit(label + '撤退選擇', 'retreatov'); await tap('#btnStay', 400)
                elif st == 'path':
                    return res
                else:
                    await pg.wait_for_timeout(500)
            return res

        res = await play_until("()=>G.state==='path'", label='第1關_')
        LOG.append(('第1關結束', res))
        if res[0] == 'path':
            await pg.wait_for_timeout(300); await audit('過關1_結算跑數字', 'pathov'); await pg.wait_for_timeout(1400); await audit('過關1_結算完')
            await tap('#pathGo1', 800); await audit('過關2_選路線'); await tap('#pathBtns .shi', 500); await audit('過關3_整備')
            await tap('#hubTrain', 400); await audit('整備_技能訓練', 'trainSheet'); await tap('#trainList button.tb', 400); await audit('整備_技能升一次'); await tap('#trainClose', 300)
            await tap('#hubForge', 400); await audit('整備_刀片鍛造', 'forgeSheet'); await tap('#forgeList button.tb', 500); await audit('整備_鍛造一次'); await tap('#forgeClose', 300)
            await tap('#pathShop', 500); await audit('整備_商店', 'shopov'); await tap('#shClose', 300)
            await audit('整備_回來'); await tap('#pathStart', 900); await audit('出發後')
            # ---------- 5. 存檔離開 → 首頁 → 繼續 ----------
            await pg.evaluate("()=>window.__bot.ff(60, true)")
            await ensure_play(); await tap('#pauseBtn', 400); await audit('第2關暫停', 'pause'); await tap('#btnSaveQuit', 1500); await audit('存檔回首頁', 'title')
            await tap('#btnStart', 3000); await audit('繼續上一局後', 'play')
            # ---------- 6. 站著不動直到倒下（看復活、結算、回首頁） ----------
            await pg.evaluate("()=>{window.__bot.idle=true;}")
            res = await play_until("()=>G.state==='revive'||G.state==='result'", max_rounds=400, label='後面_')
            LOG.append(('打到倒下', res))
            if res[0] == 'path':   # 又過了一關：再走一次流程但直接出發
                await pg.wait_for_timeout(1700); await tap('#pathGo1', 600); await tap('#pathBtns .shi', 400); await audit('第二次整備'); await tap('#pathStart', 800)
                res = await play_until("()=>G.state==='revive'||G.state==='result'", max_rounds=500, label='更後面_')
            if res[0] == 'revive':
                await tap('#btnRevive', 1200); await audit('復活後')
                res = await play_until("()=>G.state==='revive'||G.state==='result'", max_rounds=400, label='復活後_')
                if res[0] == 'revive': await tap('#btnGiveup', 1800); await audit('放棄後結算', 'result')
        st = await pg.evaluate("()=>G.state")
        if st == 'result':
            await tap('#btnMenu', 1200); await audit('回首頁', 'title')
            await tap('#btnStart', 3000); await audit('再開一局', 'play')
        out = {'size': [W, H], 'app': APP, 'steps': n[0], 'issues': ISSUES, 'errors': errs[:12], 'log': LOG[-6:]}
        json.dump({'size': [W, H], 'issues': ISSUES, 'errors': errs, 'log': LOG}, open(os.path.join(ROOT, f'play_{TAG}.json'), 'w'), ensure_ascii=False, indent=1)
        print(json.dumps(out, ensure_ascii=False, indent=1))
        await b.close()

asyncio.run(main())
