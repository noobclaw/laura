# Rootpass app icon — brief for Codex

## Task
Draw the App Store icon for **Rootpass** (中文名「管匠」), an iPhone tool for pipefitters and welders: offset calculator + 1:1 printable pipe cutting templates (fish-mouth / saddle / miter).

Deliver **3 different directions**, then the chosen one as the final file.

## The idea to show
The app's signature is a **fish-mouth (cope) cut**: the saddle-shaped curved end of a pipe that fits onto another pipe. Show that shape — it's what a fitter recognises instantly and what no generic calculator icon has.
Good directions to explore:
1. A single steel pipe seen at 3/4 angle, its end cut in a clean fish-mouth curve, a thin glowing weld-root line along the curve.
2. Two pipes meeting at a 90° tee, the joint traced by one bright line (the "root pass").
3. Flat, bold mark: the fish-mouth curve drawn as one thick line over a pipe outline, like a layout template, with a small square/ruler tick.

## Style
- Modern iOS icon: simple, bold, readable at 29 pt (Settings) and 60 pt (home screen). One main shape, no small details.
- Colours: deep steel-blue background (around #0F3554 → #1F6FA8 gradient), brushed-steel greys for metal, **one** warm accent for the weld/root line (orange-amber #FF9A3C → #FFD27A glow).
- Light coming from top-left, soft shading, no heavy noise or photo texture.
- Fill the whole square edge to edge. **No** rounded corners drawn in (iOS adds the mask), no border, no drop shadow outside the shape.

## Do not
- No text, letters, numbers or the word "Rootpass".
- No wrench/hammer/hard-hat/calculator-keypad clichés.
- No transparency, no alpha channel.
- No likeness to any existing app's icon or brand logo.

## Output (final)
- `apps/rootpass/Rootpass/Assets.xcassets/AppIcon.appiconset/icon-1024.png`, overwrite the existing file.
- 1024 × 1024 px, PNG, sRGB, **RGB with no alpha channel**.
- Also save the 3 drafts to `apps/rootpass/design/icon-drafts/` (`a.png`, `b.png`, `c.png`) so we can compare.
- Commit to branch `app/rootpass` with an English commit message; don't touch other files.
