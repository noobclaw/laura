import SwiftUI

struct Blueprint: View {
    let r: Run
    let mark: String
    var body: some View {
        Canvas { ctx,size in
            ctx.scaleBy(x:size.width/360,y:size.width/360)
            func line(_ a:CGFloat,_ b:CGFloat,_ u:CGFloat,_ v:CGFloat,_ color:Color = hint,_ dash:Bool = false) {
                var l = Path()
                l.move(to:CGPoint(x:a,y:b))
                l.addLine(to:CGPoint(x:u,y:v))
                ctx.stroke(l,with:.color(color),style:StrokeStyle(lineWidth:1,dash:dash ? [4,4] : []))
            }
            func label(_ s:String,_ x:CGFloat,_ y:CGFloat,_ c:Color = ink,_ n:CGFloat = 15,_ w:CGFloat = 100) {
                let t = ctx.resolve(Text(verbatim:s).font(.system(size:n,weight:.bold)).foregroundColor(c))
                let width = t.measure(in:CGSize(width:2000,height:32)).width
                var g = ctx
                g.translateBy(x:x,y:y)
                g.scaleBy(x:min(1,w/max(1,width)),y:1)
                g.fill(Path(roundedRect:CGRect(x:-width/2-3,y:-n/2-4,width:width+6,height:n+8),cornerRadius:4),with:.color(Color(0x101D2A)))
                g.draw(t,at:.zero)
            }
            for i in 0...18 {
                let a = CGFloat(i*20), col = Color(i%5 == 0 ? 0x233445 : 0x192C3D)
                line(a,0,a,270,col)
                line(0,a,360,a,col)
            }
            let angle = CGFloat(r.angle) * .pi / 180
            let dx = min(174,100/tan(angle)), dy = dx*tan(angle)
            let x = 162-dx/2, y = 139+dy/2, u = 162+dx/2, v = 139-dy/2
            var path = Path()
            var marks = [CGPoint]()
            switch r.mode {
            case 1,4:
                let top: CGFloat = r.mode == 1 ? 117.32 : 172-min(90,90*tan(angle))
                path.move(to:CGPoint(x:-8,y:172))
                marks = [CGPoint(x:48,y:172)]
                if r.mode == 4 {
                    marks += [CGPoint(x:138,y:top),CGPoint(x:222,y:top)]
                } else { marks.append(CGPoint(x:180,y:top)) }
                marks.append(CGPoint(x:312,y:172))
                for pt in marks { path.addLine(to:pt) }
                path.addLine(to:CGPoint(x:368,y:172))
                label(r.mode == 4 ? inches(r.width) : "22.5° / 45° / 22.5°",180,r.mode == 4 ? 34 : top-37,ink,16,r.mode == 4 ? 62 : 160)
                label(inches(r.height),180,194)
            case 2:
                path.move(to:CGPoint(x:88,y:36))
                path.addLine(to:CGPoint(x:88,y:132))
                path.addArc(center:CGPoint(x:148,y:132),radius:60,startAngle:.degrees(180),endAngle:.degrees(90),clockwise:true)
                path.addLine(to:CGPoint(x:368,y:192))
                marks = [CGPoint(x:148,y:192)]
                line(38,36,38,192)
                label(inches(r.height),38,105,ink,17,66)
                label("90°",165,121,gold)
            default:
                marks = [CGPoint(x:x,y:y),CGPoint(x:u,y:v)]
                path.move(to:CGPoint(x:-8,y:y))
                path.addLine(to:CGPoint(x:x-14,y:y))
                path.addQuadCurve(to:CGPoint(x:x+14*cos(angle),y:y-14*sin(angle)),control:marks[0])
                path.addLine(to:CGPoint(x:u-14*cos(angle),y:v+14*sin(angle)))
                path.addQuadCurve(to:CGPoint(x:u+14,y:v),control:marks[1])
                path.addLine(to:CGPoint(x:368,y:v))
                line(x,y,340,y,hint,true)
                line(310,v,310,y)
                let saved = ctx
                ctx.translateBy(x:162,y:139)
                ctx.rotate(by:.degrees(-r.angle))
                let half = dx/cos(angle)/2
                for i: CGFloat in [-1,1] {
                    let a = half*i
                    line(a,-55,a,-9,hint,true)
                    line(a,-46,a-i*7,-50)
                    line(a,-46,a-i*7,-42)
                }
                line(-half,-46,half,-46)
                label(inches(r.travel),0,-46,ink,17,half*2-20)
                ctx = saved
                label(inches(r.rise),310,139,ink,17,78)
                if r.mode == 3 { label("↗ "+fmt(atan2(r.roll,r.height)*180 / .pi,1)+"°",260,234,gold) }
            }
            let steel = [0xFCFFFF,0x8799AB,0xB7C6D1,0xF8FCFF,0xECF4FA,0xC3D2DC,0xA1B1C2,0x8495A7,0x6E8091,0x445469,0x2F3E51,0x3D4E61,0x5E7184,0xAEBDCC]
            for (i,c) in steel.enumerated() {
                var g = ctx
                g.translateBy(x:0,y:CGFloat(i)*0.8)
                g.stroke(path,with:.color(Color(c)),style:StrokeStyle(lineWidth:23-CGFloat(i)*1.6,lineJoin:.round))
            }
            if r.mode == 0 || r.mode == 3 {
                var arc = Path()
                arc.addArc(center:marks[0],radius:55,startAngle:.zero,endAngle:.degrees(-r.angle),clockwise:true)
                ctx.stroke(arc,with:.color(gold),lineWidth:2)
                label(fmt(r.angle,r.angle == 22.5 ? 1 : 0)+"°",x+86,y-79*sin(angle/2)+2,gold)
            }
            for (i,p) in marks.enumerated() {
                ctx.fill(Path(ellipseIn:CGRect(x:p.x-5,y:p.y-5,width:10,height:10)),with:.color(gold))
                if i == 0 || i == marks.count-1 || r.mode == 4 {
                    let sign: CGFloat = i == 0 || i == marks.count-1 && r.mode != 0 && r.mode != 3 ? 1 : -1
                    line(p.x,p.y+sign*12,p.x,p.y+sign*32,gold,true)
                    let shift: CGFloat = r.mode == 4 && (1...2).contains(i) ? (i == 1 ? -28 : 28) : 0
                    label(mark+" \(i+1)",p.x+shift,p.y+sign*44,gold,14,80)
                }
            }
        }.aspectRatio(360.0/270,contentMode:.fit).background(Color(0x101D2A))
    }
}

struct Dial: View {
    let r: Run
    var body: some View {
        Canvas { ctx,size in
            ctx.scaleBy(x:size.width/360,y:size.width/360)
            let ratio = min(1,r.percent/Double(r.target))
            let c = r.percent <= Double(r.target) ? gold : bad
            let center = CGPoint(x:180,y:146)
            for i in 0...40 {
                var g = ctx
                g.translateBy(x:180,y:146)
                g.rotate(by:.degrees(Double(i)*4.5-90))
                var tick = Path()
                tick.move(to:CGPoint(x:0,y:-124))
                tick.addLine(to:CGPoint(x:0,y:i%5 == 0 ? -134 : -129))
                g.stroke(tick,with:.color(Double(i) <= ratio*40 ? c : Color(0x607186)),lineWidth:1.5)
            }
            for active in [false,true] {
                var arc = Path()
                arc.addArc(center:center,radius:113,startAngle:.degrees(180),endAngle:.degrees(active ? 180+180*ratio : 360),clockwise:false)
                var paint = GraphicsContext.Shading.color(Color(0x354252))
                if active {
                    paint = r.percent > Double(r.target) ? .color(bad) : .linearGradient(Gradient(colors:[Color(0xD97706),Color(0xFFC441)]),startPoint:CGPoint(x:67,y:0),endPoint:CGPoint(x:293,y:0))
                }
                ctx.stroke(arc,with:paint,style:StrokeStyle(lineWidth:12,lineCap:.round))
            }
            ctx.translateBy(x:180,y:146)
            ctx.rotate(by:.degrees(180*ratio-90))
            let end = Path(ellipseIn:CGRect(x:-8,y:-121,width:16,height:16))
            ctx.fill(end,with:.color(.white))
            ctx.stroke(end,with:.color(c),lineWidth:4)
        }.aspectRatio(360.0/181,contentMode:.fit)
    }
}
