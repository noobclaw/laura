# ClueGrid: Daily Deduction

A portrait logic game for iOS, Android, TapTap CN H5 and TapTap.io. Bundle and application ID `com.laura.cluegrid`.

## Local build

From the repository root, use Python 3.12 with Pillow and Playwright. The headless runner prefers system Chrome on Windows. Elsewhere it accepts CHROME_PATH or the Chromium installed with Playwright.

```sh
python apps/cluegrid/tools/check_l10n.py
python apps/cluegrid/tests/test_ios_testflight.py
python apps/cluegrid/tools/build_platform.py --all
python apps/cluegrid/tests/run_headless_suite.py
```

Open [the local preview](index.html) after building. The generated iOS web payload also runs directly from dist/ios/web/index.html. To preview a single target, build with `--platform ios`, `android`, `taptap_cn` or `taptap_io`. Every payload has a SHA-256 file manifest. Build output is disposable. Native project resources and the original studio JPEG are retained for CI when the top-level spec directory is absent.

The builder links the named imports used here and JSON data into a single classic script for file-based web views. Keep exported constants on separate lines. The test-only bot is bundled separately inside Playwright.

## Play

Practice starts on the first launch. Follow the first gold outline and tap a portrait to choose a verdict. In the two-clue cases, the arrows below the board cycle through all testimony. Tap a stamped card to return to its testimony. Long-press a portrait or tap the pencil to try a theory. A red outline identifies a conflicting set of hypotheses.

Solve Case resumes the active file. Calendar selects today or an earlier UTC date. Starting another regular file replaces the active board. Practice has its own state. Undo and redo cover the board, including pencil notes. They never rewind transactions, spending or strikes.

## Release paths

* iOS uses XcodeGen in platforms/ios, SwiftUI, WKWebView and StoreKit 2. Generate the web payload first, run `xcodegen generate` there, then open the ClueGrid scheme. The simulator workflow does not sign.
* The manual TestFlight job expects APPLE_TEAM_ID, ASC_API_KEY_ID, ASC_API_KEY_ISSUER_ID or ASC_API_ISSUER_ID, and ASC_API_KEY_P8. IOS_DEV_CERT_P12 and IOS_CERT_PASSWORD supply an existing development identity if required. Use an existing app record and beta group. On a retry, pass the original build number. The helper skips duplicate uploads, waits for VALID processing, and uses the [build access endpoint](https://developer.apple.com/documentation/appstoreconnectapi/post-v1-builds-_id_-relationships-betagroups). A 409 succeeds only after [group membership verification](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-betagroups-_id_-relationships-builds).
* Android builds use JDK 17, SDK 35 and Gradle 8.11.1 in platforms/android. Run `gradle -Ptarget=android assembleDebug` or `gradle -Ptarget=taptap_io assembleDebug`. Manual workflow dispatch builds the signed Play bundle or international APK. Configure CLUEGRID_KEYSTORE_BASE64, CLUEGRID_STORE_PASSWORD, CLUEGRID_KEY_ALIAS and CLUEGRID_KEY_PASSWORD. TapTap.io also needs CLUEGRID_TAPTAP_ID, CLUEGRID_TAPTAP_TOKEN and CLUEGRID_TAPTAP_CERT_MD5. The APK job checks the v2 signature, certificate digest and merged permissions.
* The [TapTap Payments integration](https://developer.taptap.io/docs/sdk/TapPayments/develop/android/) finishes an order after local delivery. Restore replays unfinished orders. Completed purchases across fresh installations require a separate verified entitlement service on this channel. No service credentials or server are included.
* For [TapTap CN H5](https://developer.taptap.cn/minigameapidoc/dev/engine/h5-adaptation/), zip the contents of dist/taptap_cn/pkg/cluegrid with index.html at the root. The host supplies tap. Only completed, explicitly requested [rewarded videos](https://developer.taptap.cn/minigameapidoc/dev/tutorial/open-capabilities/ad/rewarded-video-ad/) count. No paid UI is exposed.

## Store configuration

Configure the seven IDs in [listing.md](store/listing.md) in the paid consoles. The native catalogs are generated from src/core/products.json. There is no embedded runtime price table. The screenshot fixture simulates responses from a US storefront.

The feedback address follows the studio convention of support@256btc.com. The privacy page belongs at https://256btc.com/privacy/cluegrid/. Set CLUEGRID_IOS_STORE_URL, CLUEGRID_TAPTAP_CN_STORE_URL and CLUEGRID_TAPTAP_IO_STORE_URL in release CI once direct listings exist. The local defaults open store search for those channels. Android uses the package URL. Rate us always opens a URL. A qualifying clean win may request an independent system review.

See [PLAN.md](PLAN.md), [TEST-CASES.md](TEST-CASES.md) and [ACCEPTANCE.md](ACCEPTANCE.md) for verification boundaries.
