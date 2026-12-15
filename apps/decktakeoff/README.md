# DeckTakeoff · Deck Quote & Diff

Native Android 26+ and iOS 16+ source for `com.laura.decktakeoff`. This folder follows the FrameCut payload layout for `noobclaw/laura`, branch `app/decktakeoff`. The app payload belongs under `apps/decktakeoff/`. The two workflow files belong at the monorepo root in `.github/workflows/`. The static privacy file maps to `https://256btc.com/privacy/decktakeoff/` and accepts a `?lang=zh-Hant` query or any of the other nine supported language tags.

## Using the app

The initial 20 × 14 ft deck has a complete example bill and sample USD prices. Tap a measurement or member to edit it. Change units without rewriting the stored dimensions. Choose individual rail edges. A change of board direction rotates the framing layout. Free use includes estimates and material lists. Pro enables local pricing, saving client quotes, comparisons and PDF sharing.

Tap a bill row to edit its per-piece price. Review example prices when stock length, section, or material changes. Prices follow the draft until edited. In Quotes, saving the same client/project name appends a revision. Use a distinct name for a separate job. Selecting a saved entry loads a working copy. Unsaved edits never change the PDF for a saved revision. The displayed comparison uses the immediately preceding revision of that job.

Both apps keep the draft and the archive locally, outside cloud backup. Exported PDFs are handed to the system share sheet. Store operations and opening the external privacy page may need connectivity.

## Estimating conventions

- Dimensions use integer micrometres. The quote uses USD cents and rates in hundredths of a percent. Round markup first, then calculate tax on the marked-up subtotal.
- Rows cover deck depth including only internal gaps. Per row, count full stock lengths and one remaining cut. Pack equal remaining cuts into shared stock and round up before applying the board waste allowance. The estimate assumes zero kerf. The cut sheet lists net board cuts separately from stock purchases.
- Joists run across the board direction. Include both ends and round the number of intervals up. Count a rim and ledger, two hangers per joist, one footing per post, beam lines at one per started 10 ft of depth, and one more post than started 10 ft bays per line. Each beam ply and other framing piece is priced at the full indicated length. Rail sections round up per selected side in 6 ft units.
- Each board seam adds a fixing position. The clip estimate includes both outside rows of edge fixings. Screw fastening uses two screws at each crossing. Costs exclude labor and unlisted components.
- The diagram is schematic. These are quantity allowances only. The app provides no structural or code certification, stair calculations or rafter calculations.

## Release checks

Run `python3 scripts/verify.py` from this directory for offline resource checks. The two test suites share 36 reference cases in `shared-spec/takeoff.json`. The CI workflow also runs Android lint and JUnit, checks the APK and signed AAB, and runs XCTest on a macOS 15 iPhone simulator. Native Gradle and Xcode builds belong in CI.

The requested Billing 7.1.1 dependency has passed Google's [submission deadline](https://developer.android.com/google/play/billing/deprecation-faq). The optional `scripts/play-billing-8.patch` changes the dependency and callback API for Billing 8.0.0. It is separate from the pinned source. From this payload root, apply it with `git apply scripts/play-billing-8.patch` before a Play submission and rerun CI.

Both stores need a non-consumable product named `com.laura.decktakeoff.pro_unlock` priced at USD 19.99. The store supplies the localized price. Verify checkout, cancellation, pending purchases, offline relaunch, restore and revocation on sandbox accounts.

Android signing requires an RSA upload key and `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD`. Missing credentials fail the signing step. The signed artifact is `DeckTakeoff-Android-Release-AAB`.

TestFlight uses `APPLE_TEAM_ID`, `ASC_API_KEY_P8`, `ASC_API_KEY_ID`, `ASC_API_ISSUER_ID`, `IOS_DEV_CERT_P12`, and `IOS_CERT_PASSWORD`. Matching pushes archive and upload. Manual dispatch supports archive-only runs. Verify the App Store Connect record first.
