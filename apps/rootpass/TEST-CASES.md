# Rootpass — test cases (M1)

Automated = runs in `.github/workflows/rootpass-ios.yml` on every push. Device = done by hand on TestFlight.

## Core math (unit, automated)
| ID | Case | Expected |
|---|---|---|
| TC_LEN_01 | parse `8' 6 3/8"`, `6-3/8`, `250mm`, smart quotes; reject `in`, `"`, letters, exponent | inches value or nil |
| TC_LEN_02 | format to 1/16, huge values | nearest fraction; "—" above limit, no crash |
| TC_OFF_01/02 | 10" offset at 45° / 22½° | travel 14.142 / 26.131 |
| TC_OFF_03 | offset + run → angle | correct angle |
| TC_OFF_04 | rolling 12 rise, 9 roll, 45° | true 15, travel 21.213 |
| TC_OFF_05 | parallel 8" at 45° | cutback 3.314 |
| TC_OFF_06 | zero / negative / >90° | nil |
| TC_FIT_01 | LR 90° take-out = 1.5×NPS; 45° = R·tan22.5° | matches B16.9 |
| TC_FIT_02 | cut length = C-C − take-outs − gaps | exact |
| TC_DATA_01 | OD / wall / ID for sample sizes, STD/XS breaks | B36.10M values |
| TC_TPL_01/02 | square tee cope; equal tee depth = radius | — |
| TC_TPL_03 | 45° lateral | max at 0° (toe) |
| TC_TPL_04 | miter 90° / 3 joints | y = r·tanα·(1+cosφ) |
| TC_TPL_05 | branch > header | nil |
| TC_TPL_06 | saddle hole closed and symmetric | — |
| TC_TPL_08 | 90° tee tongues at 90°/270° | orientation correct |

## UI (automated)
| ID | Case |
|---|---|
| TC_UX_01 | first screen shows an answer |
| TC_OFF_07 | typing updates result live |
| TC_OFF_08 | rolling tool works |
| TC_TPL_07 | template preview + print are free for 2"–4" |
| TC_PAY_01 | Save PDF opens paywall (free) |
| TC_SET_04 | Privacy row sits directly under Language |
| TC_L10N_02 | in-app language switch changes UI |
| TC_SHARE_01 | share card opens |
| Tours | en, es, zh-Hant, ja, de screenshots of every screen |

## Device (TestFlight, by hand)
| ID | Case | Pass when |
|---|---|---|
| D-01 | Print 4" × 4" tee cope on Letter/A4 | 2" check ruler measures 2.00" ±1/32"; strip closes around a real 4.500" OD pipe |
| D-02 | Print 6" × 8" lateral 45° (Pro, multi-page) | ◆ lines on both pages line up; wrap closes; toe at 0° |
| D-03 | Miter 3-piece 90° on 4" | cut segments fit at 90° |
| D-04 | Template > 12 sheets | confirmation alert before print dialog |
| D-05 | Buy Pro (sandbox), delete app, reinstall, Restore | Pro returns |
| D-06 | Family Sharing account | Pro shows |
| D-07 | Switch language while Settings is open | no stuck sheet; gear still opens Settings |
| D-08 | Airplane mode, all tabs | everything works |
| D-09 | Largest Dynamic Type, es + de | nothing truncated on result cards |
| D-10 | Privacy link | opens 256btc.com/privacy/rootpass in the chosen language |
| D-11 | Rate button (after appStoreID set) | opens write-review page |
