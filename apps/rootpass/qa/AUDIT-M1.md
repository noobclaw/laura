# Rootpass M1 — independent audit

Date: 2026-12-06 · Branch `app/rootpass` (HEAD eecaccc) · Auditor did not write this code. No Swift compiler was available, so every finding comes from reading the code. CI results (`rootpass-ci` branch) were not available to check against.

Scope: PLAN/TEARDOWN/VALIDATION, every file under Rootpass/, RootpassTests/, RootpassUITests/, project.yml, Info.plist, PrivacyInfo.xcprivacy, localization/*.py, scripts/build_strings.py and check_strings.py.

**Bottom line**: the core math is right (offsets, rolling, cutback, take-out, arcs, miter, branch/saddle intersection, pipe OD and wall table). I found no likely compile errors. **Three P0s block release**: (1) the on-screen and share-card template preview shows the cut on the wrong side, and nothing printed says which edge goes on the pipe end; (2) a large number crashes the app; (3) the store listing folder is empty and the privacy page is only on `main`.

---

## P0 — fix before TestFlight or review

### P0-1 Template preview is flipped relative to the print, and the print has no orientation instruction (wrong cut)
- **Where**: `Design/Diagrams.swift:308-315` (TemplatePreview shades the waste *above* the line), `Render/TemplateRenderer.swift:18-27` (`wrap`: distance from the bottom reference edge to the cut line = `below + (t − t_min)`), `Core/TemplateGeometry.swift:276`.
- **What's wrong**: `t(φ)` is the distance along the branch axis from the header axis to the intersection. The branch pipe is *longest* where `t` is *smallest* (the fish-mouth points at ±90° on a square tee). So:
  - If the bottom edge sits on the pipe's square end and the strip between that edge and the line is scrap, then the **print is correct**.
  - The **preview** (and the share card, which uses the same view) says the opposite: the material below the line is kept and the material above it is waste. That puts the body of the pipe on the bottom-edge side, which **inverts the cope**. On an equal tee you get sharp V valleys at 90°/270° and rounded peaks at 0°/180°, which is an upside-down fish-mouth.
  - Neither the print nor the UI says which edge goes on the pipe end. A fitter who follows the on-screen picture cuts the cope upside down and scraps the pipe. A lateral is not symmetric, so it fails too. A miter is symmetric under φ+180°, so it is unaffected apart from its quadrant labels.
- **Failure scenario**: 4" on 6" fish-mouth. The fitter sees the shaded preview and puts the edge on the pipe body side. The crest comes out 0.88" long instead of short, and the branch won't sit on the header.
- **Fix**: choose one convention and draw it everywhere:
  - Either shade the band between the cut line and the bottom edge as waste in TemplatePreview, and print "ALIGN THIS EDGE WITH THE SQUARE PIPE END — cut away between edge and line" along the reference edge.
  - Or flip the curve (`y = t_max − t`), so the reference edge goes on the pipe body and the waste is above the line, and update the preview to match.
  - Also label the 0° guide on the print and the preview ("0° = on header centerline / crest"; for laterals, "0° = heel").
  - Add a unit test that the template's distance from the reference edge is smallest at φ=90° for a square tee, under whichever convention you pick.

### P0-2 Crash: `Length.format` traps on large values
- **Where**: `Core/Length.swift:59`: `Int((abs(inches) * Double(denominator)).rounded())`.
- **What's wrong**: `Int(Double)` traps when the value is above `Int.max`. The threshold is about 5.8e17 inches at /16 and about 1.4e17 at /64 (the LengthField `onAppear` formats at /64).
- **Failure scenarios**:
  - Type 18 nines, or `1e18`, into any LengthField. `Length.parse` accepts it because `Double("1e18")` is finite, and the next render crashes.
  - In the Ft-in calc, `999999 × 999999 × 999999 =` crashes.
  - At 11.25°, `run = offset / tan` makes the overflow even easier to reach.
- **Fix**:
  - `guard abs(inches) < 1e9 else { return "—" }` (or scientific notation) in `format`.
  - Clamp `Length.parse` results to a sane range (for example ≤ 100,000 in) and reject `e` notation and hex (`Double("0x10")` currently parses as 16).
  - Also check `isFinite` on fraction numerators (`Length.swift:44`; `"nan/2"` currently gives NaN).

### P0-3 Store and privacy deliverables missing for submission (2.1 / 5.1.1)
- `apps/rootpass/store/` is **empty**: no listing copy, keywords or review notes. PLAN §18-5 promises a review note and a screen recording; CLAUDE.md requires `store/`. Also missing: `design-brief.md`, `TEST-CASES.md` and `store/glossary.md`, all referenced by PLAN §6.1/§15/§17 and the UITests header.
- The privacy page `privacy/rootpass/` exists only on `origin/main` (commit 4724a28), not on this branch. Its deployment to `https://256btc.com/privacy/rootpass/` is unverified, and that URL is the in-app privacy link (`Rules.swift:463`). A dead privacy link is an automatic rejection.
- **Fix**: write `store/` (10-language listing, review note "difference from a calculator: 1:1 printable wrap templates — Templates tab, Print 1:1, 4" free"). Deploy the privacy page and curl it before submitting.

---

## P1 — broken feature, wrong UX, missing requirement

### Template printing
- **P1-1 Overlap "alignment marks" mislead** (`TemplateRenderer.swift:115-120`). The crosses are drawn at the page-area corners. With `stepX = area.width − 36`, the right-edge cross on page n is at drawing x = n·step + width, but the left-edge cross on page n+1 is at x = (n+1)·step = n·step + width − 36. Lining up the crosses therefore shortens the wrap by **0.5" per seam**, so the strip won't close on the pipe.
  - Every free 4" template is 2 pages: 14.14" of wrap on a 10" Letter area.
  - Fix: draw registration ticks in *drawing* coordinates at each seam (x = k·step and k·step + overlap), labelled "A↔A", and shade the overlap band. Remove the corner crosses. Print a page grid position (e.g. "row 1 · col 2").
- **P1-2 Branch template ignores wall thickness** (PLAN §8 promised an "outside/inside surface" option). `TemplateGeometry.branch` takes a `cutRadius` parameter, but `TemplatesView.swift:254` never passes it, so the intersection is always OD on OD.
  - Example: 4" sch80 on 6". OD depth is 0.881", ID depth is 0.608", a difference of 0.27".
  - Fix: add a "Set-on / Set-in" toggle (set-on uses the branch ID for the intersection, set-in uses the OD; the paper wraps the OD either way). Use the same toggle for the saddle hole, which is currently always sized to the branch OD (`TemplateGeometry.swift:285`); set-on branches need the hole at the ID.
- **P1-3 Large Pro templates print hundreds of pages with no warning.** Example: 48" lateral at 30° is about 16 columns × 15 rows ≈ 240 Letter pages. Fix: show the page count before Print/PDF and confirm above ~12 pages.

### Data and numbers
- **P1-4 Thread make-up values for 4" and up look short** (`PipeData.swift:241-245`). The code has 4" 1-1/16, 5" 1-3/16, 6" 1-3/16, 8" 1-5/16, 10" 1-1/2, 12" 1-5/8. The commonly published fitter table has 1-1/8, 1-1/4, 1-5/16, 1-7/16, 1-5/8, 1-3/4, so the code is 1/16"–1/8" low. Sizes up to 3-1/2" match. Fix: cite one source (ASME B1.20.1 L1+L3, or the chart you trust) and correct the table.
- **P1-5 Elbows listed for sizes that have no B16.9 butt-weld elbow** (`PipeData.swift:178-181`; `PipeDataView.swift:83-88`; ElbowTool). Pro users see LR/SR/3R take-outs for 1/8"–3/8", short-radius for 1/2"–3/4", and 3R for 1/2". These fittings don't exist, so the numbers are invented. Fix: return nil and hide the rows for those sizes.
- **P1-6 Data footer and "About the data" cite B36.19M (stainless), but there are no stainless schedules (5S/10S/40S/80S).** PLAN M1 promises steel, stainless, copper and PVC; only carbon-steel schedules exist. Either add the materials or remove the claim. Also missing from PLAN §4: custom water density.

### Calculators and state
- **P1-7 LengthField silently keeps the old value** (`Components.swift:28-36`).
  - Typing a negative value (`-5`) is ignored (`v >= 0`), but the caption still shows the previous value (e.g. 2'), so the text field and the result disagree with no warning.
  - Fix: show the warning caption whenever the input is rejected, not only when it fails to parse.
  - The same field also has no sync from outside: `rootGap` is shared with Settings, so changing the gap in Settings leaves CutLengthTool's text stale while the caption shows the new value. Fix: in `.onChange(of: value)`, update `text` when not focused.
- **P1-8 Missing M1 features** (PLAN §16 M1 and §4 rows without an M2 tag):
  - T-OFF-04 back-to-back elbows: missing.
  - Threaded elbow take-out (150/300/3000/6000): missing; only make-up is shown in Data.
  - T-OFF-03 unequal spacing: missing.
  - T-CALC-02 right triangle and T-CALC-03 unit conversion / memory: missing.
  - Tape copy: missing.
  - T-UX-02 "diagram + how to measure" on every calculator: only Offset and Rolling have diagrams.
  - Template eccentric branch (PLAN §8): missing.
- **P1-9 "Rate Rootpass" can do nothing** (`SettingsView.swift:190`, `Rules.swift:462`). `appStoreID` is nil, so the button calls `requestReview()`. Apple says not to call that from a button because the system may show nothing (quota), which looks like a dead button to a reviewer (2.1). Fix: fill in `appStoreID` before release and always open `write-review`.
- **P1-10 Review card trigger differs from PLAN §11.** `ReviewGate` (`Rules.swift:439`) also fires on `calculations >= 25`. `noteCalculation()` runs on every parsed keystroke (`.onChange(of: offset)`), so the card can slide up in the middle of typing a number. The PLAN trigger is 3 templates or 5 saved jobs. Fix: drop the calculation trigger, or count only Share/Make-template actions.

### Language switch
- **P1-11 Language switch rebuilds the root while the Settings sheet is up** (`RootpassApp.swift:191`, `.id(model.language.code)`). The sheet is torn down and presented again from the new RootView: LanguagePicker pops, and there is a known risk of "attempt to present while presenting". If presentation fails, `showSettings` stays `true` and the gear button stops working until relaunch.
  - Verify on a device. Safer: key `.id` on the TabView *content* only, or dismiss Settings, then apply the language.

---

## P2 — polish and robustness

### Parsing and formatting (`Length.swift`)
- Smart quotes `“` (U+201C) and `‘` (U+2018) are not normalised. iOS inserts them after a space.
- `"0'"` returns nil. `"8 1/2'"` (fractional feet) returns nil. `ft` is not understood.
- `","` is treated as a decimal point, so `"1,250mm"` parses as 1.25 mm. The test asserts `"12,5"`, so it's intentional, but consider rejecting a comma followed by 3 digits.
- `"3/8 6"` is accepted as 6.375. It should be rejected (fraction before whole).
- `format(-0.01)` returns `-0"`. Check the sign after rounding.
- Feet with zero inches and a fraction print `8' 3/8"`. Fitters write `8' 0 3/8"`.

### Fraction calculator (`FractionCalculatorView.swift`)
- `op()` drops an invalid entry with no error when an operation is pending (lines 192-199): `5 + 3/ ×` silently loses `3/`.
- `÷ 0` sets `error`, but `equals` still appends `= <old value>` to the tape and sets `lastResult` (lines 204-209).
- `×`/`÷` parse the operand as a length, so `× 2'` multiplies by 24.
- The `space` key label is English text (`Text(verbatim: "space")`) and is never localised.

### Angles (`AnglePicker`)
- The stepper allows 1–90° everywhere. At <15° in Templates the message says "Choose a branch no larger than the header" (wrong message). At 90° in Rolling it says "Enter a rise or a roll." Pass a per-tool range and show the right message.

### Settings and paywall
- The "Default root gap" picker shows a blank selection when the gap was typed in Cut length (e.g. 0.1). Add a "Custom" tag or snap the value.
- Paywall: `pro.message` is not cleared before a new purchase or restore, so a stale error can show.
- Paywall: "Shared with your family" requires Family Sharing to be switched on for the IAP in App Store Connect (it can't be undone). Confirm it, or drop the claim.

### Localisation
- Printed template details and the size picker show English "OD" (`TemplatesView.swift:382-387`, `Components.swift:133,142`) even though "OD" has a translation (AD/DE/外径).
- `"Must measure exactly 2 in (50.8 mm). If not, print at 100% / Actual size."` contains a bare `%` in a `String(localized:)` key. Check on a device that the footer renders and that the exported xliff key matches the catalog (`%` vs `%%`). The CI l10n gate would show a mismatch. Easiest fix is to avoid `%` ("Actual Size / 100 percent").
- German and Spanish template-kind titles in the 4-segment picker will probably truncate. Check the screenshots.

### Review prompt
- The two-step review card only sends happy users to `requestReview` ("sentiment gating"). Apple 5.6.1 tolerates this but discourages custom pre-prompts. Low risk.

### Template details
- The horizontal guide on the hole template has no label.
- Miter: no segment centre length for multi-weld turns.
- Hole template "℄" label: the midpoint is mathematically correct. It equals the branch axis's crest-line intersection at R·cot β; I verified this numerically, so no fix is needed.

### UI tests
- `TC_TPL_07` relies on a SwiftUI `Canvas` showing up as `otherElements`/`images["template-preview"]`, which is often not exposed. Add `.accessibilityElement()` plus a label to the preview, or assert on `tpl-depth` only.
- `open-settings` exists in all three tabs' toolbars. `app.buttons["open-settings"].tap()` can hit "multiple matches" once more than one tab has been visited. Use `.firstMatch` everywhere.

### Printing
- PDFs from "Save PDF" will be scaled to fit when printed from Files/Preview. The ruler catches this, but say "Actual Size" in the share sheet hint as well.

---

## Verified correct (no action)

### Math
- **Simple offset**: travel = O/sinθ, run = O/tanθ. The PLAN example (24" at 45°) gives 33 15/16".
- **Rolling offset**: TO = √(rise² + roll²), travel = TO/sinθ, setback = TO/tanθ.
- **Parallel cutback**: S·tan(θ/2).
- **Elbow take-out**: R·tan(θ/2).
- **Elbow arcs**: heel (R + OD/2)θ, centreline Rθ, throat (R − OD/2)θ.
- **Cut length**: c-c − both take-outs − 2 gaps.
- **Slope**: conversions are correct.
- **Branch intersection**: t(φ) = (√(R² − (r sinφ)²) + r cosφ cosβ)/sinβ. I re-derived this; the sign is only a phase convention, and the template wraps the branch OD.
- **Saddle hole**: axial = t cosβ + r cosφ sinβ, circumferential arc = R·atan2(r sinφ, z), drawn on the header OD.
- **Miter**: height r·tanα(1 + cosφ), with α = deflection/(2·welds). This is the right per-cut angle for N welds, the depth is OD·tanα, and the template correctly wraps the OD.

### Length parsing and formatting
- Field notation that works: `8' 6 3/8"`, `8'6-3/8`, `8'-6`, `6-3/8`, `250mm`, negative, `8'`, `6"`, `1/2"`.
- Rounding carries correctly: 15.999 → `1' 4"`, 1.99999 → `2"`.

### Pipe data (spot-checked against B36.10M)
- OD and sch10/40/80/160 walls are correct for every size I checked.
- STD = sch40 up to 10", 0.375 from 12". XS = sch80 up to 8", 0.500 from 10".
- LR = 1.5×NPS, with 1/2" LR = 1.5".
- Weight formula = 10.69(OD − t)t; water formula = 0.3405·ID².

### Printing pipeline
- PDF scale is 72 pt/in.
- PDF page is Letter landscape 792×612 (US/CA/MX/PH/CL/CO/VE), otherwise A4 landscape 842×595.
- The print renderer draws into `printableRect` in UIKit y-down coordinates with no scaling.
- A 64 pt footer is reserved on every page, and the 2" calibration ruler (1/8" ticks) is on every page.
- The tiler always produces at least one page and can't loop forever (step ≥ 36 pt).

### Pro gating
- Free template print sizes are {2, 2-1/2, 3, 4}, which matches "Free: print 2"–4"" (3-1/2 can't be selected free anyway).
- The header must be one of the 12 free data sizes.
- The defaults (4" on 6", and 4" miter) can be printed free, so a reviewer sees the signature feature without paying (4.3 defence OK).
- PDF export is Pro only. Locked sizes open the paywall.

### StoreKit and paywall
- Uses StoreKit 2. Shows the real `displayPrice` with a spinner, never a hard-coded price.
- Restore and Privacy buttons are present. `Transaction.updates` is listened to from launch.
- Entitlements are checked offline from local data.

### Sheets
- The Settings paywall vs root paywall binding is logically sound. The root binding returns nil while Settings is up, Settings has its own `sheet(item:)`, and no path leaves `paywall` non-nil when Settings closes.

### Privacy and project settings
- PrivacyInfo: no collection or tracking. The only required-reason API is UserDefaults CA92.1, which is accurate.
- No permissions are requested. Encryption flag is false. The app is iPhone-only and portrait-only.

### Localisation
- All 155 keys are present in 10 languages. Format specifiers match: `%lld` for Int (page numbers, "Pipe %lld starts back") and `%@` for String.
- `Text(verbatim:)` is used only for numbers, sizes and brand text, apart from the `space` key and "OD" noted above.

### Accessibility identifiers
- Every identifier the UI tests use exists in the views.
