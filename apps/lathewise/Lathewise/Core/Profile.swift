import Foundation

/// How one element of a turned profile is given. X values are **diameters**, as on the drawing.
enum ElementKind: String, Codable, CaseIterable, Identifiable {
    case point      // straight line to (X, Z)
    case zLine      // outer/inner diameter: X fixed, runs along Z; end Z optional
    case xLine      // face: Z fixed, runs along X; end X optional
    case angle      // straight line at an angle to the Z axis (positive = diameter grows toward the chuck)
    case arcTo      // arc to (X, Z) with radius R
    case arcCenter  // arc on a circle given by centre (X, Z) and R; ends where it meets the next element (or at X/Z)
    var id: String { rawValue }
}

enum CornerKind: String, Codable, CaseIterable { case sharp, round, chamfer }

struct Element: Codable, Equatable, Identifiable {
    var id = UUID()
    var kind: ElementKind
    var x: Double?          // end X (diameter) — or the fixed X of a zLine
    var z: Double?          // end Z — or the fixed Z of an xLine
    var angle: Double?      // degrees, for .angle
    var thruX: Double?      // optional point the angled line passes through (diameter)
    var thruZ: Double?
    var cx: Double?         // circle centre X (diameter value) for .arcCenter
    var cz: Double?
    var r: Double?          // arc radius
    var clockwise = false   // G02 when true
    var alternate = false   // use the other intersection
    var corner: CornerKind = .sharp
    var cornerSize: Double = 1  // R or C at the end of this element

    init(kind: ElementKind, x: Double? = nil, z: Double? = nil, angle: Double? = nil,
         thruX: Double? = nil, thruZ: Double? = nil, cx: Double? = nil, cz: Double? = nil,
         r: Double? = nil, clockwise: Bool = false, corner: CornerKind = .sharp, cornerSize: Double = 1) {
        self.kind = kind; self.x = x; self.z = z; self.angle = angle; self.thruX = thruX; self.thruZ = thruZ
        self.cx = cx; self.cz = cz; self.r = r; self.clockwise = clockwise; self.corner = corner; self.cornerSize = cornerSize
    }

    static func point(_ x: Double, _ z: Double) -> Element { Element(kind: .point, x: x, z: z) }
    static func zLine(_ x: Double, to z: Double? = nil) -> Element { Element(kind: .zLine, x: x, z: z) }
    static func xLine(_ z: Double, to x: Double? = nil) -> Element { Element(kind: .xLine, x: x, z: z) }
    static func angled(_ a: Double, toX x: Double? = nil, toZ z: Double? = nil) -> Element { Element(kind: .angle, x: x, z: z, angle: a) }
    static func arcTo(_ x: Double, _ z: Double, r: Double, cw: Bool) -> Element { Element(kind: .arcTo, x: x, z: z, r: r, clockwise: cw) }
    static func arcCenter(cx: Double, cz: Double, r: Double, cw: Bool, toX x: Double? = nil, toZ z: Double? = nil) -> Element {
        Element(kind: .arcCenter, x: x, z: z, cx: cx, cz: cz, r: r, clockwise: cw)
    }

    func with(corner: CornerKind, _ size: Double) -> Element { var e = self; e.corner = corner; e.cornerSize = size; return e }

    /// Its primitive can be built without knowing where the element starts.
    var isIndependent: Bool {
        switch kind {
        case .zLine: return x != nil
        case .xLine: return z != nil
        case .arcCenter: return cx != nil && cz != nil && (r ?? 0) > 0
        case .angle: return thruX != nil && thruZ != nil && angle != nil
        default: return false
        }
    }
}

struct ProfileError: Error, Equatable {
    enum Code: String {
        case empty, missingValue, zeroLength, radiusTooSmall, needsKnownStart, lastNeedsEnd
        case nextMustBeIndependent, noIntersection, startNotOnElement, chamferNeedsLines, cornerTooBig
        case noseTooBigForArc, noseTooBig, tooManyElements
    }
    var code: Code
    var index: Int?
}

struct Profile: Codable, Equatable {
    var startX: Double = 0
    var startZ: Double = 0
    var elements: [Element] = []
}

/// A solved profile: segments in order plus the node list shown to the user.
struct SolvedProfile: Equatable {
    var segments: [Seg]
    var nodes: [Vec] { segments.isEmpty ? [] : [segments[0].a] + segments.map(\.b) }
}

enum ProfileSolver {
    static func solve(_ profile: Profile) throws -> SolvedProfile {
        let els = profile.elements
        guard !els.isEmpty else { throw ProfileError(code: .empty) }
        var cur = Vec(profile.startZ, profile.startX / 2)
        var prims: [Primitive] = []
        var starts: [Vec] = []
        var ends: [Vec] = []
        for (i, e) in els.enumerated() {
            let p = try primitive(e, start: cur, index: i)
            var end = try explicitEnd(e, prim: p, start: cur, index: i)
            if end == nil {
                guard i + 1 < els.count else { throw ProfileError(code: .lastNeedsEnd, index: i) }
                let next = els[i + 1]
                guard next.isIndependent else { throw ProfileError(code: .nextMustBeIndependent, index: i) }
                let q = try primitive(next, start: nil, index: i + 1)
                end = pick(Geo.intersect(p, q), start: cur, alternate: e.alternate, along: p, clockwise: e.clockwise)
                guard end != nil else { throw ProfileError(code: .noIntersection, index: i) }
            }
            if p.distance(to: cur) > 1e-6 { throw ProfileError(code: .startNotOnElement, index: i) }
            prims.append(p); starts.append(cur); ends.append(end!); cur = end!
        }
        var segs: [Seg] = []
        for (i, e) in els.enumerated() {
            if starts[i].distance(to: ends[i]) < 1e-9 { throw ProfileError(code: .zeroLength, index: i) }
            switch prims[i] {
            case .line: segs.append(.line(starts[i], ends[i]))
            case let .circle(c, r): segs.append(.arc(starts[i], ends[i], center: c, r: r, cw: e.clockwise))
            }
        }
        var out: [Seg] = [segs[0]]
        for i in 0..<(segs.count - 1) {
            let e = els[i]
            var next = segs[i + 1]
            switch e.corner {
            case .sharp:
                out.append(next)
            case .chamfer:
                var prev = out.removeLast()
                guard prev.kind == .line, next.kind == .line else { throw ProfileError(code: .chamferNeedsLines, index: i) }
                let c = e.cornerSize
                guard c > 0 else { throw ProfileError(code: .missingValue, index: i) }
                let v = prev.b
                let t1 = v - prev.tanEnd * c
                let t2 = v + next.tanStart * c
                if (t1 - prev.a).dot(prev.tanEnd) <= 1e-9 || (next.b - t2).dot(next.tanStart) <= 1e-9 {
                    throw ProfileError(code: .cornerTooBig, index: i)
                }
                prev.b = t1; next.a = t2
                out.append(prev); out.append(.line(t1, t2)); out.append(next)
            case .round:
                var prev = out.removeLast()
                let r = e.cornerSize
                guard r > 0 else { throw ProfileError(code: .missingValue, index: i) }
                guard let (t1, t2, c) = fillet(prev, next, r: r) else { throw ProfileError(code: .cornerTooBig, index: i) }
                prev.b = t1; next.a = t2
                if prev.length < 1e-9 || next.length < 1e-9 { throw ProfileError(code: .cornerTooBig, index: i) }
                let cw = (t1 - c).cross(t2 - c) < 0
                out.append(prev); out.append(.arc(t1, t2, center: c, r: r, cw: cw)); out.append(next)
            }
        }
        // Sanity: the chain must stay connected (corners only ever trim inside their own segments).
        for i in 1..<max(out.count, 1) where out[i].a.distance(to: out[i - 1].b) > 1e-6 {
            throw ProfileError(code: .cornerTooBig, index: nil)
        }
        return SolvedProfile(segments: out.filter { $0.length > 1e-9 })
    }

    static func primitive(_ e: Element, start: Vec?, index i: Int) throws -> Primitive {
        func need(_ v: Double?) throws -> Double {
            guard let v else { throw ProfileError(code: .missingValue, index: i) }
            return v
        }
        switch e.kind {
        case .zLine:
            return .line(p: Vec(0, try need(e.x) / 2), d: Vec(-1, 0))
        case .xLine:
            return .line(p: Vec(try need(e.z), 0), d: Vec(0, 1))
        case .arcCenter:
            let r = try need(e.r)
            guard r > 0 else { throw ProfileError(code: .missingValue, index: i) }
            return .circle(c: Vec(try need(e.cz), try need(e.cx) / 2), r: r)
        case .angle:
            let a = try need(e.angle) * .pi / 180
            let d = Vec(-cos(a), sin(a))
            if let tx = e.thruX, let tz = e.thruZ { return .line(through: Vec(tz, tx / 2), direction: d) }
            guard let start else { throw ProfileError(code: .needsKnownStart, index: i) }
            return .line(through: start, direction: d)
        case .point:
            guard let start else { throw ProfileError(code: .needsKnownStart, index: i) }
            let end = Vec(try need(e.z), try need(e.x) / 2)
            guard start.distance(to: end) > 1e-9 else { throw ProfileError(code: .zeroLength, index: i) }
            return .line(through: start, direction: end - start)
        case .arcTo:
            guard let start else { throw ProfileError(code: .needsKnownStart, index: i) }
            let end = Vec(try need(e.z), try need(e.x) / 2)
            let r = try need(e.r)
            let chord = end - start
            let l = chord.length
            guard l > 1e-9 else { throw ProfileError(code: .zeroLength, index: i) }
            guard r >= l / 2 - 1e-9 else { throw ProfileError(code: .radiusTooSmall, index: i) }
            let h = max(r * r - (l / 2) * (l / 2), 0).squareRoot()
            let m = start + chord * 0.5
            let n = chord.unit.rightNormal
            return .circle(c: e.clockwise ? m + n * h : m + n * (-h), r: r)
        }
    }

    static func explicitEnd(_ e: Element, prim: Primitive, start: Vec, index i: Int) throws -> Vec? {
        switch e.kind {
        case .point, .arcTo:
            return Vec(e.z!, e.x! / 2)
        case .zLine:
            return e.z.map { Vec($0, e.x! / 2) }
        case .xLine:
            return e.x.map { Vec(e.z!, $0 / 2) }
        case .angle, .arcCenter:
            if let x = e.x {
                guard let p = pick(Geo.intersect(prim, .line(p: Vec(0, x / 2), d: Vec(1, 0))), start: start, alternate: e.alternate, along: prim, clockwise: e.clockwise) else {
                    throw ProfileError(code: .noIntersection, index: i)
                }
                return p
            }
            if let z = e.z {
                guard let p = pick(Geo.intersect(prim, .line(p: Vec(z, 0), d: Vec(0, 1))), start: start, alternate: e.alternate, along: prim, clockwise: e.clockwise) else {
                    throw ProfileError(code: .noIntersection, index: i)
                }
                return p
            }
            return nil
        }
    }

    /// Which of two intersections is "next": for arcs the one reached first in the arc's direction, for lines that
    /// run toward the chuck the first one ahead, otherwise the nearest. `alternate` takes the other one.
    static func pick(_ candidates: [Vec], start: Vec, alternate: Bool, along prim: Primitive? = nil, clockwise: Bool = false) -> Vec? {
        var c = candidates.filter { $0.distance(to: start) > 1e-7 }
        if c.isEmpty { c = candidates }
        switch prim {
        case let .circle(center, _)?:
            c.sort { Geo.sweep(center: center, from: start, to: $0, clockwise: clockwise) < Geo.sweep(center: center, from: start, to: $1, clockwise: clockwise) }
        case let .line(_, d)? where abs(d.z) > 1e-9:
            func key(_ p: Vec) -> Double { let t = (p - start).dot(d); return t > 1e-9 ? t : 1e12 - t }
            c.sort { key($0) < key($1) }
        default:
            c.sort { $0.distance(to: start) < $1.distance(to: start) }
        }
        if alternate && c.count > 1 { return c[1] }
        return c.first
    }

    private static func offsets(_ p: Primitive, _ r: Double) -> [Primitive] {
        switch p {
        case .line: return [p.offset(r), p.offset(-r)]
        case let .circle(c, rr): return [.circle(c: c, r: rr + r)] + (rr - r > 1e-9 ? [.circle(c: c, r: rr - r)] : [])
        }
    }

    /// Circle of radius r tangent to both segments, touching s1 before its end and s2 after its start.
    static func fillet(_ s1: Seg, _ s2: Seg, r: Double) -> (Vec, Vec, Vec)? {
        let v = s1.b
        let p1 = s1.primitive, p2 = s2.primitive
        var best: (Double, Vec, Vec, Vec)?
        for o1 in offsets(p1, r) {
            for o2 in offsets(p2, r) {
                for c in Geo.intersect(o1, o2) {
                    let t1 = p1.foot(of: c), t2 = p2.foot(of: c)
                    guard s1.parameter(of: t1) != nil, s2.parameter(of: t2) != nil else { continue }
                    guard abs(t1.distance(to: c) - r) < 1e-6, abs(t2.distance(to: c) - r) < 1e-6 else { continue }
                    let score = t1.distance(to: v) + t2.distance(to: v)
                    if best == nil || score < best!.0 { best = (score, t1, t2, c) }
                }
            }
        }
        guard let best else { return nil }
        return (best.1, best.2, best.3)
    }
}
