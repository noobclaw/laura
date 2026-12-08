# Lathewise / 车工宝 — ASO plan (M1)

Main market: **China mainland (zh-Hans)** — opens only after the user's ICP filing; until then zh-Hans still serves Singapore/Malaysia and Chinese-language users elsewhere, zh-Hant serves TW/HK/MO.
Rule: no competitor app names and no control makers' trademarks (FANUC/发那科/广数/GSK/新代/SYNTEC/凯恩帝/KND) in name, subtitle or keywords — `store/listing.py` asserts this. The description may say "FANUC-style cycles", which is a factual compatibility statement, not in the indexed fields.

## zh-Hans terms
| Term | Field | Why |
|---|---|---|
| 车工 / 车工宝 | name | trade word + brand; "车工计算器" is the generic search |
| 数控编程 | name | second intent ("数控车床编程") |
| 切点 / 刀尖补偿 / G71 / 螺纹公差 | subtitle | the four things competitors are reviewed on; 螺纹公差 is ours alone |
| 数控车床, 刀补, G76, G92, 宏程序, 锥度, 切槽, 圆弧, 椭圆, 粗车 | keywords | long tail; competitors' titles cover "计算器", not these |
Name/subtitle words are not repeated in keywords except where Chinese word-splitting needs the bigram (车工, 编程).

## Other locales
en-US: *turning, lathe, machinist, nose radius, G71* — thin market, listing kept honest and short.
ja: *旋盤, ノーズR, 接点*; de: *Drehen, Schneidenradius, SRK*; fr: *tournage, rayon de bec*; es-MX/pt-BR/it: *torno / tornio, radio/raio/raggio de punta*.

## Screenshots (order, CI `ui-shots/<lang>/`)
1. Solved profile with drawing + tangent table — 「任意轮廓，切点自动算」
2. Nose compensation, tip path dashed — 「整条刀尖补偿」
3. Program with roughing passes drawn — 「一键出 G71/G70」
4. Thread with 6g limits — 「螺纹带公差」
5. Infeed table / G76 — 「分层进刀，G92/G76」
6. Tools grid — 「锥度、切槽、椭圆…11 个工具」
(The paywall is not used as a screenshot: on the CI simulator StoreKit has no products, so it shows no price. The one-time price goes in the promotional text instead.)
Captions via `scripts/store_shots.py` (zh-Hans, en, zh-Hant, ja, de; others fall back to en).

## Price
Pro ¥28 (CN tier) / $3.99 US. Competitors: membership models; ours is a one-time unlock — the wedge goes in subtitle-adjacent promo text, not the name.

## Review after launch
After 14 days pull ASC search impressions per locale; swap the weakest keyword. Don't rename in the first 30 days.
