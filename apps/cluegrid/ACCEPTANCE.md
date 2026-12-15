# ClueGrid acceptance record

Local run on Windows, 2026-12-15. Python 3.12.16 came from the specified laura-games-android virtual environment. Playwright used C:\Program Files\Google\Chrome\Application\chrome.exe. All four required commands exited successfully.

| Command under apps/cluegrid | Result |
|---|---|
| tools/check_l10n.py | 10/10 languages, 129 keys each, 80/80 AST templates, 7/7 SKU definitions, 70/70 localized offers and 10/10 privacy and iOS resources. Zero missing keys, hardcoded currency prices, brand leaks or competitor names |
| tests/test_ios_testflight.py | 10/10 tests, including the build betaGroups POST, confirmed 409 membership, pagination, rejection of other conflicts and retry of an existing build |
| tools/build_platform.py --all | 4/4 web payloads, 5 SHA-256 entries each and 9/9 opaque RGB icons including 1024 × 1024 for iOS |
| tests/run_headless_suite.py | 135 browser and integration checks across 4/4 platforms, 77 separate core state checks, 13 PNGs |

## Deduction and economy

All 30 free files, 300 archive files and 30 daily seeds passed 7,086 forced moves. The solver closed 360/360 and the seeded blind bot closed 0/360. Tiers one through four had 88, 92, 88 and 92 files. All eight AST types appeared. Practice was completed separately. The history audit passed 1,000 mixed operations, 1,000 consecutive undos and 1,000 consecutive redos.

Each 30-day profile passed 4/4 criteria with 30 daily and 30 free wins. No-ad ended with 35 hints. Rewarded ended with 215 hints after 180 completed rewards. The unit-cost ordering passed. These are simulated grants and purchases.

## Screenshots

- [home_en.png](qa/evidence/home_en.png)
- [guide_modal_en.png](qa/evidence/guide_modal_en.png)
- [onboarding_step1.png](qa/evidence/onboarding_step1.png)
- [gameplay_4x5_en.png](qa/evidence/gameplay_4x5_en.png)
- [gameplay_closed_en.png](qa/evidence/gameplay_closed_en.png)
- [settings_en.png](qa/evidence/settings_en.png)
- [shop_ios.png](qa/evidence/shop_ios.png)
- [shop_offline_en.png](qa/evidence/shop_offline_en.png)
- [home_taptap_cn.png](qa/evidence/home_taptap_cn.png)
- [home_de.png](qa/evidence/home_de.png)
- [home_ja.png](qa/evidence/home_ja.png)
- [home_zh_hans.png](qa/evidence/home_zh_hans.png)
- [share_card.png](qa/evidence/share_card.png)

## Release verification still open

The Chrome tests exercise offline packages with simulated purchase, ad and share host callbacks. The TestFlight tests mock network and upload operations. No physical-device testing, native compilation, actual store payment, signature validation, upload, privacy-site deployment or external HTTP verification occurred here. Run the six workflows and device checks from TEST-CASES before distribution. Supply signing secrets, store records, final external listing URLs and TapTap credentials. TapTap.io restores locally retained ownership and unfinished orders. A new installation cannot retrieve previously finished purchases without a separate entitlement service.
