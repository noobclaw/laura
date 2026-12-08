# Lathewise — independent correctness audit (Core + wiring)

Scope read: `Lathewise/Core/*.swift`, `Features/Profile|Thread|Tools`, `Design/Components.swift` (input fields), `LathewiseTests/CoreTests.swift`, `data/metric_6g.txt`, `data/metric_6H.txt`, `PLAN.md`.
Method: Geo/Profile/NoseComp/GCode/Infeed were ported line-for-line to Python (`/tmp/lw/*.py`) and run on all 7 templates plus extra hand-built cases. Each centre path was checked numerically (every sampled centre point lies exactly r from the profile). The thread tables were diffed against the data files and against ISO 965-1/-2 values I know. No Swift toolchain, so nothing was compiled.
Note: during the audit the sources were edited (`internal:` labels renamed to `isInternal:`, plus some view formatting). The logic was unchanged. Line numbers below are for the current files.

Rating: 🔴 a machinist could act on a wrong output (or the app crashes) · 🟡 misleading or edge case · 🟢 nit

---

## 🔴 Findings

### R1. G72 with G41/G42 emits the wrong compensation side, for both OD and ID
`Core/GCode.swift:153`: `let right = NoseComp.toolOnRight(body, isInternal:) != reversed`
`body` is already the reversed path, so `toolOnRight(body)` already returns the right side for the reversed direction. The extra `!= reversed` flips it a second time.
- Input: template "stepFillet" (OD), Cycle = G72, Method = G41/G42.
  - Actual: `N10 G00 Z-40.` / `G01 G42 X36. F0.1`
  - Expected: `G41`. The contour runs +Z, and the tool is above it, which is on the left.
- Input: template "blindBoreCorner" (ID), G72, G41/G42.
  - Actual: `G41`. Expected: `G42`.
- Effect: with tip number 3 or 2 set in the offset page, the control offsets the nose into the material. On diameters and faces the tip lands about 2r on the wrong side (about 4r on diameter), and on tapers and arcs it overcuts.
- The UI allows this combination: Cycle chips include G72 (`ProfileView.swift:542`) and Method chips include G41/G42 (`:175`). No test covers G72 together with g4x.
- Fix: `let right = NoseComp.toolOnRight(body, isInternal: isInternal)`.

### R2. A profile with zero net Z travel gets compensated on the wrong side (silent)
`Core/NoseComp.swift:10-13` picks the tool side from `last.b.z < first.a.z`. When the profile ends at the same Z it started (a facing profile drawn from the centre outward), `towardChuck` is false, and an OD profile gets "tool on the left".
- Input: OD, start X0 Z0, one element `point(X40, Z0)`, nose R0.8, tip coordinates on.
  - Actual tip path: `X-1.6 Z-1.6 → X38.4 Z-1.6`
  - Expected: `X-1.6 Z0 → X38.4 Z0`. On a face the imaginary tip of tip 3 runs on the drawing line.
  - Result: the face is cut 1.6 mm (2r) too deep, and the app shows no warning.
- The same happens for `X0 Z0 → X40 Z0 → X40 Z-5 → X60 Z-5 → X60 Z0`: every element is offset into the material.
- Fix: decide the side from the local material side, or at least throw an error when |ΔZ| ≈ 0.

### R3. Crash (Swift trap) when Depth/pass becomes 0 while a G73 program is shown
`Core/GCode.swift:145`: `Int((depth / s.roughDepth).rounded(.up))`. With `roughDepth == 0` this is `Int(+inf)` or `Int(NaN)`, which traps at run time.
- `ReqField` accepts 0 and commits on every keystroke (`Design/Components.swift:31-36`). Retyping "1.5" as "0.8" passes through "0".
- Input: template "outerArcGroove" or "innerArcGroove" (both pick G73 automatically), press Generate program, then edit Depth/pass.
  - Result: the app crashes.
- G71 and G72 do not crash, but they briefly print `G71 U0.` / `G72 W0.`.
- `roughPasses` guards against 0 (`GCode.swift:188`). `build` does not.

### R4. Face groove (G74): the tool reference corner is undocumented, and the source comment says the opposite of the math
`Core/Ops.swift:118-120`. The comment says "Reference = outer corner", but `xFirst = diameter − 2·tool` is only correct when the tool is touched off on its **inner** (smaller-Ø) corner. The face-groove UI has no reference chip and no text about it (`ToolsView.swift:199` hides the chip for `.face`).
- Input: Face G74, outer Ø60, inner Ø50, tool 3, depth 5.
  - Output: `G00 X54. Z2.` … `G74 X50. P2400 Z-5. Q1000`
  - With an outer-corner-referenced tool (the source's stated intent), this cuts Ø44–Ø54 instead of Ø50–Ø60. The groove is off by one tool width (6 mm on Ø) and goes into the wrong wall.
- Either the comment or the math is wrong. The UI must state which corner is the reference.

---

## 🟡 Findings

### Y1. G71/G72 profile end can lie beyond the cycle start point, likely FANUC alarm PS0322 (no check)
`GCode.swift:165-173`.
- Template "blindBoreCorner" (ID, hole Ø18, cycle start X17): the tip path runs down to X0.8, and the closing block is `N15 G01 X-0.2`. For an ID G71 this end is on the wrong side of the start X17, so the control is likely to alarm.
- OD case: the part is bigger than the stock (e.g. stepFillet with Stock Ø30). The close becomes `G01 X37.` with the start at X32. Nothing validates the stock against the profile.

### Y2. Forced G72 is never checked for monotonic shape
The monotonic warning is only computed for `.g71` (`GCode.swift:119`). If the user forces G72 on a profile that dips, the program is output with no warning.

### Y3. A fillet or chamfer that exactly uses up a segment is rejected as "corner too big"
`Profile.swift:129` and `:140` reject a remaining length of 0.
- Input: start X100, `zLine(100,→Z-30)` with corner R10, then `xLine(Z-30,→X120)`, then `zLine(120,→Z-60)`.
  - Result: error `cornerTooBig`.
  - This is a valid drawing (the R10 fillet takes the whole 10 mm step), and the final `filter { length > 1e-9 }` would handle it. The same applies to C1 on a 1 mm face.

### Y4. Concave radius exactly equal to the nose radius is rejected
`NoseComp.swift:29` requires `r2 > 1e-9`.
- Input: drawing fillet R0.8 with insert R0.8.
  - Result: error `noseTooBigForArc`, although the nose fits exactly. This is very common in practice. A groove exactly 2r wide is also rejected (`noseTooBig`).

### Y5. Taper tool: compensated start/end points are offset along the taper line by about r(1 − sin θ)
`Ops.swift:62-71`. The tip line itself is correct: its X at the start Z matches the textbook d − ΔX exactly. The endpoints are not intersected with the start/end Z planes.
- Input: D30 d28 L20, r0.8, lead-in 0, run-out 0.
  - Actual: compStart = X27.998 **Z-0.760**, compEnd = X29.998 **Z-20.760**
  - Textbook points: (X27.922, Z0) and (X29.922, Z-20)
- With lead-in below about 0.76, the G00 to "Start" lands inside the material. With run-out 0 against a shoulder, the nose goes 0.76 mm past Z-20. The ΔZ/ΔX shown on the same card do not agree with the point coordinates, which confuses users.

### Y6. Taper solver: if both C and α are entered, α is silently ignored when D, d and L are not all given
`Ops.swift:40`: `ratio ?? angle`.
- Input: D=40, L=20, α=60°, C=0.05.
  - Result: d = 39 and the displayed α = 2.864°. There is no "inconsistent" error, even though the user typed 60°.
  - The consistency check only runs in the D+d+L branch, and even there only C is checked, not α.

### Y7. Ellipse/parabola Z range is not validated: the macro alarms and the point list silently trims
`Ops.swift:164-196`, `ToolsView.swift:250`.
- Input: ellipse a=20, centre Z-20, From Z +5, To Z -20.
  - Macro output: `#1=25.` then `SQRT[1-#1*#1/[20.*20.]]`, a negative argument, so FANUC alarms (PS0119-type).
  - GSK point list: silently starts at Z0, not Z5.
- The UI only checks `pts.count >= 2`.

### Y8. Macro writes `Z[#1+-20.]`
`Ops.swift:185,188`. This appears for any negative centre Z, including the default input. "+-" (a binary operator followed by a sign) is not portable across FANUC and SYNTEC macro parsers. Emit `Z[#1-20.]` instead.

### Y9. Non-ASCII characters in the O-line comment of thread programs
`GCode.swift:55` uses `spec.name` as the title.
- Fine metric: `O0001 (M20×1.5)`. Trapezoidal: `(Tr20×4)`. Custom: `(Ø20×P2.5)`.
- "×" and "Ø" are outside ISO/EIA. FANUC TH/parity checks (and GSK) can reject the program on load. Use ASCII ("M20X1.5").

### Y10. Thread infeed: first pass is heavy, and the "first-cut cap" promised in PLAN §4 T-LW-04 is not in the UI
`Threads.swift:275-290`. With n = round(2P+1) and cumulative depth ∝ √k, the first pass is depth/√n:

| Thread | First pass (radial) | First pass (on Ø) | Textbook first pass on Ø |
|---|---|---|---|
| M20×2.5 | 0.663 | 1.33 | ≈1.0 |
| M24×3 | 0.736 | 1.47 | ≈1.2 |
| M48×5 | 0.979 | — | — |
| Tr20×4 | 0.750 | — | — |
| Tr40×7 | 1.033 | — | — |

- Sandvik's constant-area formula (φ = 0.3 first pass) gives ≈0.40 radial for M20×2.5.
- For trapezoidal threads with G92 (straight radial plunge of a full-form tool), a 1 mm first plunge is a tool-breakage risk.
- `ThreadCut.firstMax`, `minCut`, `finishAllowance` and `finishPasses` exist in the model but no view binds them (grep: only `ThreadView.swift:206` reads `firstMax`).
- The same first pass becomes the G76 `Q`.

### Y11. Thread depth 0 gives an empty program
A depth override of 0 (allowed) gives `Infeed.plan` → `[]`, so G92 has no cutting blocks at all, and G76 gets `P0`. No error is shown.

---

## 🟢 Nits

- **N1. Free end of the tip path overshoots by r.** Every Z-parallel last element is extended by r. Example: stepFillet ends at Z-40.4 for r = 0.4, and innerArcGroove at Z-61.5 for r = 1.5. This is fine for a free end, but it gouges an unmodelled shoulder.
- **N2. Arcs of 179° or more are shown only as R.** The node/tip tables show only "G02/G03 R…" (`ProfileView.swift:487,518`), and arcs over 180° need I/K. The program itself correctly switches to I/K.
- **N3. Possible FANUC alarm near 179° with R.** Endpoints are rounded to 0.001 (Ø) while R is exact. For arcs between about 176° and 179° with a small R, the rounded chord can exceed 2R, and some controls alarm. The I/K threshold could be lowered to about 170°.
- **N4. Multi-start taper thread.** Start Z shifts by k·P but the G92/G76 `R` is not recomputed. The error is k·P/32 on the radius, which is negligible in practice.
- **N5. "Turn OD before threading" and "Drill/bore" for R/Rc/NPT.** These show one cylinder value at the reference plane, but the blank needs a taper.
- **N6. Inconsistent external programming depths.** Metric external programs to d − 1.299P (the Chinese textbook value 0.6495P). Unified programs to d3 = d − 1.2269P (17/24H). "Minor Ø (d3)" and "Program to minor Ø" therefore differ for metric. Both are labelled and both are defensible.
- **N7. Speed card suggests `G50 S` equal to the rpm at the entered Ø.** If the user enters the largest diameter, G96 can never speed up.
- **N8. Comp toggle UI.** The toggle is bound to `== .manual`, so it shows OFF while G41/G42 is selected (`ProfileView.swift:159`).
- **N9. Gap of exactly 2r is rejected.** An ID groove of width exactly 2r is rejected; a hair less passes. This is conservative.
- **N10. Ellipse/parabola output has no nose compensation**, and no header or footer: it is a snippet only.

---

## Verified correct (hand-computed or numerically checked)

**Frame and arc direction.**
- Z right, X up, CW = G02. This matches the FANUC convention for programming the upper half with X up, and it holds for both rear- and front-turret lathes.
- Concave shoulder fillet = G02; convex ball end = G03.
- The tip-number chart matches the FANUC 3×3 layout (2-6-1 / 7-0-5 / 3-8-4).

**Hand-computed geometry cases.**

| Case | Profile result | Tip-path result |
|---|---|---|
| d100 → D120 shoulder, R5 corner | `G02 X110. Z-30. R5.` from (X100, Z-25) | r0.8: `G02 X108.4 Z-30. R4.2` from (X100, Z-25.8), then convex `G03 X120. Z-30.8 R0.8` |
| SR12 ball meeting Ø20 | end Z = −12 + √44 = −5.3668 | `G03 X19.867 Z-5.546 R12.4`, then `G03 X20. Z-5.767 R0.4` |
| Hemisphere SR10 | `G03 X20. Z-10. R10.` | `G03 … R10.8` |
| Ø16 → 15° taper → Ø30, R2/R3 fillets | tangent points X16 Z-9.7367 / X16.1363 Z-10.2543 and X29.7956 Z-35.7429 / X30 Z-36.5193; tangent lengths R·tan 7.5° | — |
| 30° line meeting circle (X60, Z-30) R10 | first crossing X46.254 Z-22.736, picked correctly | — |
| Fillets between a line and a concave arc, a line and a convex arc, and a ball and a cylinder | turn angle at every joint is 0.000° | — |
| Equal-leg chamfer C2 on a 45°/90° corner | correct | — |

**Nose compensation.**
- Offset side is correct for OD and ID going toward the chuck.
- Convex corners get an arc of radius r about the vertex; concave corners are trimmed.
- On every template and test shape, the sampled centre-to-profile distance equals r (to 1e-3).
- Narrow grooves, V-grooves and too-small concave arcs raise errors.
- Imaginary tip: tip 3 = (−r, −r) and tip 2 = (−r, +r), both correct.
- Taper correction ΔZ = r(1 − tan(θ/2)), ΔX = 2ΔZ·tan θ with θ = half cone angle. This matches my derivation r(sin θ + cos θ − 1)/sin θ and the tip line.

**G-code formats.**
- G71/G72/G73/G70 use the two-block FANUC format. P/Q are N numbers, U/W/R carry a decimal point, and the G73 R count is an integer.
- G72 runs from the far Z / large X end, with a Z-only first block.
- G76 first block: `P mm rr aa` (`010060`, `010055`, `010030`), Q in µm, R in mm. Second block: X Z [R] P(µm) Q(µm) F. The taper R sign is start − end.
- G92 taper R uses the same sign.
- G75/G74: P and Q in µm without a decimal point; the G75 left/right corner plunge positions are correct.
- I/K are signed radius increments.
- NC.f always writes a decimal point.

**Thread tables.**
- All 76 Swift rows equal the data files value-for-value.
- es(g) and EI(G) match the ISO 965-1 tabulated values (−21/−22/−28/−38/−53/−60/−63/−71/−75 µm, and so on).
- Spot-checked against ISO 965-2:

| Size | Class | Limits |
|---|---|---|
| M6 | 6g | 5.974 / 5.794 / 5.324 / 5.212 |
| M8×1.25 | 6g | 7.972 / 7.760 / 7.160 / 7.042 |
| M10×1.5 | 6g | 9.968 / 9.732 / 8.994 / 8.862 |
| M10×1.5 | 6H | 8.376 / 8.676 / 9.026 / 9.206 |
| M12×1.75 | 6g / 6H | correct |
| M20×2.5 | 6g | 19.958 / 19.623 / 18.334 / 18.164 |
| M20×2.5 | 6H | 17.294 / 17.744 / 18.376 / 18.600 |
| M24×3 | 6g | correct |
| M3.5, M2.5 | 6g / 6H | correct |
| M12×1, M25×1.5, M48×2, M50×1.5, M95×2, M100×6 | 6g / 6H | correct |

- TD1 values for P0.35 to P6 are correct.
- 6h and 6G derivations are correct.

**Basic thread formulas.**
- Metric: H = 0.866P, d2 = d − 0.649519P, D1 = d − 1.082532P, d3 = d − 1.226869P.
- UNC/UNF: sizes and TPI correct.
- BSP: majors 7.723 to 113.030, TPI, gauge lengths 4.0 to 25.4, and h = 0.640327P are correct. The 1:16 taper direction is correct for R and for Rc.
- NPT: OD and TPI correct. E0 = D − (0.05D + 1.1)p gives 0.75843 in for ½″; L2 = (0.8D + 6.8)p; h = 0.8p.
- Trapezoidal: ac (0.15 / 0.25 / 0.5 / 1), h3 = 0.5P + ac, d2 = d − 0.5P, D1 = d − P, D4 = d + 2ac, crest 0.366P, tip width 0.366P − 0.536ac.

**Infeed plan.** Strictly decreasing increments; the sum equals the rounded depth; minPass merging is correct.

**Multi-start threads.** F = lead; start shifted by one pitch per start; depth taken from pitch.

**Other tools.**
- Right-triangle solver: all four input branches correct.
- General triangles: SSS, SAS and ASA correct.
- Across corners: S / cos(π/n), including the triangle as 2× the inscribed Ø. Side = S·tan(π/n).
- Weight: hex area √3/2·S²; densities correct.
- rpm and Vc correct.
- Roughness: Ra = 0.0321 f²/r (0.903 µm at f0.15, r0.8) and Rt = f²/8r correct.
- ▽1 to ▽12 → Ra 50 … 0.025 matches the usual GB 1031 conversion.

---

## Fix status (2026-12-07, commit after 8d9a9fa)
| Finding | Status | Test |
|---|---|---|
| R1 G72 + G41/G42 side | fixed: side from the reversed body only | TC_PRG_08 |
| R2 zero-net-Z profiles | fixed: tool side from the material region (profile closed to the axis / to a large radius), not from net Z | TC_NOSE_06 |
| R3 crash at Depth/pass 0 | fixed: `badSettings` error before any division | TC_PRG_09 |
| R4 face groove reference | fixed: reference chip for face grooves (inner / outer corner), both formulas | — |
| Y1 part past stock | fixed: `stockTooSmall` error; blindBoreCorner template now ends at Ø20 over a Ø18 hole | TC_PRG_09, TC_TPL_01 |
| Y2 forced G72 monotonic | fixed: warning also for G72 | — |
| Y3 exact-fit corner | fixed | TC_NOSE_07 |
| Y4 nose R = fillet R, groove = 2r | fixed | TC_NOSE_07 |
| Y5 taper comp points | fixed: points on the same Z planes, X shifted by ΔX | TC_TAP_04 |
| Y6 angle vs ratio | fixed: disagreement reported | TC_TAP_04 |
| Y7 curve Z range | fixed: both ends must be on the curve, else a notice | — |
| Y8 `+-` in macro | fixed: `Z[#1-20.]` | — |
| Y9 non-ASCII titles | fixed: `NC.ascii` | TC_PRG_10 |
| Y10 heavy first pass | fixed: modified constant-area plan, default cap 0.25+0.1P (radius), editable "1st pass max" | TC_THR_07 |
| Y11 depth 0 | fixed: notice instead of a program | — |
| N1–N10 | left for M2 (documented); none changes a cut on the default paths | — |
