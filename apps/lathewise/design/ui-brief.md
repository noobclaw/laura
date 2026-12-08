# Lathewise UI redesign — brief for Codex

## Task
Redesign the look of **Lathewise / 车工宝**, an iPhone app for CNC lathe turners (tangent points, nose-radius compensation, G-code programs, threads, shop tools). The app works and is native SwiftUI; we want it to look like a premium, precise instrument.

**Deliver design files only, do not edit any `.swift` file** — Claude implements the design in code, so two people editing the same Swift files would collide.

Current screens (look at them first): `apps/lathewise/design/current/` (zh-Hans and en screenshots from CI).

## What to draw (iPhone 6.7", 1290 × 2796, light mode; plus screen 1 in dark mode)
1. **Profile / 切点** (home): part drawing on a dark "control screen" plate, OD/ID switch, nose-radius compensation, element cards (each with type menu, X/Z fields, corner R/C chips), results table (# · X · Z · G01/G02 R), primary "Generate program" button.
2. **Program**: the G-code listing (copy / share), roughing passes drawn.
3. **Threads / 螺纹**: thread type chips (metric, UNC/UNF, pipe G/R, NPT, Tr, worm), size picker, a big readout of major / pitch / minor Ø with tolerance limits, infeed table, Generate program.
4. **Tools / 工具** grid: 15 tools (taper, grooving, dovetail, ellipse & parabola, knurling, oil groove, deep-hole drilling, fits ISO 286, right triangle, any triangle, across corners, weight, speed & feed, roughness, G/M codes, tip numbers). Each tool: icon + title + one-line subtitle.
5. **One tool page** (e.g. Taper): inputs, results, "programming points" card.
6. **Paywall**: 车工宝 Pro, one-time ¥28, feature list, Unlock / Restore.
7. **Component sheet**: number field (idle / focused / invalid), chips (selected / idle), segmented switch, primary / secondary buttons, card, result row, warning notice, Pro badge, tab bar, section header — with exact sizes, radii, colours, fonts.

## Direction
- Who: machinists at the machine — oily fingers, glare, quick glances. Big, calm numbers; tap targets ≥ 44 pt.
- Feel: precise measuring instrument (think high-end calipers / a modern CNC control), not a toy, not a generic form app.
- Keep the brand: graphite drawing plate (#14191C), chalk-white line work, **one** accent coolant-teal (#0E8F80 light / #34D1BE dark), amber #F4B04A only for the tool path. You may refine neutrals, spacing, typography and depth.
- Numbers: SF Pro Rounded or SF Mono, tabular digits. Chinese UI text must look good (PingFang).
- No skeuomorphic metal textures, no gradients everywhere, no stock illustrations.

## Output
- PNG mockups in `apps/lathewise/design/ui/` named `01-profile.png`, `02-program.png`, `03-threads.png`, `04-tools.png`, `05-tool-taper.png`, `06-paywall.png`, `07-components.png`, `01-profile-dark.png`. Chinese (简体) text on the screens.
- `apps/lathewise/design/ui/tokens.md`: colours (light + dark hex), font sizes/weights, corner radii, spacing scale, shadows.
- Commit to branch `app/lathewise` with an English commit message; don't touch any other file.
