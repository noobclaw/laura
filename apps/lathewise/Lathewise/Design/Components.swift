import SwiftUI
import UIKit

/// Numeric input bound to an optional Double. Empty = "not given" (lets the solver work it out).
/// Accepts "-", "." and "," as decimal separator. Unreadable text is flagged, never silently kept.
struct NumField: View {
    let title: LocalizedStringKey
    @Binding var value: Double?
    var placeholder: String = ""
    var allowEmpty = true
    var allowNegative = true
    var id: String
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 11)).foregroundStyle(Theme.sub).lineLimit(1).minimumScaleFactor(0.7)
            TextField(placeholder, text: $text)
                .font(.system(size: 21, weight: .medium, design: .monospaced))
                .foregroundStyle(invalid ? Theme.warn : Theme.ink)
                .keyboardType(allowNegative ? .numbersAndPunctuation : .decimalPad)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focused)
                .accessibilityIdentifier(id)
                .onChange(of: text) { _, new in
                    if new.trimmingCharacters(in: .whitespaces).isEmpty {
                        if allowEmpty { value = nil }
                    } else if let v = NumField.parse(new), allowNegative || v >= 0 {
                        value = v
                    }
                }
                .onSubmit { focused = false }
                .onChange(of: value) { _, v in
                    if !focused, NumField.parse(text) != v { text = NumField.text(v) }
                }
        }
        .padding(.horizontal, focused || invalid ? 11 : 12).padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(focused ? Theme.surface : Theme.field, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rField, style: .continuous)
            .strokeBorder(invalid ? Theme.warn : (focused ? Theme.accent : Theme.hairline),
                          style: StrokeStyle(lineWidth: focused || invalid ? 2 : 1, dash: invalid ? [5, 3] : [])))
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .animation(Theme.press, value: focused)
        .onAppear { if text.isEmpty { text = NumField.text(value) } }
    }

    private var invalid: Bool {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return !allowEmpty }
        guard let v = NumField.parse(t) else { return true }
        return !allowNegative && v < 0
    }

    static func parse(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "−", with: "-")
        guard !t.isEmpty, t.count <= 16, Set(t).isSubset(of: Set("0123456789.-")) else { return nil }
        guard let v = Double(t), v.isFinite, abs(v) < 1e6 else { return nil }
        return v
    }

    static func text(_ v: Double?) -> String {
        guard let v else { return "" }
        var s = String(format: "%.4f", v)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s == "-0" ? "0" : s
    }
}

/// Non-optional convenience wrapper.
struct ReqField: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    var allowNegative = true
    var id: String
    var body: some View {
        NumField(title: title, value: Binding(get: { value }, set: { if let v = $0 { value = v } }),
                 allowEmpty: false, allowNegative: allowNegative, id: id)
    }
}

/// Segmented chips for small enums.
struct Chips<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> Text
    var id: String

    var body: some View {
        Group {
            if options.count <= 3 {
                // Segmented: field base, selected segment on the surface (tokens: segment H44).
                HStack(spacing: 4) {
                    ForEach(options, id: \.self) { o in
                        let on = selection == o
                        Button { Haptics.select(); selection = o } label: {
                            label(o)
                                .font(.system(size: 15, weight: on ? .semibold : .medium))
                                .lineLimit(1).minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .foregroundStyle(on ? Theme.ink : Theme.sub)
                                .background(on ? Theme.surface : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .shadow(color: on ? Color.black.opacity(0.07) : .clear, radius: 1.5, y: 1)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("\(id)-\(String(describing: o))")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(4)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(options, id: \.self) { o in
                        let on = selection == o
                        Button { Haptics.select(); selection = o } label: {
                            label(o)
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1).fixedSize()
                                .padding(.horizontal, 14).frame(minHeight: 40)
                                .foregroundStyle(on ? Theme.accentInk : Theme.ink)
                                .background(on ? Theme.accentSoft : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: Theme.rField, style: .continuous)
                                    .strokeBorder(on ? Theme.accent : Theme.hairline, lineWidth: on ? 1.5 : 1))
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("\(id)-\(String(describing: o))")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }
}

/// Label + monospaced value line.
struct ValueRow: View {
    let title: LocalizedStringKey
    let value: String
    var emphasized = false
    var id: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.subheadline).foregroundStyle(Theme.sub)
            Spacer(minLength: 8)
            Text(verbatim: value)
                .font(Theme.number(emphasized ? 22 : 17))
                .foregroundStyle(emphasized ? Theme.accent : Theme.ink)
                .contentTransition(.numericText())
                .accessibilityIdentifier(id ?? "")
        }
        .padding(.vertical, 3)
    }
}

struct SectionTitle: View {
    let title: LocalizedStringKey
    var body: some View {
        Text(title).font(.footnote.weight(.bold)).foregroundStyle(Theme.sub).textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, Theme.s2)
    }
}

/// Error / warning line.
struct Notice: View {
    let text: String
    var warning = true
    var body: some View {
        Label { Text(verbatim: text) } icon: { Image(systemName: warning ? "exclamationmark.triangle.fill" : "info.circle") }
            .font(.footnote)
            .foregroundStyle(warning ? Theme.warn : Theme.sub)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(warning ? "notice-warning" : "notice-info")
    }
}

/// A program listing with copy and share.
struct ProgramView: View {
    let lines: [String]
    var title: LocalizedStringKey = "Program"
    var name: String = ""
    @State private var copied = false
    @State private var sharing = false
    @State private var editing = false

    var body: some View {
        Plate {
            VStack(alignment: .leading, spacing: Theme.s2) {
                HStack {
                    Text(title).font(.headline).foregroundStyle(Theme.ink)
                    Spacer()
                    Button {
                        UIPasteboard.general.string = lines.joined(separator: "\n")
                        Haptics.success(); copied = true
                    } label: { Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") }
                        .font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("program-copy")
                    Button { editing = true } label: { Image(systemName: "square.and.pencil") }
                        .accessibilityLabel(Text("Edit"))
                        .accessibilityIdentifier("program-edit")
                    Button { sharing = true } label: { Image(systemName: "square.and.arrow.up") }
                        .accessibilityLabel(Text("Share"))
                        .accessibilityIdentifier("program-share")
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(verbatim: String(format: "%02d", i + 1))
                                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.chalkDim.opacity(0.7))
                                    .frame(width: 22, alignment: .trailing)
                                    .accessibilityHidden(true)
                                ProgramLine(text: l)
                            }
                        }
                    }
                    .textSelection(.enabled)
                    .padding(12)
                }
                .background(Theme.plate, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                .accessibilityIdentifier("program-text")
                Text("Check every program on your control (dry run or single block) before cutting.")
                    .font(.caption).foregroundStyle(Theme.sub)
            }
        }
        .sheet(isPresented: $sharing) { ActivitySheet(items: [lines.joined(separator: "\n")]) }
        .fullScreenCover(isPresented: $editing) {
            ProgramEditorView(text: lines.joined(separator: "\n"), name: name)
        }
    }
}

/// One NC block, coloured like a control screen: G/M/T words teal, values chalk, N numbers and comments dim.
struct ProgramLine: View {
    let text: String
    var body: some View {
        Text(styled).font(.system(size: 13.5, design: .monospaced))
    }
    private var styled: AttributedString {
        var out = AttributedString()
        for (i, word) in text.split(separator: " ", omittingEmptySubsequences: false).enumerated() {
            var w = AttributedString((i > 0 ? " " : "") + word)
            let c = word.first
            if c == "(" || text.hasPrefix("(") || c == "%" || c == "N" { w.foregroundColor = Theme.chalkDim }
            else if c == "G" || c == "M" || c == "T" { w.foregroundColor = Theme.tealOnPlate }
            else { w.foregroundColor = Theme.chalk }
            out += w
        }
        return out
    }
}

struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

/// Small pill marking a Pro-only control.
struct ProBadge: View {
    var body: some View {
        Text(verbatim: "PRO").font(.caption2.weight(.heavy)).foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Theme.accent, in: Capsule())
    }
}
