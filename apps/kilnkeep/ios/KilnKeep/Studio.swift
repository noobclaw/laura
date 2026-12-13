import Foundation

enum Studio {
    static let labels = ["06","05","04","03","02","01","1","2","3","4","5","6","7","8","9","10"]
    static let cones = [
        "06": [998, 1828, 1013, 1855],
        "05": [1031, 1888, 1044, 1911],
        "04": [1063, 1945, 1077, 1971],
        "03": [1086, 1987, 1104, 2019],
        "02": [1102, 2016, 1122, 2052],
        "01": [1119, 2046, 1138, 2080],
        "1": [1137, 2079, 1154, 2109],
        "2": [1142, 2088, 1164, 2127],
        "3": [1152, 2106, 1170, 2138],
        "4": [1162, 2124, 1183, 2161],
        "5": [1186, 2167, 1207, 2205],
        "6": [1222, 2232, 1243, 2269],
        "7": [1239, 2262, 1257, 2295],
        "8": [1249, 2280, 1271, 2320],
        "9": [1260, 2300, 1280, 2336],
        "10": [1285, 2345, 1305, 2381]
    ]
    static func heat(_ cone: String, fast: Bool = false) -> String {
        guard let v = cones[cone] else { return "" }
        let n = fast ? 2 : 0
        return "Δ\(cone) · \(v[n+1])°F / \(v[n])°C"
    }
    static func wet(_ fired: Double, _ rate: Double) -> Double { fired / (1-rate/100) }
    static func fired(_ wet: Double, _ rate: Double) -> Double { wet * (1-rate/100) }
    static func measured(_ wet: Double, _ fired: Double) -> Double { (wet-fired)/wet*100 }
    static func volume(_ wet: Double, _ rate: Double) -> Double { wet * pow(1-rate/100,3) }
    static func scale(_ batch: Double, _ items: [Material]) -> [Double] {
        let base = items.filter { !$0.extra }.reduce(0) { $0+$1.parts }
        guard base > 0, batch > 0 else { return [] }
        return items.map { batch * ($0.parts / ($0.extra ? 100 : base)) }
    }
    static func oz(_ g: Double) -> Double { g/28.349523125 }
    // Ideal volume mixing with water at 1 and mineral solids at 2.5 g/mL.
    static func water(_ dry: Double, _ sg: Double) -> Double { dry * (1-sg/2.5)/(sg-1) }
}
let stages = ["thrown","trimmed","leather","bone","bisque","glazed","fired","completed"]
let shapes = ["mug","bowl","vase","pot"]
struct Material: Codable, Equatable {
    var name: String
    var parts: Double
    var extra = false
    init(_ name: String, _ parts: Double, _ extra: Bool = false) {
        self.name = name
        self.parts = parts
        self.extra = extra
    }
}
struct Photo: Codable, Equatable {
    var stage: String
    var hash: String
}
struct Record: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var kind = "piece"
    var name = ""
    var stage = "thrown"
    var clay = ""
    var wet = ""
    var fired = ""
    var base = ""
    var dip = ""
    var accent = ""
    var cone = "6"
    var notes = ""
    var art = "mug"
    var photos = [Photo]()
    var materials = [Material]()
    var finish: String { [base,dip,accent].filter { !$0.isEmpty }.joined(separator:" + ") }
    var valid: Bool {
        guard !id.isEmpty, !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              ["piece","recipe","log"].contains(kind), shapes.contains(art), Studio.labels.contains(cone),
              stages.contains(stage), photos.allSatisfy({ stages.contains($0.stage) && Vault.isHash($0.hash) }) else { return false }
        if kind != "recipe" { return materials.isEmpty }
        return materials.contains { !$0.extra } && materials.allSatisfy {
            !$0.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && $0.parts > 0 && $0.parts <= 1e6
        }
    }
}
let blue = Record(id:"blue",kind:"recipe",name:"Floating Blue",materials:[
    Material("Nepheline Syenite",44),Material("Gerstley Borate",25),Material("Silica",19),
    Material("EPK Kaolin",5),Material("Rutile",4),Material("Red Iron Oxide",2),Material("Cobalt Oxide",1)])
let examples = [
    Record(name:"Morning Mug",stage:"fired",clay:"B-Mix 5",base:"Celadon",dip:"Oat"),
    Record(name:"Tide Bowl",stage:"glazed",clay:"B-Mix 5",base:"Floating Blue",art:"bowl"),
    Record(name:"Bud Vase",stage:"bisque",clay:"Red Stoneware",base:"Honey",dip:"Shino",art:"vase"),
    Record(name:"Ridge Planter",clay:"B-Mix 5",base:"Satin White",art:"pot")
]
func merged(_ current: [Record], _ incoming: [Record]) -> [Record] {
    var result = current
    for var row in incoming {
        if result.contains(where: { $0.id == row.id }) {
            if result.contains(where: { var copy = $0; copy.id = row.id; return copy == row }) { continue }
            row.id = UUID().uuidString
        }
        result.append(row)
    }
    return result
}
