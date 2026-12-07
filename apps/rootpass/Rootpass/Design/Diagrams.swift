import SwiftUI

/// Live drawing of a simple offset: two parallel runs joined by a travel piece at `angle`.
/// Drawn to scale from the actual numbers (not an illustration).
struct OffsetDiagram: View {
    let offset: Double
    let run: Double
    let angle: Double
    var labels: (offset: String, run: String, travel: String)

    var body: some View {
        Canvas { ctx, size in
            let pad: CGFloat = 26
            let w = size.width - pad * 2, h = size.height - pad * 2
            // scale so run + lead-ins fit, offset fits
            let lead = max(run, offset) * 0.45
            let totalX = lead * 2 + run
            let s = min(w / CGFloat(max(totalX, 0.001)), h / CGFloat(max(offset, 0.001)))
            let x0 = pad + (w - CGFloat(totalX) * s) / 2
            let yBottom = pad + (h + CGFloat(offset) * s) / 2
            let a = CGPoint(x: x0, y: yBottom)
            let b = CGPoint(x: x0 + CGFloat(lead) * s, y: yBottom)
            let c = CGPoint(x: b.x + CGFloat(run) * s, y: yBottom - CGFloat(offset) * s)
            let d = CGPoint(x: c.x + CGFloat(lead) * s, y: c.y)

            var dims = Path()
            dims.move(to: CGPoint(x: b.x, y: yBottom)); dims.addLine(to: CGPoint(x: c.x, y: yBottom))
            dims.move(to: CGPoint(x: c.x, y: yBottom)); dims.addLine(to: c)
            ctx.stroke(dims, with: .color(Theme.dim), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

            var pipe = Path()
            pipe.move(to: a); pipe.addLine(to: b); pipe.addLine(to: c); pipe.addLine(to: d)
            ctx.stroke(pipe, with: .color(Theme.soapstone), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
            var travel = Path(); travel.move(to: b); travel.addLine(to: c)
            ctx.stroke(travel, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            for p in [b, c] { ctx.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(Theme.bg)) }
            for p in [b, c] { ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(Theme.soapstone), lineWidth: 2) }

            let font = Font.system(size: 12, weight: .semibold, design: .monospaced)
            plateLabel(ctx, labels.run, at: CGPoint(x: (b.x + c.x) / 2, y: yBottom + 14), color: Theme.sub)
            plateLabel(ctx, labels.offset, at: CGPoint(x: c.x + 8, y: (yBottom + c.y) / 2), anchor: .leading, color: Theme.sub)
            plateLabel(ctx, labels.travel, at: CGPoint(x: (b.x + c.x) / 2 - 10, y: (b.y + c.y) / 2 - 12), anchor: .trailing, color: Theme.accent)
            plateLabel(ctx, AnglePicker.label(angle), at: CGPoint(x: b.x + 26, y: b.y - 10), color: Theme.ink)
        }
        .frame(height: 180)
        .accessibilityHidden(true)
    }
}

/// Rolling offset box in isometric projection. Drag sideways to turn it.
struct RollingBoxView: View {
    let rise: Double
    let roll: Double
    let setback: Double
    var labels: (rise: String, roll: String, travel: String)
    @State private var yaw: Double = -0.6
    @State private var dragStart: Double?

    var body: some View {
        Canvas { ctx, size in
            let pts3: [SIMD3<Double>] = [
                [0, 0, 0], [setback, 0, 0], [setback, roll, 0], [0, roll, 0],
                [0, 0, rise], [setback, 0, rise], [setback, roll, rise], [0, roll, rise],
            ]
            let cy = cos(yaw), sy = sin(yaw)
            let pitch = 0.55
            func proj(_ p: SIMD3<Double>) -> CGPoint {
                let x = p.x * cy - p.y * sy
                let y = p.x * sy + p.y * cy
                return CGPoint(x: x, y: -p.z * cos(pitch) + y * sin(pitch))
            }
            let raw = pts3.map(proj)
            let minX = raw.map(\.x).min()!, maxX = raw.map(\.x).max()!
            let minY = raw.map(\.y).min()!, maxY = raw.map(\.y).max()!
            let s = min((size.width - 60) / max(maxX - minX, 0.001), (size.height - 50) / max(maxY - minY, 0.001))
            let ox = (size.width - (maxX - minX) * s) / 2 - minX * s
            let oy = (size.height - (maxY - minY) * s) / 2 - minY * s
            let p = raw.map { CGPoint(x: $0.x * s + ox, y: $0.y * s + oy) }

            var box = Path()
            for (i, j) in [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)] {
                box.move(to: p[i]); box.addLine(to: p[j])
            }
            ctx.stroke(box, with: .color(Theme.dim), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            // true offset across the end face
            var tru = Path(); tru.move(to: p[1]); tru.addLine(to: p[6])
            ctx.stroke(tru, with: .color(Theme.sub), style: StrokeStyle(lineWidth: 1.5, dash: [2, 3]))
            // the pipe: in along x at origin-bottom, travel to the far top corner, out along x
            let inStart = CGPoint(x: p[0].x - (p[1].x - p[0].x) * 0.35, y: p[0].y - (p[1].y - p[0].y) * 0.35)
            let outEnd = CGPoint(x: p[6].x + (p[6].x - p[7].x) * 0.35, y: p[6].y + (p[6].y - p[7].y) * 0.35)
            var pipe = Path(); pipe.move(to: inStart); pipe.addLine(to: p[0]); pipe.move(to: p[6]); pipe.addLine(to: outEnd)
            ctx.stroke(pipe, with: .color(Theme.soapstone), style: StrokeStyle(lineWidth: 8, lineCap: .round))
            var travel = Path(); travel.move(to: p[0]); travel.addLine(to: p[6])
            ctx.stroke(travel, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 8, lineCap: .round))

            let font = Font.system(size: 12, weight: .semibold, design: .monospaced)
            plateLabel(ctx, labels.rise, at: mid(p[1], p[5]), anchor: .leading, color: Theme.sub)
            plateLabel(ctx, labels.roll, at: mid(p[1], p[2]).offsetBy(0, 14), color: Theme.sub)
            plateLabel(ctx, labels.travel, at: mid(p[0], p[6]).offsetBy(0, -26), color: Theme.accent)
        }
        .frame(height: 220)
        .contentShape(Rectangle())
        .gesture(DragGesture()
            .onChanged { v in
                if dragStart == nil { dragStart = yaw }
                yaw = (dragStart ?? yaw) + Double(v.translation.width) / 120
            }
            .onEnded { _ in dragStart = nil })
        .accessibilityIdentifier("rolling-box")
        .accessibilityHidden(true)
    }

    private func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
}

/// Draws a label on a small plate so it never fights the line work behind it.
func plateLabel(_ ctx: GraphicsContext, _ string: String, at p: CGPoint, anchor: UnitPoint = .center, color: Color) {
    let t = ctx.resolve(Text(verbatim: string).font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit()).foregroundColor(color))
    let sz = t.measure(in: CGSize(width: 300, height: 40))
    let origin = CGPoint(x: p.x - sz.width * anchor.x, y: p.y - sz.height * anchor.y)
    let r = CGRect(origin: origin, size: sz).insetBy(dx: -5, dy: -2)
    ctx.fill(Path(roundedRect: r, cornerRadius: 5), with: .color(Theme.surface.opacity(0.92)))
    ctx.draw(t, in: CGRect(origin: origin, size: sz))
}

extension CGPoint {
    func offsetBy(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: x + dx, y: y + dy) }
}

/// Unrolled template strip, drawn to fit. Grid lines every inch along the wrap.
struct TemplatePreview: View {
    let curve: TemplateCurve
    var extraHeight: Double = 1.0   // paper below the cut line (inches)

    var body: some View {
        Canvas { ctx, size in
            let totalH = curve.height + extraHeight
            let s = min((size.width - 16) / CGFloat(curve.width), (size.height - 16) / CGFloat(max(totalH, 0.5)))
            let ox = (size.width - CGFloat(curve.width) * s) / 2
            let oy = (size.height - CGFloat(totalH) * s) / 2
            let rect = CGRect(x: ox, y: oy, width: CGFloat(curve.width) * s, height: CGFloat(totalH) * s)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Theme.raised))
            var grid = Path()
            var gx = 0.0
            while gx <= curve.width + 1e-6 {
                grid.move(to: CGPoint(x: ox + CGFloat(gx) * s, y: oy)); grid.addLine(to: CGPoint(x: ox + CGFloat(gx) * s, y: rect.maxY))
                gx += 1
            }
            ctx.stroke(grid, with: .color(Theme.hairline), lineWidth: 0.5)
            // quarter marks (0°, 90°, 180°, 270°)
            for q in 0...4 {
                var m = Path(); let x = ox + CGFloat(curve.width) * s * CGFloat(q) / 4
                m.move(to: CGPoint(x: x, y: oy)); m.addLine(to: CGPoint(x: x, y: rect.maxY))
                ctx.stroke(m, with: .color(Theme.dim), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            var path = Path()
            for (i, pt) in curve.points.enumerated() {
                // y measured down from the top edge: the cut line, tallest point at the top edge
                let p = CGPoint(x: ox + pt.x * s, y: oy + CGFloat(curve.height - Double(pt.y)) * s)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            ctx.stroke(path, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
            var waste = path
            waste.addLine(to: CGPoint(x: rect.maxX, y: oy)); waste.addLine(to: CGPoint(x: ox, y: oy)); waste.closeSubpath()
            ctx.fill(waste, with: .color(Theme.accent.opacity(0.12)))
        }
        .accessibilityIdentifier("template-preview")
    }
}
