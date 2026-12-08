import Foundation

// MARK: - Taper

/// Any three of: large diameter D, small diameter d, length L, cone angle α (full, degrees), taper C = (D−d)/L.
struct TaperInput: Codable, Equatable {
    var bigD: Double? = 40
    var smallD: Double? = 30
    var length: Double? = 20
    var angle: Double?
    var ratio: Double?          // C, e.g. 0.05 for 1:20
    var noseRadius = 0.4
    var isInternal = false
    var startZ = 0.0            // small end at this Z (OD), large end (ID)
    var approach = 2.0          // extension before the taper (along it)
    var exit = 1.0              // extension past the taper
}

struct TaperResult: Equatable {
    var bigD: Double
    var smallD: Double
    var length: Double
    var angle: Double           // full cone angle
    var halfAngle: Double
    var ratio: Double           // C
    var oneTo: Double           // 1 : k
    var start: Vec              // program points without compensation (radius coords), with approach/exit
    var end: Vec
    var compStart: Vec          // imaginary-tip points (manual nose compensation)
    var compEnd: Vec
    var deltaZ: Double          // classic textbook corrections
    var deltaX: Double          // on the diameter
}

enum TaperCalc {
    enum Failure: Error, Equatable { case needThree, inconsistent, invalid }

    static func solve(_ i: TaperInput) throws -> TaperResult {
        var D = i.bigD, d = i.smallD, L = i.length
        let fromAngle = i.angle.map { 2 * tan($0 * .pi / 360) }
        if let r0 = i.ratio, let a0 = fromAngle, abs(r0 - a0) > 1e-4 * max(r0, 1e-3) { throw Failure.inconsistent }
        var C = i.ratio ?? fromAngle
        let known = [D, d, L, C].compactMap { $0 }.count
        guard known >= 3 else { throw Failure.needThree }
        if let D0 = D, let d0 = d, let L0 = L {
            guard L0 > 0, D0 > d0 else { throw Failure.invalid }
            let c = (D0 - d0) / L0
            if let C0 = C, abs(C0 - c) > 1e-4 * max(c, 1e-3) { throw Failure.inconsistent }
            C = c
        } else if let C0 = C, C0 > 0 {
            if D == nil, let d0 = d, let L0 = L { D = d0 + C0 * L0 }
            else if d == nil, let D0 = D, let L0 = L { d = D0 - C0 * L0 }
            else if L == nil, let D0 = D, let d0 = d { L = (D0 - d0) / C0 }
        } else { throw Failure.invalid }
        guard let D1 = D, let d1 = d, let L1 = L, let C1 = C, L1 > 0, D1 > d1, d1 >= 0 else { throw Failure.invalid }
        let half = atan(C1 / 2)
        // OD: small end at startZ, large end toward the chuck. ID (bore): large end at the opening, small end inside.
        let a: Vec, b: Vec
        if i.isInternal {
            a = Vec(i.startZ, D1 / 2); b = Vec(i.startZ - L1, d1 / 2)
        } else {
            a = Vec(i.startZ, d1 / 2); b = Vec(i.startZ - L1, D1 / 2)
        }
        let dir = (b - a).unit
        let s = a - dir * i.approach
        let e = b + dir * i.exit
        let seg = Seg.line(s, e)
        let tip = try NoseComp.tipPath([seg], r: i.noseRadius, isInternal: i.isInternal)
        // The offset line keeps its slope; its points are taken where it crosses the same Z as the uncompensated
        // start and end, so the program's Z words do not move (textbook practice: only X changes by ΔX).
        let tl = tip.first { $0.kind == .line && abs(($0.b - $0.a).z) > 1e-9 } ?? tip[0]
        func onTip(_ z: Double) -> Vec {
            let d = tl.b - tl.a
            guard abs(d.z) > 1e-12 else { return Vec(z, tl.a.x) }
            return Vec(z, tl.a.x + d.x * (z - tl.a.z) / d.z)
        }
        let r = i.noseRadius
        let dz = r * (1 - tan(half / 2))
        let dx = 2 * dz * tan(half)
        return TaperResult(bigD: D1, smallD: d1, length: L1, angle: 2 * half * 180 / .pi, halfAngle: half * 180 / .pi,
                           ratio: C1, oneTo: 1 / C1, start: s, end: e, compStart: onTip(s.z), compEnd: onTip(e.z),
                           deltaZ: dz, deltaX: dx)
    }
}

// MARK: - Grooves

struct GrooveInput: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable { case outer, inner, face }
    var kind: Kind = .outer
    var diameter = 40.0         // outer/inner: surface diameter; face: outer diameter of the groove
    var bottom = 32.0           // outer/inner: groove bottom diameter; face: inner diameter of the groove
    var zRight = -10.0          // outer/inner: groove's right wall; face: face Z
    var width = 8.0             // outer/inner: groove width; face: depth (Z)
    var tool = 3.0              // insert width
    var refLeft = true          // tool reference point at the left corner (face groove: the inner, smaller-Ø corner)
    var peck = 1.0              // Δi
    var stepOver = 0.0          // Δk (0 = 80 % of the tool)
    var feed = 0.08
    var retract = 0.5
}

enum GrooveProgram {
    enum Failure: Error, Equatable { case toolWiderThanGroove, invalid }

    static func build(_ g: GrooveInput, dialect: Dialect, toolNo: Int, spindle: Double, retreatX: Double, retreatZ: Double) throws -> [String] {
        guard g.tool > 0, g.width > 0, g.peck > 0 else { throw Failure.invalid }
        guard g.tool <= g.width + 1e-9 else { throw Failure.toolWiderThanGroove }
        let step = g.stepOver > 0 ? min(g.stepOver, g.tool) : g.tool * 0.8
        var lines = NC.header(dialect, title: "GROOVE")
        lines.append(String(format: "T%02d%02d", toolNo, toolNo))
        lines.append("M03 S\(Int(spindle.rounded()))")
        switch g.kind {
        case .outer, .inner:
            guard g.kind == .outer ? g.bottom < g.diameter : g.bottom > g.diameter else { throw Failure.invalid }
            // Reference corner position for the first and last plunge.
            let zLeftWall = g.zRight - g.width
            let first = g.refLeft ? g.zRight - g.tool : g.zRight
            let last = g.refLeft ? zLeftWall : zLeftWall + g.tool
            let clear = g.kind == .outer ? g.diameter + 2 : g.diameter - 2
            lines.append("G00 X\(NC.f(clear)) Z\(NC.f(first))")
            lines.append("G75 R\(NC.f(g.retract))")
            let zWord = abs(first - last) > 1e-9 ? " Z\(NC.f(last))" : ""
            let qWord = zWord.isEmpty ? "" : " Q\(NC.um(step))"
            lines.append("G75 X\(NC.f(g.bottom))\(zWord) P\(NC.um(g.peck))\(qWord) F\(NC.f(g.feed))")
        case .face:
            guard g.bottom < g.diameter else { throw Failure.invalid }
            // Face groove: X between the inner and outer diameters, depth = width along −Z. First plunge at the outer
            // wall. Reference corner: `refLeft` = the inner (smaller-Ø) corner, otherwise the outer corner.
            let xFirst = g.refLeft ? g.diameter - 2 * g.tool : g.diameter
            let xLast = g.refLeft ? g.bottom : g.bottom + 2 * g.tool
            guard xFirst >= xLast - 1e-9 else { throw Failure.toolWiderThanGroove }
            lines.append("G00 X\(NC.f(xFirst)) Z\(NC.f(g.zRight + 2))")
            lines.append("G74 R\(NC.f(g.retract))")
            let xWord = abs(xFirst - xLast) > 1e-9 ? " X\(NC.f(xLast)) P\(NC.um(step))" : ""
            lines.append("G74\(xWord) Z\(NC.f(g.zRight - g.width)) Q\(NC.um(g.peck)) F\(NC.f(g.feed))")
        }
        lines.append(contentsOf: NC.footer(retreatX: retreatX, retreatZ: retreatZ))
        return lines
    }
}

// MARK: - Ellipse / parabola

struct CurveInput: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable { case ellipse, parabola }
    var kind: Kind = .ellipse
    var a = 20.0                // ellipse semi-axis along Z
    var b = 10.0                // ellipse semi-axis along X (radius)
    var p = 5.0                 // parabola: x² = −2p·z (radius x, apex at the centre)
    var centerX = 20.0          // ellipse centre / parabola apex X (diameter)
    var centerZ = -20.0
    var zFrom = 0.0             // segment start Z (absolute)
    var zTo = -20.0
    var convex = true           // ellipse: upper (outward) half
    var step = 0.2              // Z step
    var feed = 0.1
}

enum CurveProgram {
    static func x(_ c: CurveInput, z: Double) -> Double? {
        switch c.kind {
        case .ellipse:
            let u = (z - c.centerZ) / c.a
            guard abs(u) <= 1 + 1e-12 else { return nil }
            let h = c.b * max(1 - u * u, 0).squareRoot()
            return c.centerX + 2 * (c.convex ? h : -h)
        case .parabola:
            let dz = z - c.centerZ
            guard dz <= 1e-12, c.p > 0 else { return nil }
            return c.centerX + 2 * (-2 * c.p * dz).squareRoot()
        }
    }

    static func points(_ c: CurveInput) -> [Vec] {
        // Both ends must lie on the curve; otherwise the macro would take the root of a negative number.
        guard c.step > 0, x(c, z: c.zFrom) != nil, x(c, z: c.zTo) != nil else { return [] }
        let n = max(Int((abs(c.zTo - c.zFrom) / c.step).rounded(.up)), 1)
        return (0...n).compactMap { i in
            let z = c.zFrom + (c.zTo - c.zFrom) * Double(i) / Double(n)
            return x(c, z: z).map { Vec(z, $0 / 2) }
        }
    }

    static func build(_ c: CurveInput, dialect: Dialect) -> [String] {
        let pts = points(c)
        guard let first = pts.first, let last = pts.last else { return [] }
        var lines: [String] = ["G01 X\(NC.f(first.x * 2)) Z\(NC.f(first.z)) F\(NC.f(c.feed))"]
        if dialect.supportsMacroB {
            let dir = c.zTo < c.zFrom ? "-" : "+"
            let cmp = c.zTo < c.zFrom ? "GE" : "LE"
            let zExpr = abs(c.centerZ) < 5e-4 ? "#1" : (c.centerZ < 0 ? "[#1-\(NC.f(-c.centerZ))]" : "[#1+\(NC.f(c.centerZ))]")
            lines.append("#1=\(NC.f(c.zFrom - c.centerZ))")
            lines.append("WHILE [#1 \(cmp) \(NC.f(c.zTo - c.centerZ))] DO1")
            switch c.kind {
            case .ellipse:
                lines.append("#2=\(NC.f(c.b))*SQRT[1-#1*#1/[\(NC.f(c.a))*\(NC.f(c.a))]]")
                lines.append("G01 X[\(NC.f(c.centerX))\(c.convex ? "+" : "-")2*#2] Z\(zExpr)")
            case .parabola:
                lines.append("#2=SQRT[-2*\(NC.f(c.p))*#1]")
                lines.append("G01 X[\(NC.f(c.centerX))+2*#2] Z\(zExpr)")
            }
            lines.append("#1=#1\(dir)\(NC.f(c.step))")
            lines.append("END1")
        } else {
            for p in pts.dropFirst() { lines.append("X\(NC.f(p.x * 2)) Z\(NC.f(p.z))") }
        }
        lines.append("G01 X\(NC.f(last.x * 2)) Z\(NC.f(last.z))")
        return lines
    }
}

// MARK: - Shop math

enum Shop {
    // Right triangle: any two of legs a (opposite angle A), b, hypotenuse c, angle A (degrees).
    struct RightTriangle: Equatable { var a: Double; var b: Double; var c: Double; var angleA: Double; var angleB: Double }

    static func rightTriangle(a: Double?, b: Double?, c: Double?, angleA: Double?) -> RightTriangle? {
        var a = a, b = b, c = c
        var A = angleA.map { $0 * .pi / 180 }
        if let x = a, let y = b { c = (x * x + y * y).squareRoot(); A = atan2(x, y) }
        else if let x = a, let h = c, h > x { b = (h * h - x * x).squareRoot(); A = asin(x / h) }
        else if let y = b, let h = c, h > y { a = (h * h - y * y).squareRoot(); A = acos(y / h) }
        else if let t = A, t > 0, t < .pi / 2 {
            if let x = a { b = x / tan(t); c = x / sin(t) }
            else if let y = b { a = y * tan(t); c = y / cos(t) }
            else if let h = c { a = h * sin(t); b = h * cos(t) }
            else { return nil }
        } else { return nil }
        guard let a, let b, let c, let A, a > 0, b > 0, c > 0 else { return nil }
        return RightTriangle(a: a, b: b, c: c, angleA: A * 180 / .pi, angleB: 90 - A * 180 / .pi)
    }

    /// General triangle from SSS, SAS (sides b, c and included angle A) or ASA (angles A, B and side c).
    struct Triangle: Equatable { var a: Double; var b: Double; var c: Double; var A: Double; var B: Double; var C: Double; var area: Double }

    static func triangleSSS(_ a: Double, _ b: Double, _ c: Double) -> Triangle? {
        guard a > 0, b > 0, c > 0, a + b > c, a + c > b, b + c > a else { return nil }
        let A = acos((b * b + c * c - a * a) / (2 * b * c)), B = acos((a * a + c * c - b * b) / (2 * a * c))
        let C = .pi - A - B
        return Triangle(a: a, b: b, c: c, A: A * 180 / .pi, B: B * 180 / .pi, C: C * 180 / .pi, area: 0.5 * b * c * sin(A))
    }

    static func triangleSAS(b: Double, c: Double, angleA: Double) -> Triangle? {
        guard b > 0, c > 0, angleA > 0, angleA < 180 else { return nil }
        let A = angleA * .pi / 180
        let a = (b * b + c * c - 2 * b * c * cos(A)).squareRoot()
        return triangleSSS(a, b, c)
    }

    static func triangleASA(angleA: Double, angleB: Double, c: Double) -> Triangle? {
        guard angleA > 0, angleB > 0, angleA + angleB < 180, c > 0 else { return nil }
        let A = angleA * .pi / 180, B = angleB * .pi / 180, C = .pi - A - B
        let a = c * sin(A) / sin(C), b = c * sin(B) / sin(C)
        return triangleSSS(a, b, c)
    }

    /// Across-corners of a regular n-gon from across-flats (even n) or side length.
    static func acrossCorners(flats s: Double, sides n: Int) -> Double { s / cos(.pi / Double(n)) }
    static func flatsFromCorners(_ e: Double, sides n: Int) -> Double { e * cos(.pi / Double(n)) }

    enum Material: String, CaseIterable, Codable, Identifiable {
        case steel, stainless, castIron, aluminum, brass, copper, titanium, pom
        var id: String { rawValue }
        var density: Double {   // g/cm³
            switch self {
            case .steel: return 7.85
            case .stainless: return 7.93
            case .castIron: return 7.2
            case .aluminum: return 2.70
            case .brass: return 8.5
            case .copper: return 8.9
            case .titanium: return 4.51
            case .pom: return 1.41
            }
        }
    }

    enum Shape: String, CaseIterable, Codable, Identifiable {
        case round, tube, hex, square, plate
        var id: String { rawValue }
    }

    /// Weight in kg. Dimensions in mm: round (a = Ø), tube (a = OD, b = ID), hex (a = across flats),
    /// square (a = side), plate (a × b); length L.
    static func weight(_ shape: Shape, a: Double, b: Double, length: Double, material: Material) -> Double {
        let area: Double
        switch shape {
        case .round: area = .pi * a * a / 4
        case .tube: area = .pi * (a * a - b * b) / 4
        case .hex: area = 3.0.squareRoot() / 2 * a * a
        case .square: area = a * a
        case .plate: area = a * b
        }
        return area * length * material.density / 1_000_000
    }

    static func rpm(vc: Double, diameter: Double) -> Double { diameter > 0 ? 1000 * vc / (.pi * diameter) : 0 }
    static func vc(rpm: Double, diameter: Double) -> Double { .pi * diameter * rpm / 1000 }
    static func feedPerMinute(_ fr: Double, rpm: Double) -> Double { fr * rpm }
    static func feedPerRev(_ fm: Double, rpm: Double) -> Double { rpm > 0 ? fm / rpm : 0 }

    /// Theoretical roughness from feed f (mm/r) and nose radius r (mm): Rt = f²/(8r); Ra ≈ 0.0321·f²/r. Results in µm.
    static func theoreticalRa(feed f: Double, nose r: Double) -> Double { r > 0 ? 0.0321 * f * f / r * 1000 : 0 }
    static func theoreticalRt(feed f: Double, nose r: Double) -> Double { r > 0 ? f * f / (8 * r) * 1000 : 0 }
    /// Feed that gives a target Ra (µm).
    static func feedFor(ra: Double, nose r: Double) -> Double { r > 0 ? (ra / 1000 * r / 0.0321).squareRoot() : 0 }

    /// Old Chinese finish grades (▽, GB 1031-68) against the Ra series of GB/T 1031.
    static let roughnessTable: [(grade: String, ra: Double)] = [
        ("▽1", 50), ("▽2", 25), ("▽3", 12.5), ("▽4", 6.3), ("▽5", 3.2), ("▽6", 1.6),
        ("▽7", 0.8), ("▽8", 0.4), ("▽9", 0.2), ("▽10", 0.1), ("▽11", 0.05), ("▽12", 0.025),
    ]
}
