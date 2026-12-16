# QuiltCut · Sampler Yardage Calc

The app payload follows FrameCut. In `noobclaw/laura` on `app/quiltcut`, place the contents of this directory under `apps/quiltcut/` except for `.github/workflows/`, which belongs at repository root. The standalone privacy file is `privacy/quiltcut/index.html`. Serve it at `https://256btc.com/privacy/quiltcut/` with optional `?lang=zh-Hant` or another supported language tag.

## Project and cutting model

- The free editable tutorial is 60″ × 72″. A 36″ × 48″ panel and eighteen 12″ Ohio Star and Nine-Patch blocks fill the layout. The app places the focal panel first and fills available rectangles in reading order. It reports pieces that cannot fit the preview. The cutting list includes all requested pieces.
- Finished dimensions are stored in inches. Unit changes only change presentation. Set the usable fabric width after excluding selvages. Keep rotation disabled for directional fabrics. When enabled, the planner may turn a size 90° if that saves strip length or makes it fit.
- Add ¼″ per seam. HST pairs use squares ⅞″ larger than finished size. QST pairs use 1¼″ extra. Ohio Stars use four corner squares, a center square and two QST pairs. Flying Geese use the stitch-and-flip method with two corner squares.
- The planner groups shared fabrics, orders tall cuts first and uses the smallest fitting rectangular offcut. This is a deterministic strip plan with no guarantee of a global minimum. Purchases round up in 4½″ or 9″ increments. The original purchase includes that rounding surplus.
- Mark cuts in the displayed order, one piece or one row at a time. Each cut consumes its actual rectangle. Marking a good piece ruined puts one replacement in the queue without returning the spoiled fabric. The first cut needing extra fabric records the displayed additional purchase. Changing block geometry, grouping, grain or rounding requires confirmation to reset the cutting record.
- Backing and batting include the selected 4″ or 8″ total excess on each dimension. Subtract ½″ for each backing join. Binding adds 12″ for finishing and deducts a strip width per join. Bias uses centered 45° strips in equal squares, measured on the shorter edge. Divide the strip count equally between the squares. Border estimates assume side borders first and include joining allowance.
- Project data and entitlement caches stay local. No embedded network, ad, analytics or login service is used. Store transactions and restores use the operating system store. Sharing and the privacy link are user initiated.

## Distribution

Configure `com.laura.quiltcut.pro_unlock` as a permanent, non-consumable purchase for US$14.99 in both stores for `com.laura.quiltcut`. The localized store price replaces the US fallback. Pro covers additional projects, recuts and PDF export. The tutorial and Basics calculators are free.

The default Android configuration uses Billing 7.1.1. CI tests that configuration and uses `-Pplay8=true` for the signed Play release because [Google’s v7 extension ended November 1, 2026](https://developer.android.com/google/play/billing/deprecation-faq). Both adapters share the same purchase, acknowledgment and restore implementation.

- Android signing uses `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. The RSA alias must produce `META-INF/UPLOAD.RSA`. Release CI fails if the signing material is missing.
- TestFlight uses `APPLE_TEAM_ID`, `IOS_DEV_CERT_P12`, `IOS_CERT_PASSWORD`, `ASC_API_KEY_P8`, `ASC_API_KEY_ID` and `ASC_API_ISSUER_ID`. Matching pushes trigger upload, and manual dispatch supports disabling upload.
- The standard-library check `python3 scripts/verify.py` covers locale parity, policy sections, artwork, icon formats, permissions and privacy metadata. Native Gradle and Xcode builds belong in GitHub Actions.
- Before distribution, verify CI, install the signed builds, exercise cancelled and pending purchases, offline access, restoration, revocation, the third-save review prompt and multipage PDF sharing in the platform sandboxes.
