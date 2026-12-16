# PegBurst Build 2 acceptance

Local checks on Windows, 15 December 2026, with the requested Python and Chrome 159.0.8154.59. [Results](qa/evidence/report.json) · [Offline preview](qa/play.html)

| Check | Outcome |
| --- | --- |
| Localization | 100 keys × 10 languages. Zero missing translations, hardcoded UI prices or brand leaks. All seven SKUs matched. |
| TestFlight | 32/32 tests passed across 15 distribution cases, 10 IPA and bundle checks, 2 native source checks and 5 simulator selection and image checks. App Store Connect responses and IPAs were fixtures. Build membership was verified after both 409 and 422 responses. |
| iOS web startup | 4/4 Chrome cases passed with a mock WebKit bridge. The iOS package launched from a local test server and an offline file with one classic script and no translation fetch. Invalid inline translations reported startup failure. The injected logger forwarded uncaught errors, promise rejections and console errors. |
| Packages | Four payloads, 52 manifest entries verified. Nine studio asset derivatives pixel-matched the supplied JPEG. The 1024 × 1024 iOS PNG is opaque RGB. |
| Kernel | 44 checks passed, including 1,000/1,000 undo hashes, four Wonder pairs, skip equivalence, 48-ball cap, duplicate receipt suppression, migration and four boosters. |
| Campaign | 400/400 greedy runs cleared 4,000/4,000 rounds without boosters. The minimum gap was 57.5 percentage points. |
| Economy | 4/4 checks for each of two 30-day profiles. Both had 30 free wins, 30 unique check-ins, zero duplicate daily awards and 425 badges. Completed videos totaled zero and 180 respectively. |
| Browser | 4/4 platform smokes passed. Store callbacks, TapTap capsule, storage, interrupted video, shared daily cap and external links used test bridges. Nine required screen captures verified at 390 × 844. |
| Offline | File preview passed practice, reroll, Aim Guide, offline Shop and exact preservation of an armed guide on a paused run. |

## Campaign policies

Each table used 40 seeds across four starting arrangements. Greedy play prioritizes fusions and aims at valuable pegs. After a miss it simulates opening bounces. On the final ball it can evaluate whole routes with a stationary paddle. Random play samples legal placements, entries and paddle positions. The difference measures whole policies and is specific to these seeds.

| Table | Greedy wins | Random wins | Gap |
| --- | ---: | ---: | ---: |
| 1 | 40/40 | 9/40 | 77.5 pp |
| 2 | 40/40 | 3/40 | 92.5 pp |
| 3 | 40/40 | 3/40 | 92.5 pp |
| 4 | 40/40 | 3/40 | 92.5 pp |
| 5 | 40/40 | 17/40 | 57.5 pp |
| 6 | 40/40 | 5/40 | 87.5 pp |
| 7 | 40/40 | 2/40 | 95.0 pp |
| 8 | 40/40 | 8/40 | 80.0 pp |
| 9 | 40/40 | 0/40 | 100.0 pp |
| 10 | 40/40 | 2/40 | 95.0 pp |

## Pricing exception

The specified reference amounts and grants were preserved. The Mega pack is strictly cheapest per raw booster. Individual upgrade paths from either small pack to Arcade to Mega decrease strictly. Across the entire ordered list the raw cost changes from 6.60 to 16.58 to 4.90 to 3.88 cents per item, so strict raw monotonicity is false. The simulator exposes this as `rawMonotonic: false`. Weighted costs treating a three-ball booster as three units decrease strictly. See [economy assumptions](PLAN.md).

## Evidence

- [home_en.png](qa/evidence/home_en.png)
- [guide_modal_en.png](qa/evidence/guide_modal_en.png)
- [onboarding_step1.png](qa/evidence/onboarding_step1.png)
- [gameplay_en.png](qa/evidence/gameplay_en.png)
- [gameplay_multiball_en.png](qa/evidence/gameplay_multiball_en.png)
- [rescue_modal_en.png](qa/evidence/rescue_modal_en.png)
- [tables_en.png](qa/evidence/tables_en.png)
- [shop_ios.png](qa/evidence/shop_ios.png)
- [shop_offline_en.png](qa/evidence/shop_offline_en.png)

## Release checks

The signed workflow and XcodeGen project parsed successfully. Windows checks cover the screenshot validator with test frames. The real simulator launch and capture at `apps/pegburst/build/sim-launch.png` run on macOS before signing. The signed workflow was not dispatched. Cold launch and resume on an iPhone, signing, App Store Connect assignment, native checkout and restore, production ad delivery, sustained device frame rate and thermal behavior require release-environment verification. The [setup guide](README.md) lists credentials and runtime variables.
