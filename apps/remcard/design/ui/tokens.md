# Remcard / 记得 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/remcard/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Soft Tactile. Warm paper, green-grey dark surfaces and calm teal. Due cards are a physical stack; layer count = ceil(due / 4), capped at eight visible layers, with the exact due count printed on the front. The thin 90% arc shows FSRS predicted recall. The stack shrinks after grading; it is not decorative.

## Deliverables

- 01-home.png
- 01-home-dark.png
- 01-home-zh.png
- 02-review-question.png
- 03-review-answer.png
- 04-review-done.png
- 05-deck.png
- 06-card-edit.png
- 07-import.png
- 08-settings.png
- 09-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F6F4ED | #152621 |
| paper | #FFFEF9 | #223A32 |
| ink | #203A34 | #F2F3E8 |
| muted | #65736C | #ADBCB1 |
| accent | #007C70 | #74CDBA |
| soft | #E1EEE6 | #294B40 |
| line | #D9DFD5 | #3F594D |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Nunito**. Local file: fonts/Nunito[wght].ttf. Weights used: 400 Regular, 600 Semibold, 700 Bold. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/nunito/Nunito%5Bwght%5D.ttf); source blob SHA 2ec1f4b0676c83ef33049db87b311171699e9192. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/nunito/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Nunito | 34 / 38 | 700 |
| Section | Nunito | 22 / 30 | 700 |
| Item title | Nunito | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Signature readout | Nunito | 76 / 84 | 700, tabular |

## Shape and spacing

Exactly three application radii: **10 / 20 / 28 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: review card x0 y12 blur30 #213A3410; deck cover x3 y3 blur0 soft; dark cards none. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Deck stack shrink and recall arc: 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home → Review 23 cards immediately (one tap). Due = 18 French + 5 Anatomy; 240 and 164 total cards. Free user has two decks; every card is unlimited.
- Question → tap card / Reveal → Answer → Again (10 min), Hard (1 d), Good (3 d), Easy (15 d). Again is requeued in the current session. Progress counts 12 remaining after 11 reviews.
- Done shows 23 cards, 4:12, two relearned misses, 18 due tomorrow; Back to decks and Share.
- Deck retains review, card list with next due, add/edit/delete card, rename/delete deck. More on each card opens edit/delete actions; deck delete requires a destructive confirmation with a count.
- Card editor keeps front/back fields and Save above the native keyboard; editing content does not reset the schedule.
- Import accepts CSV/TSV and .apkg; parsed preview 120 cards / 3 skipped, editable deck name, skipped-row explanation. At the two-deck free limit, merge into an existing deck or open Pro before adding a third. No import capability silently disappears.
- Settings retains file import and scheduling explanation; retention range 80–97%, selected 90%. Midnight and foreground refresh update the due count.
- Home More contains Settings and deck management. Add-deck uses a sheet with a name field and a save action; duplicate/empty names have field errors.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. FSRS grade controls with their next intervals and the retention slider are also shown. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($4.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. The session share image includes reviewed count and elapsed time, not card text or deck names unless enabled.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

Source screenshots contain legacy scheduling wording; the current fsrs.dart and task brief are authoritative for the FSRS labels. No scheduling algorithm was changed. The keyboard in the mockup is a system control illustration and is not an app-owned fourth radius.

Final layout check: import preview rows are compact read-only 50 pt rows; import group gaps use 12/16 pt so the two-deck limit notice stays above the bottom action area.
