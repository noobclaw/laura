# Orbit / 卫星过境 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Predicts when satellites (ISS, Tiangong, Hubble, Starlink trains…) pass over your spot, where to look and whether they will be visible — offline from bundled orbital elements, with a guided pointing view.

## Who uses it
Stargazers, parents showing kids the ISS, amateur astronomers, satellite photographers.

## Identity for this app (do not borrow another app's)
- **Archetype**: Nocturne — the only app in the family allowed the night palette: an observing session, eyes adapted to the dark. Avoid neon glow and purple; think a planetarium console, red-light friendly.
- **Colour**: Blue around 223° (brand #2F6BFF) for tracks; deep blue-graphite night background (not pure black, not navy-purple); an optional red-light mode for dark-adapted eyes.
- **Fonts**: Exo 2 (OFL) for display; tabular figures for countdowns, times, azimuth and elevation; system font for Chinese.
- **Corner radii (exactly three)**: 8 / 16 / 26
- **Signature graphic (real data, on the first screen)**: The sky dome: horizon circle, elevation rings, compass points, and the real pass track from rise to set with peak marked — on the home hero for the next pass, and full-size on the detail.

## Screens to draw
- 01-passes — next visible pass hero (countdown, target, "NW → SE, max 62°", brightness/visibility badge, sky dome), then passes grouped by day, each with a mini arc, time, peak, duration, visible or not.
- 02-pass — detail: full sky dome with track, table of rise / peak / set (time, azimuth, elevation), visibility explanation (sunlit, observer in darkness), Point me button, add reminder.
- 03-align — pointing view: big compass with the target's current azimuth and elevation, phone attitude, highlight when aligned; text fallback without sensors.
- 04-targets — catalogue: featured first (ISS, Tiangong, Hubble), each with orbital-data age and accuracy grade; Pro lock; Update orbital data entry.
- 05-update-data — paste TLE text, parse summary ("42 updated, 1 failed: bad checksum"), copy source URL.
- 06-site — observing site: use GPS, enter coordinates, saved sites.
- 07-settings — Pro card, Language, Privacy policy, include passes in daylight, forecast window, Rate this app, Restore purchases, About.
- 08-paywall — Pro: full catalogue, longer forecast window, imported orbital data. One-time $3.99 placeholder.

## Deliverables
Into `apps/orbit/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/orbit/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
