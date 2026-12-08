import SwiftUI
import UIKit

/// Design tokens (PLAN §6.1, design-brief.md): "machine shop at night".
/// Steel-grey surfaces, a graphite drawing plate with chalk-white line work, one coolant-teal accent (hue ~173°).
enum Theme {
    static let bg = dyn(0xF2F4F4, 0x0F1214)
    static let surface = dyn(0xFFFFFF, 0x1B1F22)
    static let raised = dyn(0xE6ECEB, 0x252A2E)
    static let field = dyn(0xF4F7F6, 0x1F2427)          // input wells
    static let ink = dyn(0x121618, 0xECEFEF)
    static let sub = dyn(0x5A6669, 0x8F9DA1)
    static let hairline = dyn(0xDCE3E2, 0x2C3337)
    static let accent = dyn(0x0E8F80, 0x34D1BE)
    static let accentSoft = dyn(0xD7EFEB, 0x13332F)
    static let warn = dyn(0xB4521E, 0xF0915A)
    static let onAccent = dyn(0xFFFFFF, 0x07110F)
    // Drawing plate (always dark, like a CRT on the control)
    static let plate = Color(hex: 0x14191C)
    static let plateTop = Color(hex: 0x1C2427)
    static let plateGrid = Color(hex: 0x232A2F)
    static let chalk = Color(hex: 0xE6ECEA)
    static let chalkDim = Color(hex: 0x6E7C80)
    static let tool = Color(hex: 0xF4B04A)          // tool path / nose
    static let tealOnPlate = Color(hex: 0x34D1BE)

    static let rSmall: CGFloat = 6
    static let rCard: CGFloat = 18
    static let rField: CGFloat = 11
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
            .overlay(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous).stroke(Theme.hairline.opacity(0.7), lineWidth: 0.75))
            .shadow(color: .black.opacity(0.045), radius: 10, x: 0, y: 4)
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
                .background(
                    LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.86)], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.28), radius: 10, x: 0, y: 5)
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
