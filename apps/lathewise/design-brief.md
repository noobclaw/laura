# Lathewise / 车工宝 — design brief

**Who:** CNC lathe operators at the machine — oily fingers, phone on the guard or in a pocket, checking a number before they key it in. Apprentices and vocational students learning manual programming.
**Feel:** a precise instrument. Dark "plate" drawing area like a control screen, teal accent, numbers big and calm. Trust comes from seeing the geometry, not from decoration.

## Rules
- **Answer first.** Cold start shows a solved profile (drawing + tangent-point table) without scrolling (TC_UX_01).
- **Show the geometry.** Every result is drawn: profile in white, tangent points teal, tip path dashed, roughing passes as thin lines. The table node numbers match the drawing.
- **Numbers:** `.monospacedDigit()`, 3 decimals by default (setting: 2–4); X shown as diameter everywhere the machinist would key it.
- **Colour:** accent #0E8F80 (dark #34D1BE); plate #10161A; warnings amber only for things that change a cut (tool too big, not in table, untested dialect).
- **Errors say what to change** ("nose R 1.5 is bigger than the concave R 1.0 — use a smaller insert"), never a silent wrong number.
- **Programs** are monospaced, copyable in one tap, with a one-line safety note (dry-run / single block).
- **Touch targets** ≥ 44 pt; element cards are reorderable; corner chips 尖 / R / C.
- **10 languages**, no truncation (CI tours zh-Hans/en/zh-Hant/ja/de).
- **Icon:** a turned profile with a glowing tangent point — reads at 29 pt.

## Not doing
Login, cloud, ads, subscription, onboarding carousels, skeuomorphic metal.
