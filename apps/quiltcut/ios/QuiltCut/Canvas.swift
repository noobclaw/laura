import SwiftUI

struct QuiltCanvas:View {
    let p:Project, tiles:[Tile]
    var body:some View {
        Canvas { ctx,size in
            let scale=min((size.width-12)/p.w,(size.height-12)/p.h)
            let w=p.w*scale,h=p.h*scale
            ctx.translateBy(x:(size.width-w)/2,y:(size.height-h)/2)
            let frame=Path(CGRect(x:0,y:0,width:w,height:h))
            ctx.fill(frame,with:.color(.linen))
            for tile in tiles {
                var g=ctx
                g.translateBy(x:tile.x*scale,y:tile.y*scale)
                let b=tile.b
                let a=palette[p.fabrics[b.a].color]
                let bg=palette[p.fabrics[b.b].color]
                let width=b.w*scale,height=b.h*scale
                let rect=CGRect(x:0,y:0,width:width,height:height)
                g.fill(Path(rect),with:.color(b.paired ? bg : a))
                func triangle(_ x:Double,_ y:Double,_ u:Double,_ v:Double,_ j:Double,_ k:Double) {
                    var path=Path()
                    path.move(to:CGPoint(x:x,y:y))
                    path.addLine(to:CGPoint(x:u,y:v))
                    path.addLine(to:CGPoint(x:j,y:k))
                    path.closeSubpath()
                    g.fill(path,with:.color(a))
                }
                func hour(_ x:Double,_ y:Double,_ d:Double,_ vertical:Bool) {
                    if vertical {
                        triangle(x,y,x+d,y,x+d/2,y+d/2)
                        triangle(x,y+d,x+d,y+d,x+d/2,y+d/2)
                    } else {
                        triangle(x,y,x,y+d,x+d/2,y+d/2)
                        triangle(x+d,y,x+d,y+d,x+d/2,y+d/2)
                    }
                }
                let d=width/3
                switch b.type {
                case "panel":
                    g.draw(Image("flowers"),in:rect)
                    g.stroke(Path(rect),with:.color(.indigoInk),lineWidth:2)
                case "star":
                    hour(d,0,d,false); hour(d,d*2,d,false); hour(0,d,d,true); hour(2*d,d,d,true)
                    g.fill(Path(CGRect(x:d,y:d,width:d,height:d)),with:.color(a))
                case "nine":
                    for i in stride(from:0,to:9,by:2) {
                        let square=CGRect(x:Double(i%3)*d,y:Double(i/3)*d,width:d,height:d)
                        g.fill(Path(square),with:.color(a))
                    }
                case "hst": triangle(0,0,0,height,width,height)
                case "qst": hour(0,0,width,false)
                case "geese": triangle(0,height,width/2,0,width,height)
                default: break
                }
                g.stroke(Path(rect),with:.color(.indigoInk.opacity(0.26)),lineWidth:0.5)
            }
            ctx.stroke(frame,with:.color(.indigoInk),lineWidth:5)
            ctx.stroke(frame,with:.color(.linen),style:StrokeStyle(lineWidth:1,dash:[4,3]))
        }.frame(height:min(420,max(150,305*p.h/p.w)))
    }
}
struct StripCanvas:View {
    let rows:[RowCut],wof:Double,color:Color
    var body:some View {
        Canvas { ctx,size in
            for (i,r) in rows.enumerated() {
                let dx=size.width*r.size.w/wof,total=size.width*r.width/wof
                let y=Double(i)*19
                ctx.fill(Path(CGRect(x:0,y:y,width:total,height:17)),with:.color(.sage.opacity(0.24)))
                for j in 0..<r.n {
                    ctx.fill(Path(CGRect(x:Double(j)*dx,y:y,width:max(0.2,dx-1),height:17)),with:.color(color))
                }
                var g=ctx
                let edge=Double(r.n)*dx
                g.clip(to:Path(CGRect(x:edge,y:y,width:max(0,total-edge),height:17)))
                for x in stride(from:edge-17,to:total,by:6) {
                    var line=Path()
                    line.move(to:CGPoint(x:x,y:y+17))
                    line.addLine(to:CGPoint(x:x+17,y:y))
                    g.stroke(line,with:.color(.sage),lineWidth:1)
                }
            }
        }.frame(height:Double(rows.count)*19)
    }
}
