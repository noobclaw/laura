import Foundation

// Integer micrometres, USD cents and basis points. Unit changes only affect presentation.
let inch = 25400, ft = 304800, metre = 1000000
let sizes = ["2×8", "2×10", "2×12"]
let materials = ["composite","cedar","treated"]
let items = ["boards","joists","beams","rim","posts","footings","rails","hangers","clips","screws"]
let prices = [8500,3800,4200,3500,7200,2500,12500,350,45,8]
let defaults: [String:Int] = [
    "length":20*ft, "width":14*ft, "height":3*ft, "boardWidth":139700, "gap":3175,
    "stock":20, "material":0, "direction":0, "joist":1, "spacing":16, "beam":1,
    "ply":2, "post":1, "left":1, "right":1, "front":1, "back":0, "fastener":0,
    "waste":1000, "tax":0, "markup":0
].merging(Dictionary(uniqueKeysWithValues: zip(items,prices))) { first,_ in first }
let limits: [String:ClosedRange<Int>] = [
    "length":ft...100*ft, "width":ft...100*ft, "height":1...40*ft,
    "boardWidth":2*inch...12*inch, "gap":0...inch, "waste":0...10000, "tax":0...10000, "markup":0...50000
]
func valid(_ key:String, _ n:Int) -> Bool {
    switch key {
    case "material","beam","joist": return (0...2).contains(n)
    case "stock": return [12,16,20].contains(n)
    case "spacing": return [12,16,24].contains(n)
    case "ply": return (1...4).contains(n)
    default:
        if items.contains(key) { return (0...9999999).contains(n) }
        return (limits[key] ?? 0...1).contains(n)
    }
}
func parseNumber(_ text:String, _ scale:Int) -> Int? {
    let s = text.replacingOccurrences(of:",",with:".")
    guard s.range(of:"^[0-9]{0,8}([.][0-9]{0,6})?$",options:.regularExpression) != nil,
          s.contains(where: { $0.isNumber }),
          let d = Decimal(string:s,locale:Locale(identifier:"en_US_POSIX")) else { return nil }
    var product = d * Decimal(scale), rounded = Decimal()
    NSDecimalRound(&rounded,&product,0,.plain)
    return NSDecimalNumber(decimal:rounded).intValue
}
func num(_ n:Int,_ scale:Int = 1) -> String {
    var d = Decimal(n) / Decimal(scale), rounded = Decimal()
    NSDecimalRound(&rounded,&d,6,.plain)
    return NSDecimalNumber(decimal:rounded).stringValue
}
func lengthText(_ n:Int, _ metric:Bool) -> String {
    if metric { return num(n,metre)+" m" }
    return n%ft == 0 ? "\(n/ft)′" : "\(n/ft)′ \(num(n%ft,inch))″"
}
func cash(_ n:Int, _ signed:Bool = false) -> String {
    let sign = n < 0 ? "−" : signed && n > 0 ? "+" : ""
    let dollars = (abs(n)/100).formatted(.number.locale(Locale(identifier:"en_US")))
    return sign+"$"+dollars+String(format:".%02d",abs(n)%100)
}
private func up(_ n:Int, _ d:Int) -> Int { (n+d-1)/d }
private func rate(_ n:Int,_ bps:Int) -> Int { (n*bps+5000)/10000 }

struct Line: Codable, Equatable {
    let key:String
    let qty:Int
    let cents:Int
    let spec:String
    var amount:Int { qty*cents }
}
struct Deck: Codable, Equatable {
    var inputs = defaults
    var supplier = "Cedar Ridge Lumber"
    var metric = false
    subscript(key:String) -> Int {
        get { inputs[key]! }
        set { inputs[key] = newValue }
    }
    var isValid:Bool {
        inputs.keys == defaults.keys && inputs.allSatisfy { valid($0.key,$0.value) }
        && supplier.utf16.count <= 60 && supplier.rangeOfCharacter(from:.controlCharacters) == nil
    }
    func dim(_ n:Int) -> String { lengthText(n,metric) }
    var rotated:Bool { self["direction"] == 1 }
    var run:Int { self[rotated ? "width" : "length"] }
    var depth:Int { self[rotated ? "length" : "width"] }
    var rows:Int { up(depth+self["gap"],self["boardWidth"]+self["gap"]) }
    var stock:Int { self["stock"]*ft }
    var joists:Int { up(run,self["spacing"]*inch)+1 }
    var beamRows:Int { up(depth,10*ft) }
    var supports:Int { up(run,10*ft)+1 }
    var material:String { materials[self["material"]] }
    var beam:String { sizes[self["beam"]] }
    var post:String { self["post"] == 1 ? "6×6" : "4×4" }
    var dimensions:String { dim(self["length"])+" × "+dim(self["width"]) }
    var area:String {
        let unit = metric ? metre : ft
        let hundredths = (run*depth*100 + unit*unit/2)/(unit*unit)
        return num(hundredths,100) + (metric ? " m²" : " ft²")
    }
    var cuts:String {
        var parts = [String]()
        if run >= stock { parts.append("\(rows*(run/stock)) × \(dim(stock))") }
        if run%stock > 0 { parts.append("\(rows) × \(dim(run%stock))") }
        return parts.joined(separator:" + ")
    }
    func lines() -> [Line] {
        let tail = run%stock
        let raw = rows*(run/stock) + (tail == 0 ? 0 : up(rows,stock/tail))
        let boards = up(raw*(10000+self["waste"]),10000)
        let side = (self["left"]+self["right"])*up(self["width"],6*ft)
        let rail = side + (self["front"]+self["back"])*up(self["length"],6*ft)
        let count = beamRows*supports
        let crossings = joists + up(run,stock)-1
        let joist = sizes[self["joist"]]
        func line(_ k:String,_ qty:Int,_ spec:String = "") -> Line {
            Line(key:k,qty:qty,cents:self[k],spec:spec)
        }
        return [
            line("boards",boards,"\(dim(stock)) · \(num(self["boardWidth"],inch))″"),
            line("joists",joists,"\(joist) × \(dim(depth)) · \(self["spacing"])″ OC"),
            line("beams",beamRows*self["ply"],"\(beam) × \(dim(run)) · \(self["ply"])×"),
            line("rim",2,"\(joist) × \(dim(run))"),
            line("posts",count,"\(post) × \(dim(self["height"]))"),
            line("footings",count,post),
            line("rails",rail,dim(6*ft)),
            line("hangers",joists*2,joist),
            self["fastener"] == 0 ? line("clips",(rows+1)*crossings) : line("screws",2*rows*crossings)
        ]
    }
}
struct Change {
    let key:String
    let before:Int
    let after:Int
    let dollars:Int
    var quantity:Int { after-before }
}
enum QuoteError:Error { case mismatch }
struct DeckRevision: Codable, Equatable, Identifiable {
    let name:String
    let number:Int
    let deck:Deck
    let lines:[Line]
    var id:String { "\(number)/\(name)" }
    init(name:String,number:Int,deck:Deck) {
        self.name = name
        self.number = number
        self.deck = deck
        lines = deck.lines()
    }
    var subtotal:Int { lines.reduce(0) { $0+$1.amount } }
    var markup:Int { rate(subtotal,deck["markup"]) }
    var tax:Int { rate(subtotal+markup,deck["tax"]) }
    var total:Int { subtotal+markup+tax }
    func verify(_ rendered:[Line]) throws {
        guard deck.isValid, number > 0, number < Int.max, !name.isEmpty, name.utf16.count <= 60,
              name.rangeOfCharacter(from:.controlCharacters) == nil,
              lines == deck.lines(), rendered == lines else { throw QuoteError.mismatch }
        // Check nominal member labels independently of the BOM formatter.
        let joist = sizes[deck["joist"]]
        let expected = ["joists":joist,"beams":sizes[deck["beam"]],"rim":joist,
                        "posts":deck.post,"footings":deck.post,"hangers":joist]
        for (key,size) in expected {
            guard let spec = rendered.first(where:{ $0.key == key })?.spec,
                  spec.split(separator:" ").first == Substring(size) else { throw QuoteError.mismatch }
        }
    }
    private func comparable(_ old:DeckRevision) -> [Line] {
        if old.deck.metric == deck.metric { return old.lines }
        var prior = old.deck
        prior.metric = deck.metric
        return prior.lines()
    }
    func changeDetail(_ old:DeckRevision,_ key:String,_ t:(String)->String) -> String {
        guard let a = comparable(old).first(where:{ $0.key == key }),
              let b = lines.first(where:{ $0.key == key }) else { return "" }
        var parts = [String]()
        if key == "boards" && deck.material != old.deck.material {
            parts.append(t(old.deck.material)+" → "+t(deck.material))
        }
        if a.spec != b.spec { parts.append(a.spec+" → "+b.spec) }
        if a.cents != b.cents { parts.append(cash(a.cents)+" → "+cash(b.cents)) }
        return parts.joined(separator:"  ·  ")
    }
    func changes(_ old:DeckRevision) -> [Change] {
        items.compactMap { key in
            let a = comparable(old).first { $0.key == key }
            let b = lines.first { $0.key == key }
            if a == b && !(key == "boards" && old.deck.material != deck.material) { return nil }
            return Change(key:key,before:a?.qty ?? 0,after:b?.qty ?? 0,dollars:(b?.amount ?? 0)-(a?.amount ?? 0))
        }
    }
}
