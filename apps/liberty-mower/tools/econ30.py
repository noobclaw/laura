# 30 天經濟模擬（不付費玩家）。每局收入和「升級到哪能打幾關」用機器人實測校準：
#   沒升級 8 分鐘約 2.5 關；升一半約 4 關（11 分鐘）；全滿約 7 關（17 分鐘以上）。
#   每局金幣 ≈ 1900 × 關數 × (1 + 0.5 × 關數)：1 關 2,850、3 關 14,250、4 關 22,800、6 關 45,600（實測 3,625 / 15,433~20,238 / 22,788 / 48,382）。
# 假設（不是實測）：每天玩 RUNS 局；每局用 2 個道具（平均 800 金幣）；一半的局會用掉 1 張復活卡；
#   花錢順序：買得起就買最便宜的一級升級；金幣超過英雄價格就解鎖英雄。
import sys
RUNS = int(sys.argv[1]) if len(sys.argv) > 1 else 4
MOWC = [1000, 4000, 16000, 64000, 256000]; HEROC = [500 * 2 ** i for i in range(10)]
HEROES = {'baby': (60000, 4), 'earl': (150000, 8), 'santa': (400000, 0)}
coins = 0; mow = [0] * 7; hl = {'hank': 0, 'barb': 0}; own = []; cards = 3; best = 0; dn = 0
DAILY = [1000, 0, 2000, 0, 3000, 0, 0]; rows = []; zs = 0; maxz = 0; total_earned = 0
def stages(day, r):
    frac = sum(mow) / 35 * .6 + max(hl.values()) / 10 * .4
    s = 2.5 + 5.5 * frac; return int(s) + (1 if (day * 7 + r * 3) % 10 < (s % 1) * 10 else 0)
for day in range(1, 31):
    earned = ups = used = 0
    coins += DAILY[dn % 7]; cards += 1 if dn % 7 == 6 else 0; dn += 1
    for r in range(RUNS):
        S = stages(day, r); gain = int(1900 * S * (1 + .5 * S)); earned += gain; coins += gain; best = max(best, S)
        if cards > 0 and (day + r) % 2 == 0: cards -= 1; used += 1
        coins -= min(coins, 1600)
        for h, (p, stg) in HEROES.items():
            if h not in own and stg and best >= stg: own.append(h); hl[h] = 0
    if coins >= 5000 and cards < 3: coins -= 5000; cards += 1
    while True:
        tgt = next(((h, p) for h, (p, s) in HEROES.items() if h not in own), None)
        if tgt and coins >= tgt[1]: coins -= tgt[1]; own.append(tgt[0]); hl[tgt[0]] = 0; ups += 1; continue
        opts = [(MOWC[mow[i]], 'm', i) for i in range(7) if mow[i] < 5] + [(HEROC[hl[h]], 'h', h) for h in hl if hl[h] < 10]
        if not opts: break
        c, k, i = min(opts)
        if coins < c: break
        coins -= c; ups += 1
        if k == 'm': mow[i] += 1
        else: hl[i] += 1
    zs = zs + 1 if ups == 0 else 0; maxz = max(maxz, zs); total_earned += earned
    rows.append((day, earned, ups, sum(mow), sum(hl.values()), '+'.join(own) or '-', best, cards, used, coins))
print('每天', RUNS, '局'); print('天 當天收入 升級次數 割草機級數(35) 英雄級數 已有英雄 最遠關 復活卡 用卡 剩餘金幣')
for r in rows:
    if r[0] in (1, 2, 3, 5, 7, 10, 14, 21, 30): print(*r)
left = sum(MOWC[l:]) if False else sum(sum(MOWC[m:]) for m in mow) + sum(sum(HEROC[v:]) for v in hl.values()) + sum(511500 for h in ('baby','earl','santa') if h not in hl) + sum(p for h,(p,s) in HEROES.items() if h not in own)
print('連續沒東西可升級的最長天數:', maxz, '| 30 天總收入:', total_earned, '| 第 30 天還沒買完的升級總價:', left)
