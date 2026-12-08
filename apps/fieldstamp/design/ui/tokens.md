# SiteStamp / 定位水印相机 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/fieldstamp/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Rugged Utility Brutal: hard-edged field framing, strong graphite type, near-white panels and signal green only. The first screen is the camera and a live stamp band with GPS accuracy and a real bearing ruler. No decorative camera hero or soft marketing card.

## Deliverables

- 01-camera.png
- 01-home-dark.png
- 01-home-zh.png
- 02-photo-burned.png
- 03-gallery.png
- 04-select-export.png
- 05-photo.png
- 06-report.png
- 07-projects.png
- 08-settings.png
- 09-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F2F4EF | #1B211C |
| paper | #FEFFFA | #28302A |
| ink | #19241C | #F3F7EF |
| muted | #5C695E | #BAC7B8 |
| accent | #2E7D32 | #8DCB7F |
| soft | #E5EEE0 | #334B32 |
| line | #CCD5C9 | #4A5A49 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Archivo + Archivo Narrow**. Local file: fonts/Archivo[wdth,wght].ttf. Weights used: Archivo 400/600/700; Archivo Narrow 400/500/600 for sensor data. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/archivo/Archivo%5Bwdth%2Cwght%5D.ttf); source blob SHA cc64253d36665a5ca0d6719cdf1e32b3de453b51. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/archivo/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Archivo + Archivo Narrow | 34 / 38 | 700 |
| Section | Archivo + Archivo Narrow | 22 / 30 | 700 |
| Item title | Archivo + Archivo Narrow | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Stamp sensor data | Archivo + Archivo Narrow | Archivo Narrow 17 / 20 | 700, tabular |

## Shape and spacing

Exactly three application radii: **2 / 6 / 12 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: none in the camera/gallery; report paper x0 y3 blur10 #19241C14. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Compass tick ruler and GPS fix update (180 ms, actual sensor values): 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Camera is available at launch: project switch/new project, viewfinder, live GPS/altitude/bearing/time stamp, shutter, flash, last-photo thumbnail → Gallery. More opens Settings and projects. Project selection is the current capture context.
- The 520 pt viewfinder uses a backed stamp band that remains legible on light/dark areas. English watermark labels stay fixed even in Chinese UI, as required. ±4 m is a sample fix, not a live measurement. If accuracy is unknown, show Searching/unavailable instead of fabricated coordinates.
- Burned-photo screen shows the actual pixel stamp. Gallery groups by capture day with time/bearing captions; Select exposes Share, PDF, CSV and Delete. Free export gates explain Pro before purchase, never discard selected photos.
- Photo detail retains full metadata, note editing, Share and Delete. Projects list supports switch/new/rename/delete; deleting identifies both project and photo count; keep at least one project.
- PDF template preserves the source exporter’s one-photo-per-page behavior with project heading, photo, full data and note. CSV retains file, project, timestamp, latitude, longitude, altitude_m, accuracy_m, heading_deg and note.
- Settings retains decimal/DMS selection (DMS Pro), altitude unit, stamp explanation, standard Language/Privacy and purchase/help entries. Free tier has one project and a small corner tag; Pro removes the tag, not the evidentiary stamp.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. The live stamp band, stable GPS and searching/unavailable states are included. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($6.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. The ordinary branded 1080×1350 summary hides exact location and stamped-photo pixels by default; explicitly choosing Share original stamped photo / PDF / CSV includes the captured data. Never pretend a metadata-only removal can erase already burned-in GPS pixels.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

Original generated photo: assets/bridge-inspection.png, produced with built-in imagegen for this design on 2026-12-08; no people, logos or third-party photo rights. The six thumbnail examples are different view crops of this single demonstration asset, not claims of six real inspections. Both Google Fonts families and their OFL license are bundled in fonts/. Source functions: watermark.dart, sensors.dart, export.dart and fieldstamp_tool.dart. The source export is one photo per PDF page; it remains so here. No photos are written to a real user gallery by this task.

Second font: fonts/ArchivoNarrow[wght].ttf, from https://github.com/google/fonts/tree/main/ofl/archivonarrow (blob fe2841165eed7f8c0ccb31a3e8d51ac340f2c87a), with its original license in fonts/ArchivoNarrow-OFL.txt.

Final selection-mode layout: thumbnails compact to 146 pt high so all visible captions clear the bottom export dock. Normal Gallery thumbnails remain 180 pt.
