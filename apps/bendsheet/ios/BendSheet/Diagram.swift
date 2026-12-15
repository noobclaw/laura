import SwiftUI

struct Diagram:View {
    @EnvironmentObject var s:Store
    let p:Part
    let g:Pattern
    @State private var large=false
    var body:some View {
        Panel(color:Color(red:0.082,green:0.118,blue:0.153)){
            HStack {
                Text(s.t("pattern")).bold()
                Spacer()
                Text("━ CUT").foregroundColor(cyan).font(.caption.monospaced())
                Text("┄ BEND").foregroundColor(orange).font(.caption.monospaced())
                Image(systemName:"viewfinder").foregroundColor(muted)
            }
            Text(s.dim(g.flat)+" × "+s.dim(p.width)+" "+units(s.metric))
                .font(.footnote.monospaced().bold()).frame(maxWidth:.infinity)
            Canvas { ctx,size in
                var grid=Path()
                for x in stride(from:0.0,to:Double(size.width),by:18) {
                    grid.move(to:CGPoint(x:x,y:0))
                    grid.addLine(to:CGPoint(x:x,y:size.height))
                }
                for y in stride(from:0.0,to:Double(size.height),by:18) {
                    grid.move(to:CGPoint(x:0,y:y))
                    grid.addLine(to:CGPoint(x:size.width,y:y))
                }
                ctx.stroke(grid,with:.color(rule.opacity(0.5)),lineWidth:0.6)
                let z=min((Double(size.width)-24)/g.flat,(Double(size.height)-18)/p.width)
                let w=z*g.flat, h=z*p.width
                let box=CGRect(x:(Double(size.width)-w)/2,y:(Double(size.height)-h)/2,width:w,height:h)
                ctx.fill(Path(box),with:.color(cyan.opacity(0.10)))
                ctx.stroke(Path(box),with:.color(cyan),lineWidth:2)
                var marks=Path()
                for x in [box.minX,box.maxX] {
                    marks.addEllipse(in:CGRect(x:x-5,y:box.midY-5,width:10,height:10))
                    marks.move(to:CGPoint(x:x-9,y:box.midY))
                    marks.addLine(to:CGPoint(x:x+9,y:box.midY))
                }
                ctx.stroke(marks,with:.color(.white),lineWidth:1)
                for at in g.lines {
                    var line=Path()
                    let x=box.minX+CGFloat(at*z)
                    line.move(to:CGPoint(x:x,y:box.minY-6))
                    line.addLine(to:CGPoint(x:x,y:box.maxY+6))
                    ctx.stroke(line,with:.color(orange),style:StrokeStyle(lineWidth:2,dash:[8,4]))
                }
            }.frame(height:large ? 230 : 94)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:20){
                    ForEach(g.lines.indices,id:\.self){ i in
                        Text("B\(i+1)  \(s.dim(g.lines[i]))").font(.caption.monospaced().bold()).foregroundColor(orange)
                    }
                }
            }
            Divider()
            HStack {
                VStack(alignment:.leading){
                    Text(s.t("fold")).bold()
                    Text("N = \(p.angles.count)").font(.caption.monospaced()).foregroundColor(orange)
                }
                Canvas { ctx,size in
                    let pts=p.section(g)
                    let x=pts.map(\.x).min()!, y=pts.map(\.y).min()!
                    let w=pts.map(\.x).max()! - x, h=pts.map(\.y).max()! - y
                    let z=min((Double(size.width)-18)/max(w,1e-8),(Double(size.height)-18)/max(h,1e-8))
                    func point(_ v:Vertex) -> CGPoint {
                        CGPoint(x:Double(size.width)/2+(v.x-x-w/2)*z,y:Double(size.height)/2+(y+h/2-v.y)*z)
                    }
                    for (a,b) in zip(pts,pts.dropFirst()) {
                        var path=Path()
                        path.move(to:point(a))
                        path.addLine(to:point(b))
                        ctx.stroke(path,with:.color(b.arc ? orange : cyan),style:StrokeStyle(lineWidth:6,lineCap:.round))
                        ctx.stroke(path,with:.color(.white.opacity(0.6)),lineWidth:1)
                    }
                }.frame(height:large ? 170 : 70)
            }
        }.contentShape(Rectangle()).onTapGesture { large.toggle() }
    }
}
