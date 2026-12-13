import Foundation

let keys = ["fc","ph","ta","ch","cya","salt","temp","tds","boron","volume"]
let limits: [Double] = [200,14,5000,10000,1000,100000,140,100000,500,10000000]
let defaults: [Double] = [2,7.8,90,320,70,3200,66,3200,0,15000]
func num(_ n: Double, _ digits: Int = 2) -> String {
    var s = String(format: "%.*f",digits,n)
    if digits > 0 {
        while s.last == "0" { s.removeLast() }
        if s.last == "." { s.removeLast() }
    }
    return s
}
func parse(_ s: String) -> Double? {
    guard let n = Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")), n.isFinite else { return nil }
    return n
}
func display(_ i: Int,_ n: Double,_ m: Bool) -> Double {
    if m && i == 6 { return (n-32)*5/9 }
    return m && i == 9 ? n*Chem.liters : n
}
func raw(_ i: Int,_ n: Double,_ m: Bool) -> Double {
    if m && i == 6 { return n*9/5+32 }
    return m && i == 9 ? n/Chem.liters : n
}
func unit(_ i: Int,_ m: Bool) -> String {
    switch i {
    case 1: return ""
    case 6: return m ? "°C" : "°F"
    case 9: return m ? "L" : "gal"
    default: return "ppm"
    }
}
struct Water: Codable, Equatable {
    var id = UUID().uuidString
    var name: String
    var at: Int64 = 0
    var swg = true
    var spa = false
    var v = defaults
    var sample = true
    var gal: Double { v[9] }
    var lsi: Double { Chem.lsi(v[1],v[6],v[3],v[2],v[4],max(v[7],v[5])) }
    var score: String { String(format:"%+.2f",lsi) }
    var fc: [Int] { spa ? [3,4,5] : Chem.targets(v[4],swg) }
    var valid: Bool {
        guard let first = name.trimmingCharacters(in:.whitespacesAndNewlines).first else { return false }
        return UUID(uuidString:id) != nil && (0...32503680000000).contains(at) &&
        name.utf16.count <= 80 && !"=+-@".contains(first) && name.rangeOfCharacter(from:.controlCharacters) == nil &&
        v.count == 10 && v.indices.allSatisfy { (0...limits[$0]).contains(v[$0]) } && v[1] > 0 && v[6] >= 32 && gal >= 1
    }
    func goal(_ i: Int) -> Double {
        switch Chem.fields[i] {
        case "fc": return Double(fc[1])
        case "ph": return 7.6
        case "ta": return 100
        case "ch": return 300
        case "cya": return swg ? 70 : 40
        case "salt": return 3200
        default: return 0
        }
    }
    func amount(_ i: Int,_ current: Double,_ target: Double,_ metric: Bool) -> String {
        let delta = (4...7).contains(i) ? current-target : target-current
        let (scale,u) = Chem.convert(Chem.units[i],metric)
        let n = Chem.dose(Chem.products[i],gal,delta,v[2])*scale
        return (n > 0 && n < 0.01 ? "<0.01" : num(n)) + " " + u
    }
    func level(_ i: Int) -> Int {
        let ranges: [ClosedRange<Double>] = [Double(fc[0])...(spa ? 5 : Double(fc[1]+2)),7.2...7.6,80...120,200...400,
            swg ? 60...80 : 30...50,swg ? 2700...3600 : 0...3600]
        return v[i] < ranges[i].lowerBound ? -1 : v[i] > ranges[i].upperBound ? 1 : 0
    }
}
enum Backup {
    enum Failure: Error { case invalid }
    static let header = "id,at,swg,spa,fc,ph,ta,ch,cya,salt,temp,tds,boron,volume,sample,name"
    static func encode(_ rows: [Water], csv: Bool = false) throws -> Data {
        if !csv { return try JSONEncoder().encode(rows) }
        let lines = rows.map { w in
            let name = w.name.replacingOccurrences(of:"\"",with:"\"\"")
            let numbers = w.v.map { String($0) }.joined(separator:",")
            return "\(w.id),\(w.at),\(w.swg),\(w.spa),\(numbers),\(w.sample),\"\(name)\""
        }
        return Data(([header]+lines).joined(separator:"\n").utf8)
    }
    static func decode(_ data: Data) throws -> [Water] {
        let rows: [Water]
        let text = String(decoding:data,as:UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn:"\u{feff} \r\n"))
        if text.hasPrefix(header) {
            rows = try text.split(whereSeparator: { $0.isNewline }).dropFirst().map { line in
                let a = line.split(separator:",",maxSplits:15,omittingEmptySubsequences:false).map(String.init)
                guard a.count == 16, let at = Int64(a[1]), let swg = Bool(a[2]), let spa = Bool(a[3]), let sample = Bool(a[14]),
                      a[15].hasPrefix("\""), a[15].hasSuffix("\"") else { throw Failure.invalid }
                let name = String(a[15].dropFirst().dropLast()).replacingOccurrences(of:"\"\"",with:"\"")
                return Water(id:a[0],name:name,at:at,swg:swg,spa:spa,v:a[4..<14].compactMap { Double($0) },sample:sample)
            }
        } else { rows = try JSONDecoder().decode([Water].self,from:data) }
        let profiles = rows.filter { $0.at == 0 }.map(\.id)
        let ids = Set(profiles)
        guard !ids.isEmpty, ids.count == profiles.count, rows.allSatisfy({ $0.valid && ids.contains($0.id) }) else { throw Failure.invalid }
        return rows
    }
}
