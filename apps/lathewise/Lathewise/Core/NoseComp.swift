import Foundation

/// Tool-nose radius compensation done by hand: the path of the imaginary tool tip, so a program runs correctly
/// without G41/G42.
///
/// The nose centre path is the profile offset by r on the tool side (convex corners get an arc of radius r around
/// the corner; concave corners are trimmed). The imaginary tip sits at a fixed offset from the nose centre:
/// outer turning toward the chuck (tip number 3) → (−r in Z, −r in X radius); boring (tip number 2) → (−r, +r).
enum NoseComp {
    static func toolOnRight(_ segs: [Seg], isInternal: Bool) -> Bool {
        let towardChuck = segs.last!.b.z < segs.first!.a.z - 1e-9
        return (!isInternal) == towardChuck
    }

    static func tipVector(r: Double, isInternal: Bool) -> Vec { isInternal ? Vec(-r, r) : Vec(-r, -r) }

    /// Fanuc imaginary tip number for the cases this app compensates by hand.
    static func tipNumber(isInternal: Bool) -> Int { isInternal ? 2 : 3 }

    private static func offset(_ s: Seg, r: Double, right: Bool) throws -> Seg {
        let k = right ? r : -r
        if s.kind == .line {
            let n = s.tanStart.rightNormal
            return .line(s.a + n * k, s.b + n * k)
        }
        // Travelling clockwise the centre is on the right.
        let towardCentre = (right == s.cw)
        let r2 = towardCentre ? s.r - r : s.r + r
        guard r2 > 1e-9 else { throw ProfileError(code: .noseTooBigForArc) }
        let ua = (s.a - s.c).unit, ub = (s.b - s.c).unit
        return .arc(s.c + ua * r2, s.c + ub * r2, center: s.c, r: r2, cw: s.cw)
    }

    /// Nose-centre path.
    static func centrePath(_ segs: [Seg], r: Double, isInternal: Bool) throws -> [Seg] {
        guard !segs.isEmpty else { return [] }
        guard r > 0 else { return segs }
        let right = toolOnRight(segs, isInternal: isInternal)
        let offs = try segs.map { try offset($0, r: r, right: right) }
        var out: [Seg] = [offs[0]]
        var origin: [Int?] = [0]           // which source segment each output came from (nil = corner arc)
        for i in 0..<(segs.count - 1) {
            let t1 = segs[i].tanEnd, t2 = segs[i + 1].tanStart
            let cr = t1.cross(t2)
            let v = segs[i].b
            var o2 = offs[i + 1]
            if abs(cr) < 1e-9 && t1.dot(t2) > 0 {
                out.append(o2); origin.append(i + 1); continue
            }
            let convex = right ? cr > 0 : cr < 0
            if convex {
                out.append(.arc(out[out.count - 1].b, o2.a, center: v, r: r, cw: !(cr > 0)))
                origin.append(nil)
                out.append(o2); origin.append(i + 1)
            } else {
                var prev = out.removeLast()
                let pts = Geo.intersect(prev.primitive, o2.primitive)
                guard let p = pts.min(by: { $0.distance(to: v) < $1.distance(to: v) }) else {
                    throw ProfileError(code: .noseTooBig, index: i)
                }
                prev.b = p; o2.a = p
                out.append(prev); out.append(o2); origin.append(i + 1)
            }
        }
        // A trimmed segment that now runs backwards (or an arc that wrapped) means the nose cannot fit.
        for (k, s) in out.enumerated() {
            guard let src = origin[k] else { continue }
            let o = segs[src]
            if s.kind == .line && (s.b - s.a).dot(o.b - o.a) <= 1e-12 { throw ProfileError(code: .noseTooBig, index: src) }
            if s.kind == .arc && s.sweep > o.sweep + 1e-6 { throw ProfileError(code: .noseTooBig, index: src) }
        }
        return out.filter { $0.length > 1e-9 }
    }

    /// Imaginary-tip path (what goes into the program).
    static func tipPath(_ segs: [Seg], r: Double, isInternal: Bool) throws -> [Seg] {
        let v = tipVector(r: r, isInternal: isInternal)
        return try centrePath(segs, r: r, isInternal: isInternal).map { $0.translated(v) }
    }

    /// Largest / smallest radius reached by a path (arcs included).
    static func xRange(_ segs: [Seg]) -> ClosedRange<Double> {
        var lo = Double.infinity, hi = -Double.infinity
        for s in segs {
            for p in s.samples(90) { lo = min(lo, p.x); hi = max(hi, p.x) }
            if s.kind == .arc {
                // exact extremes when the arc passes the top or bottom of its circle
                for (q, value) in [(Vec(s.c.z, s.c.x + s.r), s.c.x + s.r), (Vec(s.c.z, s.c.x - s.r), s.c.x - s.r)] where s.parameter(of: q) != nil {
                    lo = min(lo, value); hi = max(hi, value)
                }
            }
        }
        return lo...hi
    }
}
