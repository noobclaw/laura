import Foundation

/// Thread standards and the numbers a turner needs: basic sizes, tolerance limits (where sourced),
/// programming depth, infeed passes.
enum ThreadFamily: String, Codable, CaseIterable, Identifiable {
    case metric, unified, bspParallel, bspTaper, npt, trapezoidal, custom60
    var id: String { rawValue }
    var flankAngle: Int {
        switch self {
        case .bspParallel, .bspTaper: return 55
        case .trapezoidal: return 30
        default: return 60
        }
    }
    var isTaper: Bool { self == .bspTaper || self == .npt }
}

/// One metric size. Tolerance arrays are as published (ASME B1.13M = ISO 965-2 values for 6g/6H):
/// g6 = [d max, d min, d2 max, d2 min]; H6 = [D1 min, D1 max, D2 min, D2 max]. nil = not in our sourced table.
struct MetricRow: Hashable {
    let d: Double
    let p: Double
    let coarse: Bool
    let g6: [Double]?
    let H6: [Double]?
    var name: String { coarse ? "M\(NC.plain(d))" : "M\(NC.plain(d))×\(NC.plain(p))" }
}

enum MetricTable {
    /// Source: amesweb.info metric thread chart (ASME B1.13M, classes 6g and 6H), fetched 2026-12-07; M2.5–M24 coarse
    /// cross-checked against Ganter technical information (identical). Rows without arrays have basic sizes only.
    static let rows: [MetricRow] = [
        MetricRow(d: 1.6, p: 0.35, coarse: true, g6: [1.581, 1.496, 1.354, 1.291], H6: [1.221, 1.321, 1.373, 1.458]),
        MetricRow(d: 2, p: 0.4, coarse: true, g6: [1.981, 1.886, 1.721, 1.654], H6: [1.567, 1.679, 1.740, 1.830]),
        MetricRow(d: 2.5, p: 0.45, coarse: true, g6: [2.480, 2.380, 2.188, 2.117], H6: [2.013, 2.138, 2.208, 2.303]),
        MetricRow(d: 3, p: 0.5, coarse: true, g6: [2.980, 2.874, 2.655, 2.580], H6: [2.459, 2.599, 2.675, 2.775]),
        MetricRow(d: 3.5, p: 0.6, coarse: true, g6: [3.479, 3.354, 3.089, 3.004], H6: [2.850, 3.010, 3.110, 3.222]),
        MetricRow(d: 4, p: 0.7, coarse: true, g6: [3.978, 3.838, 3.523, 3.433], H6: [3.242, 3.422, 3.545, 3.663]),
        MetricRow(d: 5, p: 0.8, coarse: true, g6: [4.976, 4.826, 4.456, 4.361], H6: [4.134, 4.334, 4.480, 4.605]),
        MetricRow(d: 6, p: 1, coarse: true, g6: [5.974, 5.794, 5.324, 5.212], H6: [4.917, 5.153, 5.350, 5.500]),
        MetricRow(d: 8, p: 1.25, coarse: true, g6: [7.972, 7.760, 7.160, 7.042], H6: [6.647, 6.912, 7.188, 7.348]),
        MetricRow(d: 8, p: 1, coarse: false, g6: [7.974, 7.794, 7.324, 7.212], H6: [6.917, 7.153, 7.350, 7.500]),
        MetricRow(d: 10, p: 1.5, coarse: true, g6: [9.968, 9.732, 8.994, 8.862], H6: [8.376, 8.676, 9.026, 9.206]),
        MetricRow(d: 10, p: 1.25, coarse: false, g6: [9.972, 9.760, 9.160, 9.042], H6: [8.647, 8.912, 9.188, 9.348]),
        MetricRow(d: 10, p: 1, coarse: false, g6: [9.974, 9.794, 9.324, 9.212], H6: [8.917, 9.153, 9.350, 9.500]),
        MetricRow(d: 10, p: 0.75, coarse: false, g6: [9.978, 9.838, 9.491, 9.391], H6: [9.188, 9.378, 9.513, 9.645]),
        MetricRow(d: 12, p: 1.75, coarse: true, g6: [11.966, 11.701, 10.829, 10.679], H6: [10.106, 10.441, 10.863, 11.063]),
        MetricRow(d: 12, p: 1.5, coarse: false, g6: [11.968, 11.732, 10.994, 10.854], H6: [10.376, 10.676, 11.026, 11.216]),
        MetricRow(d: 12, p: 1.25, coarse: false, g6: [11.972, 11.760, 11.160, 11.028], H6: [10.647, 10.912, 11.188, 11.368]),
        MetricRow(d: 12, p: 1, coarse: false, g6: [11.974, 11.794, 11.324, 11.206], H6: [10.917, 11.153, 11.350, 11.510]),
        MetricRow(d: 14, p: 2, coarse: true, g6: [13.962, 13.682, 12.663, 12.503], H6: [11.835, 12.210, 12.701, 12.913]),
        MetricRow(d: 14, p: 1.5, coarse: false, g6: [13.968, 13.732, 12.994, 12.854], H6: [12.376, 12.676, 13.026, 13.216]),
        MetricRow(d: 15, p: 1, coarse: false, g6: [14.974, 14.794, 14.324, 14.206], H6: [13.917, 14.153, 14.350, 14.510]),
        MetricRow(d: 16, p: 2, coarse: true, g6: [15.962, 15.682, 14.663, 14.503], H6: [13.835, 14.210, 14.701, 14.913]),
        MetricRow(d: 16, p: 1.5, coarse: false, g6: [15.968, 15.732, 14.994, 14.854], H6: [14.376, 14.676, 15.026, 15.216]),
        MetricRow(d: 17, p: 1, coarse: false, g6: [16.974, 16.794, 16.324, 16.206], H6: [15.917, 16.153, 16.350, 16.510]),
        MetricRow(d: 18, p: 2.5, coarse: true, g6: nil, H6: nil),
        MetricRow(d: 18, p: 1.5, coarse: false, g6: [17.968, 17.732, 16.994, 16.854], H6: [16.376, 16.676, 17.026, 17.216]),
        MetricRow(d: 20, p: 2.5, coarse: true, g6: [19.958, 19.623, 18.334, 18.164], H6: [17.294, 17.744, 18.376, 18.600]),
        MetricRow(d: 20, p: 1.5, coarse: false, g6: [19.968, 19.732, 18.994, 18.854], H6: [18.376, 18.676, 19.026, 19.216]),
        MetricRow(d: 20, p: 1, coarse: false, g6: [19.974, 19.794, 19.324, 19.206], H6: [18.917, 19.153, 19.350, 19.510]),
        MetricRow(d: 22, p: 2.5, coarse: true, g6: [21.958, 21.623, 20.334, 20.164], H6: [19.294, 19.744, 20.376, 20.600]),
        MetricRow(d: 22, p: 1.5, coarse: false, g6: [21.968, 21.732, 20.994, 20.854], H6: [20.376, 20.676, 21.026, 21.216]),
        MetricRow(d: 24, p: 3, coarse: true, g6: [23.952, 23.577, 22.003, 21.803], H6: [20.752, 21.252, 22.051, 22.316]),
        MetricRow(d: 24, p: 2, coarse: false, g6: [23.962, 23.682, 22.663, 22.493], H6: [21.835, 22.210, 22.701, 22.925]),
        MetricRow(d: 25, p: 1.5, coarse: false, g6: [24.968, 24.732, 23.994, 23.844], H6: [23.376, 23.676, 24.026, 24.226]),
        MetricRow(d: 27, p: 3, coarse: true, g6: [26.952, 26.577, 25.003, 24.803], H6: [23.752, 24.252, 25.051, 25.316]),
        MetricRow(d: 27, p: 2, coarse: false, g6: [26.962, 26.682, 25.663, 25.493], H6: [24.835, 25.210, 25.701, 25.925]),
        MetricRow(d: 30, p: 3.5, coarse: true, g6: [29.947, 29.522, 27.674, 27.462], H6: [26.211, 26.771, 27.727, 28.007]),
        MetricRow(d: 30, p: 2, coarse: false, g6: [29.962, 29.682, 28.663, 28.493], H6: [27.835, 28.210, 28.701, 28.925]),
        MetricRow(d: 30, p: 1.5, coarse: false, g6: [29.968, 29.732, 28.994, 28.844], H6: [28.376, 28.676, 29.026, 29.226]),
        MetricRow(d: 33, p: 3.5, coarse: true, g6: nil, H6: nil),
        MetricRow(d: 33, p: 2, coarse: false, g6: [32.962, 32.682, 31.663, 31.493], H6: [30.835, 31.210, 31.701, 31.925]),
        MetricRow(d: 35, p: 1.5, coarse: false, g6: [34.968, 34.732, 33.994, 33.844], H6: [33.376, 33.676, 34.026, 34.226]),
        MetricRow(d: 36, p: 4, coarse: true, g6: [35.940, 35.465, 33.342, 33.118], H6: [31.670, 32.270, 33.402, 33.702]),
        MetricRow(d: 36, p: 2, coarse: false, g6: [35.962, 35.682, 34.663, 34.493], H6: [33.835, 34.210, 34.701, 34.925]),
        MetricRow(d: 39, p: 4, coarse: true, g6: nil, H6: nil),
        MetricRow(d: 39, p: 2, coarse: false, g6: [38.962, 38.682, 37.663, 37.493], H6: [36.835, 37.210, 37.701, 37.925]),
        MetricRow(d: 40, p: 1.5, coarse: false, g6: [39.968, 39.732, 38.994, 38.844], H6: [38.376, 38.676, 39.026, 39.226]),
        MetricRow(d: 42, p: 4.5, coarse: true, g6: [41.937, 41.437, 39.014, 38.778], H6: [37.129, 37.799, 39.077, 39.392]),
        MetricRow(d: 42, p: 2, coarse: false, g6: [41.962, 41.682, 40.663, 40.493], H6: [39.835, 40.210, 40.701, 40.925]),
        MetricRow(d: 45, p: 4.5, coarse: true, g6: nil, H6: nil),
        MetricRow(d: 45, p: 1.5, coarse: false, g6: [44.968, 44.732, 43.994, 43.844], H6: [43.376, 43.676, 44.026, 44.226]),
        MetricRow(d: 48, p: 5, coarse: true, g6: [47.929, 47.399, 44.681, 44.431], H6: [42.587, 43.297, 44.752, 45.087]),
        MetricRow(d: 48, p: 2, coarse: false, g6: [47.962, 47.682, 46.663, 46.483], H6: [45.835, 46.210, 46.701, 46.937]),
        MetricRow(d: 50, p: 1.5, coarse: false, g6: [49.968, 49.732, 48.994, 48.834], H6: [48.376, 48.676, 49.026, 49.238]),
        MetricRow(d: 52, p: 5, coarse: true, g6: nil, H6: nil),
        MetricRow(d: 55, p: 1.5, coarse: false, g6: [54.968, 54.732, 53.994, 53.834], H6: [53.376, 53.676, 54.026, 54.238]),
        MetricRow(d: 56, p: 5.5, coarse: true, g6: [55.925, 55.365, 52.353, 52.088], H6: [50.046, 50.796, 52.428, 52.783]),
        MetricRow(d: 56, p: 2, coarse: false, g6: [55.962, 55.682, 54.663, 54.483], H6: [53.835, 54.210, 54.701, 54.937]),
        MetricRow(d: 60, p: 5.5, coarse: true, g6: nil, H6: nil),
        MetricRow(d: 60, p: 1.5, coarse: false, g6: [59.968, 59.732, 58.994, 58.834], H6: [58.376, 58.676, 59.026, 59.238]),
        MetricRow(d: 64, p: 6, coarse: true, g6: nil, H6: [57.505, 58.305, 60.103, 60.478]),
        MetricRow(d: 64, p: 2, coarse: false, g6: nil, H6: [61.835, 62.210, 62.701, 62.937]),
        MetricRow(d: 65, p: 1.5, coarse: false, g6: nil, H6: [63.376, 63.676, 64.026, 64.238]),
        MetricRow(d: 70, p: 1.5, coarse: false, g6: nil, H6: [68.376, 68.676, 69.026, 69.238]),
        MetricRow(d: 72, p: 6, coarse: false, g6: nil, H6: [65.505, 66.305, 68.103, 68.478]),
        MetricRow(d: 72, p: 2, coarse: false, g6: nil, H6: [69.835, 70.210, 70.701, 70.937]),
        MetricRow(d: 75, p: 1.5, coarse: false, g6: nil, H6: [73.376, 73.676, 74.026, 74.238]),
        MetricRow(d: 80, p: 6, coarse: false, g6: nil, H6: [73.505, 74.305, 76.103, 76.478]),
        MetricRow(d: 80, p: 2, coarse: false, g6: nil, H6: [77.835, 78.210, 78.701, 78.937]),
        MetricRow(d: 80, p: 1.5, coarse: false, g6: nil, H6: [78.376, 78.676, 79.026, 79.238]),
        MetricRow(d: 85, p: 2, coarse: false, g6: nil, H6: [82.835, 83.210, 83.701, 83.937]),
        MetricRow(d: 90, p: 6, coarse: false, g6: nil, H6: [83.505, 84.305, 86.103, 86.478]),
        MetricRow(d: 90, p: 2, coarse: false, g6: nil, H6: [87.835, 88.210, 88.701, 88.937]),
        MetricRow(d: 95, p: 2, coarse: false, g6: nil, H6: [92.835, 93.210, 93.701, 93.951]),
        MetricRow(d: 100, p: 6, coarse: false, g6: nil, H6: [93.505, 94.305, 96.103, 96.503]),
        MetricRow(d: 100, p: 2, coarse: false, g6: nil, H6: [97.835, 98.210, 98.701, 98.951]),
    ]
}

enum ToleranceClass: String, Codable, CaseIterable, Identifiable {
    case g6 = "6g", h6 = "6h", H6 = "6H", G6 = "6G"
    var id: String { rawValue }
    var isInternal: Bool { self == .H6 || self == .G6 }
}

struct Limits: Equatable {
    var majorMax: Double?
    var majorMin: Double?
    var pitchMax: Double
    var pitchMin: Double
    var minorMax: Double?
    var minorMin: Double?
}

enum MetricTolerance {
    /// Limits for a tabulated size; nil when the size or class is outside the sourced data.
    /// 6h and 6G are derived exactly: same tolerance widths as 6g/6H, shifted by the g fundamental deviation
    /// (es = basic − 6g maximum), which the standard defines with equal magnitude for G (EI = −es).
    static func limits(d: Double, p: Double, cls: ToleranceClass) -> Limits? {
        guard let row = MetricTable.rows.first(where: { abs($0.d - d) < 1e-9 && abs($0.p - p) < 1e-9 }) else { return nil }
        switch cls {
        case .g6:
            guard let g = row.g6 else { return nil }
            return Limits(majorMax: g[0], majorMin: g[1], pitchMax: g[2], pitchMin: g[3])
        case .h6:
            guard let g = row.g6 else { return nil }
            let es = d - g[0]
            return Limits(majorMax: round3(g[0] + es), majorMin: round3(g[1] + es), pitchMax: round3(g[2] + es), pitchMin: round3(g[3] + es))
        case .H6:
            guard let h = row.H6 else { return nil }
            return Limits(majorMax: nil, majorMin: d, pitchMax: h[3], pitchMin: h[2], minorMax: h[1], minorMin: h[0])
        case .G6:
            guard let h = row.H6, let g = row.g6 else { return nil }
            let ei = d - g[0]
            return Limits(majorMax: nil, majorMin: round3(d + ei), pitchMax: round3(h[3] + ei), pitchMin: round3(h[2] + ei),
                          minorMax: round3(h[1] + ei), minorMin: round3(h[0] + ei))
        }
    }

    static func round3(_ v: Double) -> Double { (v * 1000).rounded() / 1000 }
}

struct UnifiedSize: Hashable {
    let name: String
    let inch: Double
    let tpi: Double
    let fine: Bool
}

enum UnifiedTable {
    /// ASME B1.1 UNC/UNF basic major diameters and threads per inch.
    static let sizes: [UnifiedSize] = [
        UnifiedSize(name: "#4-40", inch: 0.112, tpi: 40, fine: false), UnifiedSize(name: "#4-48", inch: 0.112, tpi: 48, fine: true),
        UnifiedSize(name: "#6-32", inch: 0.138, tpi: 32, fine: false), UnifiedSize(name: "#6-40", inch: 0.138, tpi: 40, fine: true),
        UnifiedSize(name: "#8-32", inch: 0.164, tpi: 32, fine: false), UnifiedSize(name: "#8-36", inch: 0.164, tpi: 36, fine: true),
        UnifiedSize(name: "#10-24", inch: 0.190, tpi: 24, fine: false), UnifiedSize(name: "#10-32", inch: 0.190, tpi: 32, fine: true),
        UnifiedSize(name: "#12-24", inch: 0.216, tpi: 24, fine: false), UnifiedSize(name: "#12-28", inch: 0.216, tpi: 28, fine: true),
        UnifiedSize(name: "1/4-20", inch: 0.25, tpi: 20, fine: false), UnifiedSize(name: "1/4-28", inch: 0.25, tpi: 28, fine: true),
        UnifiedSize(name: "5/16-18", inch: 0.3125, tpi: 18, fine: false), UnifiedSize(name: "5/16-24", inch: 0.3125, tpi: 24, fine: true),
        UnifiedSize(name: "3/8-16", inch: 0.375, tpi: 16, fine: false), UnifiedSize(name: "3/8-24", inch: 0.375, tpi: 24, fine: true),
        UnifiedSize(name: "7/16-14", inch: 0.4375, tpi: 14, fine: false), UnifiedSize(name: "7/16-20", inch: 0.4375, tpi: 20, fine: true),
        UnifiedSize(name: "1/2-13", inch: 0.5, tpi: 13, fine: false), UnifiedSize(name: "1/2-20", inch: 0.5, tpi: 20, fine: true),
        UnifiedSize(name: "9/16-12", inch: 0.5625, tpi: 12, fine: false), UnifiedSize(name: "9/16-18", inch: 0.5625, tpi: 18, fine: true),
        UnifiedSize(name: "5/8-11", inch: 0.625, tpi: 11, fine: false), UnifiedSize(name: "5/8-18", inch: 0.625, tpi: 18, fine: true),
        UnifiedSize(name: "3/4-10", inch: 0.75, tpi: 10, fine: false), UnifiedSize(name: "3/4-16", inch: 0.75, tpi: 16, fine: true),
        UnifiedSize(name: "7/8-9", inch: 0.875, tpi: 9, fine: false), UnifiedSize(name: "7/8-14", inch: 0.875, tpi: 14, fine: true),
        UnifiedSize(name: "1-8", inch: 1.0, tpi: 8, fine: false), UnifiedSize(name: "1-12", inch: 1.0, tpi: 12, fine: true),
        UnifiedSize(name: "1-1/8-7", inch: 1.125, tpi: 7, fine: false), UnifiedSize(name: "1-1/8-12", inch: 1.125, tpi: 12, fine: true),
        UnifiedSize(name: "1-1/4-7", inch: 1.25, tpi: 7, fine: false), UnifiedSize(name: "1-1/4-12", inch: 1.25, tpi: 12, fine: true),
        UnifiedSize(name: "1-3/8-6", inch: 1.375, tpi: 6, fine: false), UnifiedSize(name: "1-3/8-12", inch: 1.375, tpi: 12, fine: true),
        UnifiedSize(name: "1-1/2-6", inch: 1.5, tpi: 6, fine: false), UnifiedSize(name: "1-1/2-12", inch: 1.5, tpi: 12, fine: true),
        UnifiedSize(name: "1-3/4-5", inch: 1.75, tpi: 5, fine: false), UnifiedSize(name: "2-4.5", inch: 2.0, tpi: 4.5, fine: false),
    ]
}

struct PipeSize: Hashable {
    let name: String
    let tpi: Double
    let major: Double      // mm; BSP: major diameter at the gauge plane; NPT: pipe OD
    let gauge: Double?     // BSP taper: basic gauge length (mm)
}

enum PipeTable {
    /// ISO 228-1 / ISO 7-1 (GB/T 7307 / GB/T 7306) basic major diameters, TPI and gauge lengths.
    static let bsp: [PipeSize] = [
        PipeSize(name: "1/16", tpi: 28, major: 7.723, gauge: 4.0), PipeSize(name: "1/8", tpi: 28, major: 9.728, gauge: 4.0),
        PipeSize(name: "1/4", tpi: 19, major: 13.157, gauge: 6.0), PipeSize(name: "3/8", tpi: 19, major: 16.662, gauge: 6.4),
        PipeSize(name: "1/2", tpi: 14, major: 20.955, gauge: 8.2), PipeSize(name: "3/4", tpi: 14, major: 26.441, gauge: 9.5),
        PipeSize(name: "1", tpi: 11, major: 33.249, gauge: 10.4), PipeSize(name: "1-1/4", tpi: 11, major: 41.910, gauge: 12.7),
        PipeSize(name: "1-1/2", tpi: 11, major: 47.803, gauge: 12.7), PipeSize(name: "2", tpi: 11, major: 59.614, gauge: 15.9),
        PipeSize(name: "2-1/2", tpi: 11, major: 75.184, gauge: 17.5), PipeSize(name: "3", tpi: 11, major: 87.884, gauge: 20.6),
        PipeSize(name: "4", tpi: 11, major: 113.030, gauge: 25.4),
    ]
    /// ASME B1.20.1 NPT: pipe OD (inch → mm) and TPI.
    static let npt: [PipeSize] = [
        PipeSize(name: "1/8", tpi: 27, major: 0.405 * 25.4, gauge: nil), PipeSize(name: "1/4", tpi: 18, major: 0.540 * 25.4, gauge: nil),
        PipeSize(name: "3/8", tpi: 18, major: 0.675 * 25.4, gauge: nil), PipeSize(name: "1/2", tpi: 14, major: 0.840 * 25.4, gauge: nil),
        PipeSize(name: "3/4", tpi: 14, major: 1.050 * 25.4, gauge: nil), PipeSize(name: "1", tpi: 11.5, major: 1.315 * 25.4, gauge: nil),
        PipeSize(name: "1-1/4", tpi: 11.5, major: 1.660 * 25.4, gauge: nil), PipeSize(name: "1-1/2", tpi: 11.5, major: 1.900 * 25.4, gauge: nil),
        PipeSize(name: "2", tpi: 11.5, major: 2.375 * 25.4, gauge: nil), PipeSize(name: "2-1/2", tpi: 8, major: 2.875 * 25.4, gauge: nil),
        PipeSize(name: "3", tpi: 8, major: 3.5 * 25.4, gauge: nil), PipeSize(name: "4", tpi: 8, major: 4.5 * 25.4, gauge: nil),
    ]
}

/// Basic geometry of one thread, in mm (diameters).
struct ThreadSpec: Equatable {
    var family: ThreadFamily
    var name: String
    var major: Double          // basic major (BSP taper: at the gauge plane; NPT: at the small end, E0 + h)
    var pitch: Double
    var pitchDia: Double
    var minorInternal: Double  // D1 basic (or 2-line minor for pipe threads)
    var minorExternal: Double  // d3 (root of external thread)
    var depthExternal: Double  // programming depth, radius
    var depthInternal: Double
    var taperLength: Double?   // NPT: L2; BSP taper: gauge length
    var extra: [String: Double] = [:]   // e.g. trapezoidal ac, D4, crest flat, tool tip width

    static func metric(d: Double, p: Double, name: String? = nil) -> ThreadSpec {
        let h = 0.649519 * p
        return ThreadSpec(family: .metric, name: name ?? "M\(NC.plain(d))×\(NC.plain(p))", major: d, pitch: p, pitchDia: d - h,
                          minorInternal: d - 1.082532 * p, minorExternal: d - 1.226869 * p,
                          depthExternal: h, depthInternal: 0.541266 * p)
    }

    static func unified(_ s: UnifiedSize) -> ThreadSpec {
        let p = 25.4 / s.tpi, d = s.inch * 25.4
        return ThreadSpec(family: .unified, name: s.name + (s.fine ? " UNF" : " UNC"), major: d, pitch: p, pitchDia: d - 0.649519 * p,
                          minorInternal: d - 1.082532 * p, minorExternal: d - 1.226869 * p,
                          depthExternal: 0.613435 * p, depthInternal: 0.541266 * p)
    }

    static func bsp(_ s: PipeSize, taper: Bool) -> ThreadSpec {
        let p = 25.4 / s.tpi, h = 0.640327 * p
        return ThreadSpec(family: taper ? .bspTaper : .bspParallel, name: (taper ? "R " : "G ") + s.name, major: s.major, pitch: p,
                          pitchDia: s.major - h, minorInternal: s.major - 2 * h, minorExternal: s.major - 2 * h,
                          depthExternal: h, depthInternal: h, taperLength: taper ? s.gauge : nil)
    }

    static func npt(_ s: PipeSize) -> ThreadSpec {
        let pIn = 1 / s.tpi, dIn = s.major / 25.4
        let e0 = (dIn - (0.05 * dIn + 1.1) * pIn) * 25.4
        let l2 = (0.8 * dIn + 6.8) * pIn * 25.4
        let p = 25.4 / s.tpi, h = 0.8 * p
        return ThreadSpec(family: .npt, name: "NPT " + s.name, major: e0 + h, pitch: p, pitchDia: e0,
                          minorInternal: e0 - h, minorExternal: e0 - h, depthExternal: h, depthInternal: h,
                          taperLength: l2, extra: ["E0": e0])
    }

    static func trapezoidal(d: Double, p: Double) -> ThreadSpec {
        let ac: Double = p <= 1.5 ? 0.15 : (p <= 5 ? 0.25 : (p <= 12 ? 0.5 : 1.0))
        let h3 = 0.5 * p + ac
        return ThreadSpec(family: .trapezoidal, name: "Tr\(NC.plain(d))×\(NC.plain(p))", major: d, pitch: p, pitchDia: d - 0.5 * p,
                          minorInternal: d - p, minorExternal: d - 2 * h3, depthExternal: h3, depthInternal: h3,
                          extra: ["ac": ac, "D4": d + 2 * ac, "crest": 0.366 * p, "tipWidth": 0.366 * p - 0.536 * ac])
    }
}

/// Infeed passes (cumulative depth on the radius).
enum Infeed {
    /// Default first-pass cap (radius) from common shop tables: about 0.7 mm on Ø at P1, 1.0 at P2.5, 1.5 at P5.
    static func defaultFirstMax(pitch: Double) -> Double { ((0.25 + 0.1 * pitch) * 1000).rounded() / 1000 }

    /// Decreasing passes: 2P+1 passes for metric pitches (1 mm → 3, 2 mm → 5 …), roughly equal chip area, more
    /// passes added until the first one is under `firstMax` (or the default cap for the pitch).
    static func plan(depth: Double, pitch: Double, firstMax: Double? = nil, minPass: Double = 0.02) -> [Double] {
        guard depth > 0, pitch > 0 else { return [] }
        var n = max(Int((2 * pitch + 1).rounded()), 3)
        let cap = (firstMax ?? 0) > 0 ? firstMax! : defaultFirstMax(pitch: pitch)
        while depth * (0.3 / Double(n - 1)).squareRoot() > cap + 1e-12 && n < 200 { n += 1 }
        // Modified constant chip area (insert makers' formula): pass 1 at √(0.3/(n−1)), pass x at √((x−1)/(n−1)).
        var cum: [Double] = (1...n).map { x in
            depth * (x == 1 ? 0.3 / Double(n - 1) : Double(x - 1) / Double(n - 1)).squareRoot()
        }
        // drop passes thinner than minPass (merge into the next)
        var out: [Double] = []
        var last = 0.0
        for c in cum where c - last >= minPass || c == cum.last! {
            out.append(c); last = c
        }
        cum = out
        return cum.map { ($0 * 1000).rounded() / 1000 }
    }
}

struct ThreadCut: Codable, Equatable {
    var isInternal = false
    var startZ = 0.0          // thread starts here (front)
    var length = 20.0         // thread length toward the chuck
    var leadIn = 3.0          // δ1
    var runOut = 1.0          // δ2
    var starts = 1
    var useG76 = false
    var springPass = true
    var depthOverride: Double?
    var firstMax: Double?
    var finishPasses = 1      // G76 m
    var minCut = 0.05         // G76 Δdmin (radius)
    var finishAllowance = 0.05
}

enum ThreadProgram {
    /// Internal NPT needs the hand-tight length L1 per size, which is not in our sourced data.
    static func supported(_ spec: ThreadSpec, isInternal: Bool) -> Bool { !(spec.family == .npt && isInternal) }

    /// Crest diameter at Z: major for external threads, minor for internal. Taper threads change 1/16 on the
    /// diameter per unit length: external R/NPT grow toward the chuck; internal Rc shrinks going in.
    static func crest(_ spec: ThreadSpec, z: Double, isInternal: Bool, startZ: Double) -> Double {
        let base = isInternal ? spec.minorInternal : spec.major
        switch spec.family {
        case .bspTaper:
            if isInternal { return base - (startZ - z) / 16 }              // gauge plane at the opening face
            let gaugeZ = startZ - (spec.taperLength ?? 0)                 // gauge plane behind the small end
            return base + (gaugeZ - z) / 16
        case .npt:
            return base + (startZ - z) / 16                               // diameters given at the small end
        default:
            return base
        }
    }

    static func build(spec: ThreadSpec, cut: ThreadCut, dialect: Dialect, tool: Int, spindle: Double, retreatX: Double, retreatZ: Double) -> [String] {
        let depth = cut.depthOverride ?? (cut.isInternal ? spec.depthInternal : spec.depthExternal)
        let lead = spec.pitch * Double(max(cut.starts, 1))
        let z0 = cut.startZ + cut.leadIn
        let z1 = cut.startZ - cut.length - cut.runOut
        let crest0 = crest(spec, z: z0, isInternal: cut.isInternal, startZ: cut.startZ)
        let crest1 = crest(spec, z: z1, isInternal: cut.isInternal, startZ: cut.startZ)
        let target1 = cut.isInternal ? crest1 + 2 * depth : crest1 - 2 * depth
        let taperR = spec.family.isTaper ? (crest0 - crest1) / 2 : 0
        let clearX = cut.isInternal ? crest0 - 2 : crest0 + 3
        var lines = NC.header(dialect, title: spec.name)
        lines.append(String(format: "T%02d%02d", tool, tool))
        lines.append("M03 S\(Int(spindle.rounded()))")
        for k in 0..<max(cut.starts, 1) {
            let zs = z0 + Double(k) * spec.pitch
            lines.append("G00 X\(NC.f(clearX)) Z\(NC.f(zs))")
            if cut.useG76 {
                let m = String(format: "%02d", max(min(cut.finishPasses, 99), 1))
                let angle = String(format: "%02d", spec.family.flankAngle)
                lines.append("G76 P\(m)00\(angle) Q\(NC.um(cut.minCut)) R\(NC.f(cut.finishAllowance))")
                let rWord = taperR != 0 ? " R\(NC.f(taperR))" : ""
                lines.append("G76 X\(NC.f(target1)) Z\(NC.f(z1))\(rWord) P\(NC.um(depth)) Q\(NC.um(firstCut(depth: depth, pitch: spec.pitch, firstMax: cut.firstMax))) F\(NC.f(lead, 4))")
            } else {
                let passes = Infeed.plan(depth: depth, pitch: spec.pitch, firstMax: cut.firstMax)
                let rWord = taperR != 0 ? " R\(NC.f(taperR))" : ""
                for (i, c) in passes.enumerated() {
                    // G92 X is the diameter at the end of the cut (Z1); R carries the taper.
                    let x = cut.isInternal ? crest1 + 2 * c : crest1 - 2 * c
                    if i == 0 {
                        lines.append("G92 X\(NC.f(x)) Z\(NC.f(z1))\(rWord) F\(NC.f(lead, 4))")
                    } else {
                        lines.append("X\(NC.f(x))")
                    }
                }
                if cut.springPass, let lastPass = passes.last {
                    let x = cut.isInternal ? crest1 + 2 * lastPass : crest1 - 2 * lastPass
                    lines.append("X\(NC.f(x))")
                }
            }
        }
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }

    static func firstCut(depth: Double, pitch: Double, firstMax: Double?) -> Double {
        let plan = Infeed.plan(depth: depth, pitch: pitch, firstMax: firstMax)
        return plan.first ?? depth
    }
}
