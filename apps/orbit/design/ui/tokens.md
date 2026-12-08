# Orbit / 卫星过境 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/orbit/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Nocturne observing console, the only app using a blue-graphite night palette. Exo 2 technical numerals and actual sampled sky tracks form the identity. The first screen is a sky dome with elevation rings and a real rise/peak/set curve; solid blue is sunlit, grey dashed is shadow. No neon, purple glow or decorative space illustration.

## Deliverables

- 01-passes.png
- 01-home-dark.png
- 01-home-zh.png
- 02-pass.png
- 03-align.png
- 04-targets.png
- 05-update-data.png
- 06-site.png
- 07-settings.png
- 08-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F0F3F7 | #17212C |
| paper | #FBFDFF | #202D3B |
| ink | #233042 | #EEF3F9 |
| muted | #637086 | #B2C0D1 |
| accent | #285DD1 | #9BB8FF |
| soft | #E3EBFA | #2B405A |
| line | #D1DBE7 | #3C5067 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Exo 2**. Local file: fonts/Exo2[wght].ttf. Weights used: 400 Regular, 600 Semibold, 700 Bold. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/exo2/Exo2%5Bwght%5D.ttf); source blob SHA 9cb20188a07687580312d2099e6c79ca8ecb7b58. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/exo2/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Exo 2 | 34 / 38 | 700 |
| Section | Exo 2 | 22 / 30 | 700 |
| Item title | Exo 2 | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Time until rise | Exo 2 | 32 / 38 | 700, tabular |

## Shape and spacing

Exactly three application radii: **8 / 16 / 26 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: none; night surfaces separate with blue-grey value differences and thin rules. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Sky-track / pointing target updates (actual pass samples; no idle orbital loop): 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home → Open pass & pointing in one tap. Share and site switch are visible; More opens Settings. Hero is the next visible ISS pass after the snapshot time. Subsequent passes retain peak, duration and visible/not-visible status.
- Pass detail has a full dome, rise/peak/set times/azimuth/elevation, sunlit/dark-sky explanation, sample table entry, Point me and Add reminder. Reminders request notification permission at that action, not launch.
- Pointing displays current azimuth/elevation and phone attitude; aligned state adds a check plus label. With no sensors retain text compass directions. A future preview must be labeled preview, not live.
- Catalogue keeps eight featured free targets plus Pro full catalogue; each target exposes orbital age and accuracy. Unknown brightness is not invented.
- TLE paste checks each two-line set and checksum, shows 42 updated / one failed, keeps prior valid data for failures, permits retry, and copies the source URL. No implicit network fetch is added.
- Observing site supports GPS, manual latitude/longitude, optional declination, saved-site selection. Out-of-range or invalid inputs receive field errors.
- Settings retains daylight-pass filter and forecast window, with the standard Language/Privacy and purchase/help order. Pro adds full catalogue, longer forecasts and import.
- The first-screen and detail curves use the identical track samples. Shadowed intervals are not advertised as visible just because the satellite is above the horizon.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. Visible/shadow/stale data states include wording and line patterns. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($3.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. The 1080×1350 observing card includes target, date, sky track and peak, but omits exact observing-site coordinates by default.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

assets/pass-sample.json contains the actual computed samples. The historical demonstration session is 2 Sep 2026 in London (BST, UTC+1), because the repository’s bundled TLE epochs are 1 Sep 2026; no fresh December data was fabricated. ISS rise 03:49:40Z (04:49:40 BST), peak 03:54:50Z at 43.04°, set from samples. Hero countdown uses snapshot 04:31 BST → 18m40s. Track computed with SGP4 2.25 WGS72, WGS84 observer and the repository astro.dart frame/shadow/magnitude formulas. Source TLE lines are included in the JSON. Blue solid samples are sunlit, not necessarily the entire pass. Future live implementation still uses the project’s own propagator. Sample size is 10 seconds; do not treat screenshot times as a current prediction.
