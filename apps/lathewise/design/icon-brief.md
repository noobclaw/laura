# Lathewise app icon — brief for Codex

## Task
Draw the App Store icon for **Lathewise** (中文名「车工宝」), an iPhone tool for CNC lathe turners: it solves the tangent points of a turned profile, does tool-nose radius compensation, and writes G71/G70 programs.

Deliver **3 different directions**, then the chosen one as the final file.

## The idea to show
The app's signature is a **turned part's profile with a glowing tangent point** — the spot where a straight diameter flows into a corner radius. A turner recognises this from the control screen and from every drawing they read.
Directions to explore:
1. A shiny turned steel part (stepped shaft, 3/4 view) with one smooth fillet; a single bright teal dot sits exactly on the tangent point, with a thin teal tool-path line following the contour just outside it.
2. A lathe insert (rhombic 80° carbide tip, nose radius visible) touching a curved profile at one glowing point; dark graphite background.
3. Flat, bold mark: the upper half of a stepped shaft drawn as one thick chalk-white line with a quarter-circle fillet and a teal dot at the tangent point, over a dark graphite plate with a faint grid (like a CNC control screen) — but bolder and cleaner than the current placeholder.

## Style
- Modern iOS icon: simple, bold, readable at 29 pt (Settings) and 60 pt (home screen). One main shape, no small details.
- Colours: graphite / near-black background (#101417 → #1B2226), brushed steel greys for metal, **one** accent: coolant teal #34D1BE (glow allowed). A touch of warm amber #F4B04A is allowed only for a tool path, if it helps.
- Light from top-left, soft shading, no heavy noise or photo texture.
- Fill the whole square edge to edge. **No** rounded corners drawn in (iOS adds the mask), no border, no drop shadow outside the shape.

## Do not
- No text, letters, numbers, "G71", or the word "Lathewise".
- No wrench / gear / hard-hat / calculator-keypad clichés, no chuck jaws close-up.
- No transparency, no alpha channel.
- No likeness to any existing app's icon or to a machine-tool maker's logo.

## Output (final)
- `apps/lathewise/Lathewise/Assets.xcassets/AppIcon.appiconset/icon-1024.png`, overwrite the existing file.
- 1024 × 1024 px, PNG, sRGB, **RGB with no alpha channel**.
- Also save the 3 drafts to `apps/lathewise/design/icon-drafts/` (`a.png`, `b.png`, `c.png`) so we can compare.
- Commit to branch `app/lathewise` with an English commit message; don't touch other files.
