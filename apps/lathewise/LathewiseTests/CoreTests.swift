import XCTest
@testable import Lathewise

/// Test IDs match TEST-CASES.md. Expected values are hand-checked (see the comments) or come from standards tables.
final class CoreTests: XCTestCase {
    let acc = 1e-3

    private func solve(_ start: (Double, Double), _ els: [Element]) throws -> [Seg] {
        try ProfileSolver.solve(Profile(startX: start.0, startZ: start.1, elements: els)).segments
    }

    private func assertPoint(_ v: Vec, x: Double, z: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(v.x * 2, x, accuracy: acc, "X", file: file, line: line)
        XCTAssertEqual(v.z, z, accuracy: acc, "Z", file: file, line: line)
    }

    // MARK: Profile geometry

    /// Shoulder with inner R2 and outer C1: tangent distance of a 90° fillet equals R.
    func test_TC_GEO_01_stepFilletAndChamfer() throws {
        let s = try solve((0, 0), ProfileTemplate.stepFillet.profile.elements)
        assertPoint(s[1].a, x: 18, z: 0)
        assertPoint(s[1].b, x: 20, z: -1)
        let fillet = s.first { $0.kind == .arc }!
        assertPoint(fillet.a, x: 20, z: -18)
        assertPoint(fillet.b, x: 24, z: -20)
        XCTAssertTrue(fillet.cw, "inner shoulder fillet is G02")
    }

    /// SR12 ball meets Ø20: z = −12 + √(12² − 10²) = −5.3668.
    func test_TC_GEO_02_ballMeetsDiameter() throws {
        let s = try solve((0, 0), ProfileTemplate.ballEnd.profile.elements)
        XCTAssertEqual(s[0].kind, .arc)
        XCTAssertFalse(s[0].cw, "ball end is G03")
        assertPoint(s[0].b, x: 20, z: -12 + (144.0 - 100).squareRoot())
    }

    /// Fillets on a 15° taper: tangent distance = R·tan(7.5°).
    func test_TC_GEO_03_taperWithFillets() throws {
        let s = try solve((0, 0), ProfileTemplate.taperToArc.profile.elements)
        let arcs = s.filter { $0.kind == .arc }
        XCTAssertEqual(arcs.count, 2)
        assertPoint(arcs[0].a, x: 16, z: -10 + 2 * tan(7.5 * Double.pi / 180))
        assertPoint(arcs[0].b, x: 16.136297, z: -10.254333)
        let cornerZ = -10 - 7 / tan(15 * Double.pi / 180)
        assertPoint(arcs[1].b, x: 30, z: cornerZ - 3 * tan(7.5 * Double.pi / 180))
        XCTAssertTrue(arcs[0].cw)
        XCTAssertFalse(arcs[1].cw)
    }

    /// Two tangent arcs (R15 convex, R10 concave): contact on the line of centres, 15/25 of the way.
    func test_TC_GEO_04_tangentArcs() throws {
        let s = try solve((0, 0), ProfileTemplate.twoArcs.profile.elements)
        assertPoint(s[0].b, x: 18, z: -27)
        assertPoint(s[1].b, x: 10, z: -35)
    }

    func test_TC_GEO_05_errors() {
        XCTAssertThrowsError(try solve((0, 0), [.zLine(20, to: -10)])) { e in
            XCTAssertEqual((e as? ProfileError)?.code, .startNotOnElement)
        }
        XCTAssertThrowsError(try solve((0, 0), [.angled(30)])) { e in
            XCTAssertEqual((e as? ProfileError)?.code, .lastNeedsEnd)
        }
        XCTAssertThrowsError(try solve((20, 0), [Element.zLine(20, to: -5).with(corner: .round, 8), .xLine(-5, to: 30)])) { e in
            XCTAssertEqual((e as? ProfileError)?.code, .cornerTooBig)
        }
        XCTAssertThrowsError(try solve((0, 0), [.arcTo(20, -2, r: 1, cw: false)])) { e in
            XCTAssertEqual((e as? ProfileError)?.code, .radiusTooSmall)
        }
    }

    /// "Use the other intersection" picks the far point of a line/circle crossing.
    func test_TC_GEO_06_alternateIntersection() throws {
        var e = Element.arcCenter(cx: 0, cz: -12, r: 12, cw: false)
        e.alternate = true
        let s = try solve((0, 0), [e, .zLine(20, to: -40)])
        XCTAssertEqual(s[0].b.z, -12 - (144.0 - 100).squareRoot(), accuracy: acc)
    }

    // MARK: Nose radius compensation

    /// Review complaint: D120 d100 R10, nose 1.5 — the tool must still reach Ø120 (another app showed 117).
    func test_TC_NOSE_01_innerRingGrooveReaches120() throws {
        let s = try solve((100, 0), ProfileTemplate.innerArcGroove.profile.elements)
        let tip = try NoseComp.tipPath(s, r: 1.5, isInternal: true)
        XCTAssertEqual(NoseComp.xRange(tip).upperBound * 2, 120, accuracy: acc)
        XCTAssertEqual(NoseComp.xRange(s).upperBound * 2, 120, accuracy: acc)
    }

    /// On diameters and faces the imaginary tip runs on the drawing line itself.
    func test_TC_NOSE_02_squareShoulderTipEqualsProfile() throws {
        let s = try solve((0, 0), [.point(20, 0), .zLine(20, to: -20), .xLine(-20, to: 40), .zLine(40, to: -40)])
        let tip = try NoseComp.tipPath(s, r: 0.8, isInternal: false)
        let cyl = tip.first { $0.kind == .line && abs($0.a.x - 10) < 1e-6 && abs($0.b.x - 10) < 1e-6 }!
        XCTAssertEqual(cyl.b.z, -20, accuracy: acc)
        let face = tip.first { $0.kind == .line && abs($0.a.z + 20) < 1e-6 && abs($0.b.z + 20) < 1e-6 }!
        XCTAssertEqual(face.a.x * 2, 20, accuracy: acc)
    }

    /// 30° taper, r = 0.8: tip line sits ΔX = 2·r(1 − tan15°)·tan30° below the drawing at the same Z.
    func test_TC_NOSE_03_taperOffsetMatchesTextbook() throws {
        let s = try solve((0, 0), [.point(20, 0), .angled(30, toX: 40), .zLine(40, to: -40)])
        let tip = try NoseComp.tipPath(s, r: 0.8, isInternal: false)
        let line = tip.first { $0.kind == .line && $0.a.x > 9 && $0.b.x < 20 && $0.b.x > 19 }!
        let slope = (line.b.x - line.a.x) / (line.b.z - line.a.z)
        let xAtZ0 = line.a.x + slope * (0 - line.a.z)
        let expected = 10 - 0.8 * (1 - tan(15 * Double.pi / 180)) * tan(30 * Double.pi / 180)
        XCTAssertEqual(xAtZ0, expected, accuracy: acc)
    }

    func test_TC_NOSE_04_grooveNarrowerThanToolIsRejected() {
        XCTAssertThrowsError(try {
            let s = try self.solve((40, 0), [.zLine(40, to: -10), .xLine(-10, to: 30), .zLine(30, to: -12), .xLine(-12, to: 40), .zLine(40, to: -30)])
            return try NoseComp.tipPath(s, r: 1.6, isInternal: false)
        }())
        XCTAssertThrowsError(try {
            let s = try self.solve((30, 0), [.zLine(30), .arcCenter(cx: 30, cz: -20, r: 1, cw: true), .zLine(30, to: -40)])
            return try NoseComp.tipPath(s, r: 1.5, isInternal: false)
        }()) { e in XCTAssertEqual((e as? ProfileError)?.code, .noseTooBigForArc) }
    }

    /// Audit R2: a face drawn from the centre outward (no net Z travel) is compensated on the free side.
    func test_TC_NOSE_06_faceOnlyProfile() throws {
        let s = try solve((0, 0), [.point(40, 0)])
        let tip = try NoseComp.tipPath(s, r: 0.8, isInternal: false)
        XCTAssertEqual(tip.first!.a.z, 0, accuracy: 1e-9)
        XCTAssertEqual(tip.last!.b.z, 0, accuracy: 1e-9)
        let back = try solve((0, 0), [.point(40, 0), .zLine(40, to: -5), .xLine(-5, to: 60), .zLine(60, to: 0)])
        let centre = try NoseComp.centrePath(back, r: 0.8, isInternal: false)
        XCTAssertEqual(centre.first!.a.z, 0.8, accuracy: 1e-9, "nose centre in front of the face, not inside the part")
    }

    /// Audit Y3/Y4: exact fits are cut, not rejected.
    func test_TC_NOSE_07_exactFits() throws {
        // R10 corner that uses the whole 10 mm (radius) step.
        let s = try solve((100, 0), [Element.zLine(100, to: -30).with(corner: .round, 10), .xLine(-30, to: 120), .zLine(120, to: -60)])
        XCTAssertEqual(s.count, 3)
        // Fillet R0.8 cut with a 0.8 insert.
        let f = try solve((40, 0), [Element.zLine(40, to: -20).with(corner: .round, 0.8), .xLine(-20, to: 60), .zLine(60, to: -40)])
        XCTAssertNoThrow(try NoseComp.tipPath(f, r: 0.8, isInternal: false))
    }

    func test_TC_NOSE_05_tipNumbers() {
        XCTAssertEqual(NoseComp.tipNumber(isInternal: false), 3)
        XCTAssertEqual(NoseComp.tipNumber(isInternal: true), 2)
    }

    // MARK: Taper

    /// Review complaint: "30 and 28, 30 and 26 give the same end point" — the end X must follow d.
    func test_TC_TAP_01_endPointsFollowDiameters() throws {
        var t = TaperInput(bigD: 30, smallD: 28, length: 20, noseRadius: 0, approach: 0, exit: 0)
        let a = try TaperCalc.solve(t)
        t.smallD = 26
        let b = try TaperCalc.solve(t)
        XCTAssertEqual(a.start.x * 2, 28, accuracy: acc)
        XCTAssertEqual(b.start.x * 2, 26, accuracy: acc)
        XCTAssertEqual(a.end.x * 2, 30, accuracy: acc)
        XCTAssertEqual(a.oneTo, 10, accuracy: acc)
    }

    func test_TC_TAP_02_solveAnyThree() throws {
        let r = try TaperCalc.solve(TaperInput(bigD: 40, smallD: nil, length: 20, angle: nil, ratio: 0.05))
        XCTAssertEqual(r.smallD, 39, accuracy: acc)
        let half = try TaperCalc.solve(TaperInput(bigD: nil, smallD: 20, length: 10, angle: 60, ratio: nil))
        XCTAssertEqual(half.bigD, 20 + 2 * 10 * tan(30 * Double.pi / 180), accuracy: acc)
        XCTAssertEqual(half.halfAngle, 30, accuracy: 1e-6)
        XCTAssertThrowsError(try TaperCalc.solve(TaperInput(bigD: 40, smallD: 30, length: 20, angle: 10, ratio: nil)))
        XCTAssertThrowsError(try TaperCalc.solve(TaperInput(bigD: 40, smallD: nil, length: nil, angle: nil, ratio: nil)))
    }

    /// Audit Y5: compensated points sit on the same Z planes as the plain ones; X moves by ΔX.
    func test_TC_TAP_04_compPointsKeepZ() throws {
        let r = try TaperCalc.solve(TaperInput(bigD: 30, smallD: 28, length: 20, noseRadius: 0.8, approach: 0, exit: 0))
        XCTAssertEqual(r.compStart.z, 0, accuracy: 1e-9)
        XCTAssertEqual(r.compEnd.z, -20, accuracy: 1e-9)
        XCTAssertEqual(r.compStart.x * 2, 28 - r.deltaX, accuracy: 1e-6)
        XCTAssertEqual(r.compEnd.x * 2, 30 - r.deltaX, accuracy: 1e-6)
        // Audit Y6: angle and ratio that disagree are reported.
        XCTAssertThrowsError(try TaperCalc.solve(TaperInput(bigD: 40, smallD: nil, length: 20, angle: 60, ratio: 0.05)))
    }

    func test_TC_TAP_03_textbookCorrections() throws {
        // (40 − 20) / 2 = 10 over L = 10 / tan 30° → half angle 30°.
        let r = try TaperCalc.solve(TaperInput(bigD: 40, smallD: 20, length: 10 / tan(30 * Double.pi / 180), noseRadius: 0.8))
        XCTAssertEqual(r.halfAngle, 30, accuracy: 1e-6)
        XCTAssertEqual(r.deltaZ, 0.8 * (1 - tan(r.halfAngle * Double.pi / 360)), accuracy: 1e-9)
        XCTAssertEqual(r.deltaX, 2 * r.deltaZ * tan(r.halfAngle * Double.pi / 180), accuracy: 1e-9)
    }

    // MARK: Threads

    func test_TC_THR_01_m20_6g() {
        let l = MetricTolerance.limits(d: 20, p: 2.5, cls: .g6)!
        XCTAssertEqual(l.majorMax!, 19.958, accuracy: 1e-9); XCTAssertEqual(l.majorMin!, 19.623, accuracy: 1e-9)
        XCTAssertEqual(l.pitchMax, 18.334, accuracy: 1e-9); XCTAssertEqual(l.pitchMin, 18.164, accuracy: 1e-9)
    }

    func test_TC_THR_02_m10_6H() {
        let l = MetricTolerance.limits(d: 10, p: 1.5, cls: .H6)!
        XCTAssertEqual(l.minorMin!, 8.376, accuracy: 1e-9); XCTAssertEqual(l.minorMax!, 8.676, accuracy: 1e-9)
        XCTAssertEqual(l.pitchMin, 9.026, accuracy: 1e-9); XCTAssertEqual(l.pitchMax, 9.206, accuracy: 1e-9)
    }

    /// 6h = 6g shifted by |es| = 0.032 for P 1.5; 6G = 6H shifted up by the same amount.
    func test_TC_THR_03_derivedClasses() {
        let h = MetricTolerance.limits(d: 10, p: 1.5, cls: .h6)!
        XCTAssertEqual(h.majorMax!, 10.000, accuracy: 1e-9); XCTAssertEqual(h.majorMin!, 9.764, accuracy: 1e-9)
        XCTAssertEqual(h.pitchMax, 9.026, accuracy: 1e-9); XCTAssertEqual(h.pitchMin, 8.894, accuracy: 1e-9)
        let g = MetricTolerance.limits(d: 10, p: 1.5, cls: .G6)!
        XCTAssertEqual(g.pitchMin, 9.058, accuracy: 1e-9); XCTAssertEqual(g.pitchMax, 9.238, accuracy: 1e-9)
        XCTAssertEqual(g.minorMin!, 8.408, accuracy: 1e-9)
    }

    /// Review complaint: "internal minor diameter came out the same as the external one".
    func test_TC_THR_04_internalAndExternalMinorDiffer() {
        let s = ThreadSpec.metric(d: 10, p: 1.5)
        XCTAssertEqual(s.minorInternal, 10 - 1.082532 * 1.5, accuracy: 1e-6)
        XCTAssertEqual(s.minorExternal, 10 - 1.226869 * 1.5, accuracy: 1e-6)
        XCTAssertGreaterThan(s.minorInternal - s.minorExternal, 0.2)
    }

    func test_TC_THR_05_untabulatedSizeSaysSo() {
        XCTAssertNil(MetricTolerance.limits(d: 64, p: 6, cls: .g6))
        XCTAssertNotNil(MetricTolerance.limits(d: 64, p: 6, cls: .H6))
        XCTAssertNil(MetricTolerance.limits(d: 18, p: 2.5, cls: .H6))
    }

    /// Every tabulated 6H row starts at the basic sizes (D2 min = d − 0.6495P, D1 min = d − 1.0825P).
    func test_TC_THR_06_tableIntegrity() {
        for r in MetricTable.rows {
            if let h = r.H6 {
                XCTAssertEqual(h[2], r.d - 0.649519 * r.p, accuracy: 6e-4, "\(r.name)")
                XCTAssertEqual(h[0], r.d - 1.082532 * r.p, accuracy: 6e-4, "\(r.name)")
                XCTAssertLessThan(h[0], h[1]); XCTAssertLessThan(h[2], h[3])
            }
            if let g = r.g6 {
                XCTAssertLessThan(g[0], r.d); XCTAssertLessThan(g[1], g[0]); XCTAssertLessThan(g[3], g[2])
            }
        }
    }

    func test_TC_THR_07_infeedPlan() {
        let p = Infeed.plan(depth: 1.299, pitch: 2)
        XCTAssertEqual(p.count, 5)
        XCTAssertEqual(p.last!, 1.299, accuracy: 1e-9)
        let inc = zip(p, [0] + p).map { $0 - $1 }
        for i in 1..<inc.count { XCTAssertLessThanOrEqual(inc[i], inc[i - 1] + 1e-9) }
        let capped = Infeed.plan(depth: 1.299, pitch: 2, firstMax: 0.3)
        XCTAssertLessThanOrEqual(capped.first!, 0.3 + 1e-9)
    }

    func test_TC_THR_08_g92Program() {
        var cut = ThreadCut()
        cut.startZ = 0; cut.length = 30; cut.leadIn = 4; cut.runOut = 2; cut.springPass = true
        let lines = ThreadProgram.build(spec: .metric(d: 20, p: 2.5), cut: cut, dialect: .fanuc, tool: 3, spindle: 500, retreatX: 100, retreatZ: 100)
        XCTAssertTrue(lines.contains("G00 X23. Z4."))
        let g92 = lines.first { $0.hasPrefix("G92") }!
        XCTAssertTrue(g92.contains("Z-32.") && g92.contains("F2.5"), g92)
        let lastX = lines.last { $0.hasPrefix("X") }!
        XCTAssertEqual(lastX, "X" + NC.f(20 - 2 * 0.649519 * 2.5))
    }

    func test_TC_THR_09_g76Program() {
        var cut = ThreadCut()
        cut.useG76 = true; cut.length = 20; cut.leadIn = 3; cut.runOut = 1
        let lines = ThreadProgram.build(spec: .metric(d: 16, p: 2), cut: cut, dialect: .gsk, tool: 3, spindle: 500, retreatX: 100, retreatZ: 100)
        XCTAssertTrue(lines.contains { $0.hasPrefix("G76 P010060") })
        XCTAssertTrue(lines.contains { $0.hasPrefix("G76 X13.402 Z-21. P1299") && $0.hasSuffix("F2.") })
    }

    func test_TC_THR_10_trapezoidal() {
        let t = ThreadSpec.trapezoidal(d: 20, p: 4)
        XCTAssertEqual(t.minorExternal, 15.5, accuracy: 1e-9)
        XCTAssertEqual(t.extra["D4"]!, 20.5, accuracy: 1e-9)
        XCTAssertEqual(t.extra["tipWidth"]!, 0.366 * 4 - 0.536 * 0.25, accuracy: 1e-9)
        XCTAssertEqual(t.pitchDia, 18, accuracy: 1e-9)
    }

    func test_TC_THR_11_npt() {
        let n = ThreadSpec.npt(PipeTable.npt.first { $0.name == "1/2" }!)
        XCTAssertEqual(n.extra["E0"]!, (0.840 - (0.05 * 0.840 + 1.1) / 14) * 25.4, accuracy: 1e-6)
        XCTAssertEqual(n.taperLength!, (0.8 * 0.840 + 6.8) / 14 * 25.4, accuracy: 1e-6)
        XCTAssertFalse(ThreadProgram.supported(n, isInternal: true))
    }

    /// R 1/2: gauge plane 8.2 mm behind the pipe end → small-end major = 20.955 − 8.2/16.
    func test_TC_THR_12_bspTaperSmallEnd() {
        let r = ThreadSpec.bsp(PipeTable.bsp.first { $0.name == "1/2" }!, taper: true)
        XCTAssertEqual(ThreadProgram.crest(r, z: 0, isInternal: false, startZ: 0), 20.955 - 8.2 / 16, accuracy: 1e-9)
        XCTAssertEqual(ThreadProgram.crest(r, z: -8.2, isInternal: false, startZ: 0), 20.955, accuracy: 1e-9)
    }

    // MARK: Programs

    func test_TC_PRG_01_g71Structure() throws {
        let solved = try ProfileSolver.solve(ProfileTemplate.stepFillet.profile)
        var c = CutSettings(); c.compensation = .none; c.stockX = 40
        let out = try ProfileProgram.build(profile: solved, isInternal: false, settings: c)
        XCTAssertEqual(out.cycle, .g71)
        let i = out.lines.firstIndex { $0.hasPrefix("G71 U") }!
        XCTAssertTrue(out.lines[i + 1].hasPrefix("G71 P10 Q"))
        XCTAssertEqual(out.lines[i + 2], "N10 G00 X0.")
        let q = out.lines[i + 1].split(separator: " ")[2].dropFirst()
        XCTAssertTrue(out.lines.contains { $0.hasPrefix("N\(q) ") })
        XCTAssertTrue(out.lines.contains("G70 P10 Q\(q)"))
        XCTAssertTrue(out.lines.contains("G02 X24. Z-20. R2."))
        XCTAssertEqual(out.lines.last, "%")
    }

    func test_TC_PRG_02_dippingContourUsesG73() throws {
        let solved = try ProfileSolver.solve(ProfileTemplate.outerArcGroove.profile)
        var c = CutSettings(); c.compensation = .none; c.stockX = 32
        let out = try ProfileProgram.build(profile: solved, isInternal: false, settings: c)
        XCTAssertEqual(out.cycle, .g73)
        XCTAssertTrue(out.lines.contains { $0.hasPrefix("G73 U") })
    }

    func test_TC_PRG_03_g72ReversedFirstBlockIsZOnly() throws {
        let solved = try ProfileSolver.solve(ProfileTemplate.stepFillet.profile)
        var c = CutSettings(); c.compensation = .none; c.cycle = .g72
        let out = try ProfileProgram.build(profile: solved, isInternal: false, settings: c)
        XCTAssertTrue(out.lines.contains("N10 G00 Z-40."))
    }

    /// Audit R1: G72 runs the contour the other way, so G41/G42 must follow the reversed direction.
    func test_TC_PRG_08_g72CompensationSide() throws {
        var c = CutSettings(); c.compensation = .g4x; c.cycle = .g72
        let od = try ProfileProgram.build(profile: try ProfileSolver.solve(ProfileTemplate.stepFillet.profile), isInternal: false, settings: c)
        XCTAssertTrue(od.lines.contains { $0.contains("G41") }, od.lines.joined(separator: "\n"))
        c.stockX = 18
        let id = try ProfileProgram.build(profile: try ProfileSolver.solve(ProfileTemplate.blindBoreCorner.profile), isInternal: true, settings: c)
        XCTAssertTrue(id.lines.contains { $0.contains("G42") }, id.lines.joined(separator: "\n"))
        c.cycle = .g71
        let od71 = try ProfileProgram.build(profile: try ProfileSolver.solve(ProfileTemplate.stepFillet.profile), isInternal: false, settings: CutSettings(compensation: .g4x))
        XCTAssertTrue(od71.lines.contains { $0.contains("G42") })
    }

    /// Audit R3 / Y1: bad settings and a part bigger than the stock are errors, not crashes or alarms.
    func test_TC_PRG_09_settingsValidated() throws {
        let solved = try ProfileSolver.solve(ProfileTemplate.outerArcGroove.profile)
        var c = CutSettings(); c.stockX = 32; c.roughDepth = 0
        XCTAssertThrowsError(try ProfileProgram.build(profile: solved, isInternal: false, settings: c)) { e in
            XCTAssertEqual((e as? ProfileError)?.code, .badSettings) }
        c.roughDepth = 1; c.stockX = 20
        XCTAssertThrowsError(try ProfileProgram.build(profile: solved, isInternal: false, settings: c)) { e in
            XCTAssertEqual((e as? ProfileError)?.code, .stockTooSmall) }
    }

    /// Audit Y9: program comments stay ASCII.
    func test_TC_PRG_10_asciiTitle() {
        let lines = ThreadProgram.build(spec: .metric(d: 20, p: 1.5), cut: ThreadCut(), dialect: .fanuc, tool: 3, spindle: 500, retreatX: 100, retreatZ: 100)
        XCTAssertTrue(lines[1].unicodeScalars.allSatisfy(\.isASCII), lines[1])
    }

    func test_TC_PRG_04_numberFormat() {
        XCTAssertEqual(NC.f(20), "20.")
        XCTAssertEqual(NC.f(0.1), "0.1")
        XCTAssertEqual(NC.f(-0.0004), "0.")
        XCTAssertEqual(NC.f(-12.3456), "-12.346")
        XCTAssertEqual(NC.um(1.299), "1299")
    }

    func test_TC_PRG_05_longArcUsesIK() {
        let s = Seg.arc(Vec(-20, 50), Vec(-40, 50), center: Vec(-30, 50), r: 10, cw: false)
        XCTAssertTrue(NC.move(s).contains(" I") && NC.move(s).contains(" K"))
    }

    func test_TC_PRG_06_manualCompProgramUsesTipPath() throws {
        let solved = try ProfileSolver.solve(ProfileTemplate.innerArcGroove.profile)
        var c = CutSettings(); c.compensation = .manual; c.noseRadius = 1.5; c.stockX = 96
        let out = try ProfileProgram.build(profile: solved, isInternal: true, settings: c)
        XCTAssertEqual(NoseComp.xRange(out.path).upperBound * 2, 120, accuracy: acc)
        XCTAssertEqual(out.cycle, .g73, "the ring groove dips, so G71 type I cannot cut it")
        XCTAssertTrue(out.lines.contains { $0.hasPrefix("G73 P10") && $0.contains("U-0.4") })
    }

    func test_TC_GRV_01_outerGroove() throws {
        let g = GrooveInput(kind: .outer, diameter: 40, bottom: 32, zRight: -10, width: 8, tool: 3, refLeft: true, peck: 1, stepOver: 0, feed: 0.08)
        let lines = try GrooveProgram.build(g, dialect: .fanuc, toolNo: 2, spindle: 400, retreatX: 100, retreatZ: 100)
        XCTAssertTrue(lines.contains("G00 X42. Z-13."))
        XCTAssertTrue(lines.contains("G75 X32. Z-18. P1000 Q2400 F0.08"))
        XCTAssertThrowsError(try GrooveProgram.build(GrooveInput(width: 2, tool: 3), dialect: .fanuc, toolNo: 2, spindle: 400, retreatX: 100, retreatZ: 100))
    }

    func test_TC_CRV_01_ellipse() {
        let c = CurveInput(kind: .ellipse, a: 20, b: 10, centerX: 20, centerZ: -20, zFrom: 0, zTo: -20, convex: true, step: 0.5)
        XCTAssertEqual(CurveProgram.x(c, z: -20)!, 40, accuracy: 1e-9)
        XCTAssertEqual(CurveProgram.x(c, z: 0)!, 20, accuracy: 1e-9)
        XCTAssertTrue(CurveProgram.build(c, dialect: .fanuc).contains { $0.hasPrefix("WHILE") })
        XCTAssertFalse(CurveProgram.build(c, dialect: .gsk).contains { $0.hasPrefix("WHILE") })
    }

    // MARK: Shop math

    func test_TC_SHOP_01() {
        XCTAssertEqual(Shop.rpm(vc: 120, diameter: 50), 763.94, accuracy: 0.01)
        XCTAssertEqual(Shop.acrossCorners(flats: 24, sides: 6), 27.7128, accuracy: 1e-4)
        XCTAssertEqual(Shop.weight(.round, a: 50, b: 0, length: 100, material: .steel), 1.5413, accuracy: 1e-4)
        XCTAssertEqual(Shop.theoreticalRa(feed: 0.15, nose: 0.8), 0.9028, accuracy: 1e-3)
        let t = Shop.rightTriangle(a: 3, b: 4, c: nil, angleA: nil)!
        XCTAssertEqual(t.c, 5, accuracy: 1e-9)
        XCTAssertEqual(Shop.triangleSSS(3, 4, 5)!.C, 90, accuracy: 1e-9)
    }

    // MARK: Rules

    func test_TC_PAY_02_freeLimits() {
        XCTAssertTrue(ProLimits(isPro: false).canUse(elements: 4))
        XCTAssertFalse(ProLimits(isPro: false).canUse(elements: 5))
        XCTAssertFalse(ProLimits(isPro: false).canMakePrograms)
        XCTAssertTrue(ProLimits(isPro: true).canUse(elements: 50))
    }

    func test_TC_REV_01_reviewGate() {
        let now = Date()
        var g = ReviewGate(installedAt: now.addingTimeInterval(-4 * 86_400), lastAskedAt: nil, programs: 3, calculations: 0)
        XCTAssertTrue(g.shouldAsk(.init(now: now, paywallOpen: false)))
        XCTAssertFalse(g.shouldAsk(.init(now: now, paywallOpen: true)))
        g.lastAskedAt = now.addingTimeInterval(-10 * 86_400)
        XCTAssertFalse(g.shouldAsk(.init(now: now, paywallOpen: false)))
        g = ReviewGate(installedAt: now, lastAskedAt: nil, programs: 9, calculations: 99)
        XCTAssertFalse(g.shouldAsk(.init(now: now, paywallOpen: false)))
    }

    func test_TC_TPL_01_allTemplatesSolve() throws {
        for t in ProfileTemplate.allCases {
            let s = try ProfileSolver.solve(t.profile)
            XCTAssertFalse(s.segments.isEmpty, t.rawValue)
            _ = try NoseComp.tipPath(s.segments, r: 0.4, isInternal: t.isInternal)
            var c = CutSettings(); c.stockX = t.stock
            _ = try ProfileProgram.build(profile: s, isInternal: t.isInternal, settings: c)
        }
    }

    // MARK: M2 tools (sources in EVIDENCE.md)

    /// Worm m4, two starts: textbook values 0.843m top land, 0.697m root space, 2.2m depth (cantaicloud, fx361).
    func test_TC_WORM_01_dimensions() throws {
        let r = try WormCalc.solve(WormInput(module: 4, starts: 2, pitchDiameter: 40))
        XCTAssertEqual(r.axialPitch, Double.pi * 4, accuracy: 1e-9)
        XCTAssertEqual(r.lead, 2 * Double.pi * 4, accuracy: 1e-9)
        XCTAssertEqual(r.depth, 8.8, accuracy: 1e-9)
        XCTAssertEqual(r.tipDiameter, 48, accuracy: 1e-9)
        XCTAssertEqual(r.rootDiameter, 30.4, accuracy: 1e-9)
        XCTAssertEqual(r.topLand, 0.843 * 4, accuracy: 0.002)
        XCTAssertEqual(r.rootSpace, 0.697 * 4, accuracy: 0.002)
        XCTAssertEqual(r.normalThickness, Double.pi * 2 * cos(atan(8.0 / 40)), accuracy: 1e-9)
    }

    func test_TC_WORM_02_program() throws {
        var w = WormInput(module: 2, starts: 1, pitchDiameter: 22.4)
        let plain = try WormCalc.program(w, dialect: .gsk)
        XCTAssertTrue(plain.contains { $0.hasPrefix("G92 X\(NC.f(22.4 + 4 - 4.4))") }, "last pass reaches the root Ø")
        let r = try WormCalc.solve(w)
        let shift = (r.rootSpace - w.toolTip) / 2
        XCTAssertTrue(plain.contains("G00 Z\(NC.f(6 + shift))"), "last pass shifted onto both flanks")
        XCTAssertTrue(plain.contains("G00 Z\(NC.f(6 + r.lead - shift))"), "the other flank starts one lead further out")
        // Audit M2: every start point is at or beyond the lead-in, every G92 ends at the thread end.
        for l in plain where l.hasPrefix("G00 Z") { XCTAssertGreaterThanOrEqual(Double(l.dropFirst(5))!, 6 - 1e-9, l) }
        for l in plain where l.hasPrefix("G92") { XCTAssertTrue(l.contains("Z-43."), l) }
        var two = w; two.starts = 2
        for l in try WormCalc.program(two, dialect: .gsk) where l.hasPrefix("G92") { XCTAssertTrue(l.contains("Z-43."), "multi-start ends at the same Z: \(l)") }
        let macro = try WormCalc.program(w, dialect: .fanuc)
        XCTAssertTrue(macro.contains { $0.contains("TAN[20.]") } && macro.contains("END1"))
        w.toolTip = 2
        XCTAssertThrowsError(try WormCalc.program(w, dialect: .fanuc))
    }

    func test_TC_DT_01_dovetail() throws {
        let d = DovetailInput(surfaceD: 60, depth: 4, topWidth: 10, angle: 60, zRight: -10, tool: 8)
        let r = try DovetailCalc.solve(d)
        XCTAssertEqual(r.undercut, 4 / tan(60 * Double.pi / 180), accuracy: 1e-9)
        XCTAssertEqual(r.bottomWidth, 10 + 2 * r.undercut, accuracy: 1e-9)
        XCTAssertEqual(r.bottomD, 52, accuracy: 1e-9)
        let lines = try DovetailCalc.program(d, dialect: .fanuc)
        XCTAssertTrue(lines.contains("G01 X52. F0.05"))
        XCTAssertTrue(lines.contains("G01 Z\(NC.f(-20 - r.undercut))"))
        XCTAssertThrowsError(try DovetailCalc.program(DovetailInput(topWidth: 10, tool: 11), dialect: .fanuc))
    }

    /// GB/T 6403.3-2008 Table 1 and §6.2.
    func test_TC_KN_01_knurl() throws {
        XCTAssertEqual(KnurlCalc.height(0.2), 0.132); XCTAssertEqual(KnurlCalc.height(0.5), 0.326)
        let r = try XCTUnwrap(KnurlCalc.solve(KnurlInput(module: 0.3, diameter: 30)))
        XCTAssertEqual(r.pitch, 0.942, accuracy: 0.001)
        XCTAssertEqual(r.blankLow, 30 - 0.48, accuracy: 1e-9)
        XCTAssertEqual(r.blankHigh, 30 - 0.24, accuracy: 1e-9)
        XCTAssertEqual(r.suggestedTeeth, 99)
        // Audit M2: the suggestion always lies inside the range shown.
        for d in stride(from: 5.0, through: 80, by: 0.035) {
            for m in KnurlCalc.modules {
                let q = try XCTUnwrap(KnurlCalc.solve(KnurlInput(module: m, diameter: d)))
                XCTAssertGreaterThanOrEqual(q.suggestedBlank, q.blankLow - 1e-9); XCTAssertLessThanOrEqual(q.suggestedBlank, q.blankHigh + 1e-9)
            }
        }
        XCTAssertEqual(r.suggestedBlank, 29.7, accuracy: 1e-9)
        XCTAssertGreaterThanOrEqual(r.suggestedBlank, r.blankLow); XCTAssertLessThanOrEqual(r.suggestedBlank, r.blankHigh)
    }

    func test_TC_OIL_01_figureEight() throws {
        let o = OilGrooveInput(boreD: 40, depth: 1, length: 40, startZ: 0, lead: 60, passDepth: 0.2)
        XCTAssertEqual(OilGrooveCalc.passes(o).count, 5)
        XCTAssertEqual(OilGrooveCalc.passes(o).last!, 1, accuracy: 1e-9)
        let lines = try OilGrooveCalc.program(o, dialect: .fanuc)
        let i = try XCTUnwrap(lines.firstIndex(of: "G32 Z-40. F60."))
        XCTAssertEqual(lines[i + 1], "G32 Z10. F60.", "back out at the same lead to the lead-in point")
        XCTAssertThrowsError(try OilGrooveCalc.program(OilGrooveInput(passDepth: 0.000001), dialect: .fanuc))
        XCTAssertTrue(lines.contains("G00 X42."))
    }

    func test_TC_DR_01_drill() throws {
        let d = DrillInput(diameter: 10, depth: 60)
        let r = try DrillCalc.solve(d)
        XCTAssertEqual(r.tipLength, 5 / tan(59 * Double.pi / 180), accuracy: 1e-9)
        XCTAssertEqual(r.pecks.last!, r.zEnd, accuracy: 1e-9)
        let steps = zip([0] + r.pecks, r.pecks).map { $0 - $1 }
        for i in 1..<steps.count - 1 { XCTAssertLessThanOrEqual(steps[i], steps[i - 1] + 1e-9) }
        XCTAssertTrue(try DrillCalc.g74(d, dialect: .fanuc).contains("G74 Z\(NC.f(r.zEnd)) Q5000 F0.08"))
        XCTAssertTrue(try DrillCalc.deep(d, dialect: .gsk).filter { $0.hasPrefix("G01 Z") }.count == r.pecks.count)
        XCTAssertThrowsError(try DrillCalc.solve(DrillInput(diameter: 1, depth: 300, peck: 0.05, minPeck: 0.05)), "too many pecks is an error, never a short hole")
    }

    /// ISO 286-2 values (also checked for 207 values by data/iso286_gen.py).
    func test_TC_FIT_01_limits() throws {
        let h7 = try XCTUnwrap(Fits.deviations("H7", size: 40)); XCTAssertEqual(h7.upper, 25); XCTAssertEqual(h7.lower, 0)
        let g6 = try XCTUnwrap(Fits.deviations("g6", size: 40)); XCTAssertEqual(g6.upper, -9); XCTAssertEqual(g6.lower, -25)
        let g6b = try XCTUnwrap(Fits.deviations("g6", size: 30)); XCTAssertEqual(g6b.upper, -7, "30 belongs to 18–30")
        let js6 = try XCTUnwrap(Fits.deviations("js6", size: 20)); XCTAssertEqual(js6.upper, 6.5)
        let m6 = try XCTUnwrap(Fits.deviations("M6", size: 300)); XCTAssertEqual(m6.upper, -9)
        XCTAssertNil(Fits.deviations("H7", size: 0)); XCTAssertNil(Fits.deviations("H7", size: 501))
        XCTAssertEqual(FitsData.table.split(separator: "\n").count, FitsData.shafts.count + FitsData.holes.count)
    }

    func test_TC_FIT_02_fitKinds() throws {
        let c = try XCTUnwrap(Fits.fit(FitInput(size: 40, hole: "H7", shaft: "g6")))
        XCTAssertEqual(c.kind, .clearance); XCTAssertEqual(c.maxClearance, 0.050, accuracy: 1e-9); XCTAssertEqual(c.minClearance, 0.009, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Fits.fit(FitInput(size: 40, hole: "H7", shaft: "k6"))).kind, .transition)
        XCTAssertEqual(try XCTUnwrap(Fits.fit(FitInput(size: 40, hole: "H7", shaft: "p6"))).kind, .interference)
    }

    func test_TC_FIT_03_everyClassEverySize() {
        for cls in FitsData.shafts + FitsData.holes {
            for size in stride(from: 1.0, through: 500, by: 7) {
                guard let d = Fits.deviations(cls, size: size) else { return XCTFail("\(cls) \(size)") }
                XCTAssertGreaterThan(d.upper, d.lower, "\(cls) \(size)")
            }
        }
    }

    func test_TC_ED_01_renumberKeepsCycleTargets() {
        let text = "G71 U1.5 R0.5\nG71 P5 Q7 U0.4 W0.1 F0.2\nN5 G00 X10.\nG01 Z-5.\nN7 X20.\nG70 P5 Q7\nM30"
        let out = ProgramEdit.renumber(text)
        XCTAssertTrue(out.contains("G71 P10 Q20 U0.4"), out)
        XCTAssertTrue(out.contains("N10 G00 X10.") && out.contains("N20 X20.") && out.contains("G70 P10 Q20"), out)
        let all = ProgramEdit.renumber(text, everyBlock: true)
        XCTAssertTrue(all.contains("N40 G01 Z-5.") && all.contains("G70 P30 Q50"), all)
        // Unspaced blocks (audit M2)
        let tight = "G71P5Q7U0.4W0.1F0.2\nN5G00X10.\nN7X20.\nG70P5Q7\nM30"
        let t2 = ProgramEdit.renumber(tight)
        XCTAssertTrue(t2.contains("G71 P10 Q20 U0.4 W0.1 F0.2") && t2.contains("G70 P10 Q20") && t2.contains("N10 G00X10."), t2)
        XCTAssertTrue(ProgramEdit.check("G71P5Q7U0.4W0.1F0.2\nG01X20Z-5.\nM30").map(\.kind).contains(.missingTarget))
        XCTAssertTrue(ProgramEdit.check("G01X20Z-5.\nM30").map(\.kind).contains(.noDecimal))
        XCTAssertTrue(ProgramEdit.renumber("N5 #1=1\nN6 GOTO 5\nM30").contains("GOTO 10"))
    }

    func test_TC_ED_02_checkFindsProblems() {
        let issues = ProgramEdit.check("O0001 (Ø20)\nG01 X20 Z-5.\nG71 P10 Q20 U0.4 W0.1 F0.2\n(open")
        let kinds = Set(issues.map(\.kind))
        XCTAssertTrue(kinds.isSuperset(of: [.nonASCII, .noDecimal, .missingTarget, .parentheses, .noEnd]), "\(kinds)")
    }

    /// Everything the app generates passes its own checker.
    func test_TC_ED_03_generatedProgramsAreClean() throws {
        var all: [[String]] = []
        var c = CutSettings(); c.stockX = 40
        all.append(try ProfileProgram.build(profile: try ProfileSolver.solve(ProfileTemplate.stepFillet.profile), isInternal: false, settings: c).lines)
        c.stockX = 32
        all.append(try ProfileProgram.build(profile: try ProfileSolver.solve(ProfileTemplate.outerArcGroove.profile), isInternal: false, settings: c).lines)
        var cut = ThreadCut(); all.append(ThreadProgram.build(spec: .metric(d: 20, p: 1.5), cut: cut, dialect: .fanuc, tool: 3, spindle: 500, retreatX: 100, retreatZ: 100))
        cut.useG76 = true; all.append(ThreadProgram.build(spec: .metric(d: 20, p: 2.5), cut: cut, dialect: .fanuc, tool: 3, spindle: 500, retreatX: 100, retreatZ: 100))
        all.append(try GrooveProgram.build(GrooveInput(), dialect: .fanuc, toolNo: 2, spindle: 400, retreatX: 100, retreatZ: 100))
        all.append(try WormCalc.program(WormInput(), dialect: .gsk))
        all.append(try DovetailCalc.program(DovetailInput(), dialect: .fanuc))
        all.append(try OilGrooveCalc.program(OilGrooveInput(), dialect: .fanuc))
        all.append(try DrillCalc.g74(DrillInput(), dialect: .fanuc))
        all.append(KnurlCalc.program(KnurlInput(), blank: 29.7, dialect: .fanuc))
        all.append(try WormCalc.program(WormInput(), dialect: .fanuc))
        all.append(try DrillCalc.deep(DrillInput(), dialect: .fanuc))
        all.append(try DrillCalc.deep(DrillInput(), dialect: .gsk))
        all.append(CurveProgram.build(CurveInput(), dialect: .fanuc))
        all.append(CurveProgram.build(CurveInput(), dialect: .gsk))
        for lines in all {
            let issues = ProgramEdit.check(lines.joined(separator: "\n"))
            XCTAssertTrue(issues.isEmpty, "\(lines.prefix(3)) → \(issues)")
        }
    }
}
