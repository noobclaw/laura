# Rootpass — design brief

**Who:** pipefitters and welders on site — gloves, sun glare, one hand, phone in a chest pocket.
**Feel:** a well-made tool, not a toy: steel-blue on near-white, numbers big and steady, no decoration that doesn't carry information.

## Rules
- **Answer first.** Every tool opens with a worked example already filled in, result visible without scrolling (TC_UX_01).
- **Numbers:** rounded system font, `.monospacedDigit()` so digits don't jump while typing; results ≥ 28 pt.
- **Colour:** accent #1F6FA8 (dark mode #4DB0F0); warn only for things that change a cut (invalid input, elbow not made, >12 sheets). Scrap area on templates is shaded, never coloured red.
- **Touch targets** ≥ 44 pt; tool chips scroll horizontally; primary action is a full-width button at thumb height.
- **Diagrams draw to scale** as values change (offset triangle, rolling box you can drag, template preview identical to the printed sheet).
- **Paper:** every printed sheet carries pipe-end edge note, scrap note, toe/heel or throat/heel labels, ◆ seam lines on both neighbouring pages, and a 2" check ruler.
- **Dynamic Type** up to accessibility sizes; no truncated labels in any of the 10 languages (checked in CI tours en/es/zh-Hant/ja/de).
- **Icon:** pipe end with a glowing root bead — reads at 29 pt.

## Not doing
Skeuomorphic steel textures, splash animations, onboarding carousels, ads.
