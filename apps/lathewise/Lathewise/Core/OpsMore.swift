import Foundation

// M2 tools (2026-12-07): worm, dovetail groove, knurling, figure-8 oil groove, deep-hole drilling.
// Every program is plain FANUC-style G-code; macro versions only for dialects with custom macro B.

private func rad(_ deg: Double) -> Double { deg * .pi / 180 }

// MARK: - Worm (axial module, ZA / Archimedean, GB/T 10087 basic rack: α = 20°, ha = 1m, c = 0.2m)

struct WormInput: Codable, Equatable {
    var module = 2.0            // axial module m
    var starts = 1              // z1
    var pitchDiameter = 22.4    // d1 (= q·m)
    var pressureAngle = 20.0    // axial profile angle α (half of the 40° included angle)
    var startZ = 0.0            // front of the threaded length
    var length = 40.0
    var leadIn = 6.0
    var runOut = 3.0
    var toolTip = 1.2           // tip width of the 40° tool, must not exceed the root space width
    var macroStep = 0.15        // radial step per pass (both versions)
    var flankAllowance = 0.05   // left on each flank until the last pass
}

struct WormResult: Equatable {
    var axialPitch: Double      // px = πm
    var lead: Double            // pz = z1·πm
    var tipDiameter: Double     // da1 = d1 + 2m
    var rootDiameter: Double    // df1 = d1 − 2.4m
    var depth: Double           // h = 2.2m (radial)
    var thickness: Double       // axial tooth thickness on the pitch line, πm/2
    var topLand: Double         // tooth width at the tip
    var rootSpace: Double       // space width at the root (max tool tip width)
    var leadAngle: Double       // γ, degrees
    var normalThickness: Double // sn = sx·cos γ (gear-tooth caliper)
    var normalHeight: Double    // ha = m (caliper height setting)
}

enum WormCalc {
    enum Failure: Error, Equatable { case invalid, toolTooWide }

    static func solve(_ w: WormInput) throws -> WormResult {
        let m = w.module, a = rad(w.pressureAngle)
        guard m > 0, w.starts >= 1, w.pitchDiameter > 2.4 * m, w.pressureAngle > 0, w.pressureAngle < 45 else { throw Failure.invalid }
        let px = Double.pi * m
        let sx = px / 2
        let top = sx - 2 * m * tan(a)
        let root = px - sx - 2 * 1.2 * m * tan(a)
        let gamma = atan(Double(w.starts) * m / w.pitchDiameter)
        return WormResult(axialPitch: px, lead: px * Double(w.starts), tipDiameter: w.pitchDiameter + 2 * m,
                          rootDiameter: w.pitchDiameter - 2.4 * m, depth: 2.2 * m, thickness: sx, topLand: top,
                          rootSpace: root, leadAngle: gamma * 180 / .pi, normalThickness: sx * cos(gamma), normalHeight: m)
    }

    /// Space width at radial depth t below the tip: widest at the tip, the root space at full depth.
    static func space(_ r: WormResult, alpha: Double, depth t: Double) -> Double {
        r.rootSpace + 2 * (r.depth - t) * tan(rad(alpha))
    }

    /// Left-right (staggered) cutting with G92: each pass is cut in the middle, then shifted along Z both ways so
    /// the narrow tool reaches both flanks. Shifting the start point shifts the helix; the "−s" pass starts one lead
    /// further out (same helix) so no start point ever moves toward the part. Constant radial step per pass.
    static func program(_ w: WormInput, dialect: Dialect, tool: Int = 3, spindle: Double = 100,
                        retreatX: Double = 100, retreatZ: Double = 100) throws -> [String] {
        let r = try solve(w)
        guard w.toolTip > 0, w.toolTip <= r.rootSpace + 1e-9 else { throw Failure.toolTooWide }
        guard w.length > 0, w.macroStep >= 0.02, w.leadIn >= 0, w.runOut >= 0, r.depth / w.macroStep <= 400 else { throw Failure.invalid }
        let z0 = w.startZ + w.leadIn, z1 = w.startZ - w.length - w.runOut
        let clear = r.tipDiameter + 4
        var lines = NC.header(dialect, title: "WORM M\(NC.plain(w.module))")
        lines.append(String(format: "T%02d%02d", tool, tool))
        lines.append("M03 S\(Int(spindle.rounded()))")
        if dialect.supportsMacroB {
            for k in 0..<w.starts {
                let zs = z0 + Double(k) * r.axialPitch
                lines.append("#1=0")
                lines.append("#2=\(NC.f(r.depth))")
                lines.append("WHILE [#1 LT #2] DO1")
                lines.append("#1=#1+\(NC.f(w.macroStep))")
                lines.append("IF [#1 GT #2] THEN #1=#2")
                lines.append("#3=[\(NC.f(r.rootSpace))+2*[#2-#1]*TAN[\(NC.f(w.pressureAngle))]-\(NC.f(w.toolTip))]/2")
                lines.append("IF [#1 LT #2] THEN #3=#3-\(NC.f(w.flankAllowance))")
                lines.append("IF [#3 LT 0] THEN #3=0")
                lines.append("G00 X\(NC.f(clear)) Z\(NC.f(zs))")
                lines.append("G92 X[\(NC.f(r.tipDiameter))-2*#1] Z\(NC.f(z1)) F\(NC.f(r.lead, 4))")
                lines.append("G00 Z[\(NC.f(zs))+#3]")
                lines.append("G92 X[\(NC.f(r.tipDiameter))-2*#1] Z\(NC.f(z1)) F\(NC.f(r.lead, 4))")
                lines.append("G00 Z[\(NC.f(zs + r.lead))-#3]")      // one lead further out: same helix, never inside the part
                lines.append("G92 X[\(NC.f(r.tipDiameter))-2*#1] Z\(NC.f(z1)) F\(NC.f(r.lead, 4))")
                lines.append("END1")
            }
        } else {
            let n = Int((r.depth / w.macroStep).rounded(.up))
            let plan = (1...n).map { min(Double($0) * w.macroStep, r.depth) }
            for k in 0..<w.starts {
                let zs = z0 + Double(k) * r.axialPitch
                let ze = z1
                for (i, t) in plan.enumerated() {
                    let last = i == plan.count - 1
                    let room = (space(r, alpha: w.pressureAngle, depth: t) - w.toolTip) / 2
                    let s = max(0, room - (last ? 0 : w.flankAllowance))
                    let x = r.tipDiameter - 2 * t
                    lines.append("G00 X\(NC.f(clear)) Z\(NC.f(zs))")
                    lines.append("G92 X\(NC.f(x)) Z\(NC.f(ze)) F\(NC.f(r.lead, 4))")
                    if s > 0.0005 {
                        // Shifting the start point shifts the helix; the end Z stays where the thread ends.
                        lines.append("G00 Z\(NC.f(zs + s))")
                        lines.append("G92 X\(NC.f(x)) Z\(NC.f(ze)) F\(NC.f(r.lead, 4))")
                        lines.append("G00 Z\(NC.f(zs + r.lead - s))")
                        lines.append("G92 X\(NC.f(x)) Z\(NC.f(ze)) F\(NC.f(r.lead, 4))")
                    }
                }
            }
        }
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }
}

// MARK: - Dovetail ring groove (undercut both sides), cut with a dovetail form tool

struct DovetailInput: Codable, Equatable {
    var isInternal = false
    var surfaceD = 60.0         // OD (or bore Ø)
    var depth = 4.0             // radial
    var topWidth = 10.0         // opening at the surface
    var angle = 60.0            // flank to groove bottom (55° and 60° are common)
    var zRight = -10.0          // right edge of the opening
    var tool = 8.0              // dovetail tool width at its tip (reference = left tip corner)
    var feed = 0.05
}

struct DovetailResult: Equatable {
    var bottomWidth: Double     // B + 2H/tan α
    var bottomD: Double
    var zLeftTop: Double, zLeftBottom: Double, zRightBottom: Double
    var undercut: Double        // per side, H/tan α
    var neck: Double            // tool width at the surface level when bottomed: must stay > 0
}

enum DovetailCalc {
    enum Failure: Error, Equatable { case invalid, toolWiderThanOpening, toolNeckTooThin }

    static func solve(_ d: DovetailInput) throws -> DovetailResult {
        let minSurface = d.isInternal ? 0 : 2 * d.depth
        guard d.depth > 0, d.topWidth > 0, d.angle > 20, (d.angle < 90), d.surfaceD > minSurface else { throw Failure.invalid }
        let u = d.depth / tan(rad(d.angle))
        let bottomD = d.isInternal ? d.surfaceD + 2 * d.depth : d.surfaceD - 2 * d.depth
        let zl = d.zRight - d.topWidth
        return DovetailResult(bottomWidth: d.topWidth + 2 * u, bottomD: bottomD, zLeftTop: zl, zLeftBottom: zl - u,
                              zRightBottom: d.zRight + u, undercut: u, neck: d.tool - 2 * u)
    }

    static func program(_ d: DovetailInput, dialect: Dialect, toolNo: Int = 4, spindle: Double = 300,
                        retreatX: Double = 100, retreatZ: Double = 100) throws -> [String] {
        let r = try solve(d)
        guard d.tool <= d.topWidth + 1e-9 else { throw Failure.toolWiderThanOpening }
        guard r.neck > 0.5 else { throw Failure.toolNeckTooThin }
        guard d.feed > 0 else { throw Failure.invalid }
        let clear = d.isInternal ? d.surfaceD - 2 : d.surfaceD + 2
        let zc = d.zRight - d.topWidth / 2 - d.tool / 2                // reference (left tip corner), tool centred
        var lines = NC.header(dialect, title: "DOVETAIL")
        lines.append("(ROUGH THE OPENING WITH A GROOVING TOOL FIRST)")
        lines.append(String(format: "T%02d%02d", toolNo, toolNo))
        lines.append("M03 S\(Int(spindle.rounded()))")
        lines.append("G00 X\(NC.f(clear)) Z\(NC.f(zc))")
        lines.append("G01 X\(NC.f(r.bottomD)) F\(NC.f(d.feed))")
        lines.append("G01 Z\(NC.f(r.zLeftBottom))")
        lines.append("G01 Z\(NC.f(r.zRightBottom - d.tool))")
        lines.append("G01 Z\(NC.f(zc))")
        lines.append("G01 X\(NC.f(clear)) F\(NC.f(d.feed * 4))")
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }
}

// MARK: - Knurling (GB/T 6403.3: P = πm, h = 0.785m − 0.414r)

struct KnurlInput: Codable, Equatable {
    var module = 0.3
    var diameter = 30.0         // finished (nominal) diameter
    var length = 20.0
    var startZ = 0.0
    var feed = 0.3
    var spindle = 80.0
}

struct KnurlResult: Equatable {
    var pitch: Double
    var height: Double
    var blankLow: Double, blankHigh: Double      // turn the blank this much smaller first (0.8m … 1.6m on Ø)
    var teeth: Double                            // πD / P for the finished diameter
    var suggestedBlank: Double                   // a blank in the range whose circumference holds a whole number of teeth
    var suggestedTeeth: Int?                     // nil: no whole number fits the range (then the middle of the range)
}

enum KnurlCalc {
    /// GB/T 6403.3 table: module → (pitch, height). r = 0.06/0.09/0.12/0.16.
    static let modules: [Double] = [0.2, 0.3, 0.4, 0.5]
    static func height(_ m: Double) -> Double? {
        switch m {
        case 0.2: return 0.132
        case 0.3: return 0.198
        case 0.4: return 0.264
        case 0.5: return 0.326
        default: return nil
        }
    }

    static func solve(_ k: KnurlInput) -> KnurlResult? {
        guard let h = height(k.module), k.diameter > 2 else { return nil }
        let p = Double.pi * k.module
        let lo = k.diameter - 1.6 * k.module, hi = k.diameter - 0.8 * k.module
        // whole number of teeth on the blank circumference: D0 = z·m, z between ⌈lo/m⌉ and ⌊hi/m⌋
        let mid = (lo + hi) / 2
        let zLo = Int((lo / k.module - 1e-9).rounded(.up)), zHi = Int((hi / k.module + 1e-9).rounded(.down))
        if zLo <= zHi {
            let z = min(max(Int((mid / k.module).rounded()), zLo), zHi)
            return KnurlResult(pitch: p, height: h, blankLow: lo, blankHigh: hi, teeth: k.diameter / k.module,
                               suggestedBlank: Double(z) * k.module, suggestedTeeth: z)
        }
        return KnurlResult(pitch: p, height: h, blankLow: lo, blankHigh: hi, teeth: k.diameter / k.module,
                           suggestedBlank: mid, suggestedTeeth: nil)
    }

    static func program(_ k: KnurlInput, blank: Double, dialect: Dialect, toolNo: Int = 5,
                        retreatX: Double = 100, retreatZ: Double = 100) -> [String] {
        var lines = NC.header(dialect, title: "KNURL M\(NC.plain(k.module))")
        lines.append(String(format: "T%02d%02d", toolNo, toolNo))
        lines.append("M03 S\(Int(k.spindle.rounded()))")
        let root = k.diameter - 2 * (height(k.module) ?? 0)
        let first = min(3, k.length)
        lines.append("G00 X\(NC.f(blank + 4)) Z\(NC.f(k.startZ - 1))")
        lines.append("G01 X\(NC.f(root)) F\(NC.f(0.05))")
        lines.append("G01 Z\(NC.f(k.startZ - first)) F\(NC.f(k.feed))")
        lines.append("M05")
        lines.append("M00 (CHECK THE PATTERN, ADJUST X IF NEEDED)")
        lines.append("M03 S\(Int(k.spindle.rounded()))")
        lines.append("G01 Z\(NC.f(k.startZ - k.length)) F\(NC.f(k.feed))")
        lines.append("G01 Z\(NC.f(k.startZ + 2))")
        lines.append("G00 X\(NC.f(blank + 4))")
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }
}

// MARK: - Figure-8 oil groove in a bore (G32 in and back out: the helix changes hand on the way back)

struct OilGrooveInput: Codable, Equatable {
    var boreD = 40.0
    var depth = 1.0             // radial
    var length = 40.0           // groove length along Z
    var startZ = 0.0            // bore face
    var lead = 60.0             // helix lead (F of G32)
    var passDepth = 0.2         // radial per pass
    var spindle = 60.0
    var leadIn = 10.0           // G32 needs room to get up to speed before the bore
}

enum OilGrooveCalc {
    enum Failure: Error, Equatable { case invalid }

    static func passes(_ o: OilGrooveInput) -> [Double] {
        guard o.depth > 0, o.passDepth > 0, o.depth / o.passDepth <= 200 else { return [] }
        let n = Int((o.depth / o.passDepth).rounded(.up))
        return (1...n).map { min(Double($0) * o.passDepth, o.depth) }
    }

    static func program(_ o: OilGrooveInput, dialect: Dialect, toolNo: Int = 6,
                        retreatX: Double = 100, retreatZ: Double = 100) throws -> [String] {
        guard o.boreD > 2, o.length > 0, o.lead > 0, o.spindle > 0, o.leadIn >= 1 else { throw Failure.invalid }
        let ps = passes(o)
        guard !ps.isEmpty else { throw Failure.invalid }
        let inside = o.boreD - 2
        let zs = o.startZ + o.leadIn, ze = o.startZ - o.length
        var lines = NC.header(dialect, title: "OIL GROOVE")
        lines.append(String(format: "T%02d%02d", toolNo, toolNo))
        lines.append("M03 S\(Int(o.spindle.rounded()))")
        lines.append("G00 X\(NC.f(inside)) Z\(NC.f(zs))")
        for t in ps {
            lines.append("G00 X\(NC.f(o.boreD + 2 * t))")
            lines.append("G32 Z\(NC.f(ze)) F\(NC.f(o.lead, 4))")
            lines.append("G32 Z\(NC.f(zs)) F\(NC.f(o.lead, 4))")
            lines.append("G00 X\(NC.f(inside))")
        }
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }
}

// MARK: - Deep-hole drilling (G74 peck, or a macro with full retracts and shrinking pecks)

struct DrillInput: Codable, Equatable {
    var diameter = 10.0
    var depth = 60.0            // full-diameter depth from the face (Z0)
    var pointAngle = 118.0
    var peck = 5.0
    var minPeck = 1.5
    var shrink = 0.8            // each peck = previous × shrink, not below minPeck
    var clearance = 0.5         // stop this far above the last bottom when re-entering
    var feed = 0.08
    var spindle = 800.0
    var safeZ = 3.0
}

struct DrillResult: Equatable {
    var tipLength: Double       // cone length of the point
    var zEnd: Double            // programmed Z of the drill tip
    var pecks: [Double]         // tip Z after each peck (macro / point-list version)
}

enum DrillCalc {
    enum Failure: Error, Equatable { case invalid }

    static func solve(_ d: DrillInput) throws -> DrillResult {
        guard d.diameter > 0, d.depth > 0, d.pointAngle > 60, (d.pointAngle < 180), d.peck > 0, d.minPeck > 0,
              d.shrink > 0, d.shrink <= 1, d.feed > 0 else { throw Failure.invalid }
        let tip = (d.diameter / 2) / tan(rad(d.pointAngle / 2))
        let zEnd = -(d.depth + tip)
        var pecks: [Double] = []
        var z = 0.0, p = d.peck
        while z > zEnd + 1e-9 {
            z = max(z - p, zEnd)
            pecks.append(z)
            p = max(p * d.shrink, d.minPeck)
            if pecks.count > 2000 { throw Failure.invalid }      // never show a program that stops short
        }
        return DrillResult(tipLength: tip, zEnd: zEnd, pecks: pecks)
    }

    /// Plain G74 (chip-breaking retract R) for every control.
    static func g74(_ d: DrillInput, dialect: Dialect, toolNo: Int = 7, retreatX: Double = 100, retreatZ: Double = 100) throws -> [String] {
        let r = try solve(d)
        var lines = NC.header(dialect, title: "DRILL D\(NC.plain(d.diameter))")
        lines.append(String(format: "T%02d%02d", toolNo, toolNo))
        lines.append("M03 S\(Int(d.spindle.rounded()))")
        lines.append("G00 X0. Z\(NC.f(d.safeZ))")
        lines.append("G74 R\(NC.f(d.clearance))")
        lines.append("G74 Z\(NC.f(r.zEnd)) Q\(NC.um(d.peck)) F\(NC.f(d.feed))")
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }

    /// Full retract after every peck (chips out of deep holes), pecks shrinking with depth.
    static func deep(_ d: DrillInput, dialect: Dialect, toolNo: Int = 7, retreatX: Double = 100, retreatZ: Double = 100) throws -> [String] {
        let r = try solve(d)
        var lines = NC.header(dialect, title: "DEEP DRILL D\(NC.plain(d.diameter))")
        lines.append(String(format: "T%02d%02d", toolNo, toolNo))
        lines.append("M03 S\(Int(d.spindle.rounded()))")
        lines.append("G00 X0. Z\(NC.f(d.safeZ))")
        if dialect.supportsMacroB {
            lines.append("#1=0")                          // last bottom
            lines.append("#2=\(NC.f(d.peck))")            // current peck
            lines.append("#3=\(NC.f(r.zEnd))")
            lines.append("WHILE [#1 GT #3] DO1")
            lines.append("#4=#1-#2")
            lines.append("IF [#4 LT #3] THEN #4=#3")
            lines.append("G00 Z[#1+\(NC.f(d.clearance))]")
            lines.append("G01 Z#4 F\(NC.f(d.feed))")
            lines.append("G00 Z\(NC.f(d.safeZ))")
            lines.append("#1=#4")
            lines.append("#2=#2*\(NC.f(d.shrink))")
            lines.append("IF [#2 LT \(NC.f(d.minPeck))] THEN #2=\(NC.f(d.minPeck))")
            lines.append("END1")
        } else {
            var last = 0.0
            for z in r.pecks {
                lines.append("G00 Z\(NC.f(last + d.clearance))")
                lines.append("G01 Z\(NC.f(z)) F\(NC.f(d.feed))")
                lines.append("G00 Z\(NC.f(d.safeZ))")
                last = z
            }
        }
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }
}
