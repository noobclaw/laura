# PoolDose — Pool & Spa Chem Calc

The native SwiftUI and Jetpack Compose projects share the identifier `com.laura.pooldose`, chemistry fixtures and a portable file format. The calculator and logs work offline. Purchases, restoration, platform review prompts and links use system services.

## Verification and releases

Run `scripts/verify_math.ps1` and `scripts/verify_resources.ps1` with PowerShell from any directory. The independent math check covers 15 grouped vectors with 49 assertions. Both native test targets read the same JSON file. They also check unit conversions, range boundaries, backup round trips and malformed imports.

Native builds run only in GitHub Actions. The workflow in `.github/workflows/pooldose-ci.yml` runs for pushes to `app/pooldose`, pull requests and manual dispatch. It checks packaged permissions on debug and release APKs, runs Android lint and JUnit, builds the Android bundle and runs XCTest on a simulator. Treat successful CI, signed-device smoke tests and sandbox purchases as release gates.

- Configure `com.laura.pooldose.pro_unlock` as a one-time non-consumable at USD 14.99 in App Store Connect and Google Play Console. The app displays the store’s localized price when available. Purchases are verified with StoreKit on iOS. Android trusts the device’s Play Billing service, acknowledges purchases and caches the result. No receipt or payment details are sent to a developer server. Device-only verification has weaker tamper resistance than server verification.
- Android uses the PipeRule wrapper and signing block. For distribution, provision `android/key.properties` on a secure CI runner with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. The keystore path is relative to `android/` or absolute. Without these files the release variant uses the debug key for CI only. The build-type overlay removes permissions introduced by libraries.
- For TestFlight use the manual workflow in `noobclaw/laura` on `app/pooldose` with a unique build number. Configure the protected `pooldose-testflight` environment with `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8_BASE64`, `IOS_DISTRIBUTION_P12_BASE64`, `IOS_DISTRIBUTION_PASSWORD` and `POOLDOSE_PROFILE_BASE64`. Use an App Store distribution profile matching the bundle identifier and certificate.
- Publish `privacy/pooldose/index.html` at `https://256btc.com/privacy/pooldose/`. The static page supports all ten in-app language tags through `?lang=`. Support links open `https://256btc.com/support/`.
- Smoke-test airplane-mode startup, changing locale and units, purchase cancellation, pending purchases, restoration, refunds, entry eleven, two profiles, and importing each backup format on the other platform.

## Chemistry and presentation

The first profile illustrates the Set B dashboard. At 66°F, pH 7.8, TA 90, CH 320, CYA 70 and TDS 3,200 the LSI is −0.07860872. The SWG formula gives a target of 5 ppm FC from 2 ppm. For 15,000 gal the calculated 10% chlorine dose is 57.6 fl oz. The design’s 38.4 fl oz represents a 2 ppm change, covered separately in the tests. The acid card uses a target of pH 7.6. The two cards are independent estimates. LSI describes mineral balance only. Confirm volume, test results and the product label before treatment. Never mix pool chemicals. See [CDC pool chemical safety](https://stacks.cdc.gov/view/cdc/78570/cdc_78570_DS1.pdf).

The lookup tables clamp to their endpoints. LSI uses the larger of the TDS and salt readings. CYA correction is linear between knots. FC ties round upward. The weaker acid uses twice the 31.45% volume for pH as well as TA. Soda ash uses the unclamped TA multiplier. Kidney pools use two widths. A spa starts at 102°F, with a chlorine midpoint of 4 ppm and a separate bromine target range. The plan does not specify a borate coefficient. The boric acid option uses 24 lb per 10,000 US gal for a 50 ppm increase as B, based on [IPSSA, July 2025, page 5](https://ipssa.com/common/Uploaded%20files/IPSSAN-July%202025%20FINAL%20%281%29.pdf#page=5). Confirm the chemistry and intended target ranges with a qualified pool professional before release.

The winning HTML provides the colors, sizes, Inter font, diagrams and illustrations. Native canvases render the dial, dimensioned pool and data-driven chart. The original 1024 px icon is in the iOS asset catalog. `scripts/icons.ps1` uses System.Drawing on Windows to regenerate both Android launcher variants.

## Local records

Profiles use a UUID and an epoch-millisecond timestamp of zero. Each log is a snapshot with that profile ID and a positive timestamp. The backup contains all profiles and tests, including pool name, SWG, spa and sample flags. The JSON array stores readings in `v` in the same order as CSV columns FC, pH, TA, CH, CYA, salt, temperature, TDS, boron and volume. Units on disk are ppm, °F and US gallons. CSV uses UTF-8, decimal points and quoted names. A restore validates the incoming records and asks before replacing local data. Entitlements, purchase tokens, device preferences and review counters are excluded. Backup files are human-readable. Keep them in a location you trust.

Ten stored logs and FC, pH and TA calculations are free. Pro enables additional profiles, unlimited logs, advanced products and SLAM, trends and backup or restore. The estimated volume tool supports both pools and spas.
