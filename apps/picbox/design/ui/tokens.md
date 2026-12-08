# PicWorks / 图片万能箱 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/picbox/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Utility Brutal workbench, distinct from SiteStamp’s camera. A heavy grid of six named tools, square action corners, strong byte numerals and lime action ink. The data signature is before/after byte bars driven by per-image results, repeated in compact form on Home. No ornament or generic card dashboard.

## Deliverables

- 01-home.png
- 01-home-dark.png
- 01-home-zh.png
- 02-tool-compress.png
- 03-tool-exif.png
- 04-tool-watermark.png
- 05-result.png
- 06-compare.png
- 07-settings.png
- 08-paywall.png
- 09-tool-resize-convert.png
- 10-tool-crop.png
- 11-watermark-style.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F2F2E9 | #24291F |
| paper | #FEFFF8 | #313A28 |
| ink | #252E20 | #F0F5DF |
| muted | #6A735F | #BCC7A7 |
| accent | #4D6F23 | #B7D98D |
| soft | #E5EDCE | #435436 |
| line | #D1D8C0 | #576745 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Familjen Grotesk**. Local file: fonts/FamiljenGrotesk[wght].ttf. Weights used: 400 Regular, 600 Semibold, 700 Bold. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/familjengrotesk/FamiljenGrotesk%5Bwght%5D.ttf); source blob SHA 1c03eb598e678759e94946e5bfc21729fbbf3214. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/familjengrotesk/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Familjen Grotesk | 34 / 38 | 700 |
| Section | Familjen Grotesk | 22 / 30 | 700 |
| Item title | Familjen Grotesk | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Bytes saved | Familjen Grotesk | 36 / 39 | 700, tabular |

## Shape and spacing

Exactly three application radii: **0 / 8 / 16 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: none; 2 pt grid rules and square tool/action edges. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Size bars animate from actual before to after in 280 ms; compare drag is immediate: 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home permits Pick photos first or any tool first. The six tiles are Compress, Resize & convert, HEIC→JPG shortcut, Crop & rotate, Remove EXIF/GPS and Watermark; More opens Settings. Last-batch bars and total saved are data, not invented progress.
- Compress retains quality/target-size methods, 500KB/1MB/2MB/custom, format choice and EXIF toggle. Free includes up to three images; the fourth is visibly gated, not silently lost. Target search lowers quality then dimensions; PNG is lossless, HEIC writes JPEG, WebP is Pro. Report a best-effort miss in plain words.
- EXIF removal previews which fields exist, removes the full metadata set, and writes new copies. It cannot erase a watermark burned into pixels. Do not promise selective per-field editing that the source does not implement.
- Watermark retains text, Single/Tiled placement, anchor, angle, margin, size, opacity, color, shadow, keep-EXIF (default off), Pro save/load presets. Logo selection is a brief-required design adaptation; the current source only implements text, so Logo requires implementation rather than being claimed available already.
- Added 09-resize-convert, 10-crop and 11-watermark-style expose functions beyond the short screen list: longest-side/percent/pixels, aspect-ratio lock, upscaling off, output/quality; ratios, 90° rotation, horizontal/vertical flips, reset and apply-to-all; watermark style and presets.
- Results show three full per-image before→after byte/dimension/format rows, a concrete fourth-file exclusion, save count and Share. Working files stay temporary until saved. Errors/cancel preserve completed successful outputs and explain unfinished files.
- Compare keeps swipe split, side-by-side toggle and pinch inspect. Settings retains temporary cleanup, Apache credits, Language/Privacy and purchase/help order.
- JPEG fills alpha white; PNG preserves alpha; iOS WebP cannot retain EXIF. The design must not offer HEIC as an output format when the current encoder cannot write it.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. Target-size best-effort warning and format-dependent quality controls are shown. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($4.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. The default 1080×1350 branded result card shows sizes saved without filenames, GPS or capture dates; explicit image Share exports the generated copies with the chosen metadata setting.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

assets/photo-demo.png is the same original AI-generated boathouse photograph used as allowed sample content; no source private photo was read. The comparison’s tiny blur treatment is a design illustration, not a measured codec-quality test. assets/batch-demo.json keeps the arithmetic consistent: 25.60→5.90MB, 19.70MB saved, rounded77%; each successful output is below the selected 2MB target. Source tool_board.dart, compress_screen.dart, resize_screen.dart, convert_screen.dart, crop_screen.dart, watermark_screen.dart and result_screen.dart were checked. The initial template advertised six different tools; these designs retain all their settings through reorganized entries. Brand #7CB342 appears in the icon, contrast-safe #4D6F23 controls in light UI.
