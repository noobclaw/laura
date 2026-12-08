# PixelLift / 离线老照片修复 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/photolift/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Print-lab Darkroom. Warm neutral greys, wide Syne titles and small pink-magenta controls. The photograph occupies the working surface, while the split slider and rectangular 100% loupe carry the signature. No big pink hero, decorative pixel confetti or neon.

## Deliverables

- 01-home.png
- 01-home-dark.png
- 01-home-zh.png
- 02-setup.png
- 03-processing.png
- 04-result.png
- 05-settings.png
- 06-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F3F0EC | #282426 |
| paper | #FCFAF7 | #373033 |
| ink | #332D30 | #F4EEF1 |
| muted | #7A7077 | #C3B4BD |
| accent | #B8265B | #F2A0BC |
| soft | #F2E2E9 | #503744 |
| line | #DFD5DA | #604852 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Syne**. Local file: fonts/Syne[wght].ttf. Weights used: 400 Regular, 600 Semibold, 700 Bold. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/syne/Syne%5Bwght%5D.ttf); source blob SHA af1814d0f4d9d4302b57c9b0f5aab4c85847479a. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/syne/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Syne | 34 / 38 | 700 |
| Section | Syne | 22 / 30 | 700 |
| Item title | Syne | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Restoration heading | Syne | 32 / 39 | 700, tabular |

## Shape and spacing

Exactly three application radii: **6 / 14 / 28 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: loupe x0 y2 blur6 #332D3033; other image surfaces none. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Before/after split follows input immediately; loupe 120 ms; tile progress from actual engine callbacks: 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home → Choose a photo → Setup, with compact free quota, recent results, before/after split and loupe already shown for the last result. More opens Settings.
- Setup retains 2× / 4× (Pro), Off/Light/Strong denoise, output dimensions and estimated time. Free is 3 photos per local day at 2×; Pro unlocks 4×, unlimited daily runs and removes the corner tag. All gates explain Pro before a store action.
- Processing names reading/enhancing tile n/N/saving, progress and remaining-time estimate. Cancel cleans unfinished output and leaves the original untouched.
- Result retains split compare, 100% loupe/zoom, actual engine/scale/denoise/output/time, Save, Share, Delete and restore another. Copy in source Photos is not removed when deleting an app restoration.
- AI-unavailable or load-failed engine states offer Retry or clearly labeled basic resize. The existing fallback must never be called AI restoration; source engine labels remain authoritative. Android-only Vulkan acceleration is not shown on these iPhone screens; it remains an implementation setting on Android.
- Settings keeps default denoise and count/MB history cleanup, with confirmation stating app source/result copies only, Photos unchanged; standard Pro/Language/Privacy/rating/restore/about order.
- Permission refusal and save/share failure use a concrete Notice and a retry/settings route. Daily quota updates on the device’s day boundary, not on a server.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. AI-unavailable fallback and scale/denoise selection states are explicit. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($6.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. The default app-branded 1080×1350 comparison image omits source filename, EXIF/GPS and capture dates; full result sharing remains a deliberate action.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

assets/boathouse-demo.png is original generated photographic content made with built-in imagegen on 2026-12-08, with no identifiable people or third-party photograph rights. The before side is a CSS preview treatment and the after side is the original generated asset, used to communicate the comparison interaction; no Real-ESRGAN job was executed and this design does not claim measured restoration quality. 800×600 → 1600×1200 and 7/12 tiles are coherent illustrative job metadata. Source native_upscaler.dart/upscaler.dart require truthful engine labeling; pro.dart also retains the free corner-tag rule. Brand #E0407A is used in the icon; controls use contrast-safe #B8265B.
