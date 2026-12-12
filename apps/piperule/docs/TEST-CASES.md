# PipeRule verification

The acceptance matrix follows the five field checks D1–D5 in PLAN.md. The engineering specification supersedes the old concept image and plan for the 45° fitting and metric cut. The plan’s example of 6″ per fitting is the 90° center-to-end dimension. The standard sample uses two 2½″ fittings.

## Repeatable checks

From the repository root on Windows, run the following commands. The first two need only Windows PowerShell. The Android build uses JDK 17, Android platform 35 and Build Tools 35.0.0.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File shared-spec/verify_math.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File shared-spec/verify_resources.ps1
Set-Location android
.\gradlew.bat :app:assembleDebug :app:testDebugUnitTest
& "$env:ANDROID_HOME/build-tools/35.0.0/aapt.exe" dump permissions app/build/outputs/apk/debug/app-debug.apk
```

On macOS, install XcodeGen, run `cd ios && xcodegen generate`, open PipeRule.xcodeproj and run the PipeRule scheme tests on an iOS 17 or newer simulator. The iOS workflow chooses an installed iPhone automatically.

## Golden cases · P0

Both test targets read the same JSON. The comparison tolerance is 10⁻⁹ in the indicated units. The table abbreviates irrational values. Linear arguments are inches and angles are degrees. Round the final dimension to the selected tick, ties away from zero. Multiply those rounded inches by 25.4 for the displayed metric equivalent, then round to one decimal. Never round travel before subtracting take-offs.

| ID | Input | Expected result |
|---|---|---|
| 01 | 3′ 7-3/8″ + 2′ 5-3/4″ | 73.125″ = 6′ 1-1/8″, 1857.4 mm |
| 02 | 1′ − 1′ 2-1/16″ | −2-1/16″ |
| 03 | 6-1/8″ × 7 | 42.875″ |
| 04 | 4′ 9″ ÷ 8 | 7.125″ |
| 05 | −11.9921875″ at 1/64 | −12″, −304.8 mm |
| 06 | 0.015625″ at 1/32 | 1/32″, 0.8 mm |
| 07 | 42″ run, 45°, NPS 4 LR, 1/16 | Rise 42″, travel 59.39696962″ → 4′ 11-3/8″, take-off 2 × 2.500″, cut 4′ 6-3/8″, 1381.1 mm |
| 08 | 60″ run, 30°, NPS 4 LR, 1/8 | Rise 34.641016″, travel 69.282032″, take-off 1.607695″ each, cut 66.125″, 1679.6 mm |
| 09 | Roll 12″, rise 16″, 45°, NPS 4 LR | True offset 20″, travel 28.284271″, raw cut 23.284271″ |
| 10 | Roll 5″, rise 12″, 30°, NPS 4 LR | True offset 13″, travel 26″, raw cut 22.784610″ |
| 11 | Radius 6″, retained bend 37.5° | Tangent 6 tan(18.75°), centerline arc 1.25π″ |
| 12 | Header OD 8″, branch OD 4″, 90°, 16 stations | Compare all 32 scalars. Station i uses x = πi/4, depth = 4 − √(16 − 4 sin²(πi/8)). Station 4 depth 0.535898″. |
| 13 | Run 144″, rise 3″ | 2.083333%, 0.25 in/ft, 1.193489° |
| 14 | Total rise 105″, run 154″, 15 risers | 7″ rise, 14 treads at 11″ |
| 15 | Rafter run 144″, rise 60″ | 156″ diagonal |

## Native and store acceptance

Use both operating systems. Record OS, build, language, device, observed output and a screenshot or receipt state. Device cases below are procedures, not recorded passes.

| Priority | Area | Procedure | Pass condition |
|---|---|---|---|
| P0 | D1 cold start | Clear local state, enable airplane mode, launch and run 01 and 07. | Offset prefilled, no network blocking. Both readings match. |
| P0 | D2 geometry | Run 07–11. Switch LR/SR, disable deduction and re-enable. | Travel stays unchanged by fitting selection. Recompute tangent from radius × tan(angle/2) for cutbacks. 45° LR uses table. |
| P0 | D3 ownership | Use store test account, cancel checkout, simulate pending payment, then complete the one-time purchase. | Only verified Apple or purchased Play state unlocks. Play acknowledges and retries an unacknowledged purchase on refresh. |
| P0 | D3 offline cache | Force quit after purchase. Start offline and use all Pro tools. Reconnect, reinstall, restore. | Pro survives offline restart. Ownership can be recovered from the original store account. A failed restore preserves existing access. |
| P0 | Free boundary | Check ½″ and 4″ Sch 40. Attempt 5″, Sch 80, Rolling, Coping, Stair and Rafter. Try Slope. | Restricted selections display paywall and preserve prior selection. Slope remains free. |
| P0 | Cut limit | Save three valid cuts, attempt fourth, dismiss, delete one and save again. Repeat after unlock. | Free count never exceeds three. Removing one releases a slot. Pro can save four or more. Invalid input consumes no slot. |
| P0 | Compliance | Dump packaged permissions, inspect privacy manifest, check product types and network traffic in airplane mode. | Android requests only com.android.vending.BILLING. No trackers, ad identifier, camera, location, contacts or media permissions. Both products are single purchases. |
| P0 | D4 sharing | Enter a sensitive project name, export nine cuts. Inspect PNG dimensions and metadata, open CSV. | Two 1080×1350 cards, no project name, location or personal metadata. UTF-8 CSV correctly quotes commas and double quotes. |
| P1 | D5 localization | Switch through ten languages, relaunch, inspect all tabs and paywall, open policy and change language on page. | Selected language persists, query tag matches, numeric units remain unambiguous. |
| P1 | Catalog | Select NPS 4 Sch 40, change class, toggle mm and apply. Check unavailable schedules. | OD 4.500, ID 4.026, wall 0.237. Class 150 OD 9, circle 7.5, 8 × 5/8. Class 300 OD 10, circle 7.875, 8 × 3/4. |
| P1 | Saddle | Repeat case 12 at 8, 12, 16 and 32 stations. Try branch larger than header. | Curve closes at one circumference and symmetry holds at 90°. Invalid geometry cannot be saved. |
| P1 | Precision | Repeat 05–08 at all four scales. Try zero denominator and run, negative cuts, 90° simple offsets. | No crashes or nonfinite saved cuts. Metric label follows the rounded fraction. |
| P1 | Metric midpoint | Enter 1¾″ and −1¾″ at 1/16. | Display 44.5 mm and −44.5 mm. Compute in tenths using 254 to avoid rounding below the midpoint. |
| P1 | Review | Complete five valid calculations including one save. Dismiss invitation and repeat within 30 days. | No prompt before eligibility, no repeat in cooldown, manual rating stays available. |
| P2 | Appearance | Compare 390 × 844 with Codex B. Check small displays, large fonts, daylight, rotation, and long translations. | Readout, fitting choice, arrows and keypad remain usable. Record any clipping. |
| P2 | Privacy page | Test all language tags and an unknown tag with site scripts loaded locally. | Ten translated policies, English fallback, no external assets or telemetry. |

## Catalog and release notes

- The catalog is in inches. ID = OD − 2 × wall. B36.10M Schedule 160 at NPS 3½ and Schedule 40 at NPS 22 are unspecified and omitted from pickers. The 90° LR and SR fields follow the requested nominal 1.5D and D conventions. Small manufactured elbows can have catalog exceptions. Confirm actual fitting dimensions and tolerances against the applicable licensed edition and manufacturer before field release.
- Flange values were cross-checked against the [Texas Flange Class 150](https://www.texasflange.com/products/flange-dims-weights/ansi-b16-5-forged-flanges/class-150/) and [Class 300](https://www.texasflange.com/products/flange-dims-weights/ansi-b16-5-forged-flanges/class-300/) charts. Nominal bolt diameter is 1/8″ less than the hole diameter. The drawings illustrate geometry and are not printable scale templates.
- The coping table measures along a centered branch circumference from station 0. It reports axial depth relative to that station. It excludes weld gaps, kerf and wall preparation. Stair count assumes the upper landing is the last step.
- Configure `com.laura.piperule.pro_unlock` as a non-consumable and one-time in-app product at USD 14.99 in the two store consoles. Use test accounts, store signing and device tests before distribution. Publish the supplied privacy page at https://256btc.com/privacy/piperule/ before validating the external link.
