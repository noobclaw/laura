# Cozy Days iOS shell

Flutter app that runs the Cozy Days web game (`apps/cozy-days`) from the app bundle in a WKWebView.
Bundle id `com.laura.cozydays` (App Store Connect app "Cozy Days: Sort & Tidy Up", Apple ID 6840346021).

- `prepare_assets.sh` (run by `.github/workflows/build-ios.yml`): rebuilds the web game from source
  (`pnpm install --frozen-lockfile && node web/build.mjs`), copies the runtime files into `assets/www`
  (no generation sources, QA, tests or sandbox page), and lists every asset folder in `pubspec.yaml`.
- `lib/main.dart`: serves `assets/www` on `http://127.0.0.1:47321` (ES modules need an http origin; the fixed
  port keeps the localStorage save across launches), rebinds the server when the app returns to the foreground,
  portrait only, safe-area padding.
- Info.plist: portrait only, `NSAllowsLocalNetworking`, `ITSAppUsesNonExemptEncryption = false`, iPhone only.

Build to TestFlight: Actions → "Build iOS" → app `apps/cozy-days-ios`, upload on.

Not in this shell yet (CR-17): StoreKit purchases and restore, native review prompt, native haptics, splash art.
The app icon uses the homepage-inspired original cottage illustration in `apps/cozy-days/icon.png`. Native icon sizes are committed under AppIcon.appiconset; see `apps/cozy-days/presentation/american-v1/branding/manifest.json` for provenance.

## Store, review and share (C-19, 2026-11-29)

`lib/main.dart` exposes a `CozyNative` JavaScript channel (see `apps/cozy-days/src/native-bridge.js`):
`products`, `buy`, `finish`, `review`, `storePage`, `share`. Products are the four consumables in App Store
Connect (`cozy.toolbox.welcome`, `cozy.toolbox.helpers`, `cozy.space.bundle`, `cozy.energy.refill`).
A paid transaction is finished only after the game confirms it granted the items; unfinished ones are sent
again on the next launch. Not compiled locally (no Flutter here): the first CI build is the compile check, and
purchases must be tried on a device with a sandbox account.

