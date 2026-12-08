# PixelLift / 离线老照片修复 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Upscales old, small or blurry photos 2× or 4× with an on-device AI model (Real-ESRGAN), with optional denoise; shows before/after; nothing is uploaded.

## Who uses it
People restoring family photos and scans, sellers enlarging product pictures, anyone with a small blurry image.

## Identity for this app (do not borrow another app's)
- **Archetype**: Darkroom — a print lab: the photograph is the hero, tools are quiet and precise.
- **Colour**: Pink-magenta around 335° (brand #E0407A) as a small accent; warm neutral greys; dark mode first-class.
- **Fonts**: Syne (OFL) for display; tabular figures for sizes, megapixels and times; system font for Chinese.
- **Corner radii (exactly three)**: 6 / 14 / 28
- **Signature graphic (real data, on the first screen)**: The before/after loupe: a split slider over the real photo plus a magnifier showing original pixels next to restored detail at 100 %.

## Screens to draw
- 01-home — pick a photo (the job itself), today's free quota (e.g. 3 per day) shown compactly, recent restorations grid.
- 02-setup — chosen photo with its size, scale 2× / 4× (4× Pro), denoise Off / Light / Strong, output size and estimated time, Restore photo button.
- 03-processing — progress with stage (reading, enhancing tile n/N, saving), time remaining, Cancel.
- 04-result — before/after split + loupe, zoom, info (scale, denoise, size, time), Save to Photos, Share, Delete.
- 05-settings — Pro card, Language, Privacy policy, Default denoise, Clear restorations (count, MB), Rate this app, Restore purchases, About.
- 06-paywall — Pro: 4× upscaling, no daily limit. One-time $6.99 placeholder.
- Use photos you are allowed to use (your own or public domain) and avoid identifiable people; an old landscape, building or pet works.

## Deliverables
Into `apps/photolift/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/photolift/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
