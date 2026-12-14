# Acceptance record

Local run on Windows, 14 December 2026. Python 3.12.16 and system Chrome 158.0.8127.108. [Machine-readable results](qa/evidence/report.json) and [screenshots](qa/evidence/) are checked alongside the code.

| Check | Result |
| --- | --- |
| Localization | 70 keys × 10 locales. No missing values, banned names or store-brand leaks detected. |
| Platform build | Four web payloads. All 14 files in each SHA-256 manifest verified. |
| Determinism | 1,000 of 1,000 undo/reset hashes equal. Replay, fixed-step skip, four fusions, rescue and overflow passed. |
| Save and awards | Backup recovery, invalid values, migration, rollback and forward-clock checks, milestone and transaction deduplication passed. |
| Economy | Both profiles passed all four defined checks. |
| Browser smoke | All four packaged targets passed. Platform events were mocked. |
| Evidence | Nine 390 × 844 screen captures and one 1080 × 1350 score card. All PNGs decoded. |
| Local privacy | All ten language query values displayed one matching article at 360 px width. |
| Native resources | Android XML and iOS privacy plist parsed. Ten localized InfoPlist files counted. The app icon is an opaque 1024 × 1024 PNG. |
| Offline preview | Opened qa/play.html in Chrome with networking disabled. Draft, placement, launch, skip and result passed. |

## Bot results

Each policy ran 40 seeds per table, using four rotating starters, no store items, extra refreshes, videos or character bonuses. The greedy policy scores nearby fusions, aims at specials and follows low balls. The random policy picks a random offer, socket, launch point and paddle position. The gap measures the entire policy, including aiming and rescue.

| Table | Random | Synergy greedy | Gap in percentage points |
| --- | ---: | ---: | ---: |
| Walnut Parlor | 27.5% | 100% | 72.5 |
| Neon Arcade | 10% | 100% | 90 |
| Brass Clockwork | 7.5% | 100% | 92.5 |
| Magma Foundry | 7.5% | 100% | 92.5 |
| Zero-G Orbital | 42.5% | 100% | 57.5 |

All five meet the requested 45% greedy minimum and 35-point advantage. A perfect greedy score suggests an experienced player may master these boards quickly. The statistics are specific to the included seeds.

## Economy assumptions

The brief requests four criteria without defining their cutoffs. The simulator requires a free win in 30 days, exactly 30 unique daily grants with no repeats, zero ad grants for the no-ad profile or exactly 180 for the capped profile, and at least 60 badges with 30 free refreshes. Both profiles recorded 30 wins, 425 badges and 30 refreshes. The rewarded profile exercises the claim ledger at saturation. The separate browser test exercises actual loss rescue, early close and the daily limit using a test bridge.

## Open release checks

The Python build produces web payloads. Neither native toolchain was available here. Native compilation, device profiling, 30-minute memory and 60 fps checks, human actions per minute, hardware haptics, payment and review SDKs, real video, signing, APK signature checks and distribution are unverified. CI files are provided and were not run remotely. The policy was tested locally. Its public hosting and the support mailbox need confirmation. Direct listing links for iOS and both TapTap targets need their assigned store IDs. See [README](README.md) for configuration.
