import Foundation

/// ISO 286 / GB/T 1800 limits and fits, 0–500 mm. Values come from FitsData (generated and checked against the
/// published ISO 286-2 tables by data/iso286_gen.py).
struct FitInput: Codable, Equatable {
    var size = 40.0
    var hole = "H7"
    var shaft = "g6"
}

struct FitLimits: Equatable {
    var upper: Double   // µm
    var lower: Double
    var max: Double     // mm
    var min: Double
}

struct FitResult: Equatable {
    enum Kind: Equatable { case clearance, transition, interference }
    var hole: FitLimits
    var shaft: FitLimits
    var maxClearance: Double    // mm, hole max − shaft min (negative = interference)
    var minClearance: Double    // hole min − shaft max
    var kind: Kind
}

enum Fits {
    private static let parsed: [String: [(Double, Double)]] = {
        var out: [String: [(Double, Double)]] = [:]
        for line in FitsData.table.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            out[String(parts[0])] = parts[1].split(separator: ",").compactMap { pair in
                let v = pair.split(separator: "/").compactMap { Double($0) }
                return v.count == 2 ? (v[0], v[1]) : nil
            }
        }
        return out
    }()

    /// Size step index: "above a, up to and including b".
    static func step(_ size: Double) -> Int? {
        let s = FitsData.steps
        guard size > 0, size <= s.last! else { return nil }
        for k in 0..<(s.count - 1) where size > s[k] && size <= s[k + 1] { return k }
        return nil
    }

    static func deviations(_ cls: String, size: Double) -> (upper: Double, lower: Double)? {
        guard let k = step(size), let row = parsed[cls], k < row.count else { return nil }
        return row[k]
    }

    static func limits(_ cls: String, size: Double) -> FitLimits? {
        guard let d = deviations(cls, size: size) else { return nil }
        return FitLimits(upper: d.upper, lower: d.lower, max: size + d.upper / 1000, min: size + d.lower / 1000)
    }

    static func fit(_ f: FitInput) -> FitResult? {
        guard let h = limits(f.hole, size: f.size), let s = limits(f.shaft, size: f.size) else { return nil }
        let maxC = (h.upper - s.lower) / 1000, minC = (h.lower - s.upper) / 1000
        let kind: FitResult.Kind = minC >= 0 ? .clearance : (maxC <= 0 ? .interference : .transition)
        return FitResult(hole: h, shaft: s, maxClearance: maxC, minClearance: minC, kind: kind)
    }

    /// Fits machinists ask for most (hole basis).
    static let common: [(String, String)] = [("H7", "g6"), ("H7", "h6"), ("H7", "js6"), ("H7", "k6"), ("H7", "n6"),
                                             ("H7", "p6"), ("H7", "s6"), ("H8", "f7"), ("H9", "d9"), ("H11", "c11")]
}
