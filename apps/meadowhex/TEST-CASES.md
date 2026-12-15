# Verification matrix

Run the three commands in [README](README.md) in order. The smoke suite serves the repository on loopback, loads each staged target in a fresh browser context and fails on uncaught page errors. The local mock owns the product list, transaction responses, TapTap storage, capsule and video callbacks. Check the simulation JSON and PNGs in `qa/evidence`.

| ID | Automated coverage | Separate release check |
|---|---|---|
| TC-RULE | Coordinates, rotation, disconnected moves, incompatible transport ends, cluster membership, center miracle with 185 total points, reset and 1,000 undo hashes | Test simultaneous fingers and animation locks |
| TC-GUIDE | Dashed slots and quest count drawn, tray-edge drag and cancellation, touch preview, blocked route, rotate in place, tap twice and ✓, three steps in ten languages, compact-screen badge clearance, bonus and replay | Verify thumb reach on small and large iPhones |
| TC-QUEST | Open completion, exact waiting for enclosure, overfill with chapter win, closure points and tile for three terrains, undo and deck migration | Check exact quest readability at low zoom |
| TC-LVL | Six trials per strategy for each of 100 chapters without boosters. Require perfect greedy results and a gap of at least 30 percentage points per chapter | Observe new players finding the first match |
| TC-WILD | Wild repeat tap, river and rail compatibility, six-way bonus, saved board, spent ticket and +5 revival, CN abort and full view | Verify shimmer, counter and modal on device |
| TC-HINT | Reveal, rotate, refocus, undo, empty Shop, duplicate pack grant, video cancel and +2 refill | Verify native consumable receipts and interrupted ads |
| TC-ECO | Simulate 30 UTC dates, two free profiles, mixed decisions, one hint and up to two redraws at low stock when possible, Wild placement, Rescue tickets, rewarded refills when empty and day-30 bundle unit costs, stars and uncapped inventory | Validate the willingness to buy and actual prices with players |
| TC-SAVE | Repair incomplete fields, invalid counts and truncated JSON. Recover a backup and resume the same board after reload | Test storage quota, OS termination and version upgrades |
| TC-LIFE | Finish Chapter 3 with the network disabled, compare home frames | Interrupt with calls and background audio. Repeat foreground transitions and verify retries at 0, 300, 1000 and 2500 ms |
| TC-ANTI | Reject rollback, a multi-day jump and drift from a supplied baseline. Verify one stamp per date, daily attempt persistence, milestone deduplication and the video limit | Test timezone changes near midnight UTC and long offline gaps |
| TC-IAP | Check Privacy Policy below Restore Purchases in Shop and the chapter paywall, seven product quotes, offline placeholders with no currency, starter restore deduplication, unavailable/retry state, simulated transaction, duplicate delivery and Zen unlock. Check CN hides Shop | Real sandbox accounts on each store. Cancel, refund, restore, redeliver interrupted transactions, check pending charges and consumables |
| TC-L10N | 10 locale columns with placeholder equality, live language changes, board identity and element widths | Native speakers check line breaks, fonts, terms and localized prices |
| TC-PERF | Observe canvas changes without interaction. Exercise repeated placement, undo and restart | Profile ten games, a 30-minute Zen session and an animated dense board at 60 fps on a physical device |
| TC-UI | Count primary actions, badges and HUD numbers, validate modal height, tray cancellation, rotation, real drops, CN capsule geometry | Check small displays, safe areas, large text, reduced motion and touch comfort |
| TC-SHR | Decode 1080 × 1350 PNGs from Settings before first play, during play, from Home after saving, and from the result. Compare saved and active postcards | Save to Photos and send through Android FileProvider |
| TC-REV | On each target tap Rate us and require exactly one external store link with no native review request | Exercise install age and 30-day cooldown with a test clock. Verify direct native sheet without a survey |
| TC-PRV | Assert the language query on the outbound link and all ten translations in the standalone document | Check production HTTPS response and platform data disclosures before publication |

## Reproducibility

The bot tie breaker uses a fixed stream. Random play samples legal position/rotation pairs. Greedy play prioritizes matching edges and progress on active quests. Both use the production state transition for every move. The browser run finishes the introductory campaign with the tray and rotation control. It sets up a one-tile domestic loss to check both video outcomes and a completed daily state to test the replay limit. Mock receipts and prices are isolated to the browser context. A successful mock is evidence of client behavior only.
