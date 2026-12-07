import XCTest
@testable import Rootpass

/// Reference values were computed independently (Python, closed-form trig) — see PLAN §8.
final class CoreMathTests: XCTestCase {
    let eps = 1e-6

    // MARK: Length parsing / formatting
    func test_TC_LEN_01_parsesFieldNotation() {
        XCTAssertEqual(Length.parse("8' 6 3/8\"")!, 102.375, accuracy: eps)
        XCTAssertEqual(Length.parse("8'-6-3/8")!, 102.375, accuracy: eps)
        XCTAssertEqual(Length.parse("6 3/8")!, 6.375, accuracy: eps)
        XCTAssertEqual(Length.parse("3/8")!, 0.375, accuracy: eps)
        XCTAssertEqual(Length.parse("5'")!, 60, accuracy: eps)
        XCTAssertEqual(Length.parse("102.375")!, 102.375, accuracy: eps)
        XCTAssertEqual(Length.parse("254mm")!, 10, accuracy: eps)
        XCTAssertEqual(Length.parse("12,5")!, 12.5, accuracy: eps)
        XCTAssertNil(Length.parse(""))
        XCTAssertNil(Length.parse("abc"))
        XCTAssertNil(Length.parse("3/0"))
        // Audit P0: huge or exponent input must not crash formatting.
        XCTAssertNil(Length.parse("1e18"))
        XCTAssertNil(Length.parse("999999999999999999"))
        XCTAssertNil(Length.parse("0x10"))
        XCTAssertEqual(Length.parse("0'")!, 0, accuracy: eps)
        XCTAssertNil(Length.parse("in"))
        XCTAssertNil(Length.parse("\""))
        XCTAssertEqual(Length.parse("6\u{201D}")!, 6, accuracy: eps)
        XCTAssertEqual(Length.parse("1.5m")!, 59.05511811, accuracy: 1e-6)
        XCTAssertEqual(Length.format(1e18), "—")
    }

    func test_TC_LEN_02_formatsToFraction() {
        XCTAssertEqual(Length.format(33.941125, denominator: 16), "2' 9 15/16\"")
        XCTAssertEqual(Length.format(6.375, denominator: 16), "6 3/8\"")
        XCTAssertEqual(Length.format(0.5, denominator: 16), "1/2\"")
        XCTAssertEqual(Length.format(24, denominator: 16), "2'")
        XCTAssertEqual(Length.format(24, denominator: 16, showFeet: false), "24\"")
        XCTAssertEqual(Length.format(0, denominator: 16), "0\"")
        XCTAssertEqual(Length.format(1.99999, denominator: 8), "2\"")
    }

    // MARK: Offsets
    func test_TC_OFF_01_simpleOffset45() {
        let r = OffsetMath.simple(offset: 24, angle: 45)!
        XCTAssertEqual(r.travel, 33.941125496954285, accuracy: eps)
        XCTAssertEqual(r.run, 24, accuracy: eps)
    }

    func test_TC_OFF_02_simpleOffset22_5() {
        let r = OffsetMath.simple(offset: 10, angle: 22.5)!
        XCTAssertEqual(r.travel, 26.13125929752753, accuracy: eps)
        XCTAssertEqual(r.run, 24.14213562373095, accuracy: eps)
    }

    func test_TC_OFF_03_simpleOffsetSolvesAngle() {
        let r = OffsetMath.simple(offset: 24, run: 24)!
        XCTAssertEqual(r.angle, 45, accuracy: eps)
        XCTAssertEqual(r.travel, 33.941125496954285, accuracy: eps)
    }

    func test_TC_OFF_04_rollingOffset() {
        let r = OffsetMath.rolling(rise: 12, roll: 16, angle: 45)!
        XCTAssertEqual(r.trueOffset, 20, accuracy: eps)
        XCTAssertEqual(r.travel, 28.284271247461902, accuracy: eps)
        XCTAssertEqual(r.setback, 20, accuracy: eps)
    }

    func test_TC_OFF_05_parallelCutback() {
        XCTAssertEqual(OffsetMath.parallelCutback(spacing: 8, angle: 45)!, 3.3137084989847603, accuracy: eps)
    }

    func test_TC_OFF_06_rejectsBadInput() {
        XCTAssertNil(OffsetMath.simple(offset: 0, angle: 45))
        XCTAssertNil(OffsetMath.simple(offset: 10, angle: 0))
        XCTAssertNil(OffsetMath.rolling(rise: 0, roll: 0, angle: 45))
        XCTAssertNil(OffsetMath.elbowTakeout(radius: 6, angle: 120))
    }

    // MARK: Fittings
    func test_TC_FIT_01_longRadiusTakeouts() {
        let four = PipeData.size("4")!
        XCTAssertEqual(four.longRadius, 6, accuracy: eps)
        XCTAssertEqual(OffsetMath.elbowTakeout(radius: four.longRadius, angle: 90)!, 6, accuracy: eps)
        XCTAssertEqual(OffsetMath.elbowTakeout(radius: four.longRadius, angle: 45)!, 2.4852813742385704, accuracy: eps)
        XCTAssertEqual(PipeData.size("1/2")!.longRadius, 1.5, accuracy: eps)
    }

    func test_TC_FIT_02_cutLengthSubtractsTakeoutsAndGaps() {
        XCTAssertEqual(OffsetMath.cutLength(centerToCenter: 48, takeoutA: 6, takeoutB: 6, gap: 0.0625), 35.875, accuracy: eps)
    }

    func test_TC_DATA_01_pipeTable() {
        XCTAssertEqual(PipeData.sizes.count, 27)
        let six = PipeData.size("6")!
        XCTAssertEqual(six.od, 6.625, accuracy: eps)
        XCTAssertEqual(six.insideDiameter(.s40)!, 6.065, accuracy: 1e-3)
        XCTAssertEqual(PipeData.size("12")!.walls[.std]!, 0.375, accuracy: eps)
        XCTAssertEqual(PipeData.size("10")!.walls[.xs]!, 0.5, accuracy: eps)
        XCTAssertEqual(PipeData.size("48")!.od, 48, accuracy: eps)
        // ODs strictly increase
        for (a, b) in zip(PipeData.sizes, PipeData.sizes.dropFirst()) { XCTAssertLessThan(a.od, b.od) }
    }

    // MARK: Templates
    func test_TC_TPL_01_squareTeeCope() {
        let t = TemplateGeometry.branch(branchOD: 4.5, headerOD: 6.625, angle: 90)!
        XCTAssertEqual(t.width, 14.137166941154069, accuracy: eps)
        XCTAssertEqual(t.height, 0.8814187076529096, accuracy: 1e-4)
        XCTAssertEqual(t.points.count, TemplateGeometry.samples + 1)
    }

    /// Re-audit: orientation. y grows away from the cut end, so the tongues of a square tee
    /// (90°/270°, where the branch reaches closest to the header) are at y = 0 — the top of the paper.
    func test_TC_TPL_08_teeTonguesAtNinetyDegrees() {
        let t = TemplateGeometry.branch(branchOD: 4.5, headerOD: 6.625, angle: 90)!
        XCTAssertEqual(Double(t.points[90].y), 0, accuracy: 1e-9)
        XCTAssertEqual(Double(t.points[270].y), 0, accuracy: 1e-9)
        XCTAssertEqual(Double(t.points[0].y), t.height, accuracy: 1e-9)
        // Miter: 0° is the throat (most removed), 180° the heel (least removed)
        let m = TemplateGeometry.miter(outsideDiameter: 4.5, deflection: 90)!
        XCTAssertEqual(Double(m.points[0].y), m.height, accuracy: 1e-9)
        XCTAssertEqual(Double(m.points[180].y), 0, accuracy: 1e-9)
    }

    func test_TC_TPL_02_equalTeeDepthIsRadius() {
        let t = TemplateGeometry.branch(branchOD: 4.5, headerOD: 4.5, angle: 90)!
        XCTAssertEqual(t.height, 2.25, accuracy: 1e-4)
    }

    func test_TC_TPL_03_lateral45() {
        let t = TemplateGeometry.branch(branchOD: 4.5, headerOD: 4.5, angle: 45)!
        XCTAssertEqual(t.height, 5.431980515339465, accuracy: 1e-3)
    }

    func test_TC_TPL_04_miter() {
        XCTAssertEqual(TemplateGeometry.miter(outsideDiameter: 4.5, deflection: 90)!.height, 4.5, accuracy: 1e-6)
        XCTAssertEqual(TemplateGeometry.miter(outsideDiameter: 4.5, deflection: 45)!.height, 1.8639610306789276, accuracy: 1e-6)
        XCTAssertEqual(TemplateGeometry.miter(outsideDiameter: 4.5, deflection: 90, joints: 2)!.height, 1.8639610306789276, accuracy: 1e-6)
    }

    func test_TC_TPL_05_rejectsBranchLargerThanHeader() {
        XCTAssertNil(TemplateGeometry.branch(branchOD: 6.625, headerOD: 4.5, angle: 90))
        XCTAssertNil(TemplateGeometry.branch(branchOD: 4.5, headerOD: 6.625, angle: 10))
    }

    func test_TC_TPL_06_saddleHoleIsClosedAndSymmetric() {
        let p = TemplateGeometry.saddleHole(branchOD: 4.5, headerOD: 6.625, angle: 90)!
        XCTAssertEqual(Double(p.first!.x), Double(p.last!.x), accuracy: 1e-9)
        XCTAssertEqual(Double(p.first!.y), Double(p.last!.y), accuracy: 1e-9)
        let xs = p.map { Double($0.x) }
        XCTAssertEqual(xs.max()!, -xs.min()!, accuracy: 1e-6)
    }
}
