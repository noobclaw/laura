# Build 7 acceptance record

Local Windows run on 15 December 2026 with the supplied Python environment, Playwright, Pillow and system Chrome in headless mode. The final commands exited successfully.

| Check | Result |
|---|---|
| Locale audit | 98 keys × 10 languages, seven matching SKUs, zero hardcoded display prices, no missing values, mismatched placeholders, banned names or disallowed display brands |
| Target staging | 16 runtime resources plus a checksum manifest for each target. The H5 parent is dist/taptap_cn/pkg |
| Rule suite | Adjacency, rotation, route restrictions, open and exact quests, expiry, three land closure bonuses, deck migration, score, reset and deterministic daily seeds passed |
| Reversal | 1,000 of 1,000 placement/undo hashes identical |
| Chapter sample | 100 chapters × 6 seeded trials per strategy. Greedy 600/600, random 0/600. Smallest chapter gap 100 percentage points. Neither strategy used boosters |
| Pacing | Chapter 1 completed in eight greedy drops. At 5–8 seconds per drop that is 40–64 seconds plus instruction time. This is an estimate, not a player study |
| Free profile | 26 daily wins, 4 losses. Spent 19 Hints, 28 Redraws, 17 Wilds and 7 Rescues. Day 30 balances in that order were 30, 39, 0 and 10 |
| Reward profile | 27 daily wins, 3 losses and 7 full videos. Spent 22 Hints, 28 Redraws, 30 Wilds and 7 Rescues. Day 30 balances were 27, 39, 1 and 10 |
| Economy | Both reached the Chapter 6 gate. Zero stuck days and zero days without star progress. Independent grant previews on day 30 confirmed all five bundle quantities. Counting each booster as one item, the US reference cost per item falls from 6.60 cents to 4.90 to 3.88 across the small, medium and large packs. The largest is also cheaper per item than the Starter and Wild bundles. This does not establish real player demand |
| Guide | Three pure tiles. Chrome touch preview and second tap scored 15. Rotation raised 15 to 25 in place. Confirming the 25-point wheat move left 65 points, 14 tiles and a windmill. All three steps fit in ten languages. The quest badge stayed clear of the pill at 320 × 568. Reload and practice return preserved the board |
| Boosters | Hint deduction, free refocus through rotation and undo, redraw, zero-balance Shop, duplicate grant, CN video cancellation and two-unit refills passed. The Wild matched rail and water, activated once on repeat tap and earned a six-edge miracle. A Rescue restored the same board with five tiles |
| TestFlight | Eight local tests include both HTTP 409 relationship responses, delayed build listing and failure when the group never lists the build |
| Browser campaign | On-screen rotation and drag through chapters 1–5, windmill, 185-point opening, cancellation, undo, resume, offline final moves, purchase gate, mock full unlock and Zen passed |
| Platform smoke | All four staged targets passed. Home, settings and gameplay checked at 390 × 844 CSS pixels. CN badges, capsule, storage, incomplete video, five-tile rescue and six-per-day cap passed with a mock host |
| Sharing and privacy | Actual result Share action produced a valid 1080 × 1350 PNG through a mock native receiver. The local policy page switched between all ten languages |
| Native resources | Parsed XML, property list and privacy manifest files. Checked ten localized usage strings and eight opaque RGB studio exports, including the 1024 × 1024 iPhone icon |

See [simulation JSON](qa/evidence/simulation.json), [Home](qa/evidence/home_en.png), [How to Play](qa/evidence/guide_modal_en.png), [guide](qa/evidence/onboarding_step1.png), [Hint](qa/evidence/gameplay_hint_en.png), [play](qa/evidence/gameplay_en.png), [Wild](qa/evidence/gameplay_wild_en.png), [Rescue](qa/evidence/rescue_modal_en.png), [chapters](qa/evidence/atlas_chapters_en.png), [offline shop](qa/evidence/shop_offline_en.png), [miracle](qa/evidence/gameplay_miracle_en.png), [settings](qa/evidence/settings_en.png), [simulated shop](qa/evidence/shop_ios.png), [CN](qa/evidence/home_taptap_cn.png), [German](qa/evidence/home_de.png), [Japanese](qa/evidence/home_ja.png), [Simplified Chinese](qa/evidence/home_zh_hans.png) and [postcard](qa/evidence/share_card.png).

## Release dependencies

The run covers staged web resources. No Xcode, Gradle or vendor service ran on this host. The archive, AAB, APK, signing, SDK dependency coordinates, ABI and merged permission checks need the native jobs. The unsigned iOS archive and the separate signed TestFlight job require macOS. Local TestFlight tests exercise a generated ES256 key, simulated App Store Connect responses and a mock altool invocation. Live signing, provisioning, Apple processing and Internal group access remain unverified. Verify TapTap Payments 4.10.1 against the published Maven modules and sandbox, including restored ownership, interrupted purchases and finish callbacks. No real purchase, live video, review, photo save or external share was made. Confirm support and review URLs, CN ad placement, privacy disclosures for the enabled SDKs and production policy hosting. Long-duration performance, OS audio interruption, accessibility and native-language review are device checks. Local time and local receipts cannot establish trusted time or tamper-proof ownership after arbitrary storage edits.
