# Lathewise M2 — independent audit (2026-12-07)

Scope: `Lathewise/Core/OpsMore.swift`, `Fits.swift`, `FitsData.swift`, `data/iso286_gen.py`, `ProgramEdit.swift`,
`Features/Tools/ToolsMore.swift`, `Features/Programs/ProgramEditorView.swift`, `EVIDENCE.md`, new tests in `CoreTests.swift` (M2 section).
Method: no Swift toolchain here, so the generators, `Fits` lookup and `ProgramEdit.renumber/check` were ported line by line to Python
(`/tmp/audit/port.py`, `/tmp/audit/check.py`, `/tmp/audit/fits_check.py`) and run on the inputs below. No app files were changed.

Severity: 🔴 = build breaker, or wrong/unsafe output with no error shown · 🟡 = wrong in an edge case, or misleading · 🟢 = verified correct, or cosmetic.

---

## 🔴 Blockers

### R1. Build breaker: `struct Limits` is declared twice in the same module
- `Lathewise/Core/Fits.swift:11` `struct Limits: Equatable { upper, lower, max, min }`
- `Lathewise/Core/Threads.swift:118` `struct Limits: Equatable { majorMax, majorMin, pitchMax, … }` (M1, already in use by `MetricTolerance.limits`)
- Both are top-level types in the `Lathewise` target (project.yml takes the whole `Lathewise/` tree). Swift will report "invalid redeclaration of 'Limits'", and `Limits(...)` will be ambiguous in both files. **The M2 commit (2da281f) cannot compile.** The CI run for it was still queued when I checked (`gh run list`: run 47972089101, queued), so no green build exists for M2. None of the M2 tests have run.
- Fix: rename one of them, e.g. `FitLimits`.

### R2. Worm, plain G92 version (GSK/KND), multi-start: later starts stop short of the thread length
- `OpsMore.swift:95` `let ze = z1 + Double(k) * r.axialPitch`. This moves the **end** Z of start k by k·px as well as the start Z.
- Example: m2, d1 22.4, 2 starts, length 40, run-out 3. Start 1 ends at Z−43.000, **start 2 ends at Z−36.717**. The thread is meant to reach Z−40, so the second start is missing 3.28 mm of its groove. With 3 starts the third start is 9.57 mm short. No warning is shown.
- Shifting the end is not needed: G92 indexes the helix only at the start point. Two other code paths already keep the end fixed: the macro version of the same tool (`:84`, `Z\(z1)` for every start) and the M1 thread generator (`Threads.swift`, `z1` is the same for every start).
- Fix: `ze = z1`.

### R3. Worm left-right cutting: the Z shift uses up the lead-in and extends the run-out, and at large modules the cycle starts inside the part
- `OpsMore.swift:85-88` (macro) and `:104-107` (plain) shift both the start and the end by ±s. The largest shift s = (space(t₁) − tool)/2 − 0.05 is not checked against `leadIn` (6, fixed) or `runOut` (3, fixed). `WormView` (`ToolsMore.swift:24-39`) does not show these values, so the user cannot see or change them.
- Results (worm length 40 from Z0; Python port):

| input | max shift | lowest G92 start Z | deepest G92 end Z (declared end −43) |
|---|---|---|---|
| m2, w1.2 (defaults), FANUC macro | 1.594 | +4.406 | −44.594 |
| m4, d1 40, w1.5, macro | 3.743 | +2.257 | −46.743 |
| m5, d1 50, w1.0, macro | 5.142 | +0.858 | −48.142 |
| **m6, d1 60, w1.0, macro** | **6.292** | **−0.292** | −49.292 |
| **m6, d1 60, w1.0, GSK list** | **6.159** | **−0.159** | −49.159 |

- At m6 the block `G00 Z[6.+#3]`… `G00 Z[6.-#3]` places the tool at Z−0.29, which is past the front face. G92 then rapids X down to da−0.3 **inside the blank**: a rapid move into material, and threading begins with zero acceleration distance. At m4–m5 the lead-in falls to 0.9–2.3 mm for a lead of 12.6–15.7 mm/rev, so the start of the helix will not be synchronised.
- On every input, the shifted passes run up to s mm past the declared run-out, toward any shoulder. Even the defaults overrun by 1.6 mm, and the user is never told the program goes to Z−44.6.
- The shift itself is correct (see V1 below): it never exceeds the room at that depth, so the flanks are not overcut. The fault is only in where the shifted passes start and end.
- Fix: keep the end Z fixed at `z1`. For the "−s" side, start at `zs + lead − s` instead of `zs − s`; this is the same helix phase and keeps the full lead-in. Also either show the lead-in and run-out, or throw an error when the shift would exceed them.

### R4. Deep-hole drilling, point-list version (GSK/KND): the hole stops short after 500 pecks, with no error
- `OpsMore.swift:309` `while z > zEnd + 1e-9 && pecks.count < 500`. The plain program at `:353` writes exactly `r.pecks`.
- Example: Ø1 drill, depth 30, first peck 0.5, min peck 0.05. zEnd = −30.300, but **the last peck is at −26.735** (500 pecks).
- Example: Ø3, depth 60, peck 1.5, min peck 0.1. zEnd −60.901, but the last peck is at **−55.788**.
- The UI (`ToolsMore.swift:260-261`) still shows "Program Z (drill tip) −30.3" and "Pecks 500". The macro version (FANUC/SYNTEC) loops on the control and is not affected. The test `TC_DR_01` uses the defaults (36 pecks), so it never reaches the cap.
- Fix: throw an error, or warn, when the cap is reached.

---

## 🟡 Edge cases and misleading output

### Y1. Knurling: the "whole number of teeth" suggestion falls outside the blank range for about 17 % of diameters
- `OpsMore.swift:209-216`. The allowed range is D−1.6m … D−0.8m, which is 0.8m wide. Whole-tooth blanks are spaced m apart, so for about 1/5 of diameters there is no whole-tooth blank inside the range. The ±1 correction then moves back out of range.
- Scan of m 0.2–0.5 × Ø3.00–199.99 in 0.01 steps: 13,233 of 78,800 suggestions are outside the range, by up to 0.09 mm.
- Example: m0.3, Ø30.195. Range shown 29.715–29.955, **"Suggested blank 29.70"** (below the range), 99 teeth. Worst case: m0.5, Ø32.89, range 32.09–32.49, suggested 32.00.
- `TC_KN_01` asserts the suggestion is in range, but only for Ø30 (one input that happens to work).
- Fix: when no multiple of m lies in the range, say so, or pick the nearest end and show a note.

### Y2. Knurling program: the plunge position is undefined and the "check after 2–3 mm" comment has no stop
- `OpsMore.swift:224-229`. The tool plunges to X = D−2h at Z = startZ+2, which is off the end of the part, and then rolls onto the end at full depth. Whether any of the wheel overlaps the part depends on the wheel's reference point, which neither the code nor the UI defines.
- The comment says "CHECK THE PATTERN AFTER 2-3 MM", but there is no M00/M01, so the program never stops for that check. Either add `M00` after a short first feed, or remove the comment.

### Y3. Program editor: renumber and check ignore blocks written without spaces, so cycles can point at the wrong block with no warning
- `ProgramEdit.swift:59-63` rewrites P/Q only in space-separated words. `:95` checks targets only when the line contains `" P"` and `" Q"`. `:105` checks for missing decimal points only in space-separated words.
- Input `G71 U1.5 R0.5 / G71P5Q7U0.4W0.1F0.2 / N5G00X10. / G01Z-5. / N7X20. / G70P5Q7 / M30` → after Renumber: `N10 G00X10.`, `N20 X20.`, but **`G71P5Q7` and `G70P5Q7` are unchanged**. Check then returns **no issues**.
  - If the old numbers no longer exist, the control alarms.
  - If an old number now belongs to a different block (e.g. a step-20 program renumbered at step 10), the cycle runs the wrong blocks as its contour, and the checker says "No problems found".
- `G01X20Z-5.` is not flagged as missing a decimal point (X20 = 0.020 mm). Unspaced code is common in hand-typed and control-exported FANUC programs.
- Renumber also does not remap `GOTO n`, `M99 Pn` or `M97 Pn` (sequence-number targets). Example: `N100 …` → `N30`, while `IF […] GOTO100` keeps 100. Check does not flag this either.
- `M98 P` is correctly left alone (verified).
- Fix: tokenise on address letters rather than on spaces (as `ProgramLine` could), and include GOTO/M99 P/M97 P when remapping.

### Y4. Oil groove: the lead-in is a fixed 3 mm whatever the lead
- `OpsMore.swift:262` `zs = startZ + 3`. At the default lead 60 and S60, Z runs at 3,600 mm/min. The usual shop rule of thumb, δ1 ≈ n·L/400, gives about 9 mm here, so the entry of the groove will be distorted.
- What is safe (verified): every pass starts at Z+3, outside the part. G00 X(bore−2) → G00 X(bore+2t) happens outside the bore. G32 goes in and back out to Z+3. Passes are monotonic and the last one equals the depth exactly (1.0 at 0.2/pass, 5 passes).

### Y5. Oil groove: the number of passes is unbounded
- `OpsMore.swift:252-253` builds `(1...n)` with n = depth/passDepth. It runs in the view body on every render (`ToolsMore.swift:206`), even for free users.
- `NumField` accepts 0.000001. With depth 100 that is 1e8 Doubles, about 800 MB, and with depth 1 it is 4e6 program lines. Expect a hang or a jetsam kill.
- Fix: cap the number of passes, like `Infeed.plan` does.

### Y6. Worm infeed: the first-pass cap is quietly exceeded at larger modules
- `Infeed.plan` stops at n = 200 (`Threads.swift:282`). At m4 (h 8.8) the first pass is 0.342, at m6 it is 0.513, against `firstMax` 0.3. The UI shows no warning. This is low risk because the form tool takes a light first cut either way.

### Y7. The checker flags the app's own ellipse/parabola program
- `CurveProgram.build` (`Ops.swift:185`) returns a fragment with no header or M30. Open it from its ProgramView → Edit → Check and you get "No M30 / M02 at the end" (port: FANUC and GSK, both ellipse and parabola).
- `TC_ED_03` claims "Everything the app generates passes its own checker" but does not include the curve generator. It also does not include the worm macro, the deep-drill macro, the internal dovetail or G72. I ran all of those through the port and they are clean.

---

## 🟢 Verified correct, or cosmetic

### V1. Worm formulas and cutting logic (`OpsMore.swift:42-58`)
- m4, z1 = 2, d1 40 gives:
  - px 12.5664, lead 25.1327
  - da 48, df 30.4, h 8.8
  - top land 3.3714 = 0.8429m; root space 2.7891 = 0.6973m (both match the textbook 0.843m and 0.697m)
  - γ 11.3099°, sn 6.1612 = sx·cosγ
- The `space(t)` formula is correct. The shift is never larger than (space(t) − tool)/2 at any pass, for any input tried (0 overcut passes). Because the tool flanks are parallel to the thread flanks, no flank is overcut above the tool tip either.
- The last pass reaches full depth h with no allowance, in both the plain and the macro version. The shift is symmetric (±s), so both flanks are cut.
- Shifting the G92 start point is the right way to move the helix: the same mechanism is used for multi-start threads. The only problems are R2 and R3.
- Macro B syntax is valid: `WHILE [..] DO1 / END1`, `IF [..] THEN #i=…` (single assignment only), `TAN[20.]` (degrees on FANUC), expressions in `G92 X[..] Z[..]`, and DO1 reused across starts without nesting.
- Termination: the clamp `#1=#2` makes the final pass exact.

### V2. Dovetail (`OpsMore.swift:141-170`)
- Defaults (Ø60, H4, B10, α60, zR−10, tool 8): u 2.309, bottom width 14.619, bottom Ø52.
- Moves:
  - Plunge at zc = −19 (tool spans −19…−11, inside the −20…−10 opening).
  - Left: tool left corner to −22.309, so its left flank meets the opening edge at exactly −20 at the surface.
  - Right: tool right corner to −7.691, so its right flank meets the edge at −10.
  - At both positions the neck (3.38 wide at the surface) stays inside the opening. Nothing outside the groove is touched.
- Internal: bottom Ø = D+2H, clearance Ø = D−2, all moves mirror correctly.
- 🟢 minor: for internal with surfaceD < 2, the clearance X is negative (the tool crosses the axis). The guard at `:142` only requires surfaceD > 0.

### V3. Knurling values
- h = 0.785m − 0.414r gives 0.1322 / 0.1982 / 0.2643 / 0.3263 with r = 0.06/0.09/0.12/0.16, which matches the table values 0.132/0.198/0.264/0.326.
- P = πm (0.628/0.942/1.257/1.571).
- Blank rule: D − (0.8…1.6)m, on the diameter.

### V4. Deep drilling
- Point length 5/tan59° = 3.004 (Ø10, 118°). Pecks are monotonic and end exactly at zEnd with the defaults (36 pecks).
- `G74 R0.5` / `G74 Z-63.004 Q5000 F0.08` is valid FANUC/GSK (X omitted = drilling, Q in µm).
- Macro: re-enters with G00 to last bottom + clearance, then G01 to the new bottom, then G00 to safe Z (a full retract every peck). The shrink and minimum peck clamp are correct, and the loop ends exactly at #3.
- 🟢 minor: if min peck > first peck, pecks grow (2, 3, 3, …), which contradicts "shrinking". This is harmless.

### V5. ISO 286 limits (`FitsData.swift`, `Fits.swift`)
- Regenerating with `iso286_gen.py` (imported, not run as main) reproduces FitsData exactly (78 classes × 25 steps, 0 differences), and its self-check passes. It compares 239 cells; EVIDENCE says 207.
- **83 values checked independently** against ISO 286-2 values, 0 differences. They include:
  - js/JS odd IT: js6 18–30 ±6.5, js6 50–80 ±9.5, js5 3–6 ±2.5, JS6 10–18 ±5.5
  - K6/K7/K8 with Δ: e.g. K6 3–6 +2/−6, K8 3–6 +5/−13, K8 400–500 +29/−68
  - M6 250–315 −9/−41 (the special case), M8 6–10 +1/−21, N8 3–6 −2/−20, N9 0–3 −4/−29, N9 3–6 0/−30, P8 3–6 −12/−30, P8 400–500 −68/−165
  - Sub-steps: R7 50–65 −30/−60 vs 65–80 −32/−62, S7 −42/−72 vs −48/−78, S6 65–80 −53/−72, s6 50–65 +72/+53 vs 65–80 +78/+59, r6 65–80 +62/+43
  - Large sizes: c11 400–450 −440/−840 and 450–500 −480/−880, d9 400–500 −230/−385, e8 315–400 −125/−214
  - Boundaries: exactly 30 → 18–30 (H7 +21, g6 −7/−20), 30.001 → H7 +25, 50 → 30–50, 3 → 0–3, 3.0001 → 3–6, 65 → 50–65, 65.01 → 65–80, 40 vs 40.01 for c11, 500 → 450–500. 0 and 500.0001 → nil (UI shows a range message).
- Fit types:
  - H7/g6 @40: clearance 0.050/0.009
  - H7/h6: clearance, min clearance 0
  - H7/k6, n6: transition
  - H7/p6 @40: interference; @10: max clearance exactly 0 → interference
  - H7/p6 @2: transition (+0.004/−0.012), as ISO gives for ≤ 3 mm
- 🟢 informational, js7–js9 odd IT: the app prints exact ±IT/2 (js7 30–50 ±12.5, 6–10 ±7.5). The JIS B 0401 table on MISUMI prints the same (±7.5, ±12.5). The Mitsubishi Materials JIS fit table prints rounded-down values (js7 6–10 ±7, 18–30 ±10, 30–50 ±12, 80–120 ±17). The difference is 0.5 µm and depends on which table the user compares against. This is not a defect, but a note in the UI would head off "your table is wrong" reviews.
- 🟢 minor UI: for H7/h6 the min clearance of 0 is not shown, because `ToolsMore.swift:334` only shows the row when the value is > 0.

### V6. Checker on the app's own programs (false positives)
Ported `check()` run on: worm (FANUC macro and GSK list, also m4 with 3 starts), dovetail OD/ID, knurl, oil groove, G74 drill, deep drill (macro and list), and G75 OD/ID and G74 face grooves, each for FANUC and GSK. **All clean.** The only false positive is the curve fragment (Y7). Profile G71/G73 and threads G92/G76 are covered by the Swift test `TC_ED_03`.

Other renumber cases verified:
- `N10G01X5.` becomes `N10 G01X5.`
- Comment lines and `%`/`O` lines are skipped.
- With "Number all", G71/G70 P/Q remap correctly, including when old and new numbers overlap.
- Duplicate N: both copies take the first mapping.
- `/N10` block delete becomes `N10 /N10 …` 🟢 (cosmetic).

### V7. Crash risks
- `NumField.parse` rejects non-finite values and anything ≥ 1e6, so `Int(spindle.rounded())`, `NC.um` and the knurl `Int(mid/m)` cannot overflow or trap on inf/NaN.
- `Fits.step` uses `s.last!` on a constant array.
- `DrillView` (`ToolsMore.swift:266`) uses `try?`, which would show nothing on failure, but it cannot fail once `solve` has succeeded.
- The only resource-exhaustion path is Y5.

---
## Fix status (2026-12-07)
| Finding | Fix | Test |
|---|---|---|
| 🔴 `Limits` declared twice | renamed to `FitLimits` | build |
| 🔴 multi-start worm cut short (point list) | end Z fixed for every start | TC_WORM_02 |
| 🔴 worm shift could start inside the part | end Z fixed; "−s" passes start one lead further out; lead-in/run-out/step on screen | TC_WORM_02 |
| 🔴 drill list capped at 500 pecks | > 2000 pecks is an error, never a short hole | TC_DR_01 |
| 🟡 knurl suggestion outside range | whole-tooth z chosen inside ⌈lo/m⌉…⌊hi/m⌋, else range middle + notice | TC_KN_01 (sweep 5–80 mm × 4 modules) |
| 🟡 knurl program off the part, no stop | plunges at Z−1, M05/M00 check after 3 mm | TC_ED_03 |
| 🟡 editor on unspaced code, GOTO | tokenizer for words; G70–G73 P/Q and GOTO remapped | TC_ED_01 |
| 🟡 oil groove lead-in 3 mm, unlimited passes | lead-in field (default 10), ≤ 200 passes | TC_OIL_01 |
| 🟡 worm first pass over cap | constant radial step (same as macro), ≤ 400 passes | TC_WORM_02 |
| 🟡 checker flags curve snippet | end-of-program check only for whole programs (% or O) | TC_ED_03 |
| 🟢 js/JS ±12.5 vs ±12 | note on the fits screen | — |
