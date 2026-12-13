# FrameCut — Stair & Rafter Calc

Native iOS 17+ and Android 26+ apps for `com.laura.framecut`. The apps work offline for calculations, saved projects, estimates and PDF generation. Buying or restoring Pro uses the platform store.

## Integration

This directory is the app payload for `noobclaw/laura` on `app/framecut`. In the monorepo, place the app files under `apps/framecut/` and the two workflow YAML files under the repository root `.github/workflows/`. Publish `privacy/framecut/index.html` at `https://256btc.com/privacy/framecut/`. The URL accepts `?lang=pt-BR` and the other nine resource tags.

Both stores use a single non-consumable product, `com.laura.framecut.pro_unlock`, with a US price of $19.99. Configure a permanent buy option in Play and a non-consumable in App Store Connect. The UI uses the localized store price when available. Verify pending and cancelled purchases, unlock, restore after reinstall and revocation with sandbox accounts before release.

## Validation

Run the independent checks from the app directory with PowerShell.

```powershell
./scripts/verify_math.ps1
./scripts/verify_resources.ps1
```

Only GitHub Actions runs the native builds, JUnit, Android Lint and XCTest. Both test suites read the same 15 JSON vectors. Android CI checks the packaged debug APK with aapt. The source manifest grants only BILLING. The separate manifest overlay removes declarations inherited from libraries in both variants.

For a distributable AAB, configure `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Without the keystore the workflow uses a debug key for CI only.

TestFlight signing requires the app record, team, development identity and the following secrets — `APPLE_TEAM_ID`, `IOS_DEV_CERT_P12`, `IOS_CERT_PASSWORD`, `ASC_API_KEY_P8`, `ASC_API_KEY_ID` and `ASC_API_ISSUER_ID`. The TestFlight workflow uploads on matching pushes. Manual dispatch supports disabling upload.

## Calculation conventions

- Input dimensions are stored in inches. The unit switch changes presentation. Fractional results round to the nearest sixteenth with reduced denominators. Pitch is a rise per 12 and board feet are a volume in either display mode.
- The written plan takes priority over the illustration's example numbers. For a 109.5 in rise and 10.5 in tread the standard layout gives 15 risers, 14 treads, 191.824138 in of stringer and 5.256229 in of throat. Bottom rise deducts tread thickness. Edge marks use cumulative unit lengths, each rounded independently for display.
- The stair indicator tests only the specified rise, tread and remaining 2×12 throat thresholds. The 24–25 in comfort check is separate. The drawings are dimensioned schematics. They do not establish structural capacity or full local code compliance.
- The roof plan uses equal slopes and perpendicular walls. The common length ends at the ridge face. Overhang is a horizontal input. The common-plane birdsmouth uses actual rafter depth (initially 7.25 in), heel = seat × pitch / 12, and HAP = actual depth × common unit length / 12 − heel. See the [birdsmouth geometry reference](https://builtbyfieldlab.com/guides/rafter-birdsmouth-cuts/).
- The estimator starts with whole-foot stock rounded up from the calculated length. Adjust nominal stock, length, stair width or roof board count as needed. Waste adds 10% to total board feet. Estimator edits are temporary.
- A project name identifies a local job. Saving the same name updates it. Pro retains earlier versions. Open an earlier revision and save it again to make it current. Export and print use the selected saved layout and current units.

Inter font licensing is included in each platform's resources.
