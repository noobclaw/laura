# UX redesign of the 10 Flutter tool apps — brief for Codex (2026-12-08)

All ten apps were generated from one template shell (`shell/`). They work, but they look and feel alike: a default title bar with a gear, a list of rounded cards, the same settings page, the same empty states. Apple can reject look-alike apps under Guideline 4.3, and on the App Store they read as generic. **Redesign the UX of each app so that each feels like a purpose-built tool with its own character.**

Apps (one folder each, brief in `apps/<app>/design/ui-brief.md`):

| App (en / zh) | Folder | One line |
|---|---|---|
| Remcard / 记得 | `apps/remcard` | Offline FSRS flashcards |
| Daybird / 倒数日 | `apps/daycount` | Countdown to the days that matter, with a home-screen widget |
| EchoJot / 回声笔记 | `apps/echo-jot` | Offline dictation: talk, text appears |
| SiteStamp / 定位水印相机 | `apps/fieldstamp` | Camera that burns GPS, bearing and time into each photo |
| GoldenScout / 天光规划器 | `apps/goldenscout` | Golden hour, blue hour and sun/moon direction planner |
| Orbit / 卫星过境 | `apps/orbit` | When and where to look up for satellite passes |
| AstroPile / 星野叠加 | `apps/astropile` | Stacks a burst of night-sky photos into one clean image |
| AutoSnore / 鼾声记录 | `apps/autosnore` | Records snoring overnight, morning report |
| PixelLift / 离线老照片修复 | `apps/photolift` | On-device AI upscaling of old or blurry photos |
| PicWorks / 图片万能箱 | `apps/picbox` | Compress, convert (HEIC→JPG), strip EXIF, resize, crop, watermark |

## What to deliver (per app)

Design files only. **Do not edit any `.dart`, `.swift`, `pubspec.yaml` or build file.** Claude implements the designs in code; two people editing the same code would collide.

Into `apps/<app>/design/ui/`:
1. PNG mockups of every screen listed in that app's brief, iPhone 6.9" (1320 × 2868), light mode, **English text**. Use realistic content (real-looking words, numbers, dates), never lorem ipsum or empty states unless the brief asks for the empty state.
2. The first (home) screen again in **dark mode** and again with **Simplified Chinese text** (`01-home-dark.png`, `01-home-zh.png`).
3. `components.png`: every component the app uses, with states (buttons pressed/disabled, inputs idle/focused/error, chips, list rows, sheets, toasts, the paywall card).
4. `tokens.md`: colours (named, light + dark hex), type scale (font, size, weight, line height), the three corner radii, spacing scale, shadows/elevation, motion durations used. Name the display font file (must be OFL, from Google Fonts) and which weights.
5. `icon-1024.png`: a new App Store icon (1024 × 1024, no transparency, no rounded corners baked in), readable at 60 px.

Commit everything to branch **`design/redesign-2026-12`** with English commit messages, one commit per app is fine. Do not touch other files.

## Rules every design must meet (from `.claude/skills/tool-app-factory/references/03-UIUX.md`)

**Structure**
- The first screen **is the tool**, not "title bar + gear + list of cards". A user reaches the first useful result in ≤ 2 taps from a cold start.
- The main action sits in the bottom 60 % of the screen (thumb zone). Tap targets ≥ 44 pt.
- Empty states are a working example the user can act on, not "icon + grey sentence + button".
- Settings stay reachable but are not the centrepiece. In Settings the order is: Pro card, **Language** (first row), **Privacy policy** (second row), then app-specific rows, then **Rate this app**, Restore purchases, About.
- Every app keeps a **Share** button on the result screen (a nice 1080 × 1350 share image with the app name; sensitive data hidden by default).
- Paywall: what Pro unlocks, the price shown as a placeholder `$3.99` (real price comes from the store), Unlock button, Restore purchases. One-time purchase, no subscription.

**Identity (each app different from all the others)**
- Archetype, hue, display font and corner shapes are assigned per app in its brief; keep to them so no two apps look alike. Hues may not come within ±20° of another app's.
- Accent colour covers ≤ 10 % of a screen. No pure #000 backgrounds.
- One signature graphic per app, drawn by the app itself and driven by real data (the brief says which). It appears on the first screen.
- Numbers use tabular (monospaced) digits. Chinese text uses the system font (PingFang); Latin display font must fall back gracefully on CJK.
- Exactly three corner radius values per app.

**Banned (any three = rejected)**: default navigation title bar + gear as the main layout; gradient hero card with a big translucent system icon in the corner; "big number + small grey label" stat cards in a row; every block fading/sliding in; ALL-CAPS eyebrow labels; colouring one word of a title; emoji used as icons; gradient or glowing text; dark navy/purple + neon glow (only Orbit may use the night palette, see its brief); 01/02/03 numbering on non-steps; empty marketing words ("seamless", "effortless", "one-tap magic").
Banned fonts: Inter, Fraunces, Playfair, Space Grotesk, DM Sans, Outfit, Plus Jakarta, IBM Plex, Instrument Serif, Unbounded, Chakra Petch.

**Text length**: English strings run ~1.6× the Chinese length; leave room. Buttons are verb + object ("Stack photos", not "Go").

## Current state (look before you draw)
`apps/<app>/design/current/` has screenshots of what the app looks like today. The functions and data on them are what the app really does; keep every function, change how it looks and flows.
