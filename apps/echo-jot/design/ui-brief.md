# EchoJot / 回声笔记 — UX redesign brief for Codex

Read `design/codex-redesign-2026-12/README.md` first (deliverables, rules, banned list).

## What the app does
Offline dictation: talk and the text appears as you speak, on-device (Apple's on-device recognizer, or a bundled Whisper model that transcribes after you stop). Notes stay on the phone.

## Who uses it
People who think out loud: meeting notes, ideas while walking, journaling, lecture notes — who do not want audio sent to a server.

## Identity for this app (do not borrow another app's)
- **Archetype**: Editorial — a well-set notebook: typographic, generous margins, text is the hero, ink on paper.
- **Colour**: Violet around 258° (brand #7C4DFF) used sparingly as the ink of the live cursor and record state; warm paper light mode; dark mode charcoal, not navy.
- **Fonts**: Newsreader (OFL) for note titles and the live text; tabular digits for timers and word counts; system font for UI and Chinese.
- **Corner radii (exactly three)**: 6 / 12 / 24
- **Signature graphic (real data, on the first screen)**: The live line: while you speak, a thin waveform drawn from the real microphone level runs along the baseline and settles into the words as they are recognised. Idle, it is a calm line waiting at the bottom of home.

## Screens to draw
- 01-home — notes as an editorial timeline (title = first sentence, 2-line excerpt, duration · words · time), search when there are many notes, and the dictation panel docked at the bottom with a big record button and the engine/language shown small.
- 02-dictating — live text growing, the signature live line, timer, word count, Stop. Shows which engine (On-device / Whisper offline) and language.
- 03-note — note detail: editable text, created time, duration, language, copy / share / delete; autosaves.
- 04-engine — sheet to choose engine (System on-device recognizer vs Whisper offline) and language, with one line each on accuracy, speed and privacy.
- 05-missing-language — state when the device has no on-device language pack: what to download where, Check again, Use Whisper offline instead.
- 06-settings — Pro card, Language, Privacy policy, How offline dictation works, Export all notes, Transcription engine, Dictation language, Rate this app, Restore purchases, About.
- 07-paywall — Pro: unlimited notes (free: 30) and export everything at once. One-time $4.99 placeholder.

## Deliverables
Into `apps/echo-jot/design/ui/` (see `design/codex-redesign-2026-12/README.md` for sizes and rules):
- `NN-<screen>.png` for every screen above (English, light mode, realistic content)
- `01-home-dark.png`, `01-home-zh.png`
- `components.png`, `tokens.md`, `icon-1024.png`

Current look (keep every function, change everything about how it looks and flows): `apps/echo-jot/design/current/`.
Do not edit code. Commit to branch `design/redesign-2026-12`.
