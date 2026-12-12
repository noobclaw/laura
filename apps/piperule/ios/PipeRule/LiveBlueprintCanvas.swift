import SwiftUI

struct Plot {
    var ctx: GraphicsContext
    let aqua = Color(hex:0x6ED0FF), guide = Color(hex:0x698CA2)
    func line(_ x: Double,_ y: Double,_ u: Double,_ v: Double,_ col: Color,_ w: Double = 1,_ dash: Bool = false) {
        var path = Path()
        path.addLines([CGPoint(x:x,y:y),CGPoint(x:u,y:v)])
        ctx.stroke(path,with:.color(col),style:StrokeStyle(lineWidth:w,dash:dash ? [9,3,2,3] : []))
    }
    func label(_ s: String,_ x: Double,_ y: Double,_ color: Color = .ink,_ h: Double = 14) {
        let txt = Text(verbatim:s).font(.system(size:h,weight:.semibold,design:.monospaced)).foregroundColor(color)
        ctx.draw(txt,at:CGPoint(x:x,y:y),anchor:.bottomLeading)
    }
    func grid() {
        ctx.fill(Path(CGRect(x:0,y:0,width:358,height:190)),with:.color(Color(hex:0x101B25)))
        for i in 0...22 {
            let q = Double(i)*16
            line(q,0,q,190,.signal.opacity(0.07))
            line(0,q,358,q,.signal.opacity(0.07))
        }
    }
    func dimension(_ x: Double,_ y: Double,_ u: Double,_ v: Double,_ col: Color) {
        line(x,y,u,v,col)
        let a = atan2(v-y,u-x)
        for t in [a-0.4,a+0.4] {
            line(x,y,x+6*cos(t),y+6*sin(t),col)
            line(u,v,u-6*cos(t),v-6*sin(t),col)
        }
    }
    func ring(_ x: Double,_ y: Double,_ r: Double,_ col: Color,_ ratio: Double = 1) {
        ctx.stroke(Path(ellipseIn:CGRect(x:x-r,y:y-r*ratio,width:2*r,height:2*r*ratio)),with:.color(col))
    }
    func pipe(_ x: Double,_ y: Double,_ u: Double,_ v: Double) {
        line(x,y,u,v,aqua,18)
        line(x,y,u,v,Color(hex:0x234459),15)
        line(x,y,u,v,.ink,1,true)
    }
    func cad(_ i: Int,_ p: Pipe,_ w: Double,_ f: Flange,_ col: Color) {
        if i == 1 {
            for r in [32.0,48,64] {
                var path = Path()
                path.addArc(center:CGPoint(x:17,y:15),radius:r,startAngle:.zero,endAngle:.degrees(90),clockwise:false)
                ctx.stroke(path,with:.color(r == 48 ? guide : col),style:StrokeStyle(lineWidth:1.35,dash:r == 48 ? [6,3] : []))
                line(8,15+r,17,15+r,col)
                line(17+r,6,17+r,15,col)
            }
            dimension(90,6,90,63,.weld); dimension(8,90,65,90,.weld)
        } else {
            line(4,50,94,50,guide,1,true); line(49,5,49,95,guide,1,true)
            ring(49,50,39,col)
            if i == 0 {
                ring(49,50,39*(1-2*w/p.od),col)
                dimension(10,50,88,50,.weld)
            } else {
                let r = 39*f.boltCircle/f.od
                ring(49,50,39*p.od/f.od,col)
                ring(49,50,r,guide)
                for j in 0..<f.boltCount {
                    let a = 2*Double.pi*(Double(j)+0.5)/Double(f.boltCount)
                    ring(49+r*cos(a),50+r*sin(a),39*(f.boltDiameter+0.125)/f.od,col)
                }
            }
            dimension(97,11,97,89,.weld)
        }
    }
    func hero() {
        grid()
        let wire = Color(hex:0x92AABA)
        for i in 0...40 {
            let a = Double.pi*Double(i)/80
            var p = self
            p.ctx.translateBy(x:164+90*sin(a),y:133-90*cos(a))
            p.ctx.rotate(by:.radians(a-Double.pi/2))
            p.ring(0,0,31,wire.opacity(0.7),0.42)
        }
        for i in -5...5 { line(82,68+Double(i)*6,164,43+Double(i)*6,wire) }
        for i in 0..<8 {
            let a = Double.pi*Double(i)/4
            ring(254,142+Double(i),55,wire,0.5)
            ring(81-Double(i),68,51,wire,0.62)
            ring(254+46*cos(a),142+23*sin(a),4.5,.ink,0.52)
            ring(74+43*cos(a),68+26*sin(a),4,.ink,0.62)
        }
        ring(74,68,32,.weld,0.62); ring(254,133,32,.weld,0.45)
        line(254,5,254,185,guide,1,true)
        dimension(321,44,321,142,.weld)
        label("90°",283,27,.weld)
    }
}
struct LiveBlueprintCanvas: View {
    @Environment(Model.self) var m
    let reading: Reading?
    var body: some View {
        Canvas { ctx,size in
            ctx.scaleBy(x:size.width/358,y:size.height/190)
            let p = Plot(ctx:ctx)
            p.grid()
            guard let r = reading else { p.label(m.t("invalid"),18,88,.weld); return }
            if let g = r.geometry {
                let scale = min(194/g.run,103/g.rise)
                let x = 166-g.run*scale/2, y = 89+g.rise*scale/2
                let u = 332-x, v = 178-y
                p.pipe(15,y,x,y); p.pipe(x,y,u,v); p.pipe(u,v,340,v)
                let theta = r.angle * Double.pi/180
                for (a,b) in [(x,y),(u,v)] {
                    let side = a == x ? 1.0 : -1.0
                    let radius = min(17.0,max(7.0,scale*g.take))
                    var path = Path()
                    path.move(to:CGPoint(x:a-side*radius,y:b))
                    let end = CGPoint(x:a+side*radius*cos(theta),y:b-side*radius*sin(theta))
                    path.addQuadCurve(to:end,control:CGPoint(x:a,y:b))
                    ctx.stroke(path,with:.color(.weld),lineWidth:20)
                    ctx.stroke(path,with:.color(Color(hex:0x4B281B)),lineWidth:17)
                    ctx.stroke(path,with:.color(.ink),lineWidth:1)
                    p.ring(a,b,3,.weld)
                    p.line(a,b,a,163,p.guide,1,true)
                }
                var arc = Path()
                arc.addArc(center:CGPoint(x:x,y:y),radius:44,startAngle:.zero,endAngle:.degrees(-r.angle),clockwise:true)
                ctx.stroke(arc,with:.color(.signal))
                p.line(x,y,275,y,p.guide,1,true)
                p.dimension(x,156,u,156,.signal)
                p.dimension(275,v,275,y,.signal)
                p.label(m.t("travel").uppercased(),15,18,p.aqua,11)
                p.label(M.format(g.travel,m.precision),15,39,.ink,17)
                p.label(m.t(m.mode == 2 ? "offset" : "rise"),281,78,p.aqua,11)
                p.label(M.format(g.rise,m.precision),279,95,.ink,11)
                p.label(r.angle.fixed()+"°",187,120,p.aqua)
                p.label(m.t("run")+" "+M.format(g.run,m.precision),103,177)
                if m.mode == 2 {
                    let roll = (try? M.parse(m.values[0]).value) ?? 0
                    let w = 37*roll/g.rise
                    let h = sqrt(max(0.0,37*37-w*w))
                    p.line(25,105,25+w,105,p.guide)
                    p.line(25+w,105,25+w,105-h,p.guide)
                    p.line(25,105,25+w,105-h,.weld,2)
                }
                if r.angle != 45 { p.label(r.detail,8,189,.quiet,9) }
            } else {
                let key = m.mode == 3 ? "coping" : m.trade == 0 ? "grade" : trades[m.trade]
                p.label(m.mode == 0 ? m.left+m.op+m.values[0] : m.t(key),15,34,p.aqua,18)
                p.label(r.detail,15,62,.ink,16)
                let n = r.table.count
                if n == 0 { p.label(M.format(r.value,m.precision),15,132,.ink,30) }
                for i in 0..<n {
                    let dx = 326/Double(n), x = 16+dx*Double(i)
                    let dy = 80/max(0.000001,r.value)
                    let y = 85+dy*r.table[i].1
                    p.line(x,85,x,y,p.guide)
                    p.line(x,y,x+dx,85+dy*r.table[(i+1)%n].1,p.aqua,2)
                    p.ring(x,y,2,.weld)
                }
            }
        }.clipped()
    }
}
