import Foundation

/// Nominal pipe sizes with outside diameters (ASME B36.10M / B36.19M nominal values, inches)
/// and wall thicknesses for the common steel schedules. Facts compiled by hand; "for reference only".
struct PipeSize: Identifiable, Hashable {
    let nps: String          // display, e.g. "1-1/2"
    let npsValue: Double     // numeric, e.g. 1.5
    let od: Double
    let walls: [Schedule: Double]
    var id: String { nps }

    enum Schedule: String, CaseIterable, Identifiable {
        case s10 = "10", s40 = "40", std = "STD", s80 = "80", xs = "XS", s160 = "160"
        var id: String { rawValue }
    }

    func insideDiameter(_ s: Schedule) -> Double? { walls[s].map { od - 2 * $0 } }

    /// Long-radius 90° elbow centerline radius (B16.9 "A"); 1/2" is the one exception to 1.5 × NPS.
    var longRadius: Double { npsValue == 0.5 ? 1.5 : 1.5 * npsValue }
    var shortRadius: Double { npsValue }
    var threeR: Double { 3 * npsValue }
    /// ASME B16.9 butt-weld elbows exist from 1/2" (long radius), 1" (short radius) and 3/4" (3R).
    var hasLongRadius: Bool { npsValue >= 0.5 }
    var hasShortRadius: Bool { npsValue >= 1 }
    var hasThreeR: Bool { npsValue >= 0.75 }
    /// Standard wall, used for set-on branch templates.
    var standardID: Double { od - 2 * (walls[.std] ?? 0) }

    /// Steel weight per foot, lb, for a wall (density 0.2836 lb/in³).
    func weightPerFoot(wall: Double) -> Double { .pi * (od - wall) * wall * 12 * 0.2836 }
    /// Water weight per foot, lb.
    func waterPerFoot(id: Double) -> Double { .pi * pow(id / 2, 2) * 12 * 0.036127 }
}

enum PipeData {
    // (nps, value, OD, sch10, sch40, sch80, sch160)
    private static let rows: [(String, Double, Double, Double?, Double?, Double?, Double?)] = [
        ("1/8", 0.125, 0.405, 0.049, 0.068, 0.095, nil),
        ("1/4", 0.25, 0.540, 0.065, 0.088, 0.119, nil),
        ("3/8", 0.375, 0.675, 0.065, 0.091, 0.126, nil),
        ("1/2", 0.5, 0.840, 0.083, 0.109, 0.147, 0.188),
        ("3/4", 0.75, 1.050, 0.083, 0.113, 0.154, 0.219),
        ("1", 1, 1.315, 0.109, 0.133, 0.179, 0.250),
        ("1-1/4", 1.25, 1.660, 0.109, 0.140, 0.191, 0.250),
        ("1-1/2", 1.5, 1.900, 0.109, 0.145, 0.200, 0.281),
        ("2", 2, 2.375, 0.109, 0.154, 0.218, 0.344),
        ("2-1/2", 2.5, 2.875, 0.120, 0.203, 0.276, 0.375),
        ("3", 3, 3.500, 0.120, 0.216, 0.300, 0.438),
        ("3-1/2", 3.5, 4.000, 0.120, 0.226, 0.318, nil),
        ("4", 4, 4.500, 0.120, 0.237, 0.337, 0.531),
        ("5", 5, 5.563, 0.134, 0.258, 0.375, 0.625),
        ("6", 6, 6.625, 0.134, 0.280, 0.432, 0.719),
        ("8", 8, 8.625, 0.148, 0.322, 0.500, 0.906),
        ("10", 10, 10.750, 0.165, 0.365, 0.594, 1.125),
        ("12", 12, 12.750, 0.180, 0.406, 0.688, 1.312),
        ("14", 14, 14.000, 0.250, 0.438, 0.750, 1.406),
        ("16", 16, 16.000, 0.250, 0.500, 0.844, 1.594),
        ("18", 18, 18.000, 0.250, 0.562, 0.938, 1.781),
        ("20", 20, 20.000, 0.250, 0.594, 1.031, 1.969),
        ("24", 24, 24.000, 0.250, 0.688, 1.219, 2.344),
        ("30", 30, 30.000, 0.312, nil, nil, nil),
        ("36", 36, 36.000, 0.312, nil, nil, nil),
        ("42", 42, 42.000, nil, nil, nil, nil),
        ("48", 48, 48.000, nil, nil, nil, nil),
    ]

    static let sizes: [PipeSize] = rows.map { r in
        var w: [PipeSize.Schedule: Double] = [:]
        if let v = r.3 { w[.s10] = v }
        if let v = r.4 { w[.s40] = v }
        if let v = r.5 { w[.s80] = v }
        if let v = r.6 { w[.s160] = v }
        // STD = sch 40 through 10", 0.375" from 12" up; XS = sch 80 through 8", 0.500" from 10" up.
        w[.std] = r.1 <= 10 ? r.4 : 0.375
        w[.xs] = r.1 <= 8 ? r.5 : 0.500
        return PipeSize(nps: r.0, npsValue: r.1, od: r.2, walls: w.compactMapValues { $0 })
    }

    static func size(_ nps: String) -> PipeSize? { sizes.first { $0.nps == nps } }

    /// Sizes available without Pro.
    static let freeSizes: Set<String> = ["1/2", "3/4", "1", "1-1/4", "1-1/2", "2", "2-1/2", "3", "4", "6", "8", "10"]
    /// Template sizes that print without Pro.
    static let freeTemplateSizes: Set<String> = ["2", "2-1/2", "3", "4"]

    /// Thread make-up (engagement) for NPT, inches — typical hand-tight + wrench values.
    static let threadMakeup: [String: Double] = [
        "1/8": 0.25, "1/4": 0.375, "3/8": 0.375, "1/2": 0.5, "3/4": 0.5625, "1": 0.6875,
        "1-1/4": 0.6875, "1-1/2": 0.6875, "2": 0.75, "2-1/2": 0.9375, "3": 1.0, "3-1/2": 1.0625,
        "4": 1.125, "5": 1.25, "6": 1.3125, "8": 1.4375, "10": 1.625, "12": 1.75,
    ]
}
