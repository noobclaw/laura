# Daybird / 倒数日 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/daycount/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Paper calendar. Cream stationery, quiet coral ink, perforated tear-off paper and printed tabular numerals. The pinned calendar block is the real date difference: 31 Dec minus 8 Dec 2026 = 23 days. Future entries are soonest-first after pinned items; past entries follow. No other app uses this calendar structure.

## Deliverables

- 01-home.png
- 01-home-dark.png
- 01-home-zh.png
- 02-detail.png
- 03-edit.png
- 04-widgets.png
- 05-share-image.png
- 06-settings.png
- 07-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F6F0E5 | #272420 |
| paper | #FFFBF1 | #34302A |
| ink | #322E2B | #FAF1DF |
| muted | #74695F | #C2B6A4 |
| accent | #AD393B | #F08E87 |
| soft | #F2DAD3 | #513632 |
| line | #DFD4C4 | #554A40 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Young Serif**. Local file: fonts/YoungSerif-Regular.ttf. Weights used: 400 Regular (titles); system SF Mono 400/500 for tabular day numerals. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/youngserif/YoungSerif-Regular.ttf); source blob SHA 689af2a720c43310ef5490562b37a2c41d655bb2. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/youngserif/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Young Serif | 34 / 38 | 700 |
| Section | Young Serif | 22 / 30 | 700 |
| Item title | Young Serif | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Calendar day count | Young Serif | SF Mono 142 / 164 | 700, tabular |

## Shape and spacing

Exactly three application radii: **4 / 12 / 20 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: calendar x0 y6 blur0 background, x0 y7 blur0 separator; other cards none; dark same low-contrast paper edge. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Calendar tear / date rollover (280 ms; no fake confetti): 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home shows pinned Iceland trip, then Design exam (10 days), Mum’s birthday (35 days, yearly), and moved home (47 days since 22 Oct). Add a day is the main thumb-zone action; widget entry stays visible.
- Detail keeps target date + weekday, note, yearly status, pin/unpin, edit/delete and Share. Deleting states the day title and offers a destructive confirmation; all other edits can be undone.
- Edit retains title, calendar, repeat, pin, user-selected emoji mark, eight-color palette and note. Emoji are user content, not UI icons. Free colors remain selectable; locked colors lead to Pro before replacing the selection.
- Widgets show small one-day and medium two-day layouts in light/dark. Refresh widget is available here and in Settings.
- Share preview is a phone screen; share-card-1080x1350.png is the actual standalone share design. Note is hidden by default.
- Home More opens Settings, not a default gear/title bar. Settings follows required Pro → Language → Privacy → widget refresh → Rate → Restore → About order.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($1.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. A standalone 1080 × 1350 card is included. User notes stay out unless enabled.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

The brief allows event-specific eight-color accents. Brand coral #E7625F is retained for marks/icon; controls use contrast-safe coral #AD393B on cream. Young Serif has proportional figures, so changing day counts use system SF Mono with tabular digits. The app-specific $1.99 placeholder takes precedence over the master README’s generic $3.99 example.
