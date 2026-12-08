import SwiftUI

/// The part, drawn to scale like a sketch on the control's screen: upper half,
/// numbered tangent points, the tool-tip path and the roughing passes.
struct ProfileDrawing: View {
    var segments: [Seg]
    var tipPath: [Seg] = []
    var passes: [(Vec, Vec)] = []
    var isInternal = false
    var stockX: Double
    var showNumbers = true

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Theme.plateTop, Theme.plate]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            drawGrid(ctx, size)
            guard !segments.isEmpty else { return }
            let map = Mapper(segments: segments + tipPath, stockR: stockX / 2, size: size, cropAxis: isInternal)

            // Stock outline
            var stock = Path()
            stock.move(to: map.pt(Vec(map.zMax, stockX / 2)))
            stock.addLine(to: map.pt(Vec(map.zMin, stockX / 2)))
            ctx.stroke(stock, with: .color(Theme.chalkDim), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))

            // Material (upper half): OD = between the axis and the contour; ID = between the contour and the stock top.
            var solid = contour(map)
            let first = segments.first!.a, last = segments.last!.b
            let top = max(stockX / 2, segments.flatMap { $0.samples(8) }.map(\.x).max() ?? 0) + (isInternal ? 6 : 0)
            if isInternal {
                solid.addLine(to: map.pt(Vec(last.z, top)))
                solid.addLine(to: map.pt(Vec(first.z, top)))
            } else {
                solid.addLine(to: map.pt(Vec(last.z, map.xLo)))
                solid.addLine(to: map.pt(Vec(first.z, map.xLo)))
            }
            solid.closeSubpath()
            ctx.fill(solid, with: .color(Theme.tealOnPlate.opacity(0.16)))

            // Centre line (bores are drawn cropped around the wall, so the axis may be off the plate)
            var axis = Path()
            axis.move(to: map.pt(Vec(map.zMax + 2, 0)))
            axis.addLine(to: map.pt(Vec(map.zMin - 2, 0)))
            ctx.stroke(axis, with: .color(Theme.chalkDim), style: StrokeStyle(lineWidth: 1, dash: [12, 3, 2, 3]))

            // Rough passes
            for (a, b) in passes {
                var p = Path(); p.move(to: map.pt(a)); p.addLine(to: map.pt(b))
                ctx.stroke(p, with: .color(Theme.tool.opacity(0.45)), lineWidth: 1)
            }

            // Contour
            ctx.stroke(contour(map), with: .color(Theme.chalk), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

            // Tool tip path
            if !tipPath.isEmpty {
                var tp = Path()
                tp.move(to: map.pt(tipPath[0].a))
                for s in tipPath { for q in s.samples(30).dropFirst() { tp.addLine(to: map.pt(q)) } }
                ctx.stroke(tp, with: .color(Theme.tool), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
            }

            // Dimension labels: Ø on diameters, R on arcs (like a sketch on the drawing).
            if showNumbers {
                var used: [CGRect] = []
                for s in segments {
                    let label: String, at: Vec
                    if s.kind == .line, abs(s.a.x - s.b.x) < 1e-9, abs(s.a.z - s.b.z) * map.scale > 34, s.a.x > 1e-6 {
                        label = "Ø" + NC.plain(s.a.x * 2); at = Vec((s.a.z + s.b.z) / 2, s.a.x)
                    } else if s.kind == .arc {
                        label = "R" + NC.plain(s.r)
                        let mid = s.samples(2)[1]; at = mid
                    } else { continue }
                    let p = map.pt(at)
                    let pos = CGPoint(x: p.x, y: p.y - 11)
                    let box = CGRect(x: pos.x - 22, y: pos.y - 7, width: 44, height: 14)
                    if used.contains(where: { $0.intersects(box) }) { continue }
                    used.append(box)
                    let t = ctx.resolve(Text(verbatim: label).font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(s.kind == .arc ? Theme.tealOnPlate : Theme.chalkDim))
                    ctx.draw(t, at: pos)
                }
            }

            // Nodes
            if showNumbers {
                let nodes = [segments[0].a] + segments.map(\.b)
                for (i, n) in nodes.enumerated() {
                    let p = map.pt(n)
                    ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)), with: .color(Theme.tealOnPlate.opacity(0.55)), lineWidth: 1)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 2.6, y: p.y - 2.6, width: 5.2, height: 5.2)), with: .color(Theme.tealOnPlate))
                    let label = ctx.resolve(Text(verbatim: "\(i + 1)").font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(Theme.chalk))
                    ctx.draw(label, at: CGPoint(x: p.x + 8, y: p.y - 9))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel(Text("Part drawing"))
        .accessibilityIdentifier("profile-drawing")
    }

    private func contour(_ map: Mapper, mirror: Bool = false) -> Path {
        var p = Path()
        let m: (Vec) -> Vec = { mirror ? Vec($0.z, -$0.x) : $0 }
        p.move(to: map.pt(m(segments[0].a)))
        for s in segments {
            for q in s.samples(40).dropFirst() { p.addLine(to: map.pt(m(q))) }
        }
        return p
    }

    private func drawGrid(_ ctx: GraphicsContext, _ size: CGSize) {
        var g = Path()
        stride(from: 0, through: size.width, by: 18).forEach { x in g.move(to: CGPoint(x: x, y: 0)); g.addLine(to: CGPoint(x: x, y: size.height)) }
        stride(from: 0, through: size.height, by: 18).forEach { y in g.move(to: CGPoint(x: 0, y: y)); g.addLine(to: CGPoint(x: size.width, y: y)) }
        ctx.stroke(g, with: .color(Theme.plateGrid), lineWidth: 0.5)
    }

    /// Fits the part into the canvas: Z to the right, X up, axis near the bottom (upper half only, as on the control).
    struct Mapper {
        let zMin: Double, zMax: Double, xMax: Double, xLo: Double
        let scale: Double, ox: Double, oy: Double

        /// `cropAxis`: for bores, show the band from a little inside the smallest radius to the stock instead of the
        /// whole radius down to the axis, so the wall and its grooves fill the plate.
        init(segments: [Seg], stockR: Double, size: CGSize, cropAxis: Bool = false) {
            let pts = segments.flatMap { $0.samples(16) }
            zMin = (pts.map(\.z).min() ?? -10) - 1
            zMax = (pts.map(\.z).max() ?? 0) + 1
            xMax = max(pts.map(\.x).max() ?? 1, stockR) + 1
            let lowest = min(pts.map(\.x).min() ?? 0, stockR)
            let band = max(xMax - lowest, 1)
            xLo = cropAxis ? max(0, lowest - band * 0.6) : 0
            let padX: Double = 22, padTop: Double = 34, padBottom: Double = 30   // room for the caption and legend
            let w = Double(size.width) - 2 * padX, h = Double(size.height) - padTop - padBottom
            let upper = h * 0.92
            scale = min(w / max(zMax - zMin, 1), upper / max(xMax - xLo, 1))
            let used = (zMax - zMin) * scale
            ox = padX + (w - used) / 2 - zMin * scale
            oy = padTop + upper + xLo * scale
        }

        func pt(_ v: Vec) -> CGPoint { CGPoint(x: ox + v.z * scale, y: oy - v.x * scale) }
    }
}
