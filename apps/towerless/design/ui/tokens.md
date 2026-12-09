# Towerless — design tokens

Design handoff · 2026-12-10 · iOS 17+ · dark first.
Source requirements: ../ui-brief.md, ../icon-brief.md and ../../PLAN.md.
These specifications are Codex design decisions; the source briefs remain unchanged.

## Canvas and hierarchy

- Screens: 1290 × 2796 px; reference layout 430 × 932 pt, @3x.
- Share export: 1080 × 1350 px; no status bar, navigation or personal name by default.
- Content inset 24 pt; compact panel inset 16 pt. Safe top 62 pt, safe bottom 34 pt.
- Header 44 pt; bottom tabs 56 pt above the bottom safe area. Three equal-width tabs: Transmit / My Watches / Guide.
- Home: header → watch-zone time → station → time-code instrument → placement coach → circular action → tabs. Main action stays in the lower 60%.
- At larger accessibility sizes, use vertical scrolling and retain a reachable action; do not shrink type or clip translated text.
- PNGs are visual mockups, not screenshots from an implemented app. Exact tokens and protocol-driven geometry below take precedence over raster approximations.

## Semantic colours

| Token | Dark | Light | Usage |
|---|---|---|---|
| background | #0E1013 | #F7F6F1 | Full screen |
| surface | #171A1F | #FFFFFF | Instrument and grouped controls |
| ink | #F3F1E8 | #15171A | Primary text |
| secondary | #9AA3AE | #59616B | Supporting text; brighter than brief's starting grey |
| divider | #30353D | #D5D8DC | Non-text hairlines |
| accent | #E6D84A | #84740C | Selection, waveform and actions |
| onAccent | #0E1013 | #FFFFFF | Filled action labels |
| accentSubtle | #292A1B | #EEE9CD | Selected quiet surface |
| warning | #E8978F | #943B32 | Route/hearing warnings only |
| warningSurface | #30201F | #F7E8E5 | Warning banner background |
| disabledInk | #747B85 | #747A82 | Disabled controls only |

One yellow hue family, no teal/blue. Accent dark is approximately 55°.
Light accent is deliberately darker than #A8961A so white button text and small accent text remain readable.
Body text must achieve 4.5:1; interactive outlines and meaningful graphics 3:1.
Never distinguish success/failure solely by colour: filled dot + check versus hollow dot + cross and a summary label.
Do not use disabledInk for ordinary metadata.

## Typography

| Role | Face | Size / line height (pt) | Weight |
|---|---|---|---|
| Watch-zone time | SF Mono, tabular | 56 / 64 | Semibold 600 |
| Result headline | System sans | 36 / 44 | Bold 700 |
| Page title | System sans | 28 / 34 | Semibold 600 |
| Action label | System sans | 20 / 26 | Semibold 600 |
| Row title | System sans | 16 / 22 | Semibold 600 |
| Body | System sans | 16 / 24 | Regular 400 |
| Supporting | System sans | 14 / 20 | Regular 400 |
| Instrument label | SF Mono | 12 / 16 | Medium 500 |
| Micro legend | SF Mono | 11 / 14 | Regular 400 |
| Accuracy / countdown | SF Mono, tabular | 14 / 20 | Medium 500 |

Recommended optional Latin display face: **Sora SemiBold (600)** for the Towerless wordmark and page titles only; keep clocks in SF Mono and body text native. This handoff does not bundle or claim to render an installed Sora font.
Sora is OFL 1.1; primary source checked 2026-12-10: [project](https://github.com/sora-xor/sora-font), [licence](https://github.com/sora-xor/sora-font/blob/master/OFL.txt).
If adopted during implementation, bundle only weight 600 and retain OFL.txt. Do not redistribute Apple's system fonts.
CJK: PingFang SC for Simplified Chinese; native language fallback for other scripts. Wordmark may stay Towerless; the supplied Chinese screen uses 电波校时 as requested.
Allow 1.6× English expansion in labels. Never truncate time zone or station frequency.

## Shape, spacing and strokes

- Spacing scale: 4, 8, 12, 16, 24, 32, 40, 48, 64 pt; base 8 pt.
- Three surface radii: 8 pt compact, 14 pt panels/buttons, 28 pt sheets.
- Circles/capsules use half their height; these are semantic shapes, not extra surface-radius tokens.
- Divider 1/3 pt at @3x; ordinary icon 1.5 pt; waveform 2 pt; active minute ring 3 pt.
- System icons 20–24 pt inside a minimum 44 × 44 pt hit target.
- Shadows: none on cards, controls or home instrument. Modal only: black at 24%, y 8 pt, blur 24 pt.
- Modal scrim: black 56%; no background blur required.

## Component geometry

| Component | Dimensions in pt | Geometry / behaviour |
|---|---|---|
| Station pill | min 168 × 44 | Capsule, 16 pt horizontal inset, 8 pt label/chevron gap |
| Primary/secondary button | full available width × 52 | r14, min hit height 44 |
| Start/Stop | 136 × 136 | True circle, 3 pt ring outside 6 pt inset |
| Disabled Start | 136 × 136 | divider fill, disabledInk, no ring animation |
| Coach | available width × min 128 | r14, inset 16, illustration ~112 × 76, text flexible |
| Station row | min 76 high | Country, frequency, zone; recommended badge adds 20 |
| Standard list row | min 52 high | Label/value with 12 pt gap, flexible text |
| Toggle row | min 52 high | Native 51 × 31 toggle inside 44 high target |
| Warning banner | min 64 high | r14, inset 16, warning glyph + reason + action |
| Pro badge | min 28 × 18 | r8, 1 pt accent border, 10 pt semibold |
| Watch card | available width × min 216 | r14; named watch, station/zone/position/history, action |

Start: filled accent, onAccent play glyph. Transmitting: surface centre, square stop glyph, minute ring.
At second 7, elapsed fraction is 7/60 and yellow sweep is 42° clockwise from 12 o'clock; never show an almost full ring.
Reset ring on the next frame boundary. Ring denotes the current minute, not estimated time to success.
The coach countdown is independent (90 seconds). On idle it previews the next 1:30 step and does not run.

## Time-code strip and waveform

Use the encoder's actual 60 symbols and level schedule; never generate random bars in the app.
Reference strip width 360 pt inside a 382 pt content area, centred; one-second cell pitch 6 pt.
Each cell has a 5 pt drawable pulse area and a 1 pt separator; total 60 × 6 = 360 pt. Scale pitch with available width while keeping all 60 cells visible.
Pulse tile height 24 pt, common baseline, 1 pt current-cell outline; short/long width encodes duration, not an invented audio spectrum.
Idle: secondary pulses at 50% opacity; transmitting: past pulses ink, future secondary, current accent plus outline.
Use fixed marker ticks and group labels from the selected station's schema. “min / hour / day / year” are overview labels, not a claim that every protocol has identical contiguous groups.
Large accessibility view may offer a textual current-symbol inspector rather than enlarging the 60 tiles beyond the screen.

JJY reference: 0 = high carrier for 0.8 s, 1 = 0.5 s, marker = 0.2 s. At a 5 pt drawable width these are 4 / 2.5 / 1 pt. Markers remain identifiable with the outline/legend.
Primary source checked 2026-12-10: [NICT JJY signal](https://www.nict.go.jp/en/sts/jjy_signal.html).
Other stations must use their own encoder schedule; do not reuse JJY symbol semantics.
The PNG strips illustrate visual treatment; they are not validated radio-encoding fixtures or a substitute for encoder tests.

Waveform: 360 × 72 pt plot, 8 pt grid, 2 pt stroke, square joins, no glow.
Show the AM envelope, not the ultrasonic carrier cycles. Draw level changes from the same clock and level schedule as audio output.
Idle is a flat baseline. During transmission, auto-scroll a recent 6-second window; annotate that window when labels are present.
Time is in the watch's selected zone; accuracy is a signed measured offset versus the named source, never a promise that the watch has synced.
Offline state: “System time · network unavailable”; hide the stale accuracy claim.
No waveform animation or countdown implies success. “My watch synced” explicitly records the user's confirmation.

## States, routes and motion

- On first Start: one hearing reminder, then transmit; no automatic start on purchase, error or close.
- Bluetooth/AirPlay banner: “Bluetooth output” / “Use the iPhone speaker or wired audio.” Actions “Use iPhone speaker” and “Continue anyway”. This is a route warning, not a Pro gate.
- Station sheet lists all six stations for free. Station time zones follow station rules; DST-bearing zones update dynamically.
- Free saves one watch; adding a second opens Pro. Empty state contains an EXAMPLE card, never a fabricated saved watch.
- Settings order is Pro → Language → Privacy Policy → remaining controls.
- Pro price is a visual placeholder only; production renders the StoreKit display price. Restore and Privacy Policy remain reachable.
- Lock-screen transmission is free. Pro adds a countdown Live Activity; it does not unlock background audio.
- Share: personal name hidden by default; sharing is free. Export uses the session's real station and duration.
- press 120 ms; small 200 ms; state 300 ms; sheet 400 ms. Easing: (0.23,1,0.32,1) or sheet (0.32,0.72,0,1).
- Start raises a flat envelope into its first real pulse. Reduce Motion: static strip with current-cell highlight; no scrolling or pulsing.
- Haptics: medium Start/Stop; light frame boundary; rigid coach rotation prompt. One haptic per event.
- VoiceOver: announce time with zone, station, source/offset and current symbol; don't announce all 60 cells every second.

## Deliverable inventory

14 PNGs: the brief's 13 named English/light/component exports plus 01-transmit-on-zh.png.
Screens are 1290 × 2796 except 08-share-card.png (1080 × 1350).
See ../README.md for icon selection, generation provenance and verification scope.
