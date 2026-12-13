import SwiftUI
import StoreKit

struct Setups: View {
    @Environment(Shop.self) var s
    var body: some View {
        header(s.t("setuptitle"),"plus",s.t("add")) {
            if s.work.machines.count >= 2 && !s.pro { s.go(3) } else { s.open("add") }
        }
        HStack {
            Text(s.t("machines")).font(ui(18))
            Spacer()
            Text("\(s.work.machines.count) "+s.t("saved")).font(ui(14)).foregroundStyle(Color.muted)
        }
        ForEach(s.work.machines.indices,id:\.self) { i in machineCard(i) }
        Text(s.t("tooling")).font(ui(18)).padding(.top,8)
        ForEach(s.work.cards.indices,id:\.self) { i in
            let c = s.work.cards[i]
            HStack(spacing:0) {
                option(s.toolName(c),artFor(c.tool),detail:s.t(materials[c.material])+" · "+s.t(operations[c.mode])) {
                    if !s.pro && (i >= 2 || c.mode == 2 || c.thin) { s.go(3) }
                    else { s.cut = c; s.go(0) }
                }
                circleButton("dots",s.t("removetool")) { s.open("removetool",i) }
            }.frame(minHeight:84).box()
        }
        if s.pro {
            ShareLink(item:s.report) { exportLabel }.disabled(!s.cut.valid).opacity(s.cut.valid ? 1 : 0.5)
        } else { Button { s.go(3) } label: { exportLabel } }
        option(s.t("savetool")) { s.saveTool() }
        option(s.t("circle")) { if s.pro { s.open("circle") } else { s.go(3) } }
    }
    var exportLabel:some View {
        HStack { glyph("export",.ink); Text(s.t("export")) }.primaryAction()
    }
    func machineCard(_ i:Int) -> some View {
        let m = s.work.machines[i]
        let on = s.work.active == i
        let bg:[Color] = on ? [Color(0x1B303E),Color(0x172432)] : [.panel,.panel]
        return ZStack(alignment:.topTrailing) {
            Button {
                if i >= 2 && !s.pro { s.go(3) }
                else { s.work.active = i; s.persist() }
            } label: {
                HStack(spacing:12) {
                    Image(m.art == 1 ? "sc_tormach" : "sc_haas").resizable().scaledToFit()
                        .frame(maxWidth:134,maxHeight:118).accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:9) {
                        Text(m.name).font(ui(19)).padding(.trailing,22)
                        Text(num(m.rpm)+" RPM  •  "+raw(m.hp)+" HP").font(ui(14)).foregroundStyle(Color.muted)
                        if on { StatusBadge(text:"● "+s.t("active")) }
                    }.frame(maxWidth:.infinity,alignment:.leading).multilineTextAlignment(.leading)
                }.padding(.horizontal,10).padding(.vertical,10).frame(minHeight:141).contentShape(Rectangle())
            }
            Button { if i >= 2 && !s.pro { s.go(3) } else { s.open("edit",i) } } label: {
                glyph("dots",.muted).frame(width:44,height:44).contentShape(Rectangle())
            }.accessibilityLabel(s.t("edit"))
        }.background(LinearGradient(colors:bg,startPoint:.topLeading,endPoint:.bottomTrailing))
            .box(.clear,on ? Color(0x1C98D3) : .edge)
    }
}
struct Pro: View {
    @Environment(Shop.self) var s
    let features = ["unlimited","guard","library","extras","offline"]
    let icons = ["layers","bolt","thread","target","shield"]
    var body: some View {
        ZStack(alignment:.topTrailing) {
            ZStack {
                Canvas { ctx,_ in
                    ctx.translateBy(x:119,y:119)
                    let c = Color(0x2E7194).opacity(0.7)
                    for r:CGFloat in [98,86,62,48] {
                        ctx.stroke(Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2)),with:.color(c))
                    }
                    for i in 0..<72 {
                        var p = Path()
                        p.move(to:.init(x:0,y:98)); p.addLine(to:.init(x:0,y:i%3 == 0 ? 106 : 102))
                        ctx.stroke(p,with:.color(c)); ctx.rotate(by:.degrees(5))
                    }
                }.frame(width:238,height:238)
                art("emblem",218)
            }.frame(maxWidth:.infinity)
            circleButton("x",s.t("close")) { s.go(0) }
        }
        HStack(spacing:7) { Text("SpeedCut"); Text("Pro").foregroundStyle(Color.gold) }
            .font(ui(38)).italic().tracking(-1.7).frame(maxWidth:.infinity)
        Text(s.t("tagline")).font(ui(15)).foregroundStyle(Color.muted).frame(maxWidth:.infinity)
        rule()
        ForEach(features.indices,id:\.self) { i in
            HStack(spacing:14) { glyph(icons[i]); Text(s.t(features[i])).font(ui(16)) }.frame(minHeight:30)
        }
        rule()
        if !s.pro {
            Text(s.product?.displayPrice ?? "$14.99").font(ui(42)).tracking(-1.8).frame(maxWidth:.infinity)
            Text(s.t("once")).font(ui(14)).foregroundStyle(Color.muted).frame(maxWidth:.infinity)
        }
        Button { Task { await s.buy() } } label: {
            HStack { glyph("unlock",.ink); Text(s.t(s.pro ? "forever" : "unlock")) }.primaryAction()
        }.disabled(s.busy || s.pro)
        HStack {
            Button(s.t("restore")) { Task { await s.buy(restore:true) } }.disabled(s.busy)
            Text("•")
            Link(s.t("privacy"),destination:s.privacy)
        }.font(ui(13)).foregroundStyle(Color.muted).frame(maxWidth:.infinity,minHeight:44)
    }
}
