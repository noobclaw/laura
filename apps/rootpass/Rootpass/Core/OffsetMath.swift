import Foundation

/// Pipe layout geometry. All lengths in inches, angles in degrees (fitting angle = change of direction).
enum OffsetMath {
    static func rad(_ deg: Double) -> Double { deg * .pi / 180 }

    struct Simple: Equatable { var offset, run, travel, angle: Double }

    /// Simple offset from offset + fitting angle.
    static func simple(offset: Double, angle: Double) -> Simple? {
        guard offset > 0, angle > 0, angle < 90 || angle == 90 else { return nil }
        if angle == 90 { return Simple(offset: offset, run: 0, travel: offset, angle: 90) }
        let a = rad(angle)
        return Simple(offset: offset, run: offset / tan(a), travel: offset / sin(a), angle: angle)
    }

    /// Simple offset from offset + run (solves the angle).
    static func simple(offset: Double, run: Double) -> Simple? {
        guard offset > 0, run >= 0 else { return nil }
        let a = atan2(offset, run)
        return Simple(offset: offset, run: run, travel: hypot(offset, run), angle: a * 180 / .pi)
    }

    /// Simple offset from travel + angle.
    static func simple(travel: Double, angle: Double) -> Simple? {
        guard travel > 0, angle > 0, angle <= 90 else { return nil }
        let a = rad(angle)
        return Simple(offset: travel * sin(a), run: travel * cos(a), travel: travel, angle: angle)
    }

    struct Rolling: Equatable { var rise, roll, trueOffset, travel, setback, angle: Double }

    /// Rolling offset: rise and roll are measured square to each other; fittings of `angle`.
    static func rolling(rise: Double, roll: Double, angle: Double) -> Rolling? {
        guard rise >= 0, roll >= 0, rise + roll > 0, angle > 0, angle < 90 else { return nil }
        let t = hypot(rise, roll)
        let a = rad(angle)
        return Rolling(rise: rise, roll: roll, trueOffset: t, travel: t / sin(a), setback: t / tan(a), angle: angle)
    }

    /// Rolling offset when the setback (run) is fixed: solves the fitting angle.
    static func rolling(rise: Double, roll: Double, setback: Double) -> Rolling? {
        guard rise >= 0, roll >= 0, rise + roll > 0, setback > 0 else { return nil }
        let t = hypot(rise, roll)
        let a = atan2(t, setback)
        return Rolling(rise: rise, roll: roll, trueOffset: t, travel: hypot(t, setback), setback: setback, angle: a * 180 / .pi)
    }

    /// Parallel offsets with equal spread: how much farther back each successive pipe starts.
    static func parallelCutback(spacing: Double, angle: Double) -> Double? {
        guard spacing > 0, angle > 0, angle < 180 else { return nil }
        return spacing * tan(rad(angle) / 2)
    }

    /// Center-to-end (take-out) of an elbow of radius `radius` cut to `angle`.
    static func elbowTakeout(radius: Double, angle: Double) -> Double? {
        guard radius > 0, angle > 0, angle <= 90 else { return nil }
        return radius * tan(rad(angle) / 2)
    }

    /// Cut length between two fittings: center-to-center minus both take-outs minus root gaps.
    static func cutLength(centerToCenter: Double, takeoutA: Double, takeoutB: Double, gap: Double, gaps: Int = 2) -> Double {
        centerToCenter - takeoutA - takeoutB - gap * Double(gaps)
    }

    /// Arc lengths along an elbow cut to `angle`: heel (outside), throat (inside), centerline.
    static func elbowArcs(radius: Double, outsideDiameter: Double, angle: Double) -> (heel: Double, centerline: Double, throat: Double) {
        let a = rad(angle)
        let r = outsideDiameter / 2
        return ((radius + r) * a, radius * a, max(radius - r, 0) * a)
    }

    enum Slope {
        static func dropPerFoot(percent: Double) -> Double { percent / 100 * 12 }
        static func percent(dropPerFoot: Double) -> Double { dropPerFoot / 12 * 100 }
        static func degrees(percent: Double) -> Double { atan(percent / 100) * 180 / .pi }
        static func totalDrop(run: Double, percent: Double) -> Double { run * percent / 100 }
    }
}
