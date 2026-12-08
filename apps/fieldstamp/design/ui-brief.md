# SiteStamp / 定位水印相机 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
A camera that burns GPS coordinates, altitude, bearing, time and project name into each photo at the moment of capture; photos grouped by project; PDF report and CSV export.

## Who uses it
Field workers: inspectors, surveyors, contractors, insurance adjusters, farmers — anyone who must prove where and when a photo was taken.

## Identity for this app (do not borrow another app's)
- **Archetype**: Utility Brutal — rugged field equipment: hard edges, high-contrast data, nothing decorative, readable in sunlight with gloves.
- **Colour**: Green around 122° (brand #2E7D32) as a signal colour only; near-white and graphite neutrals; high contrast. Dark mode is the camera's natural home.
- **Fonts**: Archivo and Archivo Narrow (OFL) for UI and data; tabular figures for every coordinate and time; system font for Chinese.
- **Corner radii (exactly three)**: 2 / 6 / 12
- **Signature graphic (real data, on the first screen)**: The live stamp band over the viewfinder: coordinates, altitude, bearing with a compass tick ruler and accuracy, updating in real time — exactly what will be burned into the photo.

## Screens to draw
- 01-camera — project bar (switch / new project), viewfinder with the live stamp band, big shutter in the thumb zone, last-photo thumbnail, flash; GPS fix state (searching / ±4 m).
- 02-photo-burned — how the burned-in watermark looks on a real photo (design the watermark itself: legible on bright and dark photos, fixed English labels).
- 03-gallery — photos grouped by day within the project, each with time and bearing; count.
- 04-select-export — multi-select mode: Share, PDF report, CSV, Delete.
- 05-photo — detail: large photo, metadata list (lat/lon, altitude, bearing, accuracy, time), note, share, delete.
- 06-report — one page of the PDF report (photo + metadata + note per row, project header).
- 07-projects — projects list with photo counts; rename/delete.
- 08-settings — Pro card, Language, Privacy policy, Coordinate format (decimal / DMS), Altitude unit, How the stamp works, Rate this app, Restore purchases, About.
- 09-paywall — Pro: no corner tag on photos, PDF/CSV reports, unlimited projects. One-time $6.99 placeholder.

## Deliverables
Into `apps/fieldstamp/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/fieldstamp/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
