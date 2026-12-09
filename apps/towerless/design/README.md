# Towerless design handoff

2026-12-10 · branch app/towerless.

## Contents

- ui/: 14 named PNGs, including two light screens and the Simplified Chinese transmitting screen; tokens.md is the implementation specification.
- icon-drafts/a.png: generic watch with three rising radio arcs.
- icon-drafts/b.png: point transmitter with ripples forming a clock.
- icon-drafts/c.png: circular square-wave pulse train, selected.
- ../Towerless/Assets.xcassets/AppIcon.appiconset/icon-1024.png: selected C, 1024 × 1024, RGB with embedded sRGB, no alpha, no baked rounded corners.
- prompts.md: original prompts and targeted revisions for reproducibility.

The UI brief names 13 English/light/component PNGs and additionally requests 01-transmit-on-zh.png; all 14 are included.

## Icon decision

Selected by Codex for this handoff: **C / pulse ring**. Its strong, uncluttered outline survives small sizes and links directly to the time-code strip and square envelope in the app. A is immediately recognisable but closer to a generic clock/radio symbol; B tells the signal story well but relies on finer ripples. All three remain available for review. This is a design recommendation, not a claim of prior user selection.

All icon artwork and UI mockups were generated with the built-in image_gen tool; no fallback API or code-drawn icon was used. Native outputs are retained outside Git by the tool. Export processing only normalises canvas dimensions, PNG encoding and RGB/sRGB; it does not redraw the icon.

## Implementation handoff

The source PLAN and briefs are unchanged. tokens.md records Codex adaptations, including brighter dark secondary text and darker light accent for contrast.
The PNGs communicate hierarchy, composition and visual states; the exact component dimensions, colours and 60-cell pulse geometry in tokens.md are authoritative for implementation. Generative raster details are not validated time-code fixtures.
The diagrams use generic watches and contain no watch-brand logos. Brand names in Guide are informational article labels.
The one-time price is a design placeholder; load the actual display price from StoreKit.
The result requires user confirmation; the app cannot infer radio reception from a running waveform.

## Verification scope

Verify all exports open, have the required dimensions, and carry RGB pixels with embedded sRGB. Inspect the dark/light states, six station rows, watch empty state, English/Chinese content, purchase links and settings order.
Design-token contrast: dark primary/background 16.84:1, dark secondary/surface 6.83:1, light accent/white 4.68:1, light secondary/background 5.80:1.
These are token calculations, not a claim that model-rendered pixels exactly reproduce the hex values.

This is a design-only delivery: no Swift source, build, simulator run, purchase flow or hardware transmission test is part of the changes.
