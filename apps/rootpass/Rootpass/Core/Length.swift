import Foundation

/// Lengths are stored as inches (Double). Parsing accepts the ways fitters write a measurement:
/// `8' 6 3/8"`, `8'6-3/8`, `6 3/8`, `102.375`, `3/8`, `5'`, `250mm`, `25cm`, `1.2m`.
enum Length {
    /// 10 miles. Anything larger is a typo, and formatting it as Int would overflow.
    static let maxInches = 633_600.0

    static func parse(_ raw: String) -> Double? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !s.isEmpty else { return nil }
        s = s.replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{201D}", with: "\"")
            .replacingOccurrences(of: "\u{2032}", with: "'")
            .replacingOccurrences(of: "\u{2033}", with: "\"")
            .replacingOccurrences(of: "\u{201C}", with: "\"")
            .replacingOccurrences(of: "\u{2018}", with: "'")
            .replacingOccurrences(of: ",", with: ".")
        // Plain field notation only: no exponents, hex or other letters slipping through Double().
        let allowed = Set("0123456789.'\" /-incm")
        guard s.allSatisfy({ allowed.contains($0) }) else { return nil }
        var sign = 1.0
        if s.hasPrefix("-") { sign = -1; s.removeFirst() }

        // Metric
        for (suffix, factor) in [("mm", 1 / 25.4), ("cm", 10 / 25.4), ("m", 1000 / 25.4)] where s.hasSuffix(suffix) {
            let num = s.dropLast(suffix.count).trimmingCharacters(in: .whitespaces)
            guard let v = Double(num), v.isFinite else { return nil }
            let total = sign * v * factor
            return abs(total) <= Length.maxInches ? total : nil
        }

        var feet = 0.0
        var rest = Substring(s)
        if let q = s.firstIndex(of: "'") {
            let f = s[..<q].trimmingCharacters(in: .whitespaces)
            guard let fv = Double(f), fv.isFinite else { return nil }
            feet = fv
            rest = s[s.index(after: q)...]
        }
        var inchPart = rest.replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "in", with: "")
            .trimmingCharacters(in: .whitespaces)
        // "6-3/8" → "6 3/8"; leading dash after feet ("8'-6") is a separator, not a sign
        if inchPart.hasPrefix("-") { inchPart.removeFirst() }
        inchPart = inchPart.replacingOccurrences(of: "-", with: " ")
        let tokens = inchPart.split(separator: " ").map(String.init)
        var inches = 0.0
        guard tokens.count <= 2 else { return nil }
        for t in tokens {
            if t.contains("/") {
                let p = t.split(separator: "/")
                guard p.count == 2, let n = Double(p[0]), let d = Double(p[1]), d != 0 else { return nil }
                inches += n / d
            } else {
                guard let v = Double(t), v.isFinite else { return nil }
                inches += v
            }
        }
        if tokens.isEmpty && !s.contains("'") { return nil }   // "in" or "\"" alone is not a length
        let total = sign * (feet * 12 + inches)
        return abs(total) <= Length.maxInches ? total : nil
    }

    /// Formats inches as feet-inch-fraction rounded to 1/denominator, e.g. `2' 9 15/16"`.
    static func format(_ inches: Double, denominator: Int = 16, showFeet: Bool = true) -> String {
        guard inches.isFinite, abs(inches) <= maxInches * 1_000 else { return "—" }
        let negative = inches < 0
        let units = Int((abs(inches) * Double(denominator)).rounded())
        var whole = units / denominator
        var num = units % denominator
        var den = denominator
        while num > 0 && num % 2 == 0 && den % 2 == 0 { num /= 2; den /= 2 }
        var feet = 0
        if showFeet && whole >= 12 { feet = whole / 12; whole %= 12 }
        var parts: [String] = []
        if feet > 0 { parts.append("\(feet)'") }
        if num > 0 {
            parts.append(whole > 0 ? "\(whole) \(num)/\(den)\"" : "\(num)/\(den)\"")
        } else if whole > 0 || feet == 0 {
            parts.append("\(whole)\"")
        }
        return (negative ? "-" : "") + parts.joined(separator: " ")
    }

    static func formatMetric(_ inches: Double) -> String {
        guard inches.isFinite else { return "—" }
        return String(format: "%.1f mm", inches * 25.4)
    }
}
