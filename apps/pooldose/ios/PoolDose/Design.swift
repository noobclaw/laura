import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red:Double(hex >> 16)/255,green:Double((hex >> 8)&255)/255,blue:Double(hex&255)/255)
    }
}
let ink = Color(0x0B243E), muted = Color(0x516982), teal = Color(0x006D80)
let aqua = Color(0x50F0D0), tintBG = Color(0xDCF8F5), soft = Color(0xF2F7FA)
let edge = Color(0xDBE6ED), navy = Color(0x071F39)
let marine = LinearGradient(colors:[Color(0x061C36),Color(0x0A4059)],startPoint:.topLeading,endPoint:.bottomTrailing)
let zones = ["corrosive","balanced","scaling"]
let productKeys = ["liquid","liquid","hypo","hypo","acid","acid","acid","acid","baking","ash","calcium","calcium","stabilizer","salt","boric"]
let strengths = ["10%","12.5%","65%","73%","31.45%","14.5%","31.45%","14.5%","","","77%","100%","","99.8%","100%"]
extension Store {
    func label(_ i: Int) -> String {
        switch i {
        case 0,2,3,4,7: return keys[i].uppercased()
        case 1: return "pH"
        default: return t(keys[i])
        }
    }
}
func inter(_ size: CGFloat,_ bold: Bool = true) -> Font {
    .custom(bold ? "Inter-Bold" : "Inter-Medium",size:size,relativeTo:.body)
}
func txt(_ s: String,_ size: CGFloat = 15,_ color: Color = ink,_ bold: Bool = true) -> Text {
    Text(verbatim:s).font(inter(size,bold)).tracking(-size*0.026).foregroundColor(color)
}
func pic(_ key: String,_ size: CGFloat = 22,_ color: Color = teal) -> some View {
    Image("ic_"+key).renderingMode(.template).resizable().scaledToFit().frame(width:size,height:size).foregroundStyle(color).accessibilityHidden(true)
}
extension View {
    func panel(_ radius: CGFloat = 18,_ bg: Color = .white,_ line: Color = edge) -> some View {
        self.background(bg).clipShape(RoundedRectangle(cornerRadius:radius))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(line,lineWidth:1))
            .shadow(color:ink.opacity(0.03),radius:2,y:2)
    }
    func ocean(_ radius: CGFloat = 18) -> some View {
        self.background { Image("wavesbg").resizable().accessibilityHidden(true).background(marine) }
            .clipShape(RoundedRectangle(cornerRadius:radius))
    }
}
func circleButton(_ icon: String,_ desc: String,_ bg: Color = .white,_ fg: Color = ink,action:@escaping () -> Void) -> some View {
    Button(action:action) { pic(icon,22,fg).frame(width:44,height:44).background(bg,in:Circle()) }.accessibilityLabel(desc)
}
func actionLabel(_ title: String,_ icon: String? = nil,_ bg: Color = teal,_ fg: Color = .white) -> some View {
    HStack(spacing:9) {
        if let icon { pic(icon,21,fg) }
        txt(title,16,fg).multilineTextAlignment(.center)
    }.padding(10).frame(maxWidth:.infinity,minHeight:52).panel(15,bg,bg == .white ? edge : bg)
}
func action(_ title: String,_ icon: String? = nil,_ bg: Color = teal,_ fg: Color = .white,click:@escaping () -> Void) -> some View {
    Button(action:click) { actionLabel(title,icon,bg,fg) }
}
struct InputField: View {
    let label: String
    @Binding var value: String
    var unitName = ""
    var numeric = true
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            txt(label,13,muted)
            HStack(spacing:4) {
                TextField(label,text:$value).font(inter(18)).keyboardType(numeric ? .decimalPad : .default).foregroundStyle(ink)
                if !unitName.isEmpty { txt(unitName,13,muted,false).fixedSize() }
            }.padding(.horizontal,11).frame(minHeight:50).panel(13)
        }
    }
}
struct Dial: View {
    let w: Water
    let status: String
    var body: some View {
        let colors = [Color(0x59B9FF),aqua,Color(0xFFAE58)]
        let z = Chem.zone(w.lsi)+1
        ZStack(alignment:.top) {
            Canvas { ctx,size in
                let r = min(130,size.width*0.39)
                let o = CGPoint(x:size.width/2,y:148)
                func point(_ t: Double,_ scale: CGFloat) -> CGPoint {
                    CGPoint(x:o.x-r*scale*cos(.pi*t),y:o.y-r*scale*sin(.pi*t))
                }
                let sectors = [(0.016,0.228),(0.274,0.726),(0.772,0.984)]
                for i in sectors.indices {
                    var arc = Path()
                    arc.addArc(center:o,radius:r,startAngle:.degrees(180+180*sectors[i].0),
                               endAngle:.degrees(180+180*sectors[i].1),clockwise:false)
                    ctx.stroke(arc,with:.color(colors[i]),style:StrokeStyle(lineWidth:14,lineCap:.round))
                }
                for j in 0...40 {
                    var path = Path()
                    let t = Double(j)/40
                    path.move(to:point(t,0.87))
                    path.addLine(to:point(t,j%5 == 0 ? 0.79 : 0.83))
                    ctx.stroke(path,with:.color(.white.opacity(j%5 == 0 ? 0.75 : 0.42)),lineWidth:1.3)
                }
                let p = point(min(1,max(0,(w.lsi+0.6)/1.2)),1)
                for (radius,color) in [(13.5,navy),(11.0,Color.white),(6.5,Color(0x0E485B))] {
                    ctx.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),with:.color(color))
                }
                ctx.draw(txt("-0.6",13,.white,false),at:CGPoint(x:o.x-r,y:168))
                ctx.draw(txt("+0.6",13,.white,false),at:CGPoint(x:o.x+r,y:168))
            }
            VStack(spacing:3) {
                HStack(spacing:5) { txt("LSI",14,.white); pic("info",15,.white) }
                txt(w.score,49,.white).monospacedDigit()
                HStack(spacing:4) {
                    if z == 1 { pic("check",15,aqua) }
                    txt(status,12,colors[z])
                }.padding(.horizontal,11).padding(.vertical,5).background(colors[z].opacity(0.15),in:Capsule())
            }.padding(.top,53)
        }.frame(height:185)
    }
}
struct Diagram: View {
    let shape: Int
    let dims: [String]
    let u: String
    var body: some View {
        Canvas { context,size in
            context.draw(Image("diagram\(shape)"),in:CGRect(origin:.zero,size:size))
            let k = size.width/378
            func mark(_ s: String,_ x: CGFloat,_ y: CGFloat,_ angle: Double) {
                var c = context
                c.translateBy(x:x*k,y:y*k)
                c.rotate(by:.degrees(angle))
                c.draw(txt(String(s.prefix(8))+" "+u,12*k),at:.zero)
            }
            if shape == 1 { mark(dims[0],190,8,0) }
            else {
                mark(dims[0],243,45,20.8)
                mark(shape == 3 ? dims[1]+"/"+dims[3] : dims[1],78,35,-26.56)
            }
            mark(dims[2],337,142,0)
        }.aspectRatio(378/190.0,contentMode:.fit)
    }
}
struct TrendChart: View {
    let entries: [Water]
    var body: some View {
        Canvas { c,size in
            for i in 0..<4 {
                let y = size.height*CGFloat(i)/3
                var p = Path()
                p.move(to:CGPoint(x:0,y:y))
                p.addLine(to:CGPoint(x:size.width,y:y))
                c.stroke(p,with:.color(edge),style:StrokeStyle(lineWidth:1,dash:[3,4]))
            }
            for j in 0...1 {
                let color = j == 0 ? Color(0x0383CB) : Color(0xEB7835)
                let values = entries.map { $0.v[j] }
                let lo = min(values.min() ?? 0,j == 0 ? 1.5 : 7.2)
                let hi = max(values.max() ?? 1,j == 0 ? 5 : 8.2)
                var path = Path()
                var pts = [CGPoint]()
                for (i,n) in values.enumerated() {
                    let x = values.count == 1 ? size.width/2 : size.width*CGFloat(i)/CGFloat(values.count-1)
                    let p = CGPoint(x:x,y:size.height*(hi-n)/(hi-lo))
                    if let prev = pts.last {
                        let mid = (x+prev.x)/2
                        path.addCurve(to:p,control1:CGPoint(x:mid,y:prev.y),control2:CGPoint(x:mid,y:p.y))
                    } else { path.move(to:p) }
                    pts.append(p)
                }
                guard let first = pts.first, let last = pts.last else { continue }
                c.stroke(path,with:.color(color),lineWidth:3)
                path.addLine(to:CGPoint(x:last.x,y:size.height))
                path.addLine(to:CGPoint(x:first.x,y:size.height))
                path.closeSubpath()
                c.fill(path,with:.linearGradient(Gradient(colors:[color.opacity(0.16),.clear]),startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)))
                for p in pts {
                    let dot = Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8))
                    c.fill(dot,with:.color(color))
                    c.stroke(dot,with:.color(.white),lineWidth:1.6)
                }
            }
        }.padding(7).frame(height:114)
    }
}
