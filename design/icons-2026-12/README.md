# New App Store icons for the 10 tool apps — brief for Codex (2026-12-09)

The owner's verdict on the current icons (the `icon-1024.png` files from the December redesign): **too ugly**. They read as generic flat clip-art: one centred pictogram on a pale square, thin strokes, no depth, no light, nothing you would remember after scrolling past it. Redraw all ten.

## The bar

Think of icons that look **made by a craftsman, not assembled from an icon font**: Halide, Darkroom, Things, Carrot Weather, Flighty, Mercury Weather, Procreate, Pixelmator Photo, Apple's own Camera / Weather / Clock. What they share:
- **One bold, simple silhouette** that fills 60–75 % of the canvas — recognisable as a black blob at 29 px.
- **Material and light**: a believable surface (enamel, paper, glass, brushed metal, anodised aluminium, ceramic, film), a single consistent light from the top, soft contact shadow, subtle specular edge. Not glossy 2010 skeuomorphism; quiet, modern dimensionality.
- **A rich background**, not a flat pastel: a deep or saturated field with a gentle tonal gradient, vignette or texture (grain, paper fibre, brushed lines).
- **One idea per icon.** No text, no letters, no numbers that need reading, no UI screenshots, no tiny details that vanish at 60 px.
- Distinct from each other at a glance on one home screen (silhouette, colour and value all differ).

Banned: thin outline/line-icon style; a white pictogram on a pastel square; generic "image" mountain + sun glyph; map pin on a camera; stacked layers glyph; calendar-with-rings clip-art; emoji; neon glow; purple-blue gradients; any Apple / Google / Adobe trademark shape; copying a competitor's icon (Remini, Snapseed, SleepCycle, SnoreLab, Star Walk, Sky Guide, Heads Up!, Countdown apps).

## Per app (keep the brand hue so the icon matches the app; everything else is open)

| App | Folder | Brand colours (from `design/ui/tokens.md`) | Ideas to start from (pick, combine or beat them) |
|---|---|---|---|
| Remcard — offline flashcards (spaced repetition) | `apps/remcard` | teal ~#0E7C70, warm paper #FFFEF9 | a fanned stack of thick tactile index cards on teal felt, the top card's corner lifting; or a single card with a curved "memory" arc embossed |
| Daybird — countdown to the days that matter | `apps/daycount` | coral ~#E5605A, cream #FFFBF1 | a tear-off desk calendar block, the top sheet curling off, a small coral bird perched on it; paper texture, perforation |
| EchoJot — offline dictation, talk → text | `apps/echo-jot` | violet ~#7B4BE0 on warm paper | a fountain-pen nib whose ink line turns into a sound wave; or a microphone grille made of text lines on cream paper |
| SiteStamp — camera that stamps GPS/bearing/time | `apps/fieldstamp` | field green #2E7D32, dark #19241C | a rugged camera body / lens ring with a compass bezel and a crosshair, matte green rubberised material, hi-vis detail |
| GoldenScout — golden & blue hour planner | `apps/goldenscout` | warm sun orange ~#F2A12B, instrument greys | a brass sundial / sun compass disc at golden hour, warm low light raking across engraved ticks |
| Orbit — satellite pass predictor | `apps/orbit` | night blue #17212C, accent #285DD1 / #9BB8FF | a deep night-sky dome with one bright satellite arc crossing it and a tiny glint at the peak; star field; no neon |
| AstroPile — stacks night-sky bursts into one clean photo | `apps/astropile` | darkroom grey, accent #14749A | several translucent glass plates / film frames slightly offset, aligning into one sharp star field; Milky Way texture |
| AutoSnore — overnight snore recorder | `apps/autosnore` | plum #84369B, soft lilac | a plush pillow under a crescent moon with a soft sound-wave ridge; velvety night material, gentle |
| PixelLift — on-device AI photo restoration | `apps/photolift` | magenta/pink #D63384-ish accent, warm darkroom neutrals | an old deckled-edge photo print, half faded/blurry and half crisp, split by a glowing vertical line; or a loupe over a vintage portrait print |
| PicWorks — compress / convert / crop / strip EXIF / watermark | `apps/picbox` | lime action ink ~#8BC34A, dark olive #252E20 | a heavy toolbox / multitool made of photo frames; or a photo being pressed in a vice to a smaller size; workshop materials |

## What to deliver (per app)

Into `apps/<app>/design/icon/`:
1. `A.png`, `B.png`, `C.png` — **three different concepts**, each 1024 × 1024 PNG, RGB, **no transparency, no rounded corners baked in** (iOS masks it).
2. `preview.png` — the three concepts side by side, each shown at 1024, 180, 120 and 60 px, on a light and on a dark iPhone home-screen background, with the iOS corner mask applied, so the owner can pick.
3. For each concept, the layered sources for iOS 26 Liquid Glass / dark / tinted icons: `A-background.png` and `A-foreground.png` (1024, foreground on transparent), and `A-dark.png` (the dark-appearance variant). Same for B and C.

Also put one `design/icons-2026-12/all-preview.png` with all thirty concepts in a grid (app name above each row), at 180 px with the corner mask.

Do not edit any code, `Assets.xcassets`, `pubspec.yaml` or Android `res/` — Claude wires the chosen icons into both platforms after the owner picks. Commit to branch **`design/icons-2026-12`** (from `main`), English commit messages, one commit per app is fine.

## Self-check before committing (do it, don't assume it)
- Shrink every concept to 60 px and to a 29 px black silhouette: is it still the same idea? If not, simplify.
- Put all ten chosen-looking concepts in one row: does any pair look like siblings from a template? Change one.
- Would a stranger say "that looks expensive"? If the answer is "it looks like a free icon pack", redo it.

## How to make the pictures

The December icons were drawn as code (SVG / canvas) — that is why they came out as flat clip-art. **Do not draw these icons with code.** Use an image-generation model (e.g. `gpt-image-1` / the image tool in ChatGPT or Codex) with the prompts below, then clean up: crop to exactly 1024 × 1024, remove any rounded corners or drop shadow outside the square, make sure there is no text, and check the 60 px / 29 px silhouette test. Generate several takes per prompt and keep the best three different concepts.

Shared suffix for every prompt:
> premium iOS app icon, full-bleed square 1024x1024, no rounded corners, no text, no letters, single bold centered subject filling 70% of the frame, soft studio light from the top, subtle depth and soft contact shadow, refined materials, rich tonal background with gentle gradient and fine grain, modern minimal dimensional style like Halide or Flighty, crisp edges, readable at small size

| App | Prompt (prepend to the shared suffix) |
|---|---|
| Remcard | a small stack of thick cream index cards fanned slightly on deep teal felt, the top card's corner gently lifting, one thin embossed teal arc on the top card |
| Daybird | a cream tear-off desk calendar block with its top sheet curling away, a small stylised coral bird perched on top, warm coral background, paper texture and perforation |
| EchoJot | a fountain-pen nib in violet enamel whose ink line flows out and becomes a smooth sound wave on warm off-white paper |
| SiteStamp | a rugged matte dark-green camera lens ring with a compass bezel and a small crosshair in the glass, rubberised texture, high-visibility lime detail, olive background |
| GoldenScout | a brass sun-compass disc with engraved hour ticks lit by low warm golden-hour light, long soft shadow from the gnomon, warm sand-to-amber background |
| Orbit | a dark navy night-sky dome with faint stars and one elegant bright arc of a satellite pass crossing it, a tiny white glint at the top of the arc, deep blue background, no neon |
| AstroPile | three slightly offset translucent glass photo plates of a star field converging into one sharp plate, cool teal-grey darkroom background, subtle Milky Way texture |
| AutoSnore | a soft plush lilac pillow under a small crescent moon, a gentle sound-wave ridge drawn across the pillow, velvety plum night background, calm and cosy |
| PixelLift | a vintage deckled-edge photo print of an anonymous silhouette, left half faded and blurry, right half crisp and vivid, a thin glowing magenta vertical line splitting them, warm grey darkroom background |
| PicWorks | a sturdy workshop vice gently squeezing a stack of photo prints into a smaller neat stack, lime-green vice jaws, dark olive workbench background |
