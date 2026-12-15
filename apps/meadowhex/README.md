# MeadowHex: Cozy Village

Portrait, offline hex puzzle for iPhone, Android, TapTap CN H5 and TapTap Global. Package ID `com.laura.meadowhex`. No runtime CDN, remote game service or forced ad. The game draws the village and synthesizes audio locally. The launcher uses the supplied studio artwork. [Design](PLAN.md) · [Checks](TEST-CASES.md) · [Release status](ACCEPTANCE.md) · [Asset ledger](ASSETS-LICENSE.csv)

## Play locally

From this directory run `python -m http.server 8080 --bind 127.0.0.1` and open http://127.0.0.1:8080/. Use HTTP because the game uses ES modules. The source preview uses the iOS configuration. In a plain browser the store shows a retry action. There is no fake checkout.

Drag from anywhere on the tile card except the rotate button to a dashed slot. Returning to the tray cancels. Alternatively, tap a slot to preview the score, then tap it again or press ✓ to place. Tap the tile or curved arrow to rotate the preview. Green and gold edges match. A red cross flags an incompatible river or railway. The two small tiles on the left show the next draws in order, starting at the top.

Chapter 1 introduces placement, rotation and a wheat quest in three moves. The Home question mark and Settings → Replay Guide open a separate practice board. Back returns to your saved village.

Drag the map, pinch or use a wheel to zoom. Fill the gold meter to win. A last-tile match counts. The bulb previews a suggested move. Revisiting the same draw costs nothing, even after undo. The swap arrows spend one Redraw. The golden hex turns the current tile into a Wild that matches every neighbor, even a river or railway. After a loss, a Rescue ticket continues the same board with five tiles. Tap a special building or vehicle to play it. Atlas holds chapters, discoveries, all four booster balances, available themes and Zen. Settings changes apply immediately. The daily board changes at midnight UTC.

The four Atlas tabs cover 25 chapters each. Chapters 1–5 and one Daily per UTC date are free. Full Unlock adds chapters 6–100, Zen and unlimited Daily replays. TapTap CN offers all chapters without a Shop and limits optional video rewards to six per day.

## Verify

Use Python 3.10+ with Playwright and Pillow from the repository root.

```sh
python apps/meadowhex/tools/check_l10n.py
python apps/meadowhex/tools/build_platform.py --all
python apps/meadowhex/tests/run_headless_suite.py
```

The suite uses system Chrome when installed at the standard Windows location. On Linux install Chromium with `python -m playwright install --with-deps chromium`. It binds an ephemeral loopback port, runs JavaScript in Chrome and writes the PNGs and simulation data to `qa/evidence`. From the app directory run `python tools/draw_icon.py` to regenerate the eight iOS, Android and store PNGs from `../../spec/studio-icon-source.jpg`.

## Package

Run `python tools/build_platform.py --target ios` from this directory, replacing the target with `android`, `taptap_cn` or `taptap_io` as appropriate. The generated dist trees contain offline client resources with checksums. For native packages follow the corresponding workflow.

* iPhone uses SwiftUI and XcodeGen on macOS. In `platforms/ios` run `xcodegen generate`, open MeadowHex.xcodeproj and select the signing team. The iPhone archive workflow builds without signing. The separate TestFlight workflow signs, verifies and exports a distribution IPA. Bundle resources use the fixed loopback origin 127.0.0.1 port 41739.
* Android uses JDK 17, Gradle 8.11.1, SDK 35 and WebViewAssetLoader. From `platforms/android` run `gradle :app:bundleRelease`. The TapTap APK uses `gradle :app:assembleRelease -Ptarget=taptap_io`. Only one billing implementation enters each build. JNI libraries, if present, are restricted to arm64-v8a. The local game engine is JavaScript.
* The signing jobs read `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEYSTORE_ALIAS` and `ANDROID_KEYSTORE_KEY_PASSWORD`. Locally supply a decoded `ANDROID_KEYSTORE_PATH` instead of Base64. TapTap Global also uses the registered client ID in `TAPTAP_CLIENT_ID` and client token in `TAPTAP_CLIENT_TOKEN`. The SDK version is fixed at 4.10.1. The Maven group and artifact can be specified in `TAPTAP_PAYMENT_MODULE`. Verify the vendor coordinates in CI before shipping.
* [TapTap CN](platforms/taptap-cn/README.md) uses the H5 directory directly. No purchase checkout is exposed. Without a configured ad unit no video prompt is offered.
* Rate us opens the Google Play package page or a MeadowHex search on the Apple and TapTap stores. For direct published listing links, set the HTTPS build inputs `IOS_REVIEW_URL`, `ANDROID_REVIEW_URL`, `TAPTAP_CN_REVIEW_URL` and `TAPTAP_IO_REVIEW_URL`. Confirm `MEADOW_FEEDBACK` before release. It defaults to mailto:support@256btc.com. Deploy the standalone privacy file at https://256btc.com/privacy/meadowhex/. External links, transactions, reviews and opt-in videos require the relevant online services.

## TestFlight

Dispatch **MeadowHex TestFlight** from `main` after the workflow is present on the default branch. The `ref` input chooses the trusted checkout containing the game, helper and tests. It defaults to `app/meadowhex`. This checkout runs with signing access, so use a reviewed branch or commit. Leave `upload` enabled for TestFlight or disable it for a signed IPA only. Both paths use automatic provisioning on macOS 15. The artifact `meadowhex-ios-<run number>` lasts 30 days.

Configure `APPLE_TEAM_ID`, `ASC_API_KEY_ID`, `ASC_API_KEY_ISSUER_ID` (legacy fallback `ASC_API_ISSUER_ID`), `ASC_API_KEY_P8` (raw PEM), `IOS_DEV_CERT_P12` (Base64 with private key) and `IOS_CERT_PASSWORD` in repository secrets. The team key needs access to provisioning, distribution, Users and Access, and TestFlight management. Confirm cloud distribution signing access. Keep signing files out of the checkout.

For a manual check use Python 3.12 with `cryptography` and set `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_PATH` to the team key ID, issuer UUID and local .p8 path. From this directory run `python3 tools/ios_testflight.py inspect` to list visible apps and check the identifier without writing to Apple. The offline tests in `tests/test_ios_testflight.py` use generated keys and fixtures.

If the app record is missing, the upload step stops after artifact retention. Create an iOS app in App Store Connect using the registered bundle ID `com.laura.meadowhex`, a unique SKU and a primary language. On a Mac with Xcode, download and extract the artifact and run `python3 tools/ios_testflight.py distribute --ipa /path/to/MeadowHex.ipa`. A retry resumes a matching version and build number. A new dispatch increments the build number. A successful distribution prints `TESTFLIGHT_UPLOADED` with the build and Internal group IDs. The workflow sends the build to internal testing only.

## Source map

The rule engine, saves and bots are in `src/core`. Drawing uses Canvas 2D in `src/render`. User interaction and styles live in `src/ui`. The localization matrix is in `src/i18n`. The host adapter in `src/platform` translates native messages and TapTap storage. The engine never imports the DOM or audio. The native host reports a transaction, the client persists its receipt and only then sends the finish message. Review [store setup](store/aso.md), [localized listings](store/listing.md) and [review notes](store/review-notes.md).
