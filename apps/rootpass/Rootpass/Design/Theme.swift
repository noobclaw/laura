import SwiftUI
import UIKit

/// Design tokens (PLAN §6.1, design-brief.md): "shop steel + soapstone".
/// Charcoal plate, soapstone-white line work, one arc-blue accent (hue 205°). Numbers are monospaced.
enum Theme {
    static let bg = dyn(0xEEF1F3, 0x15181B)
    static let surface = dyn(0xFFFFFF, 0x1E2226)
    static let raised = dyn(0xE2E7EB, 0x272C31)
    static let ink = dyn(0x15181B, 0xEDEFF0)
    static let sub = dyn(0x5E6870, 0x93A0AA)
    static let hairline = dyn(0xD3DADF, 0x323940)
    static let accent = dyn(0x1F6FA8, 0x4DB0F0)
    static let accentSoft = dyn(0xDCEBF6, 0x17324A)
    static let soapstone = dyn(0x2B3238, 0xE4E8EA)       // line work in diagrams
    static let dim = dyn(0xA9B4BC, 0x56626C)             // construction lines
    static let warn = dyn(0xB4521E, 0xF0915A)
    static let onAccent = dyn(0xFFFFFF, 0x0E1114)

    static let rSmall: CGFloat = 6
    static let rCard: CGFloat = 14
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
            Label(title, systemImage: systemImage)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(Theme.onAccent)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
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
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 46)
                .foregroundStyle(Theme.accent)
                .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}
