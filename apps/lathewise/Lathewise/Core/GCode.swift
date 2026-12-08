import Foundation

/// CNC lathe control families. All four read FANUC-style two-block G71/G72/G73/G76/G75/G74.
enum Dialect: String, Codable, CaseIterable, Identifiable {
    case fanuc, gsk, syntec, knd
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .fanuc: return "FANUC"
        case .gsk: return "GSK 980"
        case .syntec: return "SYNTEC"
        case .knd: return "KND"
        }
    }
    /// Custom macro B (#variables, WHILE) — not assumed on GSK/KND, which get point lists instead.
    var supportsMacroB: Bool { self == .fanuc || self == .syntec }
}

enum Compensation: String, Codable, CaseIterable { case none, manual, g4x }
enum RoughCycle: String, Codable, CaseIterable { case auto, g71, g72, g73 }

enum NC {
    /// 3 decimals, trailing zeros removed, always with a decimal point (FANUC reads "20" as 20 µm on some controls).
    static func f(_ v: Double, _ places: Int = 3) -> String {
        var v = v
        if abs(v) < 0.5 * pow(10, Double(-places)) { v = 0 }
        var s = String(format: "%.\(places)f", v)
        while s.hasSuffix("0") { s.removeLast() }
        return s
    }

    /// Plain number for names: "10", "1.25".
    static func plain(_ v: Double) -> String {
        var s = f(v)
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    /// Integer µm value used by G76/G75/G74 P/Q words.
    static func um(_ mm: Double) -> String { String(Int((mm * 1000).rounded())) }

    static func move(_ s: Seg, feed: String? = nil) -> String {
        let xz = "X\(f(s.b.x * 2)) Z\(f(s.b.z))"
        let fw = feed.map { " F\($0)" } ?? ""
        if s.kind == .line { return "G01 \(xz)\(fw)" }
        let g = s.cw ? "G02" : "G03"
        if s.sweep < .pi * (179.0 / 180.0) {
            return "\(g) \(xz) R\(f(s.r))\(fw)"
        }
        // Long arcs: centre as I/K (radius increments) — R is ambiguous at and beyond 180°.
        return "\(g) \(xz) I\(f(s.c.x - s.a.x)) K\(f(s.c.z - s.a.z))\(fw)"
    }

    static func header(_ d: Dialect, number: Int = 1, title: String) -> [String] {
        var out = ["%", "O" + String(format: "%04d", number) + " (" + ascii(title) + ")"]
        switch d {
        case .fanuc, .syntec, .knd: out.append("G21 G40 G97 G99")
        case .gsk: out.append("G40 G97 G99")
        }
        return out
    }

    /// Program comments must be plain ISO/EIA characters: "M20×1.5" → "M20X1.5", "Ø" → "D".
    static func ascii(_ t: String) -> String {
        var s = t.replacingOccurrences(of: "×", with: "X").replacingOccurrences(of: "Ø", with: "D")
            .replacingOccurrences(of: "°", with: "DEG").replacingOccurrences(of: "″", with: "IN").replacingOccurrences(of: "\"", with: "IN")
        s = String(s.unicodeScalars.filter { $0.isASCII && $0 != "(" && $0 != ")" }.map(Character.init))
        return s.uppercased()
    }

    static func footer(retreatX: Double, retreatZ: Double) -> [String] {
        ["G00 X\(f(retreatX)) Z\(f(retreatZ))", "M05", "M30", "%"]
    }
}

struct CutSettings: Codable, Equatable {
    var dialect: Dialect = .fanuc
    var tool = 1
    var spindle = 800.0             // rpm
    var roughDepth = 1.5            // Δd radius per pass
    var retract = 0.5               // e
    var allowanceX = 0.4            // u, on diameter
    var allowanceZ = 0.1            // w
    var roughFeed = 0.2             // mm/r
    var finishFeed = 0.1
    var stockX = 50.0               // bar diameter (OD) or pre-drilled hole (ID)
    var safeZ = 2.0
    var retreatX = 100.0
    var retreatZ = 100.0
    var noseRadius = 0.4
    var compensation: Compensation = .manual
    var cycle: RoughCycle = .auto
}

enum ProfileProgram {
    /// G71 type I needs the contour monotonic: OD diameters never shrink going toward the chuck (ID never grow).
    static func isMonotonic(_ segs: [Seg], isInternal: Bool) -> Bool {
        var pts: [Vec] = []
        for s in segs { pts.append(contentsOf: s.samples(36)) }
        for i in 1..<pts.count {
            let dz = pts[i].z - pts[i - 1].z, dx = pts[i].x - pts[i - 1].x
            if dz > 1e-7 { return false }
            if isInternal ? dx > 1e-7 : dx < -1e-7 { return false }
        }
        return true
    }

    static func chosenCycle(_ s: CutSettings, path: [Seg], isInternal: Bool) -> RoughCycle {
        if s.cycle != .auto { return s.cycle }
        return isMonotonic(path, isInternal: isInternal) ? .g71 : .g73
    }

    struct Output: Equatable {
        var lines: [String]
        var cycle: RoughCycle
        var path: [Seg]          // the path written into the program
        var warnings: [String]   // keys
    }

    static func build(profile: SolvedProfile, isInternal: Bool, settings s: CutSettings) throws -> Output {
        guard s.roughDepth > 0, s.roughFeed > 0, s.finishFeed > 0, s.spindle > 0, s.retract >= 0 else {
            throw ProfileError(code: .badSettings)
        }
        var path = profile.segments
        var warnings: [String] = []
        if s.compensation == .manual && s.noseRadius > 0 {
            path = try NoseComp.tipPath(path, r: s.noseRadius, isInternal: isInternal)
        }
        // The cycle start sits just outside the stock; a part that reaches past the stock would put the contour on
        // the wrong side of the start point (FANUC alarms, or the tool cuts air then plunges).
        let span = NoseComp.xRange(path)
        if isInternal ? span.lowerBound * 2 < s.stockX - 1e-6 : span.upperBound * 2 > s.stockX + 1e-6 {
            throw ProfileError(code: .stockTooSmall)
        }
        let cycle = chosenCycle(s, path: path, isInternal: isInternal)
        if cycle == .g71 && !isMonotonic(path, isInternal: isInternal) { warnings.append("warn.notMonotonic") }
        if cycle == .g72 && !isMonotonic(path, isInternal: isInternal) { warnings.append("warn.notMonotonic") }
        let reversed = cycle == .g72
        let body = reversed ? path.reversed().map { seg -> Seg in
            var r = seg; r.a = seg.b; r.b = seg.a; r.cw = !seg.cw; return r
        } : path
        guard let first = body.first else { throw ProfileError(code: .empty) }

        var lines = NC.header(s.dialect, title: "LATHEWISE")
        lines.append(String(format: "T%02d%02d", s.tool, s.tool))
        lines.append("M03 S\(Int(s.spindle.rounded()))")
        let startX = isInternal ? s.stockX - 1 : s.stockX + 2
        lines.append("G00 X\(NC.f(startX)) Z\(NC.f(s.safeZ))")
        let u = isInternal ? -s.allowanceX : s.allowanceX
        let ns = 10
        let nf = ns + body.count + 2
        switch cycle {
        case .g71, .auto:
            lines.append("G71 U\(NC.f(s.roughDepth)) R\(NC.f(s.retract))")
            lines.append("G71 P\(ns) Q\(nf) U\(NC.f(u)) W\(NC.f(s.allowanceZ)) F\(NC.f(s.roughFeed))")
        case .g72:
            lines.append("G72 W\(NC.f(s.roughDepth)) R\(NC.f(s.retract))")
            lines.append("G72 P\(ns) Q\(nf) U\(NC.f(u)) W\(NC.f(s.allowanceZ)) F\(NC.f(s.roughFeed))")
        case .g73:
            let range = NoseComp.xRange(path)
            let material = isInternal ? (range.upperBound * 2 - s.stockX) / 2 : (s.stockX - range.lowerBound * 2) / 2
            let depth = max(material - s.allowanceX / 2, s.roughDepth)
            let passes = max(Int((depth / s.roughDepth).rounded(.up)), 1)
            lines.append("G73 U\(NC.f(isInternal ? -depth : depth)) W0. R\(passes)")
            lines.append("G73 P\(ns) Q\(nf) U\(NC.f(u)) W\(NC.f(s.allowanceZ)) F\(NC.f(s.roughFeed))")
        }
        // Finishing contour.
        var block: [String] = []
        let g4x: String? = {
            guard s.compensation == .g4x else { return nil }
            let right = NoseComp.toolOnRight(body, isInternal: isInternal)
            return right ? "G42" : "G41"
        }()
        if reversed {
            block.append("N\(ns) G00 Z\(NC.f(first.a.z))")
            block.append("G01\(g4x.map { " " + $0 } ?? "") X\(NC.f(first.a.x * 2)) F\(NC.f(s.finishFeed))")
        } else {
            block.append("N\(ns) G00\(g4x.map { " " + $0 } ?? "") X\(NC.f(first.a.x * 2))")
            block.append("G01 Z\(NC.f(first.a.z)) F\(NC.f(s.finishFeed))")
        }
        for seg in body { block.append(NC.move(seg)) }
        // Close the contour out to the stock so the cycle ends clear of the part.
        let last = body.last!.b
        let lastX = last.x * 2
        if !reversed && (isInternal ? lastX > s.stockX + 1e-6 : lastX < s.stockX - 1e-6) {
            block.append("G01 X\(NC.f(isInternal ? s.stockX - 1 : s.stockX + 1))")
        } else if reversed {
            block.append("G01 Z\(NC.f(s.safeZ))")
        } else {
            block.append("G01 X\(NC.f(lastX + (isInternal ? -1 : 1)))")
        }
        if g4x != nil { block.append("G40") }
        let lastNumber = "N\(nf) "
        block[block.count - 1] = lastNumber + block[block.count - 1]
        lines.append(contentsOf: block)
        lines.append("G70 P\(ns) Q\(nf)")
        lines.append(contentsOf: NC.footer(retreatX: s.retreatX, retreatZ: s.retreatZ))
        if s.compensation == .g4x {
            warnings.append("warn.setNoseInOffsets")
        }
        return Output(lines: lines, cycle: cycle, path: path, warnings: warnings)
    }

    /// Rough passes for the preview: horizontal cuts (G71 style) from the stock to the contour plus allowance.
    static func roughPasses(path: [Seg], isInternal: Bool, settings s: CutSettings) -> [(Vec, Vec)] {
        guard !path.isEmpty, s.roughDepth > 0 else { return [] }
        var pts: [Vec] = []
        for seg in path { pts.append(contentsOf: seg.samples(48)) }
        guard pts.count > 1 else { return [] }
        let stockR = s.stockX / 2
        let a = s.allowanceX / 2
        let sign: Double = isInternal ? -1 : 1          // OD: material is above the contour; ID: below
        let frontLimit = pts[0].x + sign * a
        var passes: [(Vec, Vec)] = []
        var level = stockR - sign * s.roughDepth
        for _ in 0..<400 {
            if sign * (level - frontLimit) <= 1e-9 { break }
            var zEnd: Double?
            for i in 1..<pts.count {
                let p = pts[i - 1], q = pts[i]
                let pv = p.x + sign * a, qv = q.x + sign * a
                if sign * (qv - level) >= 0 {
                    if abs(qv - pv) < 1e-12 { zEnd = q.z } else {
                        let t = min(max((level - pv) / (qv - pv), 0), 1)
                        zEnd = p.z + (q.z - p.z) * t
                    }
                    break
                }
            }
            guard let z = zEnd else { break }
            passes.append((Vec(s.safeZ, level), Vec(z, level)))
            level -= sign * s.roughDepth
        }
        return passes
    }
}
