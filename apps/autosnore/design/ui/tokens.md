# AutoSnore / 鼾声记录 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/autosnore/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Soft Tactile morning report with warm-grey dim recording mode. Muted purple, pillow-soft 14/24/pill shapes and calm Lexend numerals. The signature ridge uses the night’s actual loudness bins, episode marks and a pinned loudest event. No blue-purple neon or glowing moon button.

## Deliverables

- 01-home.png
- 01-home-dark.png
- 01-home-zh.png
- 02-recording.png
- 03-report.png
- 04-trends.png
- 05-history.png
- 06-settings.png
- 07-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F5F1F3 | #282428 |
| paper | #FCF9FA | #363037 |
| ink | #352E37 | #F1EAF1 |
| muted | #796F7C | #C0B4C1 |
| accent | #84369B | #C7A2D0 |
| soft | #EDE2EF | #4B3B4E |
| line | #DED4DF | #5B4B5D |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Lexend**. Local file: fonts/Lexend[wght].ttf. Weights used: 400 Regular, 500 Medium, 600 Semibold. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/lexend/Lexend%5Bwght%5D.ttf); source blob SHA f70999106bfa76d48051b73ad7c888573663879c. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/lexend/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Lexend | 34 / 38 | 700 |
| Section | Lexend | 22 / 30 | 700 |
| Item title | Lexend | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Recording elapsed time | Lexend | 46 / 66 | 700, tabular |

## Shape and spacing

Exactly three application radii: **14 / 24 / 999 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: none; soft surfaces use background value differences. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Night ridge reveal 280 ms; live level 120 ms; no breathing or glowing loop: 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home → Start night recording in one tap; last-night summary and three recent nights remain readable without Pro. History and Trends remain visible entries.
- Dim recording shows elapsed 02:14:32, current −44 dBFS, 11 events so far, Stop, charging reminder and local-analysis/no-kept-audio statement. iOS may lock while recording continues, matching the controller’s background-audio support. The dim recording screen is the brief’s explicit exception to the default light-mode screens.
- Report retains 0–100 score, duration, count, events/hour index, percent/time snoring, loudest moment, timeline, event list, Share and CSV. Score is a relative snore score (lower is quieter), not a sleep-quality percentage.
- Gaps and early-ended sessions must be shown: listened time excludes interruptedMs; a stream outage is never plotted as quiet. Existing watchdog/resume and persisted checkpoints remain behaviorally unchanged.
- Trends keeps same-setting week comparison, history lists all stored nights for a Pro example. Free users retain only the latest three nights; do not pretend discarded nights exist behind a visual lock.
- Settings keeps sensitivity, detection explanation, Pro CSV, Language/Privacy, rating, restore and About. Sensitivity changes apply to the next session and are recorded with each session.
- Session deletion remains behind a labeled More action with confirmation/Undo; no retained audio playback or audio export is invented.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. Interrupted recording and incomplete-listening states have explicit wording. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($3.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. Default share image hides exact bedtime, dates and identifiers; users explicitly choose which summary metrics to include. CSV is a deliberate export action.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

assets/night-demo.json contains the consistent illustrative event data: 42 events, 7h24m, 34m snoring, 5.6757 events/hour, score18 Mild. Score formula and band (<10 quiet, <25 mild, <50 moderate) follow models.dart. The synthetic loudness series is for design presentation, not an actual overnight recording. Values are dBFS (device-relative), not calibrated sound-pressure dB. The existing iOS recording_controller.dart supports lock-screen audio; the design does not remove it. Brief pill radius999 is used for continuous rounded shapes; waveform geometry is not an additional container radius.
