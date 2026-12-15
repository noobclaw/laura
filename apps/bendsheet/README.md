# BendSheet · Sheet Metal & DXF

This directory is the app subtree for `noobclaw/laura` on `app/bendsheet`. Place the app under `apps/bendsheet/` and the two workflow files in the repository root under `.github/workflows/`. The standalone privacy page is in `privacy/bendsheet/index.html` for publication at [256btc.com](https://256btc.com/privacy/bendsheet/).

## Shop workflow

Use the sliders icon on Bend to enter outside flange dimensions, inside radius, blank width, thickness and K. The angle is the amount of rotation from flat. Arrows reverse direction. Custom adds or removes bends. All dimensions are stored in millimeters. The inch display rounds the headline to sixteenths. Editors also accept decimals and fractions such as `1-3/32`. Copy uses decimal length in the selected unit.

Bend centers are cumulative from the left edge of the flat blank. Each straight span excludes the adjacent outside setbacks. Each center lies halfway through its bend allowance. The preview does not simulate tooling clearance, collisions, springback or cuts other than the rectangular perimeter.

Gauge 8–30 uses [nominal US thicknesses](https://coplain.com/tools/gauge-chart) with Brown & Sharpe for aluminum, brass and copper. Measure the stock when tolerances matter. The [radius estimates](https://www.ekinsun.com/capabilities/sheet-metal-bend-radius-chart/) and 8T die opening are starting points. Confirm with the actual temper, grain direction, tooling and a coupon. V openings on cards are in mm. The Amada and Trumpf cards are illustrative shop settings. Use measured test bends to calibrate a particular setup.

Save under an existing job name to append a revision. Saving under another name starts a new job. Choose a revision in Jobs before sharing it. PDF drawings fit the page. The 100 mm bar prints at actual size with print scaling disabled. DXF geometry uses the selected units at 1:1. Some R12 readers ignore the requested INSUNITS header. Confirm units and measure the 100 mm bar on the frozen CHECK layer before use. Select only CUT for the perimeter. BEND is a dashed reference layer.

## Release

Both stores use `com.laura.bendsheet` and a non-consumable `com.laura.bendsheet.pro_unlock` priced at USD 19.99. The store supplies the localized price. Free includes one 90° bend, gauge reference and three job names with revision history. Pro adds multiple bends, other angles, calibration, unlimited jobs and exports. Data stays local. Uninstalling can remove all jobs and cards. Store restore recovers the purchase only.

**Play submission blocker.** The requested BillingClient 7.1.1 pin is past [Google’s final v7 extension date](https://developer.android.com/google/play/billing/deprecation-faq) of November 1, 2026. A Play submission requires migration to a supported version. Store product configuration, review and live purchase validation are external to this source tree.

Builds and tests run in Actions only. Android signing needs an RSA upload key and the secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. CI verifies the signature before publishing the AAB artifact. TestFlight uses `ASC_API_KEY_P8`, `ASC_API_KEY_ID`, `ASC_API_ISSUER_ID`, `APPLE_TEAM_ID`, `IOS_DEV_CERT_P12` and `IOS_CERT_PASSWORD`. Matching branch pushes that touch iOS trigger the inherited TestFlight upload workflow. For an archive-only manual run, disable its upload input. Validate purchase, restore, offline reopening and exports on physical devices before distribution.
