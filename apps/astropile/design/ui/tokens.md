# AstroPile / 星野叠加 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/astropile/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Neutral Darkroom. Silver/graphite surfaces keep the image central; cool cyan #14749A (dark #83C8DE) is only for actionable status and residual ticks. Tall Big Shoulders headings, sharp 2/8/16 corners and a per-frame residual strip distinguish this lab from Orbit’s night sky console. The strip is generated from actual report values/states, not a random progress animation.

## Deliverables

- 01-home.png
- 01-home-dark.png
- 01-home-zh.png
- 02-frames.png
- 03-running.png
- 04-result.png
- 05-report.png
- 06-settings.png
- 07-paywall.png
- 08-capture.png
- 09-calibration.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F0F1F0 | #232729 |
| paper | #FAFBFA | #303638 |
| ink | #252B2E | #F1F4F2 |
| muted | #687279 | #B4C0C3 |
| accent | #14749A | #83C8DE |
| soft | #DDECF0 | #324A53 |
| line | #CCD4D6 | #4A5B61 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Big Shoulders Display**. Local file: fonts/BigShouldersDisplay[wght].ttf. Weights used: 500 Medium, 600 Semibold, 700 Bold. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/bigshouldersdisplay/BigShouldersDisplay%5Bwght%5D.ttf); source blob SHA abb8c8d40a9824c48e206dd293a2aa2e1dd692f7. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/bigshouldersdisplay/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Big Shoulders Display | 34 / 38 | 700 |
| Section | Big Shoulders Display | 22 / 30 | 700 |
| Item title | Big Shoulders Display | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Job stage / frame count | Big Shoulders Display | 43 / 46 | 700, tabular |

## Shape and spacing

Exactly three application radii: **2 / 8 / 16 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: none; photographic preview uses a neutral backing, not gradients. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Per-frame residual tick appearance (180 ms) and processing progress: 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home is an existing job/result with frame strip and the Pick photos action; capture-burst entry remains visible. Free stacks 6, Pro 32; report and star trails remain free.
- Frames page preserves include/exclude, tap-to-reference, size/exposure warnings, Average/Median/Kappa-sigma/Star trails, Full/Half and optional calibration. A mismatched frame cannot be selected. Exposure differences warn without silently excluding.
- Running shows Find stars → Align → Combine/export, actual frame i/N, residuals and plain-language rejection reasons. Stop returns to selection and cleans unfinished scratch files; originals are not changed.
- Result keeps full-screen preview, three existing tone sliders (Black point, Brightness, Saturation), Reset to auto, report, Save to Photos, Share and stack again. Export is full resolution, not preview size.
- Expanded report keeps stars detected/matched, RMS, reference, failure reason, shift/rotation, FWHM/ovality and score. Star trails explicitly show not-aligned fields instead of misleading zeros.
- Added 08-capture and 09-calibration preserve functions found in source beyond the short brief: 2–32-frame burst with focus/exposure locking, Keep originals toggle, source-library fallback, Pro dark/flat selection and clear controls. Camera permission is requested at capture. No manual long-exposure promise is added.
- Calibration validates pixel dimensions and explains skipped/unreadable/cap-excess files; lights and calibration sets remain distinct.
- Settings retains scratch clear, credits, Language/Privacy and purchase/help paths. Pro adds 32 frames, median, Kappa-sigma, calibration; one purchase, no subscription.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. The per-frame strip includes reference, residual, dropped and pending states. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($3.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. Export the full-resolution result through the existing system share path; branded 1080×1350 summary omits capture metadata and location by default.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

assets/star-field-demo.png is original photographic sample content generated with built-in imagegen for this design (2026-12-08); no terrain, people, trademarks or third-party photo license. The sample report values [reference, .38, .42, dropped, .51, .34] are consistent illustrative job data, not a claim that a real camera burst was processed in this design task. Source models.dart, engine/stack.dart, frames_screen.dart, result_screen.dart and capture_screen.dart define the retained advanced functions. The source image is stored only as a design asset; no runtime model or processing pipeline was changed.
