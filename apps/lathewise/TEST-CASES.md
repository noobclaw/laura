# Lathewise / 车工宝 — test cases (M1)

Automated = runs in `.github/workflows/lathewise-ios.yml` on every push to `app/lathewise`. Device = done by hand on TestFlight.
Reference values come from the Python prototype (`lw_proto`, independent of the Swift code) and from the cited tables.

## Core math (unit, automated — `LathewiseTests/CoreTests.swift`)
| ID | Case | Expected |
|---|---|---|
| TC_GEO_01 | Ø60 shoulder → Ø40, R3 at the inner corner, C1 at the end | tangent points on both segments, chamfer 1×45° |
| TC_GEO_02 | SR10 ball end into Ø20 | arc meets diameter tangentially at Z = −10 |
| TC_GEO_03 | taper with R at both ends | tangent points lie on the trimmed segments |
| TC_GEO_04 | convex arc into concave arc | tangent join, no gap |
| TC_GEO_05 | no intersection / radius too big / zero-length | error code, never a number |
| TC_GEO_06 | two intersections, `alternate` | the other solution |
| TC_NOSE_01 | inner R10 ring groove, D120/d100, nose 1.5 | compensated max Ø 120.000 |
| TC_NOSE_02 | square shoulder | tip path = profile on the straight parts |
| TC_NOSE_03 | 30°-half-angle taper | ΔZ/ΔX equal textbook formula |
| TC_NOSE_04 | groove narrower than tool / concave R < nose R | `noseTooBig` / `noseTooBigForArc` |
| TC_NOSE_05 | tip numbers OD/ID | 3 / 2 |
| TC_TAP_01..03 | taper end points, any-three solve, 30/28 vs 30/26 correction | matches hand calc |
| TC_THR_01/02 | M20×2.5-6g, M10×1.5-6H | ISO 965-2 limits |
| TC_THR_03 | 6h / 6G derived | es = 0 / EI = +G |
| TC_THR_04 | internal vs external minor | D1 ≠ d3 |
| TC_THR_05 | size not in table | "not in app", no number |
| TC_THR_06 | table integrity (70 rows) | formula consistency, ordering |
| TC_THR_07 | infeed plan | decreasing, sums to depth, first-pass cap honoured |
| TC_THR_08/09 | G92 / G76 blocks | FANUC two-block G76, P/Q in µm |
| TC_THR_10..12 | Tr, NPT, BSP R small end | standard formulas |
| TC_PRG_01 | G71 structure | U/R block, P/Q/U/W/F block, N-labels match, G70 |
| TC_PRG_02 | contour that dips | G73 chosen |
| TC_PRG_03 | G72 | reversed path, first block Z only |
| TC_PRG_04 | number format | `20.` always has a decimal point |
| TC_PRG_05 | arc ≥ 179° | I/K instead of R |
| TC_PRG_06 | manual comp program | uses tip path; ring groove → G73 |
| TC_GRV_01 | outer groove G75 | peck block format |
| TC_CRV_01 | ellipse | macro + point list agree |
| TC_SHOP_01 | trig, across corners, weight, rpm, Ra | hand calc |
| TC_PAY_02 | free limits | 4 elements; Pro gates as PLAN §10 |
| TC_REV_01 | review gate | 3 programs or 10 calcs, ≥ 3 days, 30-day spacing |
| TC_TPL_01 | all 7 templates | solve without error |

## UI (automated — `LathewiseUITests/UITests.swift`)
| ID | Case |
|---|---|
| TC_UX_01 | first screen shows a solved profile (table + drawing) |
| TC_PRF_02 | editing a value updates the table |
| TC_UX_02 | inputs survive relaunch |
| TC_PAY_01 | Generate program opens the paywall (free) |
| TC_PRG_07 | program appears once unlocked (StoreKit test) |
| TC_SET_04 | Privacy row sits directly under Language |
| TC_L10N_02 | in-app switch to 简体中文 changes tab titles |
| TC_SHARE_01 | share card opens |
| TC_THR_13 | thread screen shows basic sizes |
| Tours | zh-Hans, en, zh-Hant, ja, de screenshots of every screen |

## Device (TestFlight, by hand)
| ID | Case | Pass when |
|---|---|---|
| D_01 | cold start offline (airplane mode) | everything works, no spinner |
| D_02 | buy Pro in sandbox, delete app, reinstall, Restore | Pro back |
| D_03 | copy program → paste into WeChat / Notes | text identical, line breaks kept |
| D_04 | share card → save image | 1080×1350, readable |
| D_05 | Dynamic Type largest | no clipped numbers in result table |
| D_06 | dark mode | drawing and table legible |
| D_07 | type a real job from a drawing (customer part) and compare with the shop's CAM / manual calc | ≤ 0.001 mm |
| D_08 | run a generated G71/G70 program in a FANUC 0i simulator or dry-run on a machine | no alarm, path matches drawing |
