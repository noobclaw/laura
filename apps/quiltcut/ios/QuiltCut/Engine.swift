import Foundation

let seam = 0.25
private let epsilon = 1e-8
func up(_ value: Double) -> Int { Int(ceil(value - epsilon)) }
func purchase(_ x: Double, _ quarter: Bool = false) -> Double {
    let step = quarter ? 9.0 : 4.5
    return Double(up(x / step)) * step
}
func number(_ x: Double) -> String {
    String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), x)
        .replacingOccurrences(of: "\\.?0+$", with: "", options: .regularExpression)
}
func display(_ x: Double, _ metric: Bool) -> String { number(metric ? x * 2.54 : x) }
func inches(_ text: String, _ metric: Bool) -> Double? {
    guard let raw = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) else { return nil }
    let x = raw / (metric ? 2.54 : 1)
    return (0.125...500).contains(x) ? x : nil
}
func length(_ x: Double, _ m: Bool) -> String { display(x,m) + (m ? " cm" : "″") }
func yards(_ x: Double, _ m: Bool) -> String {
    if m { return number(x * 0.0254) + " m" }
    let n = up(x/4.5)
    let fraction = ["","1/8","1/4","3/8","1/2","5/8","3/4","7/8"][n%8]
    return [n >= 8 || n == 0 ? String(n/8) : "",fraction].filter { !$0.isEmpty }.joined(separator:" ") + " yd"
}
struct Size: Codable, Hashable {
    var w,h: Double
    init(_ w: Double, _ h: Double) { self.w=w; self.h=h }
    func label(_ m: Bool) -> String { display(w,m)+" × "+length(h,m) }
    func fits(_ s: Size) -> Bool { w+epsilon >= s.w && h+epsilon >= s.h }
}
struct Fabric: Codable {
    var name: String
    var color: Int
    var custom = false
}
let types = ["panel","star","nine","square","rectangle","hst","qst","geese","border","sashing"]
struct Block: Codable {
    var type: String
    var w,h: Double
    var count,a,b: Int
    init(_ type: String, _ w: Double, _ h: Double, _ count: Int, _ a: Int, _ b: Int = 2) {
        self.type=type; self.w=w; self.h=h; self.count=count; self.a=a; self.b=b
    }
    var paired: Bool { ["star","nine","hst","qst","geese"].contains(type) }
    func pieces() -> [Piece] {
        func square(_ f:Int, _ x:Double, _ n:Int) -> Piece { Piece(f,Size(x,x),n) }
        let cell=w/3
        switch type {
        case "star": return [square(a,cell+0.5,count),square(b,cell+0.5,4*count),
                             square(a,cell+1.25,2*count),square(b,cell+1.25,2*count)]
        case "nine": return [square(a,cell+0.5,5*count),square(b,cell+0.5,4*count)]
        case "hst","qst":
            let side=w+(type=="hst" ? 0.875 : 1.25)
            return [square(a,side,(count+1)/2),square(b,side,(count+1)/2)]
        case "geese": return [Piece(a,Size(w+0.5,h+0.5),count),square(b,h+0.5,2*count)]
        default: return [Piece(a,Size(w+2*seam,h+2*seam),count)]
        }
    }
}
struct Piece {
    let fabric:Int, size:Size, n:Int
    init(_ f:Int,_ s:Size,_ n:Int) { fabric=f; size=s; self.n=n }
}
struct Done: Codable { var size:Size, good:Int, ruined:Int }
struct Stock: Codable { var fabric:Int, scraps:[Size], done:[Done], bought:Double, original:Double }
struct Project: Codable {
    var name=""
    var w=60.0, h=72.0, wof=42.0
    var quarter=false, rotate=false, over=8.0, horizontal=false, bias=false, strip=2.5, border=3.0
    var fabrics=["indigo","clay","linen","sage","gold"].enumerated().map { Fabric(name:$0.element,color:$0.offset) }
    var blocks=[Block("panel",36,48,1,2),Block("star",12,12,5,0),Block("nine",12,12,5,4),
                Block("star",12,12,4,1),Block("nine",12,12,4,3)]
    var stocks=[Stock]()
    var step=0
    func plan() -> [Plan] {
        let groups=Dictionary(grouping:blocks.flatMap { $0.pieces() },by: \.fabric)
        return groups.keys.sorted().map { f in
            let grouped=Dictionary(grouping:groups[f] ?? [],by: \.size)
            let needs=grouped.map { s, group -> Need in
                let n=group.reduce(0) { $0+$1.n }
                func total(_ x: Double,_ y: Double) -> Double {
                    Double(up(Double(n)/floor((wof+epsilon)/x))) * y
                }
                let turned=rotate && s.h <= wof+epsilon && (s.w > wof+epsilon || total(s.h,s.w)<total(s.w,s.h))
                return Need(key:s,cut:turned ? Size(s.h,s.w) : s,n:n)
            }.sorted {
                if $0.cut.h != $1.cut.h { return $0.cut.h > $1.cut.h }
                if $0.cut.w != $1.cut.w { return $0.cut.w > $1.cut.w }
                return $0.key.w > $1.key.w
            }
            let saved=stocks.first { $0.fabric==f }
            let base:Quote
            if let saved { base=Quote(extra:saved.original,invalid:false) }
            else {
                let original=pack(needs,wof,[])
                base=Quote(extra:original.extra,invalid:original.invalid)
            }
            let buy=purchase(base.extra,quarter)
            let stock=saved ?? Stock(fabric:f,scraps:[Size(wof,buy)],done:[],bought:buy,original:base.extra)
            let pending=needs.map { item -> Need in
                var x=item
                x.n -= stock.done.first { $0.size==item.key }?.good ?? 0
                return x
            }
            let left=pack(pending,wof,stock.scraps)
            return Plan(f:f,base:base,buy:buy,stock:stock,left:left,more:purchase(left.extra,quarter),needs:needs)
        }
    }
    mutating func cut(_ plan:Plan, all:Bool) {
        guard let row=plan.left.rows.first else { return }
        let n=all ? row.n : 1
        var stock=plan.stock
        if row.source<0 { stock.scraps.append(Size(wof,plan.more)); stock.bought += plan.more }
        let i=row.source<0 ? stock.scraps.count-1 : row.source
        split(&stock.scraps,i,row.size,n)
        var d=stock.done.first { $0.size==row.key } ?? Done(size:row.key,good:0,ruined:0)
        d.good += n
        stock.done.removeAll { $0.size==row.key }
        stock.done.append(d)
        replace(stock)
    }
    mutating func ruin(_ plan:Plan,_ d:Done) {
        var stock=plan.stock
        guard let i=stock.done.firstIndex(where: { $0.size==d.size }), stock.done[i].good>0 else { return }
        stock.done[i].good -= 1
        stock.done[i].ruined += 1
        replace(stock)
    }
    private mutating func replace(_ stock:Stock) {
        stocks.removeAll { $0.fabric==stock.fabric }
        stocks.append(stock)
    }
}
struct Need { var key:Size, cut:Size, n:Int }
struct RowCut {
    let key:Size, size:Size, width:Double, n:Int, source:Int
    var tail:Double { max(0,width-size.w*Double(n)) }
}
struct Packing { let rows:[RowCut], extra:Double, scraps:[Size], invalid:Bool }
struct Quote { let extra:Double, invalid:Bool }
struct Plan { let f:Int, base:Quote, buy:Double, stock:Stock, left:Packing, more:Double, needs:[Need] }

private func split(_ stock:inout [Size],_ i:Int,_ s:Size,_ n:Int) {
    let sheet=stock.remove(at:i)
    if sheet.h-s.h>epsilon { stock.append(Size(sheet.w,sheet.h-s.h)) }
    let tail=sheet.w-s.w*Double(n)
    if tail>epsilon { stock.append(Size(tail,s.h)) }
}
// A strip removes a physical rectangle. Only its right and lower offcuts survive.
func pack(_ needs:[Need],_ wof:Double,_ scraps:[Size]) -> Packing {
    var rows=[RowCut](), stock=scraps, extra=0.0
    for item in needs {
        let s=item.cut
        if s.w>wof+epsilon { return Packing(rows:[],extra:0,scraps:[],invalid:true) }
        var left=item.n
        while left>0 {
            let source=stock.indices.filter { stock[$0].fits(s) }.min {
                stock[$0].w*stock[$0].h < stock[$1].w*stock[$1].h
            } ?? -1
            if source<0 { extra += s.h; stock.append(Size(wof,s.h)) }
            let i=source<0 ? stock.count-1 : source
            let width=stock[i].w
            let n=min(left,Int(floor((width+epsilon)/s.w)))
            rows.append(RowCut(key:item.key,size:s,width:width,n:n,source:source))
            split(&stock,i,s,n)
            left -= n
        }
    }
    return Packing(rows:rows,extra:extra,scraps:stock,invalid:false)
}
struct Basics {
    let back:Size, panels:Int, backing:Double, binding:Int, bindBuy:Double
    let side:Double, top:Double, borders:Int, borderBuy:Double
    let squares:Int, squareSize:Double
}
extension Project {
    func basics() -> Basics {
        let back=Size(w+over,h+over)
        let across=horizontal ? back.h : back.w
        let panels=max(1,up((across-0.5)/(wof-0.5)))
        let backing=Double(panels)*(horizontal ? back.w : back.h)
        let run=2*(w+h)+12
        var count=up(run/(wof-strip))
        var amount=Double(count)*strip
        var squares=0, squareSize=0.0
        if bias {
            // Use the narrow edges of centered diagonal bands, less one width per join.
            amount=Double.infinity
            let diagonal=sqrt(2.0)
            for n in 1...Int(floor(wof*diagonal/strip)) {
                let loss=Double(n*n/2+2*n)*strip
                let maxSide=floor(wof*8+epsilon)/8
                let usable=Double(n)*diagonal*maxSide-loss
                if usable<=epsilon || Double(n+1)*strip>=maxSide*diagonal { continue }
                let sheets=up(run/usable)
                let required=max((run/Double(sheets)+loss)/(Double(n)*diagonal),Double(n+1)*strip/diagonal)
                let side=Double(up(required*8))/8
                if side*Double(sheets)<amount {
                    amount=side*Double(sheets)
                    count=n*sheets
                    squares=sheets
                    squareSize=side
                }
            }
        }
        let edge=up((2*(h+0.5)+2*(w+2*border+0.5))/(wof-(border+0.5)))
        return Basics(back:back,panels:panels,backing:purchase(backing,quarter),binding:count,
                      bindBuy:purchase(amount,quarter),side:h+0.5,top:w+2*border+0.5,borders:edge,
                      borderBuy:purchase(Double(edge)*(border+0.5),quarter),squares:squares,squareSize:squareSize)
    }
}
