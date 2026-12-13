import SwiftUI

struct Profile: View {
    let pitch:String
    var body: some View {
        Canvas { ctx,size in
            var grid = Path()
            for x in stride(from:CGFloat.zero,to:size.width,by:18) {
                grid.move(to:.init(x:x,y:0)); grid.addLine(to:.init(x:x,y:size.height))
            }
            for y in stride(from:CGFloat.zero,to:size.height,by:18) {
                grid.move(to:.init(x:0,y:y)); grid.addLine(to:.init(x:size.width,y:y))
            }
            ctx.stroke(grid,with:.color(Color(0x1B2B39)))
            let k = min(size.width/366,size.height/190)
            ctx.translateBy(x:(size.width-366*k)/2,y:(size.height-190*k)/2)
            ctx.scaleBy(x:k,y:k)
            var steel = Path()
            steel.move(to:.init(x:18,y:128))
            for i in 0..<3 {
                let a = CGFloat(98*i)
                steel.addLine(to:.init(x:a+55,y:64))
                steel.addLine(to:.init(x:a+67,y:64))
                steel.addLine(to:.init(x:a+104,y:128))
                steel.addLine(to:.init(x:a+116,y:128))
            }
            steel.addLine(to:.init(x:348,y:66))
            var section = steel
            section.addLine(to:.init(x:348,y:161))
            section.addLine(to:.init(x:18,y:161))
            section.closeSubpath()
            ctx.fill(section,with:.linearGradient(Gradient(colors:[Color(0x496275),Color(0x25384A)]),
                                                 startPoint:.init(x:0,y:64),endPoint:.init(x:0,y:161)))
            var clipped = ctx
            clipped.clip(to:section)
            var hatch = Path()
            for i in 0..<46 {
                let x = CGFloat(10*i)
                hatch.move(to:.init(x:x,y:50)); hatch.addLine(to:.init(x:x-84,y:170))
            }
            clipped.stroke(hatch,with:.color(Color(0x728DA6)),lineWidth:1.5)
            ctx.stroke(steel,with:.color(Color(0xDCEEFA)),style:StrokeStyle(lineWidth:2.6,lineJoin:.round))
            var guides = Path()
            for y:CGFloat in [64,96,128,162] {
                guides.move(to:.init(x:12,y:y)); guides.addLine(to:.init(x:354,y:y))
            }
            ctx.stroke(guides,with:.color(.active.opacity(0.6)),style:StrokeStyle(dash:[6,5]))
            var dim = Path()
            dim.move(to:.init(x:61,y:40)); dim.addLine(to:.init(x:159,y:40))
            for x:CGFloat in [61,159] {
                dim.move(to:.init(x:x,y:32)); dim.addLine(to:.init(x:x,y:71))
                let end:CGFloat = x == 61 ? 70 : 150
                var arrow = Path()
                arrow.move(to:.init(x:x,y:40)); arrow.addLine(to:.init(x:end,y:37)); arrow.addLine(to:.init(x:end,y:43))
                ctx.fill(arrow,with:.color(.active))
            }
            ctx.stroke(dim,with:.color(.active))
            var angle = Path()
            angle.move(to:.init(x:166,y:66)); angle.addLine(to:.init(x:208,y:139)); angle.addLine(to:.init(x:250,y:66))
            angle.move(to:.init(x:175,y:81)); angle.addQuadCurve(to:.init(x:241,y:81),control:.init(x:208,y:62))
            ctx.stroke(angle,with:.color(.gold),lineWidth:1.6)
            ctx.draw(Text(pitch).font(jet(14)).foregroundColor(.active),at:.init(x:110,y:21))
            ctx.draw(Text("60°").font(jet(16)).foregroundColor(.gold),at:.init(x:208,y:48))
        }.frame(height:207).box(Color(0x131E29)).accessibilityLabel("60° · "+pitch)
    }
}
struct Threads: View {
    @Environment(Shop.self) var s
    let catalog = Catalog.shared
    var row:ThreadSize { catalog.threads[s.thread] }
    func size(_ d:Double) -> String { row.metric ? num(d,3)+" mm" : num(d,4)+"\"" }
    var body: some View {
        let ids = row.metric ? [0,s.thread] : [s.thread,1]
        header(s.t("threadtitle"),"search",s.t("search")) { s.open("search") }
        choice(ids.map { catalog.threads[$0].label },row.metric ? 1 : 0) { s.thread = ids[$0] }
        Profile(pitch:row.metric ? raw(row.pitch)+" mm" : size(row.pitch))
        VStack(spacing:0) {
            ForEach(0..<3) { i in
                if i > 0 { rule() }
                HStack {
                    Text(s.t(["major","pitch","minor"][i])).font(ui(15,false)).foregroundStyle(Color.muted)
                    Spacer()
                    Text(size([row.major,row.pd,row.minor][i])).font(jet(19))
                }.frame(minHeight:52)
            }
        }.padding(.horizontal,16).box()
        HStack {
            Text(s.t("tap")).font(ui(18))
            Spacer()
            if !row.pipe {
                Menu {
                    Button("75%") { s.percent = 75 }
                    Button("50%") { s.percent = 50 }
                } label: {
                    HStack { Text("\(s.percent)%").font(ui(15)); glyph("down",.muted,15) }.padding(10).box(.control,.edge,10)
                }
            }
        }
        tapDrill
        Text(s.t(row.pipe ? "pipe" : "tapnote")).font(ui(13,false)).foregroundStyle(Color.muted)
        option(s.t("circle"),color:.active) { if s.pro { s.open("circle") } else { s.go(3) } }
    }
    var tapDrill: some View {
        let n = row.pipe ? row.drill : row.tap(s.percent,s.form)
        let drill = catalog.nearest(n)
        return VStack(alignment:.leading,spacing:12) {
            if !row.pipe {
                choice([s.t("cut"),s.t("form")],s.form ? 1 : 0,dark:true) { s.form = $0 == 1 }
            }
            HStack(spacing:14) {
                art("bit",48)
                VStack(alignment:.leading,spacing:4) {
                    Text(row.pipe ? "NPT · L1" : "\(s.percent)% "+s.t(s.form ? "form" : "cut")).font(ui(13)).foregroundStyle(Color.muted)
                    if row.metric { Text(size(n)).font(jet(28)).foregroundStyle(Color.gold) }
                    else {
                        HStack {
                            Text(drill.key).font(jet(26)).foregroundStyle(Color.gold)
                            Text("("+size(drill.value)+")").font(jet(18))
                        }.lineLimit(1).minimumScaleFactor(0.6)
                        if !row.pipe { Text("Ø "+size(n)+" · "+num(n*25.4,3)+" mm").font(ui(13)).foregroundStyle(Color.muted) }
                    }
                }
            }
        }.padding(12).frame(maxWidth:.infinity,alignment:.leading).box()
    }
}
struct CircleForm: View {
    @Environment(Shop.self) var s
    @State var fields:[String]
    var body: some View {
        let labels = ["Ø "+s.cut.unit,s.t("holes"),"X","Y",s.t("angle")+" °"]
        ForEach(labels.indices,id:\.self) { i in entry(labels[i],$fields[i],text:i >= 2) }
        let v = fields.compactMap { $0.decimal }
        if v.count == 5 && v[0] > 0 && (1...360).contains(v[1]) && v[1].rounded() == v[1] {
            let coords = bolts(Int(v[1]),v[0],v[2],v[3],v[4])
            ForEach(coords.indices,id:\.self) { i in
                Text("\(i+1)   X "+num(coords[i].0,4)+"   Y "+num(coords[i].1,4)).font(jet(16)).foregroundStyle(Color.active)
            }
        } else { Text(s.t("invalid")).foregroundStyle(Color.gold) }
    }
}
