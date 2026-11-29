# UX-01 to UX-12 delivery — 2026-11-29

Status: implemented, pending independent Claude review. Source rebuilt; no hand-edited bundle.

| Item | Implementation and evidence in evidence/ux-20261129/ |
|---|---|
| UX-01 | Larger late-stage sprites, minimum-instance scaling, full-floor distribution and furniture clearance. Stage-21/30/60/100/160.png; metrics.json measures a 390x844 phone and actual 368x662 board. Minimum long edges 51.8–57.9 px; bbox union covers 72.4–75.5% of usable floor. **44px means recognizable long edge; slender pictures retain their aspect ratio. It does not mean a 44px solid alpha square.** Claude careful picking and 22px touch tolerance remain intact. |
| UX-02 | Last-slot.png: amber last empty slot, subtle pulse. Lost.png: full tray warning. last-reduced-motion.png: motion off retains static warning; CSS removes pulse. |
| UX-03 | Lost.png: two prominent rescue buttons with tool icons, quieter restart/back actions. Existing rescue logic preserved. |
| UX-04 | Stage-1.png vs Stage-21.png: locked tools use a lock badge, not a level number resembling stock. Tapping still gives the true unlock level. |
| UX-05 | pause.png: Resume is the sole green primary action; four other actions and Close are secondary. |
| UX-06 | guide-3seconds.gif: actual sequential browser frames, 100 frames / 3127ms; timestamps in guide-timing.json. Finger targets an unobstructed requested object. Actual click changed 18 to 17 objects, request 0/5 to 1/5, guide count to zero. Re-entering still showed zero guides. Reduced motion uses a static finger. |
| UX-07 | events-empty.png, ranking-empty.png, shop-empty.png: illustrated preview cards with real lock/Game Center availability; no simulated ranking or payment success. |
| UX-08 | request-help.png: locked bay says Add request, opens a booster explanation before using the existing action. New explanation supplied in all eleven languages. |

## Geometry and campaign verification

Larger pictures change obstruction. A limited search did not find a path for 32 stages; that is **not an impossibility proof**. Only those 32 neighborhood-6 stacking orders were replaced by tuner candidates verified on the actual kernel. The other 108 late-stage orders stay unchanged. See retuned-stages.json. Counts, categories, requests and ratings remain unchanged. Neighborhood-5 and earlier sizes/tables remain unchanged.

Final actual-kernel replay: **160/160 clear**. Full current project tests: **135/135 pass**, including previous editions, careful picking, rescue, audio and localization. See replay.txt and tests.txt.

Difficulty is not finally accepted: the 32 safe fallback candidates have high simulated win rates. Other stored winRate fields are historical samples from the previous layout. Please re-evaluate AUD-20 against this commit; solvability is not a player completion/retention/purchase forecast. No items were removed to satisfy visual metrics.

Screenshots use isolated QA saves via qa/ux-review.html. Last-slot/lost saves are engine-produced checkpoints, not an entire manually played session. User port 18767 progress was not changed. Desktop ~60 FPS is not physical-iPhone validation. No new TestFlight build was dispatched; build 175 lacks this revision.

## Daily rewards and shop follow-up (UX-09 to UX-12)

- UX-09/10: seven-cell calendar, claimable home-entry dot, claimed checks, reward icons, sound/pop/ring feedback and reduced-motion handling. Uses Claude's existing daily()/claimDaily() transaction; no replacement award engine. UI displays the just-claimed day even though the kernel advances its next-reward index. The overlapping home entry found during browser review was moved and retested.
- UX-11: level and album gifts now use icon cards with a short reduced-motion-aware entrance. Engine-produced stage-10 checkpoints are in fixtures.json. Full result-card browser and physical-device review remain pending.
- UX-12: one-time welcome badge and actual 29-tool contents badge; no unverified price-savings claim. Text supplied in all eleven locales. Store purchase/device review remains pending.
- Claude b5c3ec9 reward tuning retained: seven days give 4 tools and 4 energy, no daily Erase or slots. Source, tests and monetization notes synchronized. Earlier daily-calendar.png/daily-claimed.png illustrate UI interaction before this reward-quantity update and are historical, not final quantity evidence.
- Latest complete tests: 135 pass, 0 fail (tests.txt). Earlier 160-stage geometry replay remains applicable: the subsequent changes affect rewards/UI only. New TestFlight upload has not been requested or dispatched in this revision.
