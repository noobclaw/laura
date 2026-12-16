# ReefLedger · Multi-Tank Reef Log

This directory is the app payload for `noobclaw/laura` on `app/reefledger`. Place the application files under `apps/reefledger/` and the two workflow files at repository root in `.github/workflows/`. The privacy page at `privacy/reefledger/index.html` is self-contained. Serve it at [the privacy URL](https://256btc.com/privacy/reefledger/).

Both apps use `com.laura.reefledger`. Configure `com.laura.reefledger.pro_unlock` as a non-consumable at USD 12.99 in the two stores. Store pricing takes precedence over the fallback. Ownership is platform-specific and never included in exports. The journal has no backend, account, ad SDK or analytics. Purchases and restores use the platform store. The privacy link opens an external browser.

**Play submission blocker.** The required 7.1.1 pin is past [Google's Billing 7 submission deadline](https://developer.android.com/google/play/billing/deprecation-faq). A supported billing version and corresponding API migration are needed for new Play submissions.

## Using the journal

- Tap a tank card to change the name, hardware, volume or units. The starter tanks are editable. Clear sample readings and events from Tanks to keep the hardware settings and remove all demo history.
- Free includes two tanks, single-tank sessions for either tank, event logging, charts, history and PDF summaries. Pro adds unlimited tanks, batch entry, CSV and password-protected archive transfer.
- In Log, choose the session tanks, date and event type. A batch requires a valid entry for every selected tank. A matching parameter less than 15 minutes away triggers confirmation. Cancel leaves the journal unchanged.
- In Trends, choose a tank, change either parameter and inspect the plot. Each line has its own minimum and maximum. Water changes, manual additions and equipment maintenance are marked in gold, blue and violet. The history below the chart covers all dates.
- The app records observations only. No recommended levels or automated dosing calculations are generated.

## Data portability

Both platforms use UTF-8 JSON records with epoch milliseconds, liters, Celsius and ppt. Display conversions leave stored values unchanged. The volume conversion uses 3.785411784 L per US gallon. SG is referenced to fresh water at 25 °C using the atmospheric-pressure [UNESCO EOS-80 density polynomial](https://www.jodc.go.jp/jodcweb/info/ioc_doc/UNESCO_tech/059832eb.pdf#page=21) at 25 °C. The inverse uses bisection. The calculation is a reference conversion, independent of the logged tank temperature.

CSV is a full snapshot with one header, tank rows, then event rows. Use an export as the template. Flags are 0 or 1. Times are integer milliseconds. Decimal fields use a period. Text is quoted and internal quotes are doubled. The writer escapes formula-like text with an apostrophe. CSV and PDF are unencrypted.

A version 1 archive has Base64 fields `salt`, `payload` and `sha256`. The app derives a 256-bit key using PBKDF2-HMAC-SHA256 with 600,000 iterations, the UTF-8 password and a random 16-byte salt. The payload contains a 12-byte nonce, AES-GCM ciphertext and a 16-byte authentication tag. SHA-256 covers that payload. The reader checks the digest and authenticated decryption, then validates the complete ledger before offering a preview. Both import modes replace the whole journal only after confirmation. Keep the password separately. There is no recovery service.

The test fixture in `shared-spec/archive.json` contains synthetic data encrypted independently using the test password `coral-123`. Both test targets use it.

## CI and release

Run native builds through GitHub Actions. The Android release step requires `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` (upload) and `ANDROID_KEY_PASSWORD`. Use an RSA upload key. CI inspects the APK and AAB permissions, release signature, package and target SDK. The iOS test job uses XcodeGen and an available iPhone simulator on macos-15.

TestFlight uses `APPLE_TEAM_ID`, `IOS_DEV_CERT_P12`, `IOS_CERT_PASSWORD`, `ASC_API_KEY_ID`, `ASC_API_ISSUER_ID` and `ASC_API_KEY_P8`. As in FrameCut, pushes matching the TestFlight workflow trigger an upload. Manual dispatch also supports signing without uploading.

Before distribution, check both store sandboxes for purchase, pending purchase, restore, revocation and offline relaunch. On devices, exchange a CSV and encrypted archive in both directions, verify cancellation and incorrect passwords preserve the journal, and inspect the PDF and all ten languages on compact screens.
