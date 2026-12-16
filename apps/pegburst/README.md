# PegBurst: Pachinko Rogue

A portrait, offline pachinko strategy game. The application identifier is `com.laura.pegburst`. All gameplay, art and audio are local. Table 1 is free forever. Each UTC day includes one free Daily attempt.

## Play locally

Open [qa/play.html](qa/play.html) directly in a modern browser for an offline game. This self-contained preview has no store bridge. Regenerate it after source edits with `python tools/preview.py`. File-based storage is browser-specific.

From this directory run `python -m http.server 8040 --bind 127.0.0.1` and open [the game](http://127.0.0.1:8040/src/). A loopback server is needed for JavaScript modules and the language file. No account or runtime package installation is required. The source preview uses the iOS layout with an unavailable store.

Choose a gem from the tray and tap a socket. A gold ring marks a fusion. Undo or reset before launch. Slide along the rail and release to drop. Move the paddle while the ball falls. The double arrow resolves a shot with the current paddle position. In Codex, pick a table, change a starting peg or configure an unlocked mode. Gear opens Settings and pauses play. Home in Settings pauses the current run. Resume it with the main button. Selecting a different board and launching replaces the saved run. Use the ? button for a guided practice board with separate state. Closing the app saves it.

## Build and check

Python 3.12 and Playwright are used for verification. The browser runner selects installed Chrome on Windows and Playwright Chromium elsewhere.

```sh
python -m pip install playwright Pillow cryptography
python -m playwright install chromium
python tools/check_l10n.py
python tests/test_ios_testflight.py
python tools/build_platform.py --all
python tests/run_headless_suite.py
```

Each target is rebuilt under `dist/<platform>` with `manifest.json` covering each payload file. Use `--platform ios`, `android`, `taptap_cn` or `taptap_io` to build just one. Generated bundles are ignored in source control. The four web outputs are inputs to native builds or H5 packaging. The runner loads those outputs over an ephemeral loopback port, exercises Chrome and writes evidence to `qa/evidence`.

## Native packaging

- **iOS** — On macOS run `xcodegen generate` in `platforms/ios` after building the web payload. Open the generated project, set a development team and archive. The workflow builds an unsigned archive. The SwiftUI shell loads `pegburst://app/index.html` through an in-process `WKURLSchemeHandler`. A single classic `bundle.js` includes the game, configuration and translations. The app uses the default persistent WebKit data store. Saves from the previous HTTP origin are separate and do not automatically migrate.
- **Android** — Install JDK 17, SDK 35, build tools 35.0.0 and Gradle 8.11.1. From here run `gradle -p platforms/android -Ptarget=android bundleDebug` or `gradle -p platforms/android -Ptarget=taptap_io assembleDebug`. The Play source set uses Billing 7.1.1 as specified. Recheck the billing version and target API deadlines before submission.
- **TapTap global** — Configure `TAPTAP_CLIENT_ID` and `TAPTAP_CLIENT_TOKEN` for the SDK. Release CI checks v2, the expected certificate MD5 and absence of Play billing permission. Recovery queries unfinished purchases. Cross-device restore of previously finished orders needs store sandbox verification.
- **TapTap CN** — Package the contents of `dist/taptap_cn/pkg` with entry `pegburst/index.html`. The container must inject `tap`. Set `TAPTAP_CN_AD_UNIT` before packaging to offer optional booster refills. A missing unit leaves the balance unchanged. Local play does not require the bridge.

## Distribution settings

Set platform listing URLs with `IOS_LISTING_URL`, `ANDROID_LISTING_URL`, `TAPTAP_IO_LISTING_URL` and `TAPTAP_CN_LISTING_URL`. Use the same names prefixed with `PEGBURST_` for workflow variables, including the CN ad unit. Defaults use Play's package detail page and external store searches for the other three. Feedback and the standalone privacy page use `support@256btc.com`. Confirm this mailbox and publish the page under `https://256btc.com/privacy/pegburst/` before distribution.

For signed Android builds set repository secrets `PEGBURST_KEYSTORE_BASE64`, `PEGBURST_KEY_ALIAS`, `PEGBURST_STORE_PASSWORD` and `PEGBURST_KEY_PASSWORD`. TapTap global uses secrets `PEGBURST_TAPTAP_ID`, `PEGBURST_TAPTAP_TOKEN` and variable `PEGBURST_TAPTAP_CERT_MD5`. Without a keystore the Android workflows produce debug builds. Create the seven products from store/review-notes.md on each supported store. The app disables purchases until localized prices arrive.

See [acceptance](ACCEPTANCE.md), [test cases](TEST-CASES.md), [design](PLAN.md), [asset ledger](ASSETS-LICENSE.csv) and [review notes](store/review-notes.md).

## TestFlight distribution

Before signing, the macOS job boots an available iPhone simulator, installs the Release simulator build and polls `Library/Caches/pegburst-ready` once per second for up to 20 seconds. The job captures `build/sim-launch.png` even if the process never reports ready. The `pegburst-simulator-<run>-<attempt>` artifact retains the capture even if the pixel checks fail. Both the screen and its center must have less than 80% near-white pixels, spatial RGB standard deviation above 18 and more than 64 colors. The process must still be running and have recorded its own PID after JavaScript drew the first frame. Only simulator builds write this marker.

The simulator writes scheme requests and responses, navigation events, JavaScript errors and the ready signal to `Library/Caches/pegburst-diag.log`. The simulator step prints that file when present and the last two minutes of PegBurst process logs on exit. The app retries explicit startup or navigation failures and WebKit termination up to three times, then offers manual retry.

The iOS build workflow produces an unsigned archive for CI. The separate `pegburst-testflight.yml` workflow signs the app with a temporary keychain. Dispatch a trusted ref (default `app/pegburst`) with `upload=false` to register the bundle, export a signed IPA and keep it as a workflow artifact. With the default `upload=true`, it also uploads, waits for the matching iOS marketing version and build to become VALID, then checks membership in Internal.

Configure these repository secrets on the signing runner.

- `APPLE_TEAM_ID`, `IOS_DEV_CERT_P12` (base64) and `IOS_CERT_PASSWORD`
- `ASC_API_KEY_ID`, `ASC_API_KEY_ISSUER_ID` (or `ASC_API_ISSUER_ID`) and `ASC_API_KEY_P8` (PEM)
- Set the optional variable `PEGBURST_TESTFLIGHT_TESTER_EMAIL` to select a team tester. The default is the account holder.

The team key must be able to register the identifier, use automatic provisioning, deliver builds and manage internal testers. Create the App Store Connect app record for `com.laura.pegburst` before upload. The workflow run number supplies the build number. Re-running a job for the same build reuses the processed build when it already exists.

The IPA check retains the local networking flag for compatibility and requires the packaged HTML, classic script, stylesheet, favicon and translation file. WebKit reads the resources directly from the app bundle. Automatic distribution may already have added the build to Internal. The uploader reads group membership first and verifies it again after a write, including HTTP 409 and 422 responses.

## Studio assets

`tools/render_icon.py` reads the approved JPEG under `spec` or its byte-identical copy in `assets` for standalone repository builds. Install Pillow to regenerate all nine PNGs. Bare Python CI jobs verify the prebuilt icons against the recorded source and output hashes. The iOS PNG must be opaque RGB at 1024 × 1024.
