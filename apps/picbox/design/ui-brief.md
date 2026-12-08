# PicWorks / 图片万能箱 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
A batch image toolbox, offline: compress to a target size, resize and convert (HEIC→JPG, PNG, WebP), crop, remove EXIF and GPS, watermark. Shows the size saved per image.

## Who uses it
People emailing or uploading photos with size limits, sellers, privacy-minded users stripping location from photos before sharing.

## Identity for this app (do not borrow another app's)
- **Archetype**: Utility Brutal (different from SiteStamp): a workbench — bold labels, a grid you can scan, big numbers for bytes saved, no ornament.
- **Colour**: Lime around 88° (brand #7CB342) as the action colour; off-white and ink neutrals; strong black type on light.
- **Fonts**: Familjen Grotesk (OFL) for UI and numbers (tabular); system font for Chinese.
- **Corner radii (exactly three)**: 0 / 8 / 16
- **Signature graphic (real data, on the first screen)**: The size bar: for a batch, each image's before→after size as a bar, with the total saved ("−18.4 MB, −72 %") — on the result screen and in a compact form on home for the last batch.

## Screens to draw
- 01-home — the toolbox itself: pick photos first or pick a tool first, the six tools as a scannable grid (Compress to size, Resize & convert, HEIC to JPG, Crop, Remove EXIF/GPS, Watermark), last batch summary.
- 02-tool-compress — selected photos strip (4th+ locked on free), target size presets (500 KB / 1 MB / 2 MB / custom), format, Compress N photos button.
- 03-tool-exif — what each photo carries (GPS location, camera, date) and what will be removed; Remove from N photos.
- 04-tool-watermark — live preview of text/logo watermark with position, opacity, size.
- 05-result — the size bar, per-image rows (thumbnail, size/dimensions/format before→after, errors in plain words), Save to Photos (N), Share.
- 06-compare — swipe compare original vs result.
- 07-settings — Pro card, Language, Privacy policy, Clear temporary files, Rate this app, Restore purchases, About (Apache credit).
- 08-paywall — Pro: unlimited batch size, all tools. One-time $4.99 placeholder.

## Deliverables
Into `apps/picbox/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/picbox/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
