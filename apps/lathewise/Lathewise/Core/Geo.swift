import Foundation

/// Plane geometry for lathe profiles.
///
/// Points are `(z, x)` with **x as a radius**; the screen frame is Z to the right and X up (upper half of the part,
/// looking from +Y). Clockwise on that view is G02. The UI always shows X as a diameter.
struct Vec: Equatable, Codable, Hashable {
    var z: Double
    var x: Double
    init(_ z: Double, _ x: Double) { self.z = z; self.x = x }

    static func + (a: Vec, b: Vec) -> Vec { Vec(a.z + b.z, a.x + b.x) }
    static func - (a: Vec, b: Vec) -> Vec { Vec(a.z - b.z, a.x - b.x) }
    static func * (a: Vec, k: Double) -> Vec { Vec(a.z * k, a.x * k) }
    func dot(_ b: Vec) -> Double { z * b.z + x * b.x }
    func cross(_ b: Vec) -> Double { z * b.x - x * b.z }
    var length: Double { (z * z + x * x).squareRoot() }
    var unit: Vec { let l = length; return l > 0 ? Vec(z / l, x / l) : self }
    /// Right-hand normal (clockwise rotation by 90°).
    var rightNormal: Vec { Vec(x, -z) }
    /// Left-hand normal.
    var leftNormal: Vec { Vec(-x, z) }
    func distance(to b: Vec) -> Double { (self - b).length }
}

enum Primitive {
    case line(p: Vec, d: Vec)      // d is a unit vector
    case circle(c: Vec, r: Double)

    static func line(through p: Vec, direction d: Vec) -> Primitive { .line(p: p, d: d.unit) }

    func offset(_ k: Double) -> Primitive {
        switch self {
        case let .line(p, d): return .line(p: p + d.rightNormal * k, d: d)
        case let .circle(c, r): return .circle(c: c, r: r + k)
        }
    }

    /// Closest point of the primitive to `q`.
    func foot(of q: Vec) -> Vec {
        switch self {
        case let .line(p, d): return p + d * (q - p).dot(d)
        case let .circle(c, r): return c + (q - c).unit * r
        }
    }

    /// Distance from `q` to the primitive.
    func distance(to q: Vec) -> Double {
        switch self {
        case let .line(p, d): return abs((q - p).cross(d))
        case let .circle(c, r): return abs(q.distance(to: c) - r)
        }
    }
}

enum Geo {
    static let eps = 1e-9

    static func intersect(_ a: Primitive, _ b: Primitive) -> [Vec] {
        switch (a, b) {
        case let (.line(p1, d1), .line(p2, d2)):
            let den = d1.cross(d2)
            if abs(den) < 1e-12 { return [] }
            let t = (p2 - p1).cross(d2) / den
            return [p1 + d1 * t]
        case let (.line(p, d), .circle(c, r)), let (.circle(c, r), .line(p, d)):
            let f = p - c
            let bq = f.dot(d)
            let cq = f.dot(f) - r * r
            let disc = bq * bq - cq
            if disc < -1e-9 { return [] }
            if disc < 1e-9 { return [p + d * (-bq)] }
            let s = disc.squareRoot()
            return [p + d * (-bq - s), p + d * (-bq + s)]
        case let (.circle(c1, r1), .circle(c2, r2)):
            let dd = c1.distance(to: c2)
            if dd < 1e-12 { return [] }
            if dd > r1 + r2 + 1e-9 || dd < abs(r1 - r2) - 1e-9 { return [] }
            let l = (r1 * r1 - r2 * r2 + dd * dd) / (2 * dd)
            let h2 = r1 * r1 - l * l
            let u = (c2 - c1).unit
            let m = c1 + u * l
            if h2 < 1e-9 { return [m] }
            let h = h2.squareRoot()
            let n = u.leftNormal
            return [m + n * h, m + n * (-h)]
        }
    }

    /// Angle swept from `a` to `b` around `c` in the given direction, in (0, 2π].
    static func sweep(center c: Vec, from a: Vec, to b: Vec, clockwise cw: Bool) -> Double {
        let t1 = atan2(a.x - c.x, a.z - c.z)
        let t2 = atan2(b.x - c.x, b.z - c.z)
        var s = cw ? t1 - t2 : t2 - t1
        while s <= 1e-12 { s += 2 * .pi }
        while s > 2 * .pi { s -= 2 * .pi }
        return s
    }
}

/// One piece of a solved path: a straight line or a circular arc (G02 = clockwise).
struct Seg: Equatable, Codable {
    enum Kind: String, Codable { case line, arc }
    var kind: Kind
    var a: Vec
    var b: Vec
    var c: Vec = Vec(0, 0)
    var r: Double = 0
    var cw: Bool = false

    static func line(_ a: Vec, _ b: Vec) -> Seg { Seg(kind: .line, a: a, b: b) }
    static func arc(_ a: Vec, _ b: Vec, center: Vec, r: Double, cw: Bool) -> Seg { Seg(kind: .arc, a: a, b: b, c: center, r: r, cw: cw) }

    var tanStart: Vec {
        if kind == .line { return (b - a).unit }
        let u = (a - c).unit
        return cw ? u.rightNormal : u.leftNormal
    }

    var tanEnd: Vec {
        if kind == .line { return (b - a).unit }
        let u = (b - c).unit
        return cw ? u.rightNormal : u.leftNormal
    }

    var primitive: Primitive {
        kind == .line ? .line(through: a, direction: b - a) : .circle(c: c, r: r)
    }

    var sweep: Double { kind == .arc ? Geo.sweep(center: c, from: a, to: b, clockwise: cw) : 0 }

    var length: Double { kind == .line ? a.distance(to: b) : sweep * r }

    func translated(_ v: Vec) -> Seg {
        var s = self
        s.a = s.a + v; s.b = s.b + v; s.c = s.c + v
        return s
    }

    /// Position 0…1 of a point `p` (already on the primitive) along the segment, or nil if outside it.
    func parameter(of p: Vec) -> Double? {
        if kind == .line {
            let len = a.distance(to: b)
            guard len > 0 else { return nil }
            let t = (p - a).dot((b - a).unit) / len
            return (t >= -1e-9 && t <= 1 + 1e-9) ? t : nil
        }
        if p.distance(to: a) < 1e-9 { return 0 }
        let total = sweep
        let s = Geo.sweep(center: c, from: a, to: p, clockwise: cw)
        return s <= total + 1e-9 ? s / total : nil
    }

    /// Points spread along the segment, for drawing and envelope checks.
    func samples(_ n: Int = 24) -> [Vec] {
        if kind == .line { return [a, b] }
        let t0 = atan2(a.x - c.x, a.z - c.z)
        let total = sweep
        return (0...n).map { i in
            let t = t0 + (cw ? -1 : 1) * total * Double(i) / Double(n)
            return Vec(c.z + r * cos(t), c.x + r * sin(t))
        }
    }
}
