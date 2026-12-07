import Foundation
import CoreGraphics

/// Wrap-around templates, unrolled to a flat strip: `x` runs around the pipe (0…circumference),
/// `y` runs along the pipe axis (0 = the shortest point of the cut). Inches.
struct TemplateCurve: Equatable {
    var points: [CGPoint]
    var width: Double          // circumference the paper wraps around
    var height: Double         // tallest point of the curve
}

enum TemplateGeometry {
    static let samples = 360

    /// Branch (fish-mouth / cope) template for a branch of `branchOD` meeting a header of `headerOD`
    /// at `angle` degrees between the two axes (90 = square tee, 45 = lateral).
    /// `cutRadius` lets a set-on branch use its inside radius for the intersection (its bore sits on
    /// the header's outside) while the paper still wraps the outside diameter.
    static func branch(branchOD: Double, headerOD: Double, angle: Double, cutRadius: Double? = nil) -> TemplateCurve? {
        let wrapR = branchOD / 2
        let r = cutRadius ?? wrapR
        let R = headerOD / 2
        guard r > 0, R > 0, r <= R + 1e-9, angle >= 15, angle <= 90 else { return nil }
        let b = angle * .pi / 180
        var raw: [(Double, Double)] = []
        for i in 0...samples {
            let phi = Double(i) / Double(samples) * 2 * .pi
            let s = r * sin(phi)
            let z = sqrt(max(R * R - s * s, 0))
            let t = (z + r * cos(phi) * cos(b)) / sin(b)
            raw.append((wrapR * phi, t))
        }
        return normalize(raw, width: 2 * .pi * wrapR)
    }

    /// The hole to cut in the header for that branch, unrolled on the header.
    /// `x` = arc around the header (centered at 0), `y` = distance along the header axis.
    static func saddleHole(branchOD: Double, headerOD: Double, angle: Double) -> [CGPoint]? {
        let r = branchOD / 2, R = headerOD / 2
        guard r > 0, R > 0, r <= R + 1e-9, angle >= 15, angle <= 90 else { return nil }
        let b = angle * .pi / 180
        var pts: [CGPoint] = []
        for i in 0...samples {
            let phi = Double(i) / Double(samples) * 2 * .pi
            let x = r * sin(phi)
            let z = sqrt(max(R * R - x * x, 0))
            let t = (z + r * cos(phi) * cos(b)) / sin(b)
            let y = t * cos(b) + r * cos(phi) * sin(b)
            pts.append(CGPoint(x: R * atan2(x, z), y: y))
        }
        return pts
    }

    /// One cut of a miter joint: a pipe of `outsideDiameter` turning `deflection` degrees in `pieces`
    /// segments (2 pieces = one miter joint, each end cut at deflection / 2 / (pieces - 1)… per joint).
    static func miter(outsideDiameter: Double, deflection: Double, joints: Int = 1) -> TemplateCurve? {
        guard outsideDiameter > 0, deflection > 0, deflection < 180, joints >= 1 else { return nil }
        let r = outsideDiameter / 2
        let cutAngle = deflection / Double(joints) / 2 * .pi / 180
        var raw: [(Double, Double)] = []
        for i in 0...samples {
            let phi = Double(i) / Double(samples) * 2 * .pi
            raw.append((r * phi, r * tan(cutAngle) * (1 + cos(phi))))
        }
        return normalize(raw, width: 2 * .pi * r)
    }

    private static func normalize(_ raw: [(Double, Double)], width: Double) -> TemplateCurve {
        let minY = raw.map(\.1).min() ?? 0
        let pts = raw.map { CGPoint(x: $0.0, y: $0.1 - minY) }
        let h = pts.map { Double($0.y) }.max() ?? 0
        return TemplateCurve(points: pts, width: width, height: h)
    }
}
