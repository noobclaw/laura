# Towerless app icon — brief for Codex

## Task
Draw the App Store icon for **Towerless** (中文名「电波校时」): an iPhone app that sends a long-wave time signal from the phone speaker so a radio-controlled watch can set itself without reaching the real radio tower.

Deliver **3 different directions**, then the chosen one as the final file. Use an image model with your own prompts (as in the other tool-app icon briefs), not code-drawn vector art.

## The idea to show
"The tower is in your pocket": time arriving by radio waves without a tower. Directions to explore:
1. A watch face (generic analog, no brand) with its second hand, and **three concentric arcs of signal waves** rising from below it in signal yellow, as if coming from the phone underneath.
2. A tiny glowing **radio mast reduced to a single bright dot** with yellow ripples, over a dark graphite square; the ripples form the outline of a clock face.
3. A bold, flat mark: a **square-wave pulse train** (the real time-code shape: short and long pulses) curving around into a circle like a clock bezel, with one pulse highlighted.

## Style
- Modern iOS icon: simple, bold, readable at 29 pt and 60 pt. One main shape.
- Colours: near-black graphite background (#0E1013 → #1A1E24), **one** accent: signal yellow (hue ≈ 55°, around #E6D84A, glow allowed), warm off-white #F3F1E8 for secondary line work.
- Light from top-left, soft depth; no photo texture, no noise.
- Fill the whole square edge to edge. **No** rounded corners drawn in, no border, no outer drop shadow.

## Do not
- No text, letters, numbers, station names (WWVB, JJY…), or the word "Towerless".
- No real watch brand shapes or logos (no G-Shock bezel, no Casio/Citizen/Seiko marks), no Wi-Fi symbol, no cell-tower lattice cliché, no lightning bolts.
- No teal or blue (other apps of ours use them).
- No transparency / alpha channel.
- No likeness to existing apps' icons (Clock Wave, WatchWave, TimeWave, Atomic Sync).

## Output (final)
- `apps/towerless/Towerless/Assets.xcassets/AppIcon.appiconset/icon-1024.png` — 1024 × 1024 px, PNG, sRGB, **RGB without alpha**.
- The 3 drafts in `apps/towerless/design/icon-drafts/` (`a.png`, `b.png`, `c.png`).
- Commit to branch `app/towerless` with an English commit message; touch nothing else.
