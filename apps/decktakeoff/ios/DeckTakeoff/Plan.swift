import SwiftUI

struct Plan:View {
    @ObservedObject var s:Store
    var body:some View {
        let d = s.draft
        Panel {
            Canvas { context,size in drawPlan(&context,size,d) }
                .aspectRatio(1.34,contentMode:.fit).accessibilityLabel(d.dimensions)
            Divider()
            HStack {
                ForEach(["boards","joists","beam","posts"],id:\.self) { key in
                    labelText("■ "+s.t(key),11,true,key == "boards" ? cedar : key == "posts" ? pine : muted)
                    if key != "posts" { Spacer(minLength:2) }
                }
            }.padding(.vertical,9)
        }
    }
}
private func drawPlan(_ canvas:inout GraphicsContext,_ size:CGSize,_ d:Deck) {
    let w = size.width, h = size.height, u = w/330
    let ink = Color(red:0.22,green:0.30,blue:0.39)
    func line(_ x:CGFloat,_ y:CGFloat,_ x2:CGFloat,_ y2:CGFloat,_ color:Color,_ t:CGFloat = 1) {
        var path = Path()
        path.move(to:CGPoint(x:x,y:y))
        path.addLine(to:CGPoint(x:x2,y:y2))
        canvas.stroke(path,with:.color(color),lineWidth:u*t)
    }
    for n in 0...28 {
        let p = CGFloat(n)*12*u
        line(p,0,p,h,edge,0.45)
        line(0,p,w,p,edge,0.45)
    }
    let scale = min((w-43*u)/CGFloat(d["length"]),(h-50*u)/CGFloat(d["width"]))
    let dx = CGFloat(d["length"])*scale, dy = CGFloat(d["width"])*scale
    let x = (w-dx)/2+12*u, y = (h-dy)/2+10*u
    func dimension(_ span:CGFloat,_ value:String) {
        let text = canvas.resolve(Text(verbatim:value).font(.system(size:12*u,weight:.semibold)).foregroundColor(ink))
        let margin = text.measure(in:size).width/2+6*u
        let mid = span/2
        if mid > margin {
            line(0,0,mid-margin,0,ink)
            line(mid+margin,0,span,0,ink)
            for p in [CGFloat.zero,span] {
                line(p,-7*u,p,15*u,ink)
                line(p-5*u,5*u,p+5*u,-5*u,ink,1.6)
            }
        }
        canvas.draw(text,at:CGPoint(x:mid,y:0))
    }
    let original = canvas
    canvas.translateBy(x:x,y:y-18*u)
    dimension(dx,d.dim(d["length"]))
    canvas = original
    canvas.translateBy(x:x-18*u,y:y+dy)
    canvas.rotate(by:.degrees(-90))
    dimension(dy,d.dim(d["width"]))
    canvas = original
    canvas.translateBy(x:x,y:y)
    if d.rotated { canvas.rotate(by:.degrees(90)); canvas.scaleBy(x:1,y:-1) }
    func block(_ a:CGFloat,_ b:CGFloat,_ width:CGFloat,_ height:CGFloat,_ fill:Color,_ outline:Color) {
        let path = Path(CGRect(x:a,y:b,width:width,height:height))
        canvas.fill(path,with:.color(fill))
        canvas.stroke(path,with:.color(outline),lineWidth:0.85*u)
    }
    let run = CGFloat(d.run)*scale, dep = CGFloat(d.depth)*scale
    let t = min(CGFloat(4+d["joist"])*u,run/CGFloat(d.joists)*0.5)
    for j in 0..<d.joists {
        let a = CGFloat(j*d["spacing"]*inch)*scale
        block(min(a,run-t),0,t,dep,ink.opacity(0.22),ink)
    }
    block(0,dep-3*u,run,3*u,ink.opacity(0.22),ink)
    let board = CGFloat(d["boardWidth"]+d["gap"])*scale
    for j in 0..<d.rows {
        let b = CGFloat(j)*board
        if b >= dep*0.31 { break }
        let stain = Color(red:0.89,green:j%2 == 0 ? 0.66 : 0.59,blue:0.39)
        block(0,b,run,min(board,dep-b),stain,cedar)
    }
    let side = min(CGFloat(d["post"] == 1 ? 13 : 10)*u,min(dep/CGFloat(d.beamRows),run/CGFloat(d.supports))*0.6)
    for row in 0..<d.beamRows {
        let cy = dep*(CGFloat(row)+0.8)/CGFloat(d.beamRows)
        let bh = min(side*0.65,CGFloat(3+d["ply"]*2)*u)
        block(0,cy-bh/2,run,bh,ink,ink)
        for j in 0..<d.supports {
            let cx = run*(0.04+CGFloat(j)*0.92/CGFloat(d.supports-1))
            block(cx-side/2,cy-side/2,side,side,Color(red:0.13,green:0.4,blue:0.3),ink)
            let r = side*0.34
            line(cx-r,cy-r,cx+r,cy+r,.white)
            line(cx-r,cy+r,cx+r,cy-r,.white)
        }
    }
}
