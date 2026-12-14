# MeadowHex: Cozy Village

Portrait, offline hex puzzle for iPhone, Android, TapTap CN H5 and TapTap Global. Package ID `com.laura.meadowhex`. No runtime CDN, remote game service or forced ad. All art and audio use local code. [Design](PLAN.md) · [Checks](TEST-CASES.md) · [Release status](ACCEPTANCE.md) · [Asset ledger](ASSETS-LICENSE.csv)

## Play locally

From this directory run `python -m http.server 8080 --bind 127.0.0.1` and open http://127.0.0.1:8080/. Use HTTP because the game uses ES modules. The source preview uses the iOS configuration. In a plain browser the store shows a retry action. There is no fake checkout.

Drag the large tile onto a free neighbor. Green means a match and red means an incompatible river or rail. Tap the tile or curved arrow to rotate. Returning to the tray cancels. Drag the map, pinch or use a wheel to zoom. The top bar shows score against target and remaining hand size. Tap a special building or vehicle to play it. Atlas holds chapters, discoveries, redraw balance, available themes and Zen. Settings changes apply immediately. The daily board changes at midnight UTC.

## Verify

Use Python 3.10+ with Playwright and Pillow from the repository root.

```sh
python apps/meadowhex/tools/check_l10n.py
python apps/meadowhex/tools/build_platform.py --all
python apps/meadowhex/tests/run_headless_suite.py
```

The suite uses system Chrome when installed at the standard Windows location. On Linux install Chromium with `python -m playwright install --with-deps chromium`. It binds an ephemeral loopback port, runs JavaScript in Chrome and writes the PNGs and simulation data to `qa/evidence`. Use `tools/draw_icon.py` to regenerate the iPhone icon.

## Package

Run `python tools/build_platform.py --target ios` from this directory, replacing the target with `android`, `taptap_cn` or `taptap_io` as appropriate. The generated dist trees contain offline client resources with checksums. For native packages follow the corresponding workflow.

* iPhone uses SwiftUI and XcodeGen on macOS. In `platforms/ios` run `xcodegen generate`, open MeadowHex.xcodeproj and select the signing team. The workflow archives unsigned for device distribution. Sign and export with the developer account. Bundle resources use the fixed loopback origin 127.0.0.1 port 41739.
* Android uses JDK 17, Gradle 8.11.1, SDK 35 and WebViewAssetLoader. From `platforms/android` run `gradle :app:bundleRelease`. The TapTap APK uses `gradle :app:assembleRelease -Ptarget=taptap_io`. Only one billing implementation enters each build. JNI libraries, if present, are restricted to arm64-v8a. The local game engine is JavaScript.
* The signing jobs read `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEYSTORE_ALIAS` and `ANDROID_KEYSTORE_KEY_PASSWORD`. Locally supply a decoded `ANDROID_KEYSTORE_PATH` instead of Base64. TapTap Global also uses the registered client ID in `TAPTAP_CLIENT_ID` and client token in `TAPTAP_CLIENT_TOKEN`. The SDK version is fixed at 4.10.1. The Maven group and artifact can be specified in `TAPTAP_PAYMENT_MODULE`. Verify the vendor coordinates in CI before shipping.
* [TapTap CN](platforms/taptap-cn/README.md) uses the H5 directory directly. No purchase checkout is exposed. Without a configured ad unit no video prompt is offered.
* Rate us opens the Google Play package page or a MeadowHex search on the Apple and TapTap stores. For direct published listing links, set the HTTPS build inputs `IOS_REVIEW_URL`, `ANDROID_REVIEW_URL`, `TAPTAP_CN_REVIEW_URL` and `TAPTAP_IO_REVIEW_URL`. Confirm `MEADOW_FEEDBACK` before release. It defaults to mailto:support@256btc.com. Deploy the standalone privacy file at https://256btc.com/privacy/meadowhex/. External links, transactions, reviews and opt-in videos require the relevant online services.

## Source map

The rule engine, saves and bots are in `src/core`. Drawing uses Canvas 2D in `src/render`. User interaction and styles live in `src/ui`. The localization matrix is in `src/i18n`. The host adapter in `src/platform` translates native messages and TapTap storage. The engine never imports the DOM or audio. The native host reports a transaction, the client persists its receipt and only then sends the finish message. Review [store setup](store/aso.md), [localized listings](store/listing.md) and [review notes](store/review-notes.md).
