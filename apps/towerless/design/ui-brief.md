# Towerless UI — brief for Codex

## Task
Design the UI of **Towerless** (中文名「电波校时」), a new iPhone app that turns the phone speaker into a tiny long-wave time transmitter so a radio-controlled ("atomic") watch or clock that can't hear its real station can sync in a few minutes. Stations: WWVB (US, 60 kHz), JJY (Japan, 40 / 60 kHz), DCF77 (Germany, 77.5 kHz), MSF (UK, 60 kHz), BPC (China, 68.5 kHz).

**Deliver design files only, do not create or edit any `.swift` file** — Claude implements the design in SwiftUI. Read `apps/towerless/PLAN.md` (sections 5, 6, 6.1, 7, 10–12) first; it has the features, flows and a wireframe.

## What to draw (iPhone 6.7", 1290 × 2796; **dark mode first**, plus screens 1 and 6 in light mode)
1. **Transmit (home screen = the tool itself)**: big time being sent (in the watch's time zone) with date and zone label; station pill (e.g. "JJY · 60 kHz ▾"); the **time-code strip** — 60 cells for the current minute, each cell drawn as its real pulse (short / long / marker), the current second highlighted, light labels under groups (min · hour · day · year); a live **carrier envelope waveform** under it; accuracy line ("+12 ms vs network time"); the **placement coach card** (illustration of a watch face-down on the bottom speaker, step text, 1:30 countdown, "Rotate 90°" hint); one huge round **Start / Stop** button in the thumb zone; gear (settings) top-left or top-right; share button top-right; tab bar: Transmit · My Watches · Guide.
   - Draw it in two states: **idle** and **transmitting** (button turns into Stop with a progress ring for the minute; waveform active).
2. **Station picker** sheet: 6 rows (WWVB, JJY 40, JJY 60, DCF77, MSF, BPC) with frequency, country/region, the time zone it sends, and a "Recommended for your region" tag.
3. **My Watches**: watch cards (name, station, time-zone override, best position, last synced "3 days ago", a tiny success/fail history dots row), "Add watch" button; empty state with one sample card.
4. **Synced! result screen**: big check, "Synced in 3 min 12 s", station, transmit mode, position used, buttons: Save to watch · Share · Done.
5. **Guide**: list of articles (How to start manual receive — Casio / Citizen / Seiko / clocks; Placement; Which stations can my watch hear; Why Bluetooth doesn't work; Hearing safety).
6. **Paywall**: "Towerless Pro", one-time purchase, feature list (watch time-zone override, auto-rotating transmit modes, unlimited watches & history, sync reminders, lock-screen countdown), price placeholder "$2.99 · one-time", Unlock / Restore purchases / Privacy link.
7. **Settings**: Pro card on top, then Language (first row), Privacy Policy (second row), Time source, Watch time zone, Transmit mode, Hearing reminder, Rate Towerless, Send feedback, Restore purchases, Version.
8. **Share card** 1080 × 1350: station + frequency, "Synced in 3 min", the time-code strip as the hero graphic, "Synced with Towerless".
9. **Component sheet**: station pill, time-code cell (0 / 1 / marker, idle / current), waveform, round start/stop button (idle / transmitting / disabled), coach card, warning banner (Bluetooth output), list row, toggle row, Pro badge, tab bar, primary/secondary buttons — with exact sizes, radii, colours, fonts.

## Direction
- Who: watch owners at a desk or bedside, often at night, holding the watch on the phone with one hand. Big calm numbers, tap targets ≥ 44 pt, one main action.
- Feel: a precise little **radio transmitter / instrument panel** — think a high-end shortwave receiver's display or an atomic-clock lab readout — not a generic settings form, not a toy.
- Colour: accent **signal yellow, hue ≈ 55°** (start from #E6D84A on dark; a darker #A8961A on light backgrounds for contrast). Background near-black graphite #0E1013, surface #171A1F, ink #F3F1E8, secondary text #7C8590. **One** accent only; a muted red only for warnings. You may refine values.
- Type: numbers and the time code in **SF Mono** (tabular); suggest a display face for the title/time if it helps (OFL licence, say which). Chinese text must look good (PingFang).
- The time-code strip and the envelope waveform are the signature — they show real data, make them beautiful.
- Must not look like our other apps: not teal (Lathewise), not blue (Orbit), not a card list.
- No brand logos of Casio / Citizen / Seiko etc. in any drawing; draw a generic watch.

## Output
- PNG mockups in `apps/towerless/design/ui/`: `01-transmit-idle.png`, `01-transmit-on.png`, `02-stations.png`, `03-watches.png`, `03-watches-empty.png`, `04-synced.png`, `05-guide.png`, `06-paywall.png`, `07-settings.png`, `08-share-card.png`, `09-components.png`, `01-transmit-idle-light.png`, `06-paywall-light.png`. Screens in **English**; also `01-transmit-on-zh.png` in 简体中文.
- `apps/towerless/design/ui/tokens.md`: colours (dark + light hex), font sizes/weights, corner radii, spacing scale, the time-code cell geometry, waveform stroke widths, shadows.
- Commit to branch `app/towerless` with an English commit message; touch nothing outside `apps/towerless/design/`.
