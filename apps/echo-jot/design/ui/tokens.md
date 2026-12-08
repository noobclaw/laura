# EchoJot / 回声笔记 · UX redesign

2026-12-08 · Design-only handoff · 440 × 956 pt, exported at 3× to 1320 × 2868 px. Icon: 1024 × 1024, sRGB RGB, no alpha, no outer rounded mask.

## Source and scope

Source requirements: repository design/codex-redesign-2026-12/README.md and apps/echo-jot/design/ui-brief.md. All current screenshot files in design/current were inspected before design. These original source files are unchanged. Layouts, navigation, graphics, components and tokens below are this redesign's adaptations. No Dart, Swift, pubspec or build files changed.

Editorial notebook. Text is the hero: Newsreader titles and transcription, broad warm-paper margins and restrained violet. Notes form a typographic timeline, not cards. The docked live line is generated from actual microphone levels; it is flat while idle and settles into recognized words while dictating. No decorative waveform or looping pulsing mascot.

## Deliverables

- 01-home.png
- 01-home-dark.png
- 01-home-zh.png
- 02-dictating.png
- 03-note.png
- 04-engine.png
- 05-missing-language.png
- 06-settings.png
- 07-paywall.png
- components.png
- icon-1024.png
- fonts/: the exact Google Fonts display font and its OFL license.

## Color tokens

| Token | Light | Dark |
| --- | --- | --- |
| bg | #F7F4EE | #262327 |
| paper | #FFFDF8 | #302C32 |
| ink | #2C292D | #F7F0F6 |
| muted | #746D76 | #BFB3C0 |
| accent | #6940CD | #BAA3E8 |
| soft | #EDE6F7 | #44384F |
| line | #DED8DF | #524655 |

The saturated accent is reserved for the primary action, selection, and data marks: below 10% of the screen. Pale tinted surfaces are neutral support, not saturated hero blocks. Text uses ink or a contrast-safe accent shade. Dark backgrounds are never pure black. Errors use an icon, dashed outline and specific repair text as well as color.

## Typography and font license

Google Fonts family: **Newsreader**. Local file: fonts/Newsreader[opsz,wght].ttf. Weights used: 400 Regular, 500 Medium, 600 Semibold; optical size 14–36. Source: [Google Fonts repository](https://raw.githubusercontent.com/google/fonts/main/ofl/newsreader/Newsreader%5Bopsz%2Cwght%5D.ttf); source blob SHA ad4a9a8c44ec328c80b61c773f1ba02f6b5ed292. License: [SIL OFL 1.1](https://github.com/google/fonts/blob/main/ofl/newsreader/OFL.txt), bundled as fonts/OFL.txt. Retrieved 2026-12-08. Use tabular figures for all changing numerals. Chinese uses PingFang SC / system font; do not render Chinese with missing Latin font glyphs.

| Role | Font | Size / line height | Weight |
| --- | --- | --- | --- |
| Page heading | Newsreader | 34 / 38 | 700 |
| Section | Newsreader | 22 / 30 | 700 |
| Item title | Newsreader | 18 / 25 | 700 |
| Body | system | 16 / 22 | 400 |
| Primary action | system | 17 / 24 | 600 |
| Small / metadata | system | 13 / 20 | 400–600 |
| Technical caption | system | 11 / 17 | 400 |
| Live transcription | Newsreader | 31 / 43 | 700, tabular |

## Shape and spacing

Exactly three application radii: **6 / 12 / 24 pt**. Radius 1 = controls/chips; radius 2 = cards/rows; radius 3 = major surfaces/sheets. Circles in data graphics and native system keyboard/status shapes are geometric/system elements, not extra application container tokens.

Spacing scale: **4 / 8 / 12 / 16 / 24 / 32 / 48** pt. Horizontal content inset 24 (content width 392). Status area 58, secondary navigation 56; most content starts at y126. App-owned targets at least 44 × 44. Primary action 56 high. Inputs minimum 64, chip height 44; list rows at least 58. Bottom primary controls stay in the lower 60% of the viewport. Keyboard layouts retain a visible Save action. Never reduce hit areas to fit labels.

Shadows/elevation: none; paper sections use 1 pt separators and spacing. Use separation lines and real foreground/background differences in dark mode instead of increasing shadow opacity.

## Motion

- Press: 120 ms, scale .98, same-frame feedback.
- Selection / checkbox: 180 ms.
- Waveform / live cursor (sample actual mic levels, not a scripted sine wave): 280 ms, driven by actual data.
- Sheet: 380 ms enter, 260 ms exit; cubic-bezier(.32,.72,0,1).
- Other screen transitions: 280 ms; cubic-bezier(.23,1,.32,1).
- Tab changes and frequent repeated actions: immediate, no blanket entrance animations.
- Reduce Motion: replace transforms with immediate state changes or ≤120 ms opacity. No continuous animation offscreen or in background.

## Preserved functions and new flow

- Home → Start dictation in one tap. The dock exposes engine and language; search appears as a dedicated icon above the editorial timeline. More opens Settings.
- On-device mode streams words live; Stop saves a note. Whisper mode uses the same dock but labels the pending transcript “Transcribes after you stop”; do not imply streaming words from that engine. Silence does not create an empty note.
- Note detail keeps created time, duration, language, editable body with autosave, Copy, Share and Delete. Delete identifies the note and uses confirmation or reversible trash.
- Engine sheet states speed, offline behavior, system pack requirement and bundled Whisper model; selected state includes a check, not color alone. Dictation language is independent of app Language.
- Missing French pack explicitly refuses cloud fallback, explains the current project’s Settings → General → Keyboard → Dictation Languages path, offers Open speech settings, Check again and bundled Whisper alternative. Implementers must localize and validate current iOS labels and capability responses rather than assume a pack exists.
- Settings preserves the explanation, merged-text export, engine/language selectors and the standard Language/Privacy order. Free export includes the three newest notes after explaining the partial export; Pro exports all.
- Free keeps 30 notes; reaching the limit shows Pro and still permits reading/copying/exporting existing notes. No note is silently discarded.

## Components and states

components.png covers normal/pressed/disabled primary buttons, secondary button, idle/focused/error inputs, selected/idle chips, a list row, a sheet with close control, a toast with Undo and the one-time Pro card. The mic-level line, elapsed time, word count and Stop state appear in the final band. App-specific states use the same tokens; information is never encoded by color alone. All UI icons are actual vector drawings in the mockups, not emoji or text substitutes. Product content may retain user-selected symbols where the brief explicitly requires them.

Settings order: Pro card → Language → Privacy policy → app-specific controls → Rate this app → Restore purchases → About. Navigation remains available via an app-appropriate More or Settings entry; it is not the home screen's visual centerpiece.

Paywall prices are design placeholders from the app-specific brief ($4.99); production must use the localized store price. One-time purchase; no subscription or invented discount. Restore purchases is visible. Free limits are stated explicitly.

Share: each result exposes Share. Generate an app-branded 1080 × 1350 image with sensitive content hidden by default; the user can explicitly include it. Copy/share note text remains available. The branded share image hides the transcript/title by default; choose Include text to disclose it.

## Verification and implementation limits

Static images inspected at thumbnail and full-screen scale; export dimensions and source-path boundaries checked. English content is realistic demonstration content, not a claim of live measurements. The dark and Chinese home variants preserve the same functions. Native accessibility, Dynamic Type at 2×, keyboard handling, store purchase behavior, and algorithm accuracy still need implementation testing; this design delivery does not claim those runtime checks passed.

Source: dictation_language.dart supplies the iOS settings guidance; dictation.dart forbids cloud fallback; echo_jot_tool.dart retains the free partial-export route. The 57 MB model description comes from existing UI. Runtime engine availability and OS settings labels require native verification. App display-name input remains a system font, while note content uses Newsreader.
