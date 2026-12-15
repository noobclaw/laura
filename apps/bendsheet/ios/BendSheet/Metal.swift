import SwiftUI

struct Metal:View {
    let part:Part
    private let steel=Gradient(colors:[
        Color(red:0.27,green:0.36,blue:0.42),Color(red:0.78,green:0.85,blue:0.89),
        Color(red:0.47,green:0.58,blue:0.65),Color(red:0.89,green:0.95,blue:0.98),
        Color(red:0.37,green:0.47,blue:0.54)
    ])
    var body:some View {
        Canvas { context,size in
            if let g=part.pattern() { draw(&context,size,part.section(g)) }
        }
    }
    private func draw(_ c:inout GraphicsContext,_ size:CGSize,_ pts:[Vertex]) {
        let dx=part.width*0.94, dy = -part.width*0.42
        let left=pts.map(\.x).min()!
        let vertical=pts.map { $0.x*0.34-$0.y }
        let top=vertical.min()! + dy
        let w=pts.map(\.x).max()! - left+dx
        let h=vertical.max()! - top
        let z=min(Double(size.width)/w,Double(size.height)/h)*0.94
        let stroke:CGFloat=size.width>100 ? 1.6 : 0.9
        func project(_ p:Vertex) -> CGPoint {
            CGPoint(x:Double(size.width)/2+(p.x-left-w/2)*z,y:Double(size.height)/2+(p.x*0.34-p.y-top-h/2)*z)
        }
        func far(_ p:CGPoint) -> CGPoint { CGPoint(x:p.x+CGFloat(dx*z),y:p.y+CGFloat(dy*z)) }
        func edge(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:CGFloat,_ dash:[CGFloat]=[]) {
            var path=Path()
            path.move(to:a); path.addLine(to:b)
            c.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,dash:dash))
        }
        for i in 1..<pts.count {
            let a=project(pts[i-1]), b=project(pts[i])
            var face=Path()
            face.move(to:a); face.addLine(to:far(a)); face.addLine(to:far(b)); face.addLine(to:b); face.closeSubpath()
            if pts[i].arc { c.fill(face,with:.color(muted)) }
            else {
                c.fill(face,with:.linearGradient(steel,startPoint:.zero,endPoint:CGPoint(x:size.width,y:size.height)))
                for j in 1...12 {
                    let f=CGFloat(j)/13
                    let start=CGPoint(x:a.x+(b.x-a.x)*f,y:a.y+(b.y-a.y)*f)
                    edge(start,far(start),.white.opacity(0.20),stroke*0.32)
                }
            }
            if i==1 { edge(a,far(a),cyan,stroke) }
            if i==pts.count-1 { edge(b,far(b),cyan,stroke) }
            if pts[i].arc && i%17==9 { edge(b,far(b),orange,stroke,[stroke*4,stroke*2]) }
            edge(far(a),far(b),cyan,stroke)
            edge(a,b,pts[i].arc ? orange : cyan,stroke*1.5)
        }
    }
}
