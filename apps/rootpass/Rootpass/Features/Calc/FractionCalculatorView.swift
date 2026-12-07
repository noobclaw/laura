import Observation
import SwiftUI

/// Feet-inch-fraction calculator with big keys (gloves) and a paper tape.
@Observable
final class FractionCalculator {
    enum Op: String { case add = "+", sub = "−", mul = "×", div = "÷" }

    var entry = ""
    private(set) var accumulator: Double?
    private(set) var pending: Op?
    private(set) var tape: [String] = []
    private(set) var lastResult: Double?
    var error = false

    func key(_ k: String) {
        error = false
        if lastResult != nil && pending == nil && accumulator == nil { lastResult = nil }
        switch k {
        case "'", "\"":
            if !entry.contains(k) { entry += k + (k == "'" ? " " : "") }
        case "/":
            if !entry.hasSuffix("/") && !entry.isEmpty { entry += "/" }
        case "␣":
            if !entry.isEmpty && !entry.hasSuffix(" ") { entry += " " }
        default:
            entry += k
        }
    }

    func backspace() { if !entry.isEmpty { entry.removeLast() } }

    func clear() { entry = ""; accumulator = nil; pending = nil; lastResult = nil; error = false }

    /// The value currently being typed (lengths for +/−, plain numbers for ×/÷).
    private var entryValue: Double? { entry.isEmpty ? nil : Length.parse(entry) }

    func op(_ o: Op, denominator: Int) {
        let format = { Length.format($0, denominator: denominator) }
        if let v = entryValue {
            apply(v, format: format)
        } else if accumulator == nil, let r = lastResult {
            accumulator = r
        }
        guard accumulator != nil else { if !entry.isEmpty { error = true }; return }
        pending = o
        entry = ""
    }

    func equals(denominator: Int) {
        let format = { Length.format($0, denominator: denominator) }
        guard let v = entryValue else { if !entry.isEmpty { error = true }; return }
        apply(v, format: format)
        if let a = accumulator {
            tape.append("= " + format(a))
            lastResult = a
        }
        accumulator = nil; pending = nil; entry = ""
        if tape.count > 60 { tape.removeFirst(tape.count - 60) }
    }

    private func apply(_ v: Double, format: (Double) -> String) {
        guard let a = accumulator, let p = pending else {
            accumulator = v
            tape.append(format(v))
            return
        }
        let shown = (p == .mul || p == .div) ? String(format: "%g", v) : format(v)
        switch p {
        case .add: accumulator = a + v
        case .sub: accumulator = a - v
        case .mul: accumulator = a * v
        case .div:
            guard v != 0 else { error = true; return }
            accumulator = a / v
        }
        tape.append("\(p.rawValue) \(shown)")
    }
}

struct FractionCalculatorView: View {
    @Environment(AppModel.self) private var model
    @State private var calc = FractionCalculator()

    private let rows: [[String]] = [
        ["7", "8", "9", "÷"],
        ["4", "5", "6", "×"],
        ["1", "2", "3", "−"],
        ["0", ".", "/", "+"],
        ["'", "\"", "␣", "="],
    ]

    var body: some View {
        VStack(spacing: Theme.s3) {
            Plate {
                VStack(alignment: .trailing, spacing: 4) {
                    ScrollView {
                        VStack(alignment: .trailing, spacing: 2) {
                            ForEach(Array(calc.tape.suffix(6).enumerated()), id: \.offset) { _, line in
                                Text(verbatim: line).font(.footnote.monospaced()).foregroundStyle(Theme.sub)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .frame(height: 84)
                    .accessibilityIdentifier("calc-tape")
                    Text(verbatim: mainText)
                        .font(Theme.number(34)).foregroundStyle(calc.error ? Theme.warn : Theme.ink)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .accessibilityIdentifier("calc-display")
                    if model.showMetric, let v = calc.lastResult, calc.entry.isEmpty {
                        Text(Length.formatMetric(v)).font(.caption.monospacedDigit()).foregroundStyle(Theme.sub)
                    }
                }
            }
            VStack(spacing: 8) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(row, id: \.self) { k in keyButton(k) }
                    }
                }
                HStack(spacing: 8) {
                    wideButton("C", id: "calc-clear") { calc.clear() }
                    wideButton("⌫", id: "calc-back") { calc.backspace() }
                }
            }
        }
    }

    private var mainText: String {
        if calc.error { return String(localized: "Check the entry", bundle: .l10n) }
        if !calc.entry.isEmpty { return (calc.pendingSymbol.map { $0 + " " } ?? "") + calc.entry }
        if let a = calc.accumulator { return model.format(a) + (calc.pendingSymbol.map { " " + $0 } ?? "") }
        if let r = calc.lastResult { return model.format(r) }
        return "0\""
    }

    private func keyButton(_ k: String) -> some View {
        let isOp = ["÷", "×", "−", "+", "="].contains(k)
        return Button {
            Haptics.light()
            switch k {
            case "+": calc.op(.add, denominator: model.denominator)
            case "−": calc.op(.sub, denominator: model.denominator)
            case "×": calc.op(.mul, denominator: model.denominator)
            case "÷": calc.op(.div, denominator: model.denominator)
            case "=": calc.equals(denominator: model.denominator); model.noteCalculation()
            default: calc.key(k)
            }
        } label: {
            Text(verbatim: k == "␣" ? String(localized: "space", bundle: .l10n) : k)
                .font(k == "␣" ? .footnote.weight(.semibold) : Theme.number(24))
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(isOp ? Theme.onAccent : Theme.ink)
                .background(isOp ? Theme.accent : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rSmall, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rSmall, style: .continuous).stroke(Theme.hairline, lineWidth: isOp ? 0 : 1))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("key-\(k)")
    }

    private func wideButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button { Haptics.light(); action() } label: {
            Text(verbatim: title).font(Theme.number(20))
                .frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(Theme.ink)
                .background(Theme.raised, in: RoundedRectangle(cornerRadius: Theme.rSmall, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}

extension FractionCalculator {
    var pendingSymbol: String? { pending?.rawValue }
}
