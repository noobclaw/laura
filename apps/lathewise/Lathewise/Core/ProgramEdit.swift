import Foundation

/// A program the user keeps and edits (Jobs tab).
struct SavedProgram: Codable, Equatable {
    var text: String
}

/// Text tools behind the program editor: renumbering and a pre-flight check.
enum ProgramEdit {
    struct Issue: Equatable, Identifiable {
        enum Kind: String { case nonASCII, parentheses, lowercase, missingTarget, duplicateN, noEnd, noDecimal, unknownLetter }
        var line: Int           // 1-based
        var kind: Kind
        var detail: String
        var id: String { "\(line)-\(kind.rawValue)-\(detail)" }
    }

    /// Code part of a block (comments in parentheses removed).
    static func code(_ line: String) -> String {
        var out = "", depth = 0
        for c in line {
            if c == "(" { depth += 1; continue }
            if c == ")" { depth = max(depth - 1, 0); continue }
            if depth == 0 { out.append(c) }
        }
        return out
    }

    /// Comment parts "( … )" of a block, in order.
    static func comments(_ line: String) -> String {
        var out = "", depth = 0
        for c in line {
            if c == "(" { depth += 1 }
            if depth > 0 { out.append(c) }
            if c == ")" { depth = max(depth - 1, 0) }
        }
        return out
    }

    /// Address words of a plain block, with or without spaces: "G71P5Q7" → ["G71", "P5", "Q7"].
    /// Macro blocks (#, [ or keywords) are split on spaces only.
    static func words(_ code: String) -> [String] {
        let u = code.uppercased()
        if u.contains("#") || u.contains("[") || u.contains("GOTO") || u.contains("WHILE") || u.contains("IF") {
            return u.split(separator: " ").map(String.init)
        }
        var out: [String] = [], cur = ""
        for c in u where c != " " && c != "\t" {
            if c.isLetter {
                if !cur.isEmpty { out.append(cur) }
                cur = String(c)
            } else {
                cur.append(c)
            }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }

    private static func nNumber(_ line: String) -> Int? {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.first == "N" || t.first == "n" else { return nil }
        let digits = t.dropFirst().prefix { $0.isNumber }
        return digits.isEmpty ? nil : Int(digits)
    }

    /// Renumbers blocks N10, N20, … keeping the P and Q references of G70–G73 pointing at the same blocks.
    /// `everyBlock`: also number blocks that had no N word (not "%", "O" lines or blank lines).
    static func renumber(_ text: String, start: Int = 10, step: Int = 10, everyBlock: Bool = false) -> String {
        var lines = text.components(separatedBy: "\n")
        var map: [Int: Int] = [:]
        var next = start
        for (i, raw) in lines.enumerated() {
            let t = raw.trimmingCharacters(in: .whitespaces)
            if t.isEmpty || t.hasPrefix("%") || t.hasPrefix("O") || t.hasPrefix("(") { continue }
            if let n = nNumber(t) {
                if map[n] == nil { map[n] = next }
                let rest = String(t.dropFirst().drop { $0.isNumber }).trimmingCharacters(in: .whitespaces)
                lines[i] = "N\(next)" + (rest.isEmpty ? "" : " " + rest)
                next += step
            } else if everyBlock {
                lines[i] = "N\(next) " + t
                next += step
            }
        }
        // Rewrite P/Q targets of the multiple repetitive cycles (spaced or not) and GOTO targets of macros.
        for (i, l) in lines.enumerated() {
            let c = code(l)
            let ws = words(c)
            if ws.contains(where: { ["G70", "G71", "G72", "G73"].contains($0) }), ws.contains(where: { $0.hasPrefix("P") }) {
                let mapped = ws.map { w -> String in
                    guard let head = w.first, head == "P" || head == "Q", let n = Int(w.dropFirst()), let m = map[n] else { return w }
                    return "\(head)\(m)"
                }
                let com = comments(l)
                lines[i] = mapped.joined(separator: " ") + (com.isEmpty ? "" : " " + com)
            } else if c.uppercased().contains("GOTO") {
                var parts = l.components(separatedBy: "GOTO")
                for k in 1..<parts.count {
                    let rest = parts[k]
                    let digits = rest.drop { $0 == " " }.prefix { $0.isNumber }
                    if let n = Int(digits), let m = map[n] {
                        let lead = rest.prefix { $0 == " " }
                        parts[k] = String(lead) + "\(m)" + String(rest.drop { $0 == " " }.dropFirst(digits.count))
                    }
                }
                lines[i] = parts.joined(separator: "GOTO")
            }
        }
        return lines.joined(separator: "\n")
    }

    static func check(_ text: String) -> [Issue] {
        let lines = text.components(separatedBy: "\n")
        var issues: [Issue] = []
        var seenN: [Int: Int] = [:]
        var allN = Set<Int>()
        for l in lines { if let n = nNumber(l) { allN.insert(n) } }
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-+#[]=*/ \t%:,")
        for (i, l) in lines.enumerated() {
            let no = i + 1
            if !l.unicodeScalars.allSatisfy({ $0.isASCII }) {
                issues.append(Issue(line: no, kind: .nonASCII, detail: l)); continue
            }
            let opens = l.filter { $0 == "(" }.count, closes = l.filter { $0 == ")" }.count
            if opens != closes { issues.append(Issue(line: no, kind: .parentheses, detail: l)) }
            let c = code(l)
            if c.contains(where: { $0.isLowercase }) {
                issues.append(Issue(line: no, kind: .lowercase, detail: l))
            }
            let upper = c.uppercased()
            let ws = words(c)
            if let bad = upper.first(where: { !allowed.contains($0) }) {
                issues.append(Issue(line: no, kind: .unknownLetter, detail: String(bad)))
            }
            if let n = nNumber(l) {
                if let first = seenN[n] { issues.append(Issue(line: no, kind: .duplicateN, detail: "N\(n) / \(first)")) } else { seenN[n] = no }
            }
            // P/Q of G70–G73 must exist as N numbers.
            if ws.contains(where: { ["G70", "G71", "G72", "G73"].contains($0) }), ws.contains(where: { $0.hasPrefix("P") }) {
                for w in ws where (w.first == "P" || w.first == "Q") {
                    if let n = Int(w.dropFirst()), !allN.contains(n) {
                        issues.append(Issue(line: no, kind: .missingTarget, detail: String(w)))
                    }
                }
            }
            // Coordinates without a decimal point read as µm on many controls (X20 = 0.020 mm).
            let isCycleCount = ws.contains(where: { ["G74", "G75", "G76"].contains($0) })
            if !upper.contains("#"), !upper.contains("[") {
                for w in ws {
                    guard let h = w.first, "XZUWIKR".contains(h) else { continue }
                    if isCycleCount && h == "R" { continue }
                    if ws.contains("G73") && h == "R" { continue }         // G73 R = number of passes
                    let v = w.dropFirst()
                    if !v.isEmpty, !v.contains("."), Int(v) != nil, Int(v) != 0 {
                        issues.append(Issue(line: no, kind: .noDecimal, detail: String(w)))
                    }
                }
            }
        }
        // Only whole programs (with % or an O number) need an end; snippets such as a macro block do not.
        let isProgram = lines.contains { let t = $0.trimmingCharacters(in: .whitespaces); return t.hasPrefix("%") || t.hasPrefix("O") }
        let tail = lines.map { code($0).uppercased() }.joined(separator: " ")
        if isProgram && !(tail.contains("M30") || tail.contains("M02") || tail.contains("M99")) {
            issues.append(Issue(line: lines.count, kind: .noEnd, detail: ""))
        }
        return issues
    }
}
