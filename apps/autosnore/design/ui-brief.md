# AutoSnore / 鼾声记录 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Listens overnight on the phone, detects snoring locally and gives a morning report: duration, snore count, snore index, loudest moment, a 0–100 score and a night-long loudness timeline. No audio is kept.

## Who uses it
People (and partners of people) who snore and want to know how much and whether changes help.

## Identity for this app (do not borrow another app's)
- **Archetype**: Soft Tactile with a dim night mode: pillow-soft shapes, low glare at night, gentle in the morning.
- **Colour**: Purple around 290° (brand #8E24AA), muted; the recording screen is near-black warm grey with very low brightness UI; morning report in soft light mode.
- **Fonts**: Lexend (OFL) for display and numbers (tabular); system font for Chinese.
- **Corner radii (exactly three)**: 14 / 24 / pill (999)
- **Signature graphic (real data, on the first screen)**: The night timeline: the whole night's loudness as a soft ridge line, snore episodes marked, the loudest moment pinned — the hero of the morning report and a mini version on home.

## Screens to draw
- 01-home — start recording (big, thumb zone), last night's report summary with mini timeline, history list (free keeps 3 nights).
- 02-recording — dim: elapsed time, live sound level, snore count so far, Stop; reminder to plug in; screen stays on.
- 03-report — morning report: score dial 0–100, duration, snore count, snore index, loudest moment, night timeline, event list (time, length, loudness).
- 04-trends — Pro: snore index across nights (bar or line), compare weeks.
- 05-history — all nights list.
- 06-settings — Pro card, Language, Privacy policy, Sensitivity, How detection works, Export CSV (Pro), Rate this app, Restore purchases, About.
- 07-paywall — Pro: unlimited history, trends, CSV export. One-time $3.99 placeholder.

## Deliverables
Into `apps/autosnore/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/autosnore/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
