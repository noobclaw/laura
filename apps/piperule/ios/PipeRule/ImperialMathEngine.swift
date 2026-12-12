import Foundation

enum Invalid: Error { case input }

struct Fraction {
    let n, d: Decimal
    init(_ n: Decimal, _ d: Decimal = 1) throws {
        guard d != 0, !n.isNaN, !d.isNaN else { throw Invalid.input }
        self.n = d < 0 ? -n : n
        self.d = abs(d)
    }
    var value: Double { NSDecimalNumber(decimal: n / d).doubleValue }
    func apply(_ op: String, _ b: Fraction) throws -> Fraction {
        switch op {
        case "+": return try Fraction(n*b.d + b.n*d, d*b.d)
        case "−": return try Fraction(n*b.d - b.n*d, d*b.d)
        case "×": return try Fraction(n*b.n, d*b.d)
        case "÷", "/": return try Fraction(n*b.d, d*b.n)
        default: throw Invalid.input
        }
    }
    func rounded(_ scale: Int) -> Double {
        var ticks = n * Decimal(scale) / d
        var result = Decimal()
        NSDecimalRound(&result, &ticks, 0, .plain)
        return NSDecimalNumber(decimal: result).doubleValue / Double(scale)
    }
}

enum ImperialMathEngine {
    static func parse(_ raw: String) throws -> Fraction {
        var s = raw.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "−", with: "-")
        let sign: Decimal = s.first == "-" ? -1 : 1
        if sign < 0 { s.removeFirst() }
        guard !s.isEmpty, s.count <= 18 else { throw Invalid.input }
        func number(_ token: Substring, integer: Bool = false) throws -> Decimal {
            guard !token.isEmpty, token.first != ".", token.last != ".",
                  token.allSatisfy({ $0.isNumber || $0 == "." }),
                  token.filter({ $0 == "." }).count <= (integer ? 0 : 1),
                  let result = Decimal(string: String(token), locale: Locale(identifier: "en_US_POSIX"))
            else { throw Invalid.input }
            return result
        }
        var base: Decimal = 0
        if let i = s.firstIndex(of: "'") {
            base = try number(s[..<i]) * 12
            s.removeSubrange(...i)
        }
        let hasInches = s.contains("\"")
        if let i = s.firstIndex(of: "\"") {
            base += try number(s[..<i])
            s.removeSubrange(...i)
        }
        if let i = s.firstIndex(of: "/") {
            let top = try number(s[..<i], integer: true)
            let bottom = try number(s[s.index(after:i)...], integer: true)
            return try Fraction(sign*(base*bottom+top), bottom)
        }
        if !s.isEmpty {
            guard !hasInches else { throw Invalid.input }
            base += try number(s[...])
        }
        return try Fraction(sign * base)
    }
    static func round(_ x: Double, _ d: Int) -> Double {
        (x * Double(d)).rounded() / Double(d)
    }
    // Keep half-tenths exact until the tie has been resolved.
    static func mm(_ x: Double, _ d: Int) -> Double { (round(x,d)*254).rounded()/10 }
    static func format(_ x: Double, _ d: Int, _ feet: Bool = true) -> String {
        guard x.isFinite, abs(x) < 1e14 else { return "—" }
        let ticks = Int((abs(x)*Double(d)).rounded())
        let ft = feet ? ticks/(12*d) : 0
        let whole = ticks/d - ft*12
        var top = ticks%d, den = d
        while top > 0 && top%2 == 0 { top /= 2; den /= 2 }
        var result = ticks > 0 && x < 0 ? "−" : ""
        if ft > 0 { result += "\(ft)′ " }
        if whole > 0 || top == 0 { result += "\(whole)" }
        if top > 0 { result += (whole > 0 ? "-" : "") + "\(top)/\(den)" }
        return result + "″"
    }
}
extension Double {
    func fixed(_ digits: Int = 1) -> String { String(format: "%.*f", locale: Locale(identifier:"en_US_POSIX"), digits, self) }
}
