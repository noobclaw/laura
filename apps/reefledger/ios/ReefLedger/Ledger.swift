import Foundation

let parameters = ["salt", "temp", "Alk", "Ca", "Mg", "NO3", "PO4", "pH"]
let modes = ["tests", "water", "addition", "equipment"]
let gear = ["light", "skimmer", "pump", "doser"]
let day: Int64 = 86400000
func millis(_ date: Date = Date()) -> Int64 { Int64(date.timeIntervalSince1970 * 1000) }
func instant(_ time: Int64) -> Date { Date(timeIntervalSince1970: Double(time) / 1000) }
func canAdd(_ count: Int, _ pro: Bool) -> Bool { pro || count < 2 }
func liters(_ gal: Double) -> Double { gal * 3.785411784 }
func gallons(_ l: Double) -> Double { l / 3.785411784 }

// UNESCO EOS-80 at atmospheric pressure, SG 25/25 °C.
func sg(_ ppt: Double) -> Double {
    1 + ppt * (0.7592382734375 - 0.004202035 * sqrt(ppt) + 0.00048314 * ppt) / 997.0479575078125
}
func ppt(_ value: Double) throws -> Double {
    try check((1...sg(100)).contains(value))
    var low = 0.0, high = 100.0
    for _ in 0..<64 {
        let x = (low + high) / 2
        if sg(x) < value { low = x } else { high = x }
    }
    return low
}
enum LedgerError: Error { case invalid }
func check(_ condition: Bool) throws { if !condition { throw LedgerError.invalid } }
extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
func number(_ s: String) throws -> Double {
    let str = s.clean.replacingOccurrences(of: ",", with: ".")
    guard str.range(of: #"^-?(?:\d+\.?\d*|\.\d+)$"#, options: .regularExpression) != nil,
          let n = Double(str), n.isFinite else { throw LedgerError.invalid }
    return n
}

struct Tank: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var name = ""
    var volume = 0.0
    var gal = true
    var useSG = true
    var fahrenheit = true
    var hardware = Array(repeating: "", count: 4)

    func unit(_ key: String) -> String {
        switch key {
        case "volume": return gal ? "gal" : "L"
        case "salt": return useSG ? "SG" : "ppt"
        case "temp": return fahrenheit ? "°F" : "°C"
        case "Alk": return "dKH"
        case "pH": return ""
        default: return "ppm"
        }
    }
    func display(_ k: String, _ n: Double) -> Double {
        if k == "volume" && gal { return gallons(n) }
        if k == "salt" && useSG { return sg(n) }
        if k == "temp" && fahrenheit { return n * 1.8 + 32 }
        return n
    }
    func canonical(_ k: String, _ n: Double) throws -> Double {
        if k == "volume" && gal { return liters(n) }
        if k == "salt" && useSG { return try ppt(n) }
        if k == "temp" && fahrenheit { return (n - 32) / 1.8 }
        return n
    }
}

struct Entry: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var tank: String
    var time: Int64
    var kind = "tests"
    var values: [String: Double] = [:]
    var note = ""
    var sample = false
}
struct Draft {
    var tank: String
    var fields: [String: String] = [:]
    var note = ""
}
struct Session {
    let next: Ledger
    let duplicates: Set<String>
}

struct Ledger: Codable, Equatable {
    var tanks: [Tank]
    var entries: [Entry] = []

    func checked() throws -> Ledger {
        let ids = Set(tanks.map(\.id))
        try check(ids.count == tanks.count && Set(entries.map(\.id)).count == entries.count)
        for t in tanks {
            try check(!t.id.clean.isEmpty && t.id.utf16.count <= 64 && !t.name.clean.isEmpty && t.name.utf16.count <= 100)
            try check(t.volume > 0 && t.volume <= 1e9 && t.hardware.count == 4)
            try check(t.hardware.allSatisfy { $0.utf16.count <= 200 })
        }
        for e in entries {
            try check(!e.id.clean.isEmpty && e.id.utf16.count <= 64 && ids.contains(e.tank) && (1...253402300799999).contains(e.time))
            try check(modes.contains(e.kind) && e.note.utf16.count <= 500)
            switch e.kind {
            case "tests": try check(!e.values.isEmpty && e.values.keys.allSatisfy { parameters.contains($0) })
            case "water": try check(e.values.count == 1 && (e.values["%"] ?? 0) > 0)
            default: try check(!e.note.clean.isEmpty && e.values.isEmpty)
            }
            for (k, v) in e.values {
                let bounds: ClosedRange<Double>
                switch k {
                case "pH": bounds = 0...14
                case "temp": bounds = -50...100
                case "salt", "%": bounds = 0...100
                default: bounds = 0...1e6
                }
                try check(bounds.contains(v))
            }
        }
        return self
    }

    func put(_ t: Tank, pro: Bool) throws -> Ledger {
        var copy = self
        if let index = tanks.firstIndex(where: { $0.id == t.id }) {
            copy.tanks[index] = t
        } else {
            try check(canAdd(tanks.count, pro))
            copy.tanks.append(t)
        }
        return try copy.checked()
    }

    func remove(_ id: String) -> Ledger {
        Ledger(tanks: tanks.filter { $0.id != id }, entries: entries.filter { $0.tank != id })
    }

    func latest(_ id: String, _ key: String) -> Double? {
        entries.reversed().lazy.filter { $0.tank == id && $0.values[key] != nil }.max { $0.time < $1.time }?.values[key]
    }

    func session(_ drafts: [Draft], kind: String, at: Int64, pro: Bool) throws -> Session {
        try check(!drafts.isEmpty && (pro || drafts.count == 1) && Set(drafts.map(\.tank)).count == drafts.count)
        var copy = self
        var warnings = Set<String>()
        for d in drafts {
            guard let t = tanks.first(where: { $0.id == d.tank }) else { throw LedgerError.invalid }
            var values = [String: Double]()
            for (k, value) in d.fields where !value.clean.isEmpty {
                values[k] = try t.canonical(k, number(value))
            }
            for old in entries where old.tank == t.id && !old.sample && abs(old.time - at) < 900000 {
                for k in values.keys where old.values[k] != nil { warnings.insert(t.name + " · " + k) }
            }
            copy.entries.append(Entry(tank: t.id, time: at, kind: kind, values: values, note: d.note.clean))
        }
        return Session(next: try copy.checked(), duplicates: warnings)
    }

    static func seed(_ now: Int64 = millis()) -> Ledger {
        let tanks = [
            Tank(name: "75g Mixed Reef", volume: liters(75), hardware: ["2 × Radion XR15","Reef Octopus 150","Vectra M2","DOS"]),
            Tank(name: "20g Frag Tank", volume: liters(20), hardware: ["AI Prime 16HD","Tunze 9001","Sicce 1.0","Kamoer X1"])
        ]
        var history = [Entry]()
        for (i, t) in tanks.enumerated() {
            for d in 0...28 {
                let x = Double(d)
                let alk = 8.4 - x * 0.01 + 0.11 * sin(x * 0.8)
                let po4 = 0.04 + x * 0.0009 + 0.008 * sin(x * 0.5)
                let values = [35 - Double(i), 25.6666666667, alk, 430, 1340, 4.2, po4, 8.2]
                history.append(Entry(tank: t.id, time: now - Int64(d+1)*day,
                                     values: Dictionary(uniqueKeysWithValues: zip(parameters, values)), sample: true))
            }
            history.append(Entry(tank: t.id, time: now - 19*day, kind: "water", values: ["%":15], sample: true))
            history.append(Entry(tank: t.id, time: now - 9*day, kind: "equipment", note: "GFO", sample: true))
        }
        return Ledger(tanks: tanks, entries: history)
    }
}
