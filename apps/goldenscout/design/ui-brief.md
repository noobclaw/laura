# GoldenScout / 天光规划器 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Plans the light for a shoot: golden hour, blue hour, sunrise and sunset with compass bearings, sun and moon direction and altitude, moon phase — for any saved spot and (Pro) any date. Fully offline.

## Who uses it
Photographers and filmmakers planning when and where to shoot.

## Identity for this app (do not borrow another app's)
- **Archetype**: Instrument — a precise optical instrument / sundial: fine scales, engraved ticks, a single warm light.
- **Colour**: Amber around 37° (brand #F5A623) for golden hour only; blue hour uses a muted slate blue band; warm grey neutrals. Dark mode is primary-quality (used at dawn).
- **Fonts**: Sora (OFL) for display; tabular figures for all times and angles; system font for Chinese.
- **Corner radii (exactly three)**: 4 / 12 / 22
- **Signature graphic (real data, on the first screen)**: A 24-hour sun dial: a ring with night, blue hour, golden hour and day bands for the selected date and place, the current sun position on it, and the sunrise/sunset bearings as ticks — computed from the real ephemeris.

## Screens to draw
- 01-today — the dial, the next event big ("Golden hour in 1 h 12 min · 16:41"), times list (blue hour AM, sunrise + bearing, golden hour AM/PM, solar noon + max altitude, sunset + bearing, blue hour PM), moon phase; place name; works with no network.
- 02-compass — hold-up compass mode: sun and moon direction and altitude now and at sunset, aligned to where the phone points.
- 03-plan — choose any date (strip + calendar), the same dial for that day, and a multi-day table (next 7 days golden hour times).
- 04-spots — current location, saved shooting spots list, add a spot by name + coordinates or from the current position.
- 05-share-image — 1080 × 1350 share card: place, date, golden hour and sunset times, dial.
- 06-settings — Pro card, Language, Privacy policy, Rate this app, Restore purchases, About.
- 07-paywall — Pro: any date, unlimited saved spots, full moon details. One-time $3.99 placeholder.

## Deliverables
Into `apps/goldenscout/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/goldenscout/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
