import Foundation

struct Tile { let b:Block, x:Double, y:Double }
extension Project {
    func layout() -> [Tile] {
        var result=[Tile]()
        var xs:Set<Double>=[0], ys:Set<Double>=[0]
        var queue=blocks.filter { $0.type=="panel" } + blocks.filter { $0.type != "panel" }
        var skipped=Set<Size>()
        while !queue.isEmpty && result.count<400 {
            var b=queue.removeFirst()
            if skipped.contains(Size(b.w,b.h)) { continue }
            var next:Tile?
            if result.isEmpty && b.type=="panel" && b.w<=w && b.h<=h {
                next=Tile(b:b,x:(w-b.w)/2,y:(h-b.h)/2)
            } else {
                search: for y in ys.sorted() {
                    for x in xs.sorted() where x+b.w<=w+1e-8 && y+b.h<=h+1e-8 {
                        if !result.contains(where: {
                            x<$0.x+$0.b.w-1e-8 && y<$0.y+$0.b.h-1e-8 && x+b.w>$0.x+1e-8 && y+b.h>$0.y+1e-8
                        }) {
                            next=Tile(b:b,x:x,y:y)
                            break search
                        }
                    }
                }
            }
            guard let tile=next else { skipped.insert(Size(b.w,b.h)); continue }
            result.append(tile)
            xs.insert(tile.x+b.w); ys.insert(tile.y+b.h)
            b.count -= 1
            if b.count>0 { queue.append(b) }
        }
        return result
    }
}
