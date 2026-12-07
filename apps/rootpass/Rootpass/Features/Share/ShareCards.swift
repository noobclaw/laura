import SwiftUI
import UIKit

struct ShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
    let title: String
}

/// 1080×1350 result cards: plate-dark, the drawing plus the numbers a partner needs.
@MainActor
enum ShareCards {
    static let size = CGSize(width: 360, height: 450)   // rendered at 3x

    static func render<V: View>(_ view: V) -> UIImage {
        let r = ImageRenderer(content: view.frame(width: size.width, height: size.height).environment(\.colorScheme, .dark))
        r.scale = 3
        return r.uiImage ?? UIImage()
    }

    static func result(title: String, rows: [(String, String)], highlight: Int) -> ShareItem {
        ShareItem(image: render(ResultCard(title: title, rows: rows, highlight: highlight)), title: title)
    }

    static func template(title: String, details: [String], curve: TemplateCurve, depth: String, wrap: String) -> ShareItem {
        let rows = [(String(localized: "Deepest point of the cut", bundle: .l10n), depth),
                    (String(localized: "Wrap length (circumference)", bundle: .l10n), wrap)]
        return ShareItem(image: render(DrawingCard(title: title, details: details, rows: rows) {
            TemplatePreview(curve: curve)
        }), title: title)
    }

    static func hole(title: String, details: [String], points: [CGPoint]) -> ShareItem {
        ShareItem(image: render(DrawingCard(title: title, details: details, rows: []) { HolePreview(points: points) }), title: title)
    }
}

private struct CardFrame<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: title.uppercased())
                .font(.system(size: 13, weight: .heavy)).tracking(1.6)
                .foregroundStyle(Color(hex: 0x4DB0F0))
            content
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Circle().stroke(Color(hex: 0x4DB0F0), lineWidth: 3).frame(width: 14, height: 14)
                Text(verbatim: "Rootpass").font(.system(size: 15, weight: .bold)).foregroundStyle(Color(hex: 0xE4E8EA))
                Spacer()
                Text("Pipe layout & templates").font(.system(size: 10)).foregroundStyle(Color(hex: 0x93A0AA))
            }
        }
        .padding(22)
        .background(
            ZStack {
                Color(hex: 0x15181B)
                Canvas { ctx, size in
                    var p = Path()
                    var x: CGFloat = -size.height
                    while x < size.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x + size.height, y: size.height)); x += 10 }
                    ctx.stroke(p, with: .color(Color(hex: 0x1B1F23)), lineWidth: 1)
                }
            }
        )
        .environment(\.colorScheme, .dark)
    }
}

private struct ResultCard: View {
    let title: String
    let rows: [(String, String)]
    let highlight: Int
    var body: some View {
        CardFrame(title: title) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: row.0).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color(hex: 0x93A0AA))
                        Text(verbatim: row.1)
                            .font(.system(size: i == highlight ? 40 : 22, weight: .semibold, design: .monospaced))
                            .foregroundStyle(i == highlight ? Color(hex: 0x4DB0F0) : Color(hex: 0xEDEFF0))
                            .minimumScaleFactor(0.5).lineLimit(1)
                    }
                }
            }
        }
    }
}

private struct DrawingCard<D: View>: View {
    let title: String
    let details: [String]
    let rows: [(String, String)]
    @ViewBuilder let drawing: D
    var body: some View {
        CardFrame(title: title) {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: details.joined(separator: " · ")).font(.system(size: 11)).foregroundStyle(Color(hex: 0xC5CDD3))
                drawing.frame(height: 200)
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack {
                        Text(verbatim: row.0).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color(hex: 0x93A0AA))
                        Spacer()
                        Text(verbatim: row.1).font(.system(size: 18, weight: .semibold, design: .monospaced)).foregroundStyle(Color(hex: 0xEDEFF0))
                    }
                }
            }
        }
    }
}

/// Preview + share button: the card is shown first, sharing is one tap.
struct ShareSheet: View {
    let item: ShareItem
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.s3) {
                Image(uiImage: item.image).resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
                    .padding(.horizontal, Theme.s4)
                    .accessibilityIdentifier("share-card")
                ShareLink(item: Image(uiImage: item.image), preview: SharePreview(item.title, image: Image(uiImage: item.image))) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(Theme.onAccent)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
                }
                .padding(.horizontal, Theme.s4)
                .accessibilityIdentifier("share-send")
            }
            .padding(.vertical, Theme.s3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.bg)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.accessibilityIdentifier("share-close") } }
        }
        .presentationDetents([.large])
    }
}

/// System share sheet for files (PDF templates).
struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
