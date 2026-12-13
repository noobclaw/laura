# KilnKeep — Pottery & Glaze Log

Native iOS 17+ and Android 26+ apps. The package and bundle identifier is `com.laura.kilnkeep`.

## Repository layout and release

Place the app files under `apps/kilnkeep/` on `noobclaw/laura`, branch `app/kilnkeep`. Install the two files in this directory’s `.github/workflows/` at the **repository root**. Publish `privacy/kilnkeep/index.html` at [the privacy URL](https://256btc.com/privacy/kilnkeep/?lang=en). The page needs no external assets or server-side code.

Use GitHub Actions for native builds, JUnit, lint, packaged APK permission inspection and XCTest. CI runs both PowerShell verifiers before the Android build. XcodeGen resolves ZIPFoundation 0.9.19. The Android wrapper is pinned to Gradle 8.11.1.

* Android signing uses `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Without the keystore, the CI workflow uses the debug key. Only release a signed `KilnKeep-Android-Release-AAB` with the registered upload key.
* TestFlight uses `APPLE_TEAM_ID`, `ASC_API_KEY_P8`, `ASC_API_KEY_ID`, `ASC_API_ISSUER_ID`, `IOS_DEV_CERT_P12` and `IOS_CERT_PASSWORD`. A matching push triggers upload independently of CI. A manual run with upload disabled archives and signs without uploading.
* Configure the single non-consumable `com.laura.kilnkeep.pro_unlock` on both storefronts at USD 19.99. Store pricing takes precedence over the fallback display. Validate purchase, cancellation, pending approval, restore, refund and offline launch in the store sandboxes before distributing.

## Studio behavior

The empty gallery shows four editable examples. Saving the first personal piece hides them. Twelve personal pieces, calculations, the cone reference and metadata export are free. Pro adds unlimited pieces, saved recipes, firing logs, ZIP transfer and share cards. A free recipe draft can be scaled without saving. Tap the batch weight to type a target, drag the ruler in 10 g increments or use the 100 g buttons. Tap the shrinkage badge to select the unknown quantity and enter a test bar or capacity.

The Orton table uses the regular self-supporting columns in the [Orton temperature chart](https://www.ceramicraft.com.au/resources/orton-cone-temperature.pdf). Each cone has Celsius and Fahrenheit values at 60 °C/h, then Celsius and Fahrenheit at 150 °C/h. These are heatwork references. The 15 vectors include linear dimensions, measured shrinkage, mug and bowl volume, two batches and eight pairs of cones. A batch input is dry base grams, two base parts, additive percent and specific gravity. Expected outputs are three gram weights, three avoirdupois ounce weights and estimated water in mL. Water assumes additive volumes, solids at 2.5 g/mL and water at 1 g/mL. US fluid ounces are used for volume.

## Portable Studio Vault v1

The device catalog and export metadata share a UTF-8 JSON envelope. `records` holds the literal JSON array as a string. `sha256` is the lowercase digest of its UTF-8 bytes, so decoders verify the original bytes before parsing. JSON exports intentionally omit photo references. ZIP places `manifest.json` first and one original at `photos/<sha256>` per distinct content hash. Stage references are part of the checked records. A 32 MiB metadata limit and a 512 MiB per-original limit bound import size. Archives are unencrypted and may include photo metadata. SHA-256 detects corruption and does not authenticate a sender.

Merge preserves local records, ignores identical duplicates and keeps conflicts with separate IDs. Full ZIP replacement requires confirmation. Always keep an independent copy outside the app before removal or replacement. The native tests use `shared-spec/portable.zip` as a common import fixture. Before release, also exchange full archives between a physical iPhone and Android device and compare the restored originals.

The supplied set B artwork, launcher and bundled Fraunces and DM Sans fonts are packaged locally. Both apps include the font licenses.
