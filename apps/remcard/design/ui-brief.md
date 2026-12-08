# Remcard / 记得 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Offline spaced-repetition flashcards. FSRS schedules every card; import CSV/TSV and Anki .apkg; no account, no network.

## Who uses it
Students and language learners who want Anki-level scheduling without Anki's complexity, on their phone, privately.

## Identity for this app (do not borrow another app's)
- **Archetype**: Soft Tactile — cards you can almost pick up: soft depth, generous padding, calm.
- **Colour**: Teal around 174° (brand #00897B). Warm off-white paper, not pure white; dark mode deep green-grey, not black.
- **Fonts**: Nunito (OFL) for display and numbers (tabular figures); system font for body and all Chinese.
- **Corner radii (exactly three)**: 10 / 20 / 28
- **Signature graphic (real data, on the first screen)**: A deck stack: the cards due today drawn as a physical stack whose height is the real due count, with a thin arc showing predicted recall (FSRS retention, e.g. 90 %). It sits at the top of home and shrinks as you review.

## Screens to draw
- 01-home — today: total due across decks (the signature stack), list of decks with due/total counts, primary button "Review 23 cards" in the thumb zone, add-deck and import entries. Settings reachable but not a gear in a title bar.
- 02-review-question — one card front, progress (12 left), tap anywhere to reveal.
- 03-review-answer — front + back, the four grades Again / Hard / Good / Easy, each with its next interval ("10 min", "1 d", "3 d", "15 d").
- 04-review-done — session summary: cards reviewed, time, what is due tomorrow; back to decks.
- 05-deck — deck detail: name, due chip, Start review, card list (front / back preview, next due), add card.
- 06-card-edit — front and back fields, save; keyboard up.
- 07-import — import sheet: pick CSV/TSV or .apkg, preview of parsed cards ("120 cards, 3 skipped"), name the deck.
- 08-settings — Pro card, Language, Privacy policy, target retention slider (80–97 %), How spaced repetition works, Rate this app, Restore purchases, About.
- 09-paywall — Pro: unlimited decks (free: 2); cards are unlimited in both. One-time $4.99 placeholder.

## Deliverables
Into `apps/remcard/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/remcard/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
