import SwiftUI
import UIKit

/// Design tokens (PLAN §6.1, design-brief.md): "machine shop at night".
/// Steel-grey surfaces, a graphite drawing plate with chalk-white line work, one coolant-teal accent (hue ~173°).
enum Theme {
    // Colour tokens: design/ui/tokens.md (Codex, 2026-12-08).
    static let bg = dyn(0xF3F5F4, 0x101517)              // background
    static let surface = dyn(0xFFFFFF, 0x1C2427)
    static let field = dyn(0xF0F3F2, 0x252F33)           // inputs, segment base, notices
    static let raised = field
    static let ink = dyn(0x1A262A, 0xEDF3F0)
    static let sub = dyn(0x59676D, 0xADBBB9)             // secondary
    static let hairline = dyn(0xD8DFDC, 0x364448)        // separator
    static let accent = dyn(0x0E8F80, 0x34D1BE)
    static let accentInk = dyn(0x08665C, 0x34D1BE)       // small teal text and tool icons
    static let accentSoft = dyn(0xE1F2EE, 0x183D38)
    static let warn = dyn(0xB4521E, 0xF0915A)
    static let onAccent = dyn(0xFFFFFF, 0x102321)
    // Drawing plate (always dark, like a control screen)
    static let plate = Color(hex: 0x14191C)
    static let plateTop = Color(hex: 0x182023)
    static let plateGrid = Color(hex: 0x263235)
    static let chalk = Color(hex: 0xEDF3F0)
    static let chalkDim = Color(hex: 0xADBBB9)           // plateSecondary
    static let tool = Color(hex: 0xF4B04A)               // only for tool / roughing paths
    static let tealOnPlate = Color(hex: 0x34D1BE)        // tangent points, G words

    static let rSmall: CGFloat = 6
    static let rCard: CGFloat = 16
    static let rField: CGFloat = 10
    static let s1: CGFloat = 4, s2: CGFloat = 8, s3: CGFloat = 16, s4: CGFloat = 24, s5: CGFloat = 32

    static let press = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.14)
    static let medium = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.3)

    /// Big readout numbers.
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .rounded).monospacedDigit() }
    static let label = Font.system(.caption, design: .default).weight(.semibold)
    static let title = Font.system(.title2, design: .default).weight(.bold)

    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

enum Haptics {
    static func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Theme.press, value: configuration.isPressed)
    }
}

/// Plate card used everywhere.
struct Plate<Content: View>: View {
    var padding: CGFloat = Theme.s3
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
    }
}

/// Primary action button (arc blue).
struct PrimaryButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    var id: String
    let action: () -> Void
    var body: some View {
        Button(action: { Haptics.light(); action() }) {
            HStack(spacing: 10) {
                if systemImage == "lock" { Image(systemName: "lock.fill").font(.system(size: 16, weight: .bold)) }
                Text(title)
                if systemImage != "lock" { Image(systemName: "arrow.right").font(.system(size: 17, weight: .bold)) }
            }
            .font(.system(size: 19, weight: .bold))
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(Theme.onAccent)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}

struct SecondaryButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    var id: String
    let action: () -> Void
    var body: some View {
        Button(action: { Haptics.light(); action() }) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(Theme.ink)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rField, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}

/// Page header used instead of the large navigation title (tokens: pageTitle 26/34 Bold).
struct PageHeader: ViewModifier {
    let title: LocalizedStringKey
    var badge: Bool = false
    func body(content: Content) -> some View {
        content
            .navigationTitle(Text(title))                  // back-button label on pushed pages
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) }
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Text(title).font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.ink)
                            .fixedSize()
                        if badge {
                            Text("Lathewise").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.accentInk)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                    }
                    .accessibilityAddTraits(.isHeader)
                }
            }
    }
}

extension View {
    func pageHeader(_ title: LocalizedStringKey, badge: Bool = false) -> some View { modifier(PageHeader(title: title, badge: badge)) }
}

/// Wrapping row layout for chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing; row = max(row, s.height); maxX = max(maxX, x - spacing)
        }
        return CGSize(width: proposal.width ?? maxX, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; row = max(row, s.height)
        }
    }
}
