# Spin Mower iOS shell

Flutter app that runs the Spin Mower web game (`apps/liberty-mower/index.html`, one self-contained file) from the
app bundle in a WKWebView. Bundle id `com.laura.spinmower`. Store name: "Spin Mower: Blade Clash" (旋刃割草機).

- `prepare_assets.sh` (run by `.github/workflows/build-ios.yml`): copies the committed `index.html` into `assets/www`.
- `lib/main.dart`: serves `assets/www` on `http://127.0.0.1:47331` (a fixed port keeps the localStorage save across
  launches), rebinds the server when the app returns to the foreground, landscape only, reloads if iOS kills the
  WebContent process.
- No purchases, ads, analytics, Game Center or network calls in this build.

Build to TestFlight: Actions → "Build iOS" → app `apps/spin-mower-ios`, upload on. The App Store Connect app record
for `com.laura.spinmower` must exist before the upload step can succeed.

Not compiled locally (no Flutter or Xcode here): the first CI build is the compile check.
