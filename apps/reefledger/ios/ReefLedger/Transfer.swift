import Foundation
import CryptoKit
import CommonCrypto
import Security

private struct Archive: Codable {
    let version: Int
    let salt: Data
    let payload: Data
    let sha256: Data
}

enum Backup {
    private static func key(_ pass: String, _ salt: Data) throws -> SymmetricKey {
        try check(pass.unicodeScalars.count >= 8 && salt.count == 16)
        var bytes = [UInt8](repeating: 0, count: 32)
        let result = pass.withCString { password in
            salt.withUnsafeBytes { buffer in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), password, pass.utf8.count,
                                      buffer.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                      CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600000, &bytes, 32)
            }
        }
        try check(result == kCCSuccess)
        return SymmetricKey(data: bytes)
    }

    static func export(_ book: Ledger, _ pass: String) throws -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        try check(SecRandomCopyBytes(kSecRandomDefault, 16, &bytes) == errSecSuccess)
        let salt = Data(bytes)
        let raw = try JSONEncoder().encode(book.checked())
        guard let data = try AES.GCM.seal(raw, using: key(pass, salt)).combined else { throw LedgerError.invalid }
        return try JSONEncoder().encode(Archive(version: 1, salt: salt, payload: data, sha256: Data(SHA256.hash(data: data))))
    }

    static func preview(_ input: Data, _ pass: String) throws -> Ledger {
        let a = try JSONDecoder().decode(Archive.self, from: input)
        try check(a.version == 1 && a.sha256 == Data(SHA256.hash(data: a.payload)))
        let raw = try AES.GCM.open(AES.GCM.SealedBox(combined: a.payload), using: key(pass, a.salt))
        return try JSONDecoder().decode(Ledger.self, from: raw).checked()
    }
}

enum CSV {
    private static let columns = ["type","id","tank","name","liters","gal","sg","fahrenheit",
        "light","skimmer","pump","doser","epoch_ms","note","sample","ppt","celsius","Alk","Ca","Mg","NO3","PO4","pH","percent"]
    private static let keys = parameters + ["%"]
    private static func bit(_ b: Bool) -> String { b ? "1" : "0" }
    private static func flag(_ s: String) throws -> Bool {
        try check(s == "0" || s == "1")
        return s == "1"
    }

    static func export(_ book: Ledger) -> String {
        var output = ""
        func row(_ fields: [String]) {
            output += fields.map { s -> String in
                var safe = s
                if let first = s.unicodeScalars.first, "=+-@'\t\r\n ".unicodeScalars.contains(first), Double(s) == nil {
                    safe = "'" + s
                }
                return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }.joined(separator: ",") + "\r\n"
        }
        row(columns)
        for t in book.tanks {
            let fields = ["tank", t.id, "", t.name, String(t.volume), bit(t.gal), bit(t.useSG), bit(t.fahrenheit)]
            row(fields + t.hardware + Array(repeating: "", count: 12))
        }
        for e in book.entries {
            var fields = [e.kind, e.id, e.tank] + Array(repeating: "", count: 9)
            fields += [String(e.time), e.note, bit(e.sample)]
            row(fields + keys.map { k in e.values[k].map { String($0) } ?? "" })
        }
        return output
    }

    static func preview(_ text: String) throws -> Ledger {
        var book = Ledger(tanks: [])
        var header = true, quoted = false, closed = false
        var row = [String](), field = ""
        let source = Array((text + "\n").unicodeScalars)
        var i = source.first == "\u{FEFF}" ? 1 : 0
        while i < source.count {
            let c = source[i]
            i += 1
            if quoted {
                if c != "\"" { field.unicodeScalars.append(c) }
                else if i < source.count && source[i] == "\"" { field.append("\""); i += 1 }
                else { quoted = false; closed = true }
            } else if c == "," || c == "\n" || c == "\r" {
                row.append(field.hasPrefix("'") ? String(field.dropFirst()) : field)
                field = ""
                closed = false
                if c == "," { continue }
                if row == [""] { row = []; continue }
                try check(row.count == columns.count)
                if header {
                    try check(row == columns)
                    header = false
                } else if row[0] == "tank" {
                    try check(row[2].isEmpty && row.dropFirst(12).allSatisfy(\.isEmpty))
                    guard let volume = Double(row[4]) else { throw LedgerError.invalid }
                    let tank = try Tank(id: row[1], name: row[3], volume: volume, gal: flag(row[5]),
                                        useSG: flag(row[6]), fahrenheit: flag(row[7]), hardware: Array(row[8...11]))
                    book.tanks.append(tank)
                } else {
                    try check(row[3...11].allSatisfy(\.isEmpty))
                    guard let time = Int64(row[12]) else { throw LedgerError.invalid }
                    var values = [String: Double]()
                    for (key, value) in zip(keys, row.dropFirst(15)) where !value.isEmpty {
                        guard let n = Double(value) else { throw LedgerError.invalid }
                        values[key] = n
                    }
                    book.entries.append(try Entry(id: row[1], tank: row[2], time: time, kind: row[0],
                                                  values: values, note: row[13], sample: flag(row[14])))
                }
                row = []
            } else {
                try check(!closed)
                if c == "\"" { try check(field.isEmpty); quoted = true }
                else { field.unicodeScalars.append(c) }
            }
        }
        try check(!header && !quoted)
        return try book.checked()
    }
}
