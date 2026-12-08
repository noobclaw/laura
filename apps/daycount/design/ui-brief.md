# Daybird / 倒数日 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Counts days until (or since) the days that matter: trips, birthdays, anniversaries, exams. Yearly repeats roll over; pinned day shows in a home-screen widget.

## Who uses it
People who keep a few important dates in mind and like seeing them on the home screen.

## Identity for this app (do not borrow another app's)
- **Archetype**: Paper — a desk calendar and stationery: printed numerals, perforations, ink colours, quiet texture.
- **Colour**: Coral around 1° (brand #E7625F) as the ink accent; cream paper background; each day keeps its own user-chosen colour from an 8-colour palette (coral, orange, amber, green, blue, violet, pink, slate).
- **Fonts**: Young Serif (OFL) for titles and the big day numbers if its figures can be set tabular; otherwise pair a tabular-figure face of your choice (not on the banned list). System font for body and Chinese.
- **Corner radii (exactly three)**: 4 / 12 / 20
- **Signature graphic (real data, on the first screen)**: A tear-off calendar block for the next day: the big number of days, flipping (or tearing) when the date changes, coloured in that day's colour.

## Screens to draw
- 01-home — the next or pinned day as the signature block at top ("23 days until Iceland trip"), then the other days sorted: future soonest first, then past ("47 days since"), pinned first. Add-a-day button in the thumb zone.
- 02-detail — one day: huge count, target date + weekday, yearly or not, note, pin / edit / delete; share button that makes a share image.
- 03-edit — title, date picker, repeats yearly, pin, symbol (the user picks an emoji as the day's mark — this is content, keep it), colour, note.
- 04-widgets — home-screen widgets: small (one day) and medium (two days), light and dark.
- 05-share-image — the 1080 × 1350 share card for one day.
- 06-settings — Pro card, Language, Privacy policy, Refresh widget, Rate this app, Restore purchases, About.
- 07-paywall — Pro: unlimited days (free: 5) and all colours. One-time $1.99 placeholder.

## Deliverables
Into `apps/daycount/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/daycount/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
