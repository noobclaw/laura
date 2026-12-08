# AstroPile / 星野叠加 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Aligns a burst of night-sky photos on the stars and stacks them into one cleaner image (average or median), reporting frame by frame what lined up and why a frame was dropped. On-device.

## Who uses it
Phone and camera astrophotographers shooting the Milky Way or star fields who want less noise without a desktop app.

## Identity for this app (do not borrow another app's)
- **Archetype**: Darkroom — a photographic lab: neutral greys, precise data, the image is the hero.
- **Colour**: Neutral silver-graphite with one cool cyan accent around 200° (unused by the other apps); never pure black.
- **Fonts**: Big Shoulders Display (OFL) for headings; tabular figures for frame data (ISO, shutter, residuals); system font for Chinese.
- **Corner radii (exactly three)**: 2 / 8 / 16
- **Signature graphic (real data, on the first screen)**: The frame strip: one tick per frame showing alignment residual and whether it was kept or dropped (with the reason), filling in live during the run and summarising the result.

## Screens to draw
- 01-home — the job itself: pick photos to stack, how many frames the free tier stacks, what happens (find stars, line up, stack) in one compact line, recent result if any.
- 02-frames — selected frames: summary (N frames · resolution · temporary space), frame list with thumbnail, ISO · shutter, reference frame badge, warnings; stacking mode Average / Median (Pro); working resolution Full / Half; Stack photos button.
- 03-running — progress (aligning frame i/N, combining, exporting), the frame strip filling live with residuals and failures, Stop.
- 04-result — preview (tap for full screen), three stretch sliders, stacking report (used N, dropped M with reasons), Save to Photos, Share, Stack again.
- 05-report — the per-frame table expanded.
- 06-settings — Pro card, Language, Privacy policy, Clear temporary files, Rate this app, Restore purchases, About (with open-source credits).
- 07-paywall — Pro: up to 32 frames (free: 6), median stacking. One-time $3.99 placeholder.

## Deliverables
Into `apps/astropile/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/astropile/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
