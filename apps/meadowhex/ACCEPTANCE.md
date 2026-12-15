# Acceptance record

Local Windows run on 15 December 2026 with the supplied Python environment, Playwright, Pillow and system Chrome in headless mode. The final commands exited successfully.

| Check | Result |
|---|---|
| Locale audit | 72 keys × 10 languages, no missing values, mismatched placeholders, banned names or disallowed display brands |
| Target staging | 16 runtime resources plus a checksum manifest for each target. The H5 parent is dist/taptap_cn/pkg |
| Rule suite | Adjacency, rotation, route restrictions, open and exact quests, expiry, three land closure bonuses, deck migration, score, reset and deterministic daily seeds passed |
| Reversal | 1,000 of 1,000 placement/undo hashes identical |
| Chapter sample | 40 chapters × 12 trials per strategy. Greedy 480/480, random 2/480. Smallest chapter gap 91.67 percentage points |
| Pacing | Chapter 1 completed in seven greedy drops. At 5–8 seconds per drop that is 35–56 seconds plus instruction time. This is an estimate, not a player study |
| Free profile | 24 daily wins, 6 losses, 24 redraws spent, 37 remaining on day 30, zero blocked days or days without star progress |
| Reward profile | 28 daily wins, 2 final losses, 6 full video rescues, 24 redraws spent, 37 remaining on day 30, zero blocked days or days without star progress |
| Economy interpretation | Both profiles reach the paid chapter boundary. The permanent features remain unowned. The large redraw pack costs less per use under the reference pricing. This tests availability and relative price only. The ending balance indicates little purchase pressure |
| Build 5 guide | Chrome touch preview and second tap scored 35. Rotation raised 5 to 25 in place. Confirming the 15-point wheat move left 75 points, 14 tiles and a windmill. All three steps fit in ten languages. The quest badge stayed clear of the pill at 320 × 568. Reload and practice return preserved the board |
| Browser campaign | On-screen rotation and drag through chapters 1–3, windmill, 185-point opening, cancellation, undo, resume, offline final moves, purchase gate, mock full unlock and Zen passed |
| Platform smoke | All four staged targets passed. Home, settings and gameplay checked at 390 × 844 CSS pixels. CN badges, capsule, storage, incomplete video, three-tile rescue and six-per-day cap passed with a mock host |
| Sharing and privacy | Actual result Share action produced a valid 1080 × 1350 PNG through a mock native receiver. The local policy page switched between all ten languages |
| Native resources | Parsed XML, property list and privacy manifest files. Checked ten localized usage strings and eight opaque RGB studio exports, including the 1024 × 1024 iPhone icon |

See [simulation JSON](qa/evidence/simulation.json), [Home](qa/evidence/home_en.png), [guide](qa/evidence/onboarding_step1.png), [play](qa/evidence/gameplay_en.png), [miracle](qa/evidence/gameplay_miracle_en.png), [settings](qa/evidence/settings_en.png), [simulated shop](qa/evidence/shop_ios.png), [CN](qa/evidence/home_taptap_cn.png), [German](qa/evidence/home_de.png), [Japanese](qa/evidence/home_ja.png), [Simplified Chinese](qa/evidence/home_zh_hans.png) and [postcard](qa/evidence/share_card.png).

## Release dependencies

The run covers staged web resources. No Xcode, Gradle or vendor service ran on this host. The archive, AAB, APK, signing, SDK dependency coordinates, ABI and merged permission checks need the native jobs. The unsigned iOS archive and the separate signed TestFlight job require macOS. Local TestFlight tests exercise a generated ES256 key, simulated App Store Connect responses and a mock altool invocation. Live signing, provisioning, Apple processing and Internal group access remain unverified. Verify TapTap Payments 4.10.1 against the published Maven modules and sandbox, including restored ownership, interrupted purchases and finish callbacks. No real purchase, live video, review, photo save or external share was made. Confirm support and review URLs, CN ad placement, privacy disclosures for the enabled SDKs and production policy hosting. Long-duration performance, OS audio interruption, accessibility and native-language review are device checks. Local time and local receipts cannot establish trusted time or tamper-proof ownership after arbitrary storage edits.
