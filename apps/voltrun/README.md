# VoltRun — Conduit & NEC Calc

Native SwiftUI and Compose clients for `com.laura.voltrun`. The linked worksheet is local. Bending, voltage drop, the full ampacity lookup, DC Ohm’s law and three saved sheets are free. Pro unlocks advanced bends, fill, correction factors, three-phase power, estimated motor FLA, unlimited sheets and PDF sharing.

## Monorepo layout

The local folder is a staging project. In `noobclaw/laura` on `app/voltrun`, place `android`, `ios`, `scripts` and `shared-spec` under `apps/voltrun/`. Retain the Gradle wrapper JAR and LF endings on gradlew. Place both workflow files at the repository root under `.github/workflows/`. Serve `privacy/voltrun/index.html` at [the privacy URL](https://256btc.com/privacy/voltrun/). The language tags work as query parameters, including `?lang=zh-Hant`.

## Verification and distribution

Run `./scripts/verify_math.ps1` and `./scripts/verify_resources.ps1` with PowerShell from the app directory. All native builds, JUnit, lint, APK permission inspection and XCTest belong in GitHub Actions. The source manifest grants only Play Billing. The build-type overlay removes transitive permission declarations. The packaged APK check is authoritative.

The CI workflow uses Android API 36 and JDK 17. Set `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Without the keystore the workflow produces a debug-signed CI bundle. Distribute only the release-signed `VoltRun-Android-Release-AAB`.

The TestFlight workflow signs automatically and uploads on matching pushes. It requires `APPLE_TEAM_ID`, `ASC_API_KEY_P8`, `ASC_API_KEY_ID`, `ASC_API_ISSUER_ID`, `IOS_DEV_CERT_P12` and `IOS_CERT_PASSWORD`. The manual dispatch supports disabling the upload. Keep signing material out of the repository.

Both stores require one non-consumable product `com.laura.voltrun.pro_unlock` at USD 19.99. The price from the store takes precedence over the USD fallback. StoreKit verifies transactions on device. Play Billing queries ownership, handles pending state and acknowledges completed purchases. Android uses client-side entitlement checks only. Before distribution, validate purchase, cancellation, pending approval, restore, revocation, offline relaunch, localized prices and PDF sharing in store test environments.

## Calculation scope

- The reference year for electrical data is 2023. Confirm the edition adopted locally. Table values are for reference. Terminal temperature ratings, small-conductor protection rules and project-specific exceptions require separate review.
- Bend dimensions are inches. The blueprint is schematic and rounds labels to the nearest sixteenth. Calculations retain full precision. Offset shrink uses height times tan of half the angle, equivalent to the plan’s cosecant minus cotangent expression. Rolling uses the resultant of vertical and lateral offsets. Four-point saddles use two equal offsets separated by the specified top span. Three-point saddles use the supplied 2.5 and 3/16 field factors. Stub deduct and centerline radius must match the bender.
- Voltage drop uses one-way feet, circular mils and the plan’s fixed K values. The 3% branch and 5% total comparisons are design targets for the entered length. No feeder drop is added automatically. Minimum area addresses voltage drop alone.
- Fill uses one uniform THHN size and the total physical count, including grounding conductors where applicable. Trade sizes span 1/2 to 2 inches for EMT, IMC, RMC, PVC40 and PVC80. Mixed insulation or gauge combinations, compact stranding and nipple exceptions are outside this model.
- The ampacity table has 18 sizes per metal and three insulation columns. A dash denotes unavailable data. The current-carrying count is independent of fill count. Enter ambient temperature in whole degrees Celsius. The result applies the selected column’s temperature and bundling factors before other limits.
- The DC card uses the entered voltage and current. The three-phase card uses line voltage, line current and fractional power factor for input kW. FLA is an estimate using shaft horsepower, 746 W/hp and fractional efficiency. Check motor nameplate and applicable motor tables before sizing.
- Saved sheets are named snapshots. Opening a sheet restores all worksheet inputs. Saving creates a separate snapshot. Deletion is confirmed. Files are stored locally and excluded from device backup.

## Data cross-checks

- [Liberty Utilities, Table 310.16](https://central.libertyutilities.com/uploads/Commercial%20Industrial%20Service%20Standards%202025%20REV3.pdf#page=141) lists 35 A for #8 aluminum at 60°C. This corrects the HTML prototype.
- [Schneider Electric temperature and bundling factors](https://productinfo.se.com/na-std-ref/viewer?docidentity=CorrectionAndAdjustmentFactors-F20BC8E5&extension=xml&lang=en&manualidentity=DataBulletinConductorAmpacityTables-F209E73A) provide the 30°C baseline and adjustment bands.
- [Chapter 9 tables](https://fieldcalci.com/tools/conduit-fill/nec-tables/) and [raceway area cross-check](https://tradesmanmath.com/tables/conduit-fill-chart) give internal area and insulated conductor dimensions.

Inter font licenses are included in both clients.
