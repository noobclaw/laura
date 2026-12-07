import SwiftUI

/// A length input that accepts field notation (`8' 6 3/8"`, `6-3/8`, `250mm`).
/// Shows the parsed value underneath so the fitter can see what was understood.
struct LengthField: View {
    @Environment(AppModel.self) private var model
    let title: LocalizedStringKey
    @Binding var value: Double
    var id: String
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.label).foregroundStyle(Theme.sub).textCase(.uppercase)
            TextField("0", text: $text)
                .font(Theme.number(22))
                .foregroundStyle(Theme.ink)
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focused)
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(Theme.raised, in: RoundedRectangle(cornerRadius: Theme.rSmall, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rSmall, style: .continuous)
                    .stroke(focused ? Theme.accent : .clear, lineWidth: 1.5))
                .accessibilityIdentifier(id)
                .onChange(of: text) { _, new in
                    if let v = Length.parse(new), v >= 0 { value = v }
                }
                .onSubmit { focused = false }
                .onChange(of: value) { _, v in
                    // Keep the text in step when the value changes from elsewhere (Settings, "Make template").
                    if !focused, Length.parse(text) != v { text = LengthField.text(for: v) }
                }
            Text(invalid ? String(localized: "Type like 8' 6 3/8\" or 250mm", bundle: .l10n) : model.format(value))
                .font(.caption.monospacedDigit())
                .foregroundStyle(invalid ? Theme.warn : Theme.sub)
                .accessibilityIdentifier(id + "-parsed")
        }
        .onAppear { if text.isEmpty { text = LengthField.text(for: value) } }
    }

    /// Negative or unreadable input is flagged instead of silently keeping the old value.
    private var invalid: Bool {
        guard !text.isEmpty else { return false }
        guard let v = Length.parse(text) else { return true }
        return v < 0
    }

    static func text(for v: Double) -> String {
        Length.format(v, denominator: 64, showFeet: false).replacingOccurrences(of: "\"", with: "")
    }
}

/// Standard fitting angles as chips plus a free entry.
struct AnglePicker: View {
    let title: LocalizedStringKey
    @Binding var angle: Double
    var options: [Double] = [11.25, 22.5, 30, 45, 60, 90]
    var id: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.label).foregroundStyle(Theme.sub).textCase(.uppercase)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(options, id: \.self) { a in
                        Button {
                            Haptics.select(); angle = a
                        } label: {
                            Text(AnglePicker.label(a))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .padding(.horizontal, 12).frame(minHeight: 40)
                                .foregroundStyle(angle == a ? Theme.onAccent : Theme.ink)
                                .background(angle == a ? Theme.accent : Theme.raised, in: Capsule())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("\(id)-\(AnglePicker.label(a))")
                    }
                    Stepper(value: $angle, in: 1...90, step: 0.5) {
                        Text(AnglePicker.label(angle)).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.sub)
                    }
                    .fixedSize()
                    .accessibilityIdentifier("\(id)-stepper")
                }
            }
        }
    }

    static func label(_ a: Double) -> String {
        a == a.rounded() ? "\(Int(a))°" : String(format: "%g°", a)
    }
}

/// One result line: label on the left, big monospaced value on the right.
struct ResultRow: View {
    @Environment(AppModel.self) private var model
    let title: LocalizedStringKey
    let inches: Double?
    var degrees: Double? = nil
    var emphasized = false
    var id: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.subheadline).foregroundStyle(Theme.sub)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text(valueText)
                    .font(Theme.number(emphasized ? 28 : 20))
                    .foregroundStyle(emphasized ? Theme.accent : Theme.ink)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier(id)
                if model.showMetric, let inches {
                    Text(Length.formatMetric(inches)).font(.caption.monospacedDigit()).foregroundStyle(Theme.sub)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var valueText: String {
        if let degrees { return String(format: "%.2f°", degrees) }
        guard let inches else { return "—" }
        return model.format(inches)
    }
}

/// Pipe size picker (NPS) with Pro lock on the large sizes.
struct SizePicker: View {
    @Environment(AppModel.self) private var model
    let title: LocalizedStringKey
    @Binding var size: PipeSize
    var id: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.label).foregroundStyle(Theme.sub).textCase(.uppercase)
            Menu {
                ForEach(PipeData.sizes) { s in
                    Button {
                        if model.limits.canUse(size: s) { size = s } else { model.paywall = .pipeData }
                    } label: {
                        if model.limits.canUse(size: s) {
                            Text(verbatim: "\(s.nps)\"  ·  \(String(localized: "OD", bundle: .l10n)) \(String(format: "%.3f", s.od))\"")
                        } else {
                            Label { Text(verbatim: "\(s.nps)\"  ·  Pro") } icon: { Image(systemName: "lock") }
                        }
                    }
                }
            } label: {
                HStack {
                    Text(verbatim: "\(size.nps)\"").font(Theme.number(20)).foregroundStyle(Theme.ink)
                    Text(verbatim: "\(String(localized: "OD", bundle: .l10n)) \(String(format: "%.3f", size.od))\"").font(.caption.monospacedDigit()).foregroundStyle(Theme.sub)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").foregroundStyle(Theme.sub)
                }
                .padding(.horizontal, 12).frame(minHeight: 48)
                .background(Theme.raised, in: RoundedRectangle(cornerRadius: Theme.rSmall, style: .continuous))
            }
            .accessibilityIdentifier(id)
        }
    }
}
