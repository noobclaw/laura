import UIKit

/// A template laid out on paper, in inches. y grows downward on paper.
struct TemplateDrawing {
    var title: String
    var details: [String]
    var size: CGSize                 // paper area the template occupies (inches)
    var outline: [CGPoint]           // the cut line (inches, paper coordinates)
    var closed: Bool
    var verticalGuides: [(x: CGFloat, label: String)] = []
    var horizontalGuides: [CGFloat] = []
    var referenceEdgeY: CGFloat?     // straight edge square to the pipe (wrap templates)
    var scrapNote: String?           // printed on the scrap side
    var edgeNote: String?            // printed along the reference edge

    static let pointsPerInch: CGFloat = 72

    /// Wrap template for a branch (fish-mouth) or miter cut.
    /// Convention (same as the on-screen preview): the pipe END is at the top of the paper and everything
    /// above the cut line is scrap; the straight bottom edge goes on a square line marked around the pipe body.
    /// `curve.y` grows away from the end being cut (towards the material that stays), so paper y = top + y.
    static func wrap(_ curve: TemplateCurve, title: String, details: [String], below: Double = 1.5) -> TemplateDrawing {
        let h = CGFloat(curve.height)
        let top: CGFloat = 0.6
        let outline = curve.points.map { CGPoint(x: $0.x, y: top + $0.y) }
        let w = CGFloat(curve.width)
        let guides: [(x: CGFloat, label: String)] = [(0, "0°"), (w / 4, "90°"), (w / 2, "180°"), (3 * w / 4, "270°"), (w, "360°")]
        return TemplateDrawing(title: title, details: details,
                               size: CGSize(width: w, height: top + h + CGFloat(below)),
                               outline: outline, closed: false, verticalGuides: guides,
                               referenceEdgeY: top + h + CGFloat(below),
                               scrapNote: String(localized: "PIPE END ↑ — cut away everything above the line", bundle: .l10n),
                               edgeNote: String(localized: "Line this edge up with a square mark around the pipe", bundle: .l10n))
    }

    /// Hole outline on the header, centred on crossing centerlines.
    static func hole(_ pts: [CGPoint], title: String, details: [String], margin: CGFloat = 1) -> TemplateDrawing {
        let minX = pts.map(\.x).min() ?? 0, maxX = pts.map(\.x).max() ?? 0
        let minY = pts.map(\.y).min() ?? 0, maxY = pts.map(\.y).max() ?? 0
        let outline = pts.map { CGPoint(x: $0.x - minX + margin, y: $0.y - minY + margin) }
        let cx = -minX + margin
        let cy = (maxY + minY) / 2 - minY + margin
        return TemplateDrawing(title: title, details: details,
                               size: CGSize(width: maxX - minX + 2 * margin, height: maxY - minY + 2 * margin),
                               outline: outline, closed: true,
                               verticalGuides: [(cx, "℄")], horizontalGuides: [cy])
    }
}

/// Splits a drawing over as many pages as it needs, at exactly 1:1, with overlap and alignment marks.
struct TemplateTiler {
    let drawing: TemplateDrawing
    let pageContent: CGRect           // printable area on the page, points
    static let footer: CGFloat = 64   // points reserved at the bottom of each page
    static let overlap: CGFloat = 36  // half an inch repeated on neighbouring pages

    var area: CGRect { CGRect(x: pageContent.minX, y: pageContent.minY, width: pageContent.width, height: pageContent.height - TemplateTiler.footer) }

    var tiles: [CGPoint] {
        let ppi = TemplateDrawing.pointsPerInch
        let w = drawing.size.width * ppi, h = drawing.size.height * ppi
        let stepX = max(area.width - TemplateTiler.overlap, 36), stepY = max(area.height - TemplateTiler.overlap, 36)
        var out: [CGPoint] = []
        var y: CGFloat = 0
        repeat {
            var x: CGFloat = 0
            repeat { out.append(CGPoint(x: x, y: y)); x += stepX } while x < w - TemplateTiler.overlap
            y += stepY
        } while y < h - TemplateTiler.overlap
        return out
    }

    /// Template-space positions (points) where a new column / row of pages begins.
    var seamsX: [CGFloat] { Array(Set(tiles.map(\.x))).filter { $0 > 0 }.sorted() }
    var seamsY: [CGFloat] { Array(Set(tiles.map(\.y))).filter { $0 > 0 }.sorted() }

    func draw(tile index: Int, in ctx: CGContext) {
        let ppi = TemplateDrawing.pointsPerInch
        let t = tiles[index]
        let a = area
        ctx.saveGState()
        ctx.clip(to: a)
        ctx.translateBy(x: a.minX - t.x, y: a.minY - t.y)
        ctx.scaleBy(x: ppi, y: ppi)
        let lw = 1 / ppi
        // paper outline of the template
        ctx.setStrokeColor(UIColor(white: 0.55, alpha: 1).cgColor)
        ctx.setLineWidth(0.5 * lw)
        ctx.stroke(CGRect(origin: .zero, size: drawing.size))
        // guides
        ctx.setLineDash(phase: 0, lengths: [4 * lw, 4 * lw])
        for g in drawing.verticalGuides {
            ctx.move(to: CGPoint(x: g.x, y: 0)); ctx.addLine(to: CGPoint(x: g.x, y: drawing.size.height))
        }
        for y in drawing.horizontalGuides {
            ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: drawing.size.width, y: y))
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
        // the cut line
        ctx.setStrokeColor(UIColor.black.cgColor)
        ctx.setLineWidth(1.2 * lw)
        ctx.setLineJoin(.round)
        if let first = drawing.outline.first {
            ctx.move(to: first)
            for p in drawing.outline.dropFirst() { ctx.addLine(to: p) }
            if drawing.closed { ctx.closePath() }
            ctx.strokePath()
        }
        if let ry = drawing.referenceEdgeY {
            ctx.setLineWidth(1.2 * lw)
            ctx.move(to: CGPoint(x: 0, y: ry)); ctx.addLine(to: CGPoint(x: drawing.size.width, y: ry)); ctx.strokePath()
        }
        ctx.restoreGState()

        // guide labels (unscaled text), only those visible on this page
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedSystemFont(ofSize: 9, weight: .semibold), .foregroundColor: UIColor.darkGray]
        for g in drawing.verticalGuides {
            let px = a.minX - t.x + g.x * ppi
            if px >= a.minX - 1 && px <= a.maxX + 1 {
                (g.label as NSString).draw(at: CGPoint(x: px + 3, y: max(a.minY, a.minY - t.y) + 3), withAttributes: attrs)
            }
        }
        // instructions on the paper (only on pages that show that part of the strip)
        let note: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 8, weight: .semibold), .foregroundColor: UIColor.darkGray]
        if let n = drawing.scrapNote, t.y < 0.5 * ppi {
            (n as NSString).draw(at: CGPoint(x: a.minX + 40, y: a.minY - t.y + 0.12 * ppi), withAttributes: note)
        }
        if let n = drawing.edgeNote, let ry = drawing.referenceEdgeY {
            let py = a.minY - t.y + ry * ppi - 14
            if py > a.minY && py < a.maxY { (n as NSString).draw(at: CGPoint(x: a.minX + 40, y: py), withAttributes: note) }
        }
        // seam lines: where the next page starts, drawn on both pages so they can be overlapped exactly
        ctx.saveGState()
        ctx.clip(to: a)
        ctx.setStrokeColor(UIColor(red: 0.12, green: 0.44, blue: 0.66, alpha: 1).cgColor)
        ctx.setLineWidth(0.6)
        ctx.setLineDash(phase: 0, lengths: [6, 3])
        let seamAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 8), .foregroundColor: UIColor(red: 0.12, green: 0.44, blue: 0.66, alpha: 1)]
        for (k, sx) in seamsX.enumerated() {
            let px = a.minX - t.x + sx
            if px > a.minX && px < a.maxX {
                ctx.move(to: CGPoint(x: px, y: a.minY)); ctx.addLine(to: CGPoint(x: px, y: a.maxY))
                ("◆\(k + 1)" as NSString).draw(at: CGPoint(x: px + 2, y: a.maxY - 12), withAttributes: seamAttrs)
            }
        }
        for (k, sy) in seamsY.enumerated() {
            let py = a.minY - t.y + sy
            if py > a.minY && py < a.maxY {
                ctx.move(to: CGPoint(x: a.minX, y: py)); ctx.addLine(to: CGPoint(x: a.maxX, y: py))
                ("◆\(Character(UnicodeScalar(65 + k)!))" as NSString).draw(at: CGPoint(x: a.maxX - 16, y: py + 1), withAttributes: seamAttrs)
            }
        }
        ctx.strokePath()
        ctx.restoreGState()
        // overlap marks
        ctx.setStrokeColor(UIColor.gray.cgColor); ctx.setLineWidth(0.5)
        for corner in [CGPoint(x: a.minX, y: a.minY), CGPoint(x: a.maxX, y: a.minY), CGPoint(x: a.minX, y: a.maxY), CGPoint(x: a.maxX, y: a.maxY)] {
            ctx.move(to: CGPoint(x: corner.x - 8, y: corner.y)); ctx.addLine(to: CGPoint(x: corner.x + 8, y: corner.y))
            ctx.move(to: CGPoint(x: corner.x, y: corner.y - 8)); ctx.addLine(to: CGPoint(x: corner.x, y: corner.y + 8))
        }
        ctx.strokePath()
        drawFooter(index: index, in: ctx)
    }

    private func drawFooter(index: Int, in ctx: CGContext) {
        let ppi = TemplateDrawing.pointsPerInch
        let y0 = pageContent.maxY - TemplateTiler.footer + 8
        // 2-inch calibration ruler
        let x0 = pageContent.minX
        ctx.setStrokeColor(UIColor.black.cgColor); ctx.setLineWidth(0.8)
        ctx.move(to: CGPoint(x: x0, y: y0 + 14)); ctx.addLine(to: CGPoint(x: x0 + 2 * ppi, y: y0 + 14))
        for i in 0...16 {
            let x = x0 + CGFloat(i) * ppi / 8
            let tick: CGFloat = i % 8 == 0 ? 12 : (i % 4 == 0 ? 8 : 5)
            ctx.move(to: CGPoint(x: x, y: y0 + 14)); ctx.addLine(to: CGPoint(x: x, y: y0 + 14 - tick))
        }
        ctx.strokePath()
        let small: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 8), .foregroundColor: UIColor.black]
        let bold: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 9), .foregroundColor: UIColor.black]
        (String(localized: "Must measure exactly 2 in (50.8 mm). If not, print at 100% / Actual size.", bundle: .l10n) as NSString)
            .draw(in: CGRect(x: x0, y: y0 + 18, width: 2.6 * ppi, height: 30), withAttributes: small)
        let textX = x0 + 2.8 * ppi
        let w = pageContent.maxX - textX
        let pageLine = String(format: String(localized: "Page %lld of %lld", bundle: .l10n), index + 1, tiles.count)
        ("\(drawing.title) — \(pageLine)" as NSString).draw(in: CGRect(x: textX, y: y0, width: w, height: 14), withAttributes: bold)
        let joinHint = seamsX.isEmpty && seamsY.isEmpty ? "" : " · " + String(localized: "Overlap pages so the matching ◆ lines sit on top of each other.", bundle: .l10n)
        ((drawing.details.joined(separator: " · ") + joinHint) as NSString).draw(in: CGRect(x: textX, y: y0 + 14, width: w, height: 24), withAttributes: small)
        (String(localized: "Rootpass · Layout aid only — verify before cutting.", bundle: .l10n) as NSString)
            .draw(in: CGRect(x: textX, y: y0 + 38, width: w, height: 12), withAttributes: small)
    }
}

enum TemplateRenderer {
    /// Paper size by region: US/CA/MX/PH use Letter, everyone else A4. Landscape.
    static var paper: CGSize {
        let region = Locale.current.region?.identifier ?? "US"
        return ["US", "CA", "MX", "PH", "CL", "CO", "VE"].contains(region) ? CGSize(width: 792, height: 612) : CGSize(width: 842, height: 595)
    }

    /// How many sheets the template needs on this region's paper.
    static func pageCount(_ drawing: TemplateDrawing) -> Int {
        let page = CGRect(origin: .zero, size: paper)
        return TemplateTiler(drawing: drawing, pageContent: page.insetBy(dx: 36, dy: 36)).tiles.count
    }

    static func pdf(_ drawing: TemplateDrawing) -> Data {
        let page = CGRect(origin: .zero, size: paper)
        let tiler = TemplateTiler(drawing: drawing, pageContent: page.insetBy(dx: 36, dy: 36))
        let r = UIGraphicsPDFRenderer(bounds: page)
        return r.pdfData { c in
            for i in tiler.tiles.indices {
                c.beginPage()
                tiler.draw(tile: i, in: c.cgContext)
            }
        }
    }

    /// Writes the PDF to a temporary file named for sharing.
    static func pdfFile(_ drawing: TemplateDrawing, name: String) throws -> URL {
        let safe = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: "\"", with: "in")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe).pdf")
        try pdf(drawing).write(to: url, options: .atomic)
        return url
    }
}

/// Prints straight to the printer's printable area — no scaling, so the template stays 1:1.
final class TemplatePrintRenderer: UIPrintPageRenderer {
    let drawing: TemplateDrawing
    init(_ drawing: TemplateDrawing) {
        self.drawing = drawing
        super.init()
    }

    private var tiler: TemplateTiler { TemplateTiler(drawing: drawing, pageContent: printableRect.insetBy(dx: 6, dy: 6)) }

    override var numberOfPages: Int { printableRect.width > 100 ? tiler.tiles.count : 1 }

    override func drawPage(at pageIndex: Int, in printableRect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), pageIndex < tiler.tiles.count else { return }
        tiler.draw(tile: pageIndex, in: ctx)
    }

    @MainActor
    static func print(_ drawing: TemplateDrawing, jobName: String, completion: @escaping @MainActor (Bool) -> Void) {
        let pc = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.outputType = .general
        info.orientation = .landscape
        info.jobName = jobName
        pc.printInfo = info
        pc.printPageRenderer = TemplatePrintRenderer(drawing)
        pc.present(animated: true) { _, completed, _ in Task { @MainActor in completion(completed) } }
    }
}
