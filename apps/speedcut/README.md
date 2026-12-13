# SpeedCut — CNC Speeds & Threads

The native clients share package ID `com.laura.speedcut`, version 1.0.0 and product ID `com.laura.speedcut.pro_unlock`. The Apple client uses SwiftUI and StoreKit 2 on iOS 17+. The Android client uses Kotlin, Compose Material 3 and Play Billing 8 on API 26+.

## Project layout and release

Place the app directories under `apps/speedcut/` in `noobclaw/laura`. Place both workflow files in the repository root's `.github/workflows/`. The workflows watch `app/speedcut`. A push affecting iOS on that branch can upload to TestFlight. XcodeGen creates the project and Info.plist in CI.

* CI runs both verification scripts, Android debug and release builds, JUnit, lint, an APK permission check and simulator XCTest. Native builds and tests belong on GitHub Actions.
* Supply `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` to sign the release AAB. The inherited fallback signs with a debug key for CI only.
* TestFlight uses `APPLE_TEAM_ID`, `ASC_API_KEY_ID`, `ASC_API_ISSUER_ID`, `ASC_API_KEY_P8`, `IOS_DEV_CERT_P12` and `IOS_CERT_PASSWORD`. The App Store Connect record must exist.
* Register the single permanent unlock in both stores at USD 14.99. The clients show the localized store price when available. Verify new purchase, cancellation, pending approval, restore and revocation in the store sandboxes before release. Apple transactions use StoreKit verification. Google ownership and acknowledgment use the on-device Play Billing client, with no developer backend.
* Serve `privacy/speedcut/index.html` at https://256btc.com/privacy/speedcut/ and retain the language query parameter. Data stays local unless the user invokes the platform share sheet. The app uses the device store for purchases and opens external links in a browser.
* Run `./scripts/verify_math.ps1` and `./scripts/verify_resources.ps1` in PowerShell for standalone checks. The latter checks the source manifest and the removal-only build overlay. CI checks the resulting APK separately.

## Calculations and assumptions

The default 6061-T6 setup uses 800 SFM, 0.5 in diameter, three flutes, 0.004 in per tooth, 0.5 in DOC and 0.125 in WOC. The readout starts at 6,112 RPM, 73.3 IPM, 4.58 in³/min and 1.37 HP. Tap RPM or feed to solve for the corresponding input. Tool presets are starting points. Verify the cutter, stock, workholding and machine data for the job.

- The 15 cases in `shared-spec/cnc_vectors.json` drive both native suites. The cut cases use the indicated input units. Feed is IPM or mm/min, MRR is in³/min or cm³/min, and power is HP or kW. The unit power coefficients are in HP per in³/min. One HP is displayed as 0.7457 kW.
- RPM uses the given 3.81971863 constant in inches and 1000/π in metric. Drilling uses chip load per cutting edge and full hole area. Turning uses feed per revolution and actual surface speed after the RPM cap. Radial thinning applies only to milling below 50% engagement.
- All machines cap RPM. Free users see power warnings. Pro scales feed to the lower of the HP limit and the optional torque limit in lb·ft times RPM divided by 5252. Zero disables the torque limit. Power limits use full precision. Display power starts from MRR rounded to hundredths in cubic inches. The export uses actual power and shows input → effective values where applicable.
- Drill estimates for straight threads use nominal diameter minus a multiple of pitch. For inch cutting taps the multiple is 1.299038 times the engagement fraction. Metric 75% follows the plan's one-pitch shortcut. Metric 50% uses the general 50% cutting formula. Form taps use 0.0068 times the whole percentage, following [Kyocera's forming tap formula](https://asia.kyocera.com/products/cuttingtools/wp-content/uploads/2017/09/Solid_Round_Cutting_Tools_Catalog-2017.pdf#page=194). The sample UI's static approximations may differ. Inch results identify the nearest numbered, letter or 1/64-inch drill and show the calculated target separately.
- The 231-entry offline catalog includes 14 NPT sizes. Tapered pipe threads use the L1 hand-tight gauge plane and a straight tap drill without a taper reamer, following [NPT dimensions and drill references](https://www.noramark.com/resources/charts/npt-pipe-thread-dimensions/). The percentage selector applies to straight threads only. Basic diameters do not include tolerance classes. Check final drill choice with the tap manufacturer.
- Bolt coordinates start at the specified angle counterclockwise from positive X, in the selected length unit. The center defaults to the origin. Hole count ranges from 1 to 360.
- The first 15 straight threads, two machine slots and two tooling slots are free. The sample cards occupy those slots and can be replaced. Pro unlocks unlimited cards, export, the full library, radial thinning, power and torque limiting, CSS turning and bolt coordinates.

Both native asset sets use the supplied design artwork and fonts. The included licenses cover Inter and JetBrains Mono.
