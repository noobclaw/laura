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
The app icon is rendered from `apps/cozy-days/icon.svg` as a placeholder; the store icon is an art task.
