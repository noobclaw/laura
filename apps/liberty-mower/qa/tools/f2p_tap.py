"""30-day economy simulation of the TapTap edition (no purchases): a bot plays real runs of the real package.

Usage: python3 qa/tools/f2p_tap.py <package dir> <ads|noads> [days=30] [runs per day=4] [--chrome PATH]
Writes qa/econ/tap30_<mode>.json and prints a table (and a markdown copy to qa/econ/tap30_<mode>.md).

Every day: daily check-in (TapTap week), RUNS runs with tools/sim.js (fixed-step bot, no rendering), the run's coins
credited by the same rule as the results screen, quests claimed (TapTap quest extras), then spending:
  - power first: hero level, mower parts and hero skills, whichever gives the most power per coin (books and XP
    books are spent with them, as the game requires);
  - then permanent blade tiers (250k-2M for the last 10) whenever affordable.
`ads` mode also watches, through the package's own SpinTap.watch (fake host, every video watched to the end):
  revive video when the run would end (once per run, daily cap), results double, and every shop video up to its cap.
The calendar is faked by replacing the game's today().
"""
import functools, http.server, json, pathlib, sys, threading, time
from playwright.sync_api import sync_playwright

pkg = pathlib.Path(sys.argv[1]).resolve(); MODE = sys.argv[2]
DAYS = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3].isdigit() else 30
RUNS = int(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4].isdigit() else 4
chrome = sys.argv[sys.argv.index('--chrome') + 1] if '--chrome' in sys.argv else None
HERE = pathlib.Path(__file__).resolve().parent; APP = HERE.parent.parent
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(H, directory=str(pkg)))
threading.Thread(target=srv.serve_forever, daemon=True).start()

FAKE = """
window.__simDay = '2027-01-01';
window.tap = { getStorageSync: k => '', setStorageSync: () => {}, removeStorageSync: () => {},
  getMenuButtonBoundingClientRect: () => ({ left: innerWidth - 94, right: innerWidth - 7, top: 14, bottom: 46 }),
  createRewardedVideoAd: () => { let close; return { onClose: f => close = f, onError: () => {}, load: () => Promise.resolve(),
    show: () => { setTimeout(() => close && close({ isEnded: true }), 0); return Promise.resolve(); } }; } };
"""
RUN = r"""
async ([dur, ads]) => {
  startRun(); STORE.run = null;
  let L = SIM.run({ policy: 'smart', dur, cont: true, horn: true }) || {}, revived = false;
  if (ads && G.state !== 'result' && !V2.home && SpinTap.left('revive') > 0) {   // hero down for good: one video revive
    const r = await SpinTap.watch('revive', null);
    if (r.code === 'ok') { revived = true; if (G.state === 'herodown') { G.state = 'play'; P.hp = P.maxHp; P.inv = 3; } else revive();
      const rest = Math.max(60, dur - G.t); L = SIM.run({ policy: 'smart', dur: rest, cont: true, horn: true }) || L; }
  }
  if (G.state !== 'result') V2.home = true;
  const s = runBoxes(), R = v2Result(), cm = Math.floor(P.coins * R.mult) + R.covCoin + (V2.banked || 0);
  STORE.coins = (STORE.coins || 0) + cm; meta().opens += Math.floor(s * R.mult);
  let o = openPart(); while (o) { if (o.val > o.cur) equipPart(o); else scrapPart(o); o = openPart(); }
  let dbl = 0; if (ads && cm > 0 && SpinTap.left('double') > 0) { const r = await SpinTap.watch('double', SpinTap.doubleGift(cm)); if (r.code === 'ok') dbl = cm; }
  const out = { cleared: V2.seg || 0, t: Math.round(G.t), coins: cm, dbl, revived, cards: cardN() };
  G.state = 'title'; saveStore(); return out;
}
"""
DAY = r"""
async ([day, ads]) => {
  window.__simDay = day; const before = { coins: STORE.coins || 0, xb: STORE.xbooks || 0, bk: STORE.books || 0, cd: cardN() };
  const daily = dailyClaim(); let quest = 0, shop = { coins: 0, xbooks: 0, books: 0, cards: 0 }, videos = 0;
  for (const Q of QUEST) { let c; while ((c = questClaim(Q.k))) quest += c; }
  if (ads) for (const k of SpinTap.shopKeys) while (SpinTap.left(k) > 0) { const r = await SpinTap.watch(k, () => SpinTap.shopGift(k, STORE.best || 0)); if (r.code !== 'ok') break; videos++; for (const x in r.R) shop[x] += r.R[x]; }
  return { daily: daily ? rewardText(daily) : '', quest, shop, videos };
}
"""
SPEND = r"""
() => {
  const H = hero(), keys = ['h_' + H.id, ...MOW_KEYS, ...[0, 1, 2, 3].map(i => skKey(i, H))]; let ups = 0, tiers = 0;
  for (let guard = 0; guard < 300; guard++) {
    const p0 = myPower(); let best = null, bv = 0;
    for (const k of keys) { if (!upOk(k)) continue; const c = mowCost(k) || 1;
      STORE.mow = STORE.mow || {}; STORE.mow[k] = mowRaw(k) + 1; const d = myPower() - p0; STORE.mow[k]--; const v = (d + 1) / c; if (v > bv) { bv = v; best = k; } }
    if (!best) break; if (/^k\d_/.test(best)) skBuy(best); else mowBuy(best); ups++;
  }
  while (btBuyNext()) tiers++;
  const t = permTier(), next = BT_PRICE[t + 1];
  return { ups, tiers, tier: t, tierName: BLADE_TIER[t][0], nextTierPrice: next || 0, heroLv: 1 + mowRaw('h_' + hero().id), hero: hero().id, pow: myPower(),
           coins: STORE.coins || 0, xbooks: STORE.xbooks || 0, books: STORE.books || 0, cards: cardN(), best: STORE.best || 0,
           lateTiersLeft: BT_PRICE.slice(Math.max(t + 1, 10)).reduce((a, b) => a + b, 0) };
}
"""

rows = []; t0 = time.time()
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=chrome, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
    pg = b.new_context(viewport={'width': 844, 'height': 390}, locale='zh-CN').new_page()
    pg.add_init_script(FAKE)
    pg.goto(f'http://127.0.0.1:{srv.server_address[1]}/index.html')
    pg.wait_for_function("!document.getElementById('btnStart').disabled", timeout=120000)
    pg.add_script_tag(path=str(APP / 'tools' / 'sim.js'))
    pg.evaluate("() => { today = () => window.__simDay; window.NORENDER = 1; for (const k of Object.keys(STORE)) delete STORE[k]; STORE.cards = 3; STORE.fx = 'lite'; saveStore(); }")
    ads = MODE == 'ads'
    for d in range(1, DAYS + 1):
        day = f'2027-{1 + (d - 1) // 28:02d}-{(d - 1) % 28 + 1:02d}'
        runs = [pg.evaluate(RUN, [1200, ads]) for _ in range(RUNS)]
        extra = pg.evaluate(DAY, [day, ads])
        sp = pg.evaluate(SPEND)
        row = {'day': d, 'runs': runs, **extra, **sp, 'runCoins': sum(r['coins'] for r in runs), 'doubleCoins': sum(r['dbl'] for r in runs),
               'revives': sum(1 for r in runs if r['revived']), 'cleared': [r['cleared'] for r in runs]}
        rows.append(row)
        print(f"d{d:2} best {sp['best']:2} cleared {row['cleared']} run+{row['runCoins']:>7} dbl+{row['doubleCoins']:>6} quest+{extra['quest']:>6} "
              f"adCoins+{extra['shop']['coins']:>6} ups {sp['ups']:3} tiers {sp['tiers']} tier {sp['tier']:2} {sp['tierName']} heroLv {sp['heroLv']:2} "
              f"coins {sp['coins']:>8} xb {sp['xbooks']:3} bk {sp['books']:3} cards {sp['cards']} ({time.time() - t0:.0f}s)", flush=True)
    b.close()

out = APP / 'qa' / 'econ'; out.mkdir(parents=True, exist_ok=True)
(out / f'tap30_{MODE}.json').write_text(json.dumps(rows, ensure_ascii=False))
zero, worst = 0, 0
for r in rows: zero = zero + 1 if r['ups'] + r['tiers'] == 0 else 0; worst = max(worst, zero)
md = [f'# TapTap 30 天模擬（{"看廣告：每個點位看滿上限" if MODE == "ads" else "不看廣告"}，每天 {RUNS} 局）', '',
      '| 天 | 最遠關 | 當天各局過關 | 局內金幣 | 結算翻倍 | 任務金幣 | 視頻金幣 | 升級次數 | 買刀階 | 刀階 | 英雄等級 | 剩餘金幣 | 經驗書 | 技能書 | 復活卡 |',
      '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|']
for r in rows:
    md.append(f"| {r['day']} | {r['best']} | {'/'.join(map(str, r['cleared']))} | {r['runCoins']:,} | {r['doubleCoins']:,} | {r['quest']:,} | {r['shop']['coins']:,} | "
              f"{r['ups']} | {r['tiers']} | {r['tier']} {r['tierName']} | {r['heroLv']} | {r['coins']:,} | {r['xbooks']} | {r['books']} | {r['cards']} |")
last = rows[-1]
md += ['', f"- 連續「當天升級次數 = 0」最長：**{worst} 天**（及格線 < 3）",
       f"- 第 30 天刀階：{last['tier']}（{last['tierName']}）；後 10 階（第 10～19 階）還沒買的總價：**{last['lateTiersLeft']:,} 金幣**",
       f"- 第 30 天庫存：金幣 {last['coins']:,}、經驗書 {last['xbooks']}、技能書 {last['books']}、復活卡 {last['cards']}"]
(out / f'tap30_{MODE}.md').write_text('\n'.join(md) + '\n')
print('\n'.join(md[-3:]))
