# GoldenScout / 天光规划器 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/goldenscout/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Instrument / optical sundial. Warm grey etched scales, geometric Sora numerals, one amber #F5A623 signal for golden-hour bands only. Blue hour has a muted slate #647F92 band; night is graphite #555C60. Actions are neutral graphite, so amber keeps a precise photographic meaning. The 24-hour dial is generated from the same ephemeris values as the list.

## Deliverables

- 01-today.png
- 01-home-dark.png
- 01-home-zh.png
- 02-compass.png
- 03-plan.png
- 04-spots.png
- 05-share-image.png
- 06-settings.png
- 07-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F4F1E9 | #242721 |
| paper | #FFFDF7 | #30342C |
| ink | #30352F | #F1F2E6 |
| muted | #6F736A | #BBC0AF |
| accent | #343A34 | #DEE3D0 |
| soft | #E7E5DB | #3C4235 |
| line | #D7D8CE | #505744 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Sora**. Local file: fonts/Sora[wght].ttf. Weights used: 400 Regular, 500 Medium, 600 Semibold. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/sora/Sora%5Bwght%5D.ttf); source blob SHA 3b93d661fa07f5948799ba29979009b409cd4740. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/sora/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Sora | 34 / 38 | 700 |
| Section | Sora | 22 / 30 | 700 |
| Item title | Sora | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Next light event | Sora | 30 / 37 | 700, tabular |

## Shape and spacing

Exactly three application radii: **4 / 12 / 22 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: none; circles, scales and 1 pt separators carry depth. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- 24-hour dial cursor and phone-aligned compass tick updates: 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Today launches into a computed dial, next golden event, full daily schedule and Moon phase. Sun is now 203° azimuth / 26° altitude at the sample time. Next golden hour is 16:10, in 2h40m from 13:30. Home More opens Settings; Share is directly visible.
- The place switch opens Spots. Current position and manual named coordinates remain supported; saved spots can be renamed/deleted; free keeps one saved spot. Latitude/longitude ranges validate in the field and never silently clamp.
- Compass mode shows sun/moon now, sunset direction, phone bearing and a text turn instruction. The screen’s target bearing must rotate relative to the measured phone heading. Without sensors retain the numerical bearings and explain manual use.
- Plan keeps the date strip plus full calendar entry, a date-specific dial and next-seven-day table. Future dates gate to Pro without losing selected place/date.
- Today retains all blue/golden AM/PM times, sunrise/sunset bearings, solar noon/max altitude and moon phase. Moon details route expands rise/set times and current direction; missing rise/set and polar daylight/night show explanations instead of fabricated clock values.
- Settings follows the exact Pro, Language, Privacy, Rate, Restore, About order. Pro unlocks any date, unlimited spots and full Moon details; no subscriptions.
- The Share screen previews a standalone 1080×1350 card included beside the phone screens.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. The night/blue/golden bands and timestamp/bearing event row are shown. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($3.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. Exact coordinates are hidden by default. Place name, date, offset, golden hour, sunset and the same dial are retained.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

assets/ephemeris-demo.json records the calculated sample. Values were computed from the repository’s existing pure-Dart Schlyter formulas (temporarily ported for drawing), not copied from a stock dial or claimed as live sensor data. UTC−08:00 is explicitly labeled estimated, preserving the app’s remote-location clock semantics. Golden thresholds: −4° to +6°; blue −6° to −4°; sunrise −0.833°. At 2026-12-08T21:30Z the computed lunar illumination is 0.018%, correctly shown as New Moon / <1%. The location is demonstration content. Exact astronomical behavior still belongs to the existing implementation.
