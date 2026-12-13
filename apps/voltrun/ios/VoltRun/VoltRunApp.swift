import SwiftUI
import StoreKit

@main struct VoltRunApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Home().environmentObject(store).preferredColorScheme(.dark)
                .task { await store.listen() }
                .task { await store.refresh(); await store.loadProduct() }
                .onChange(of:phase) { _,p in if p == .active { Task { await store.refresh() } } }
        }
    }
}

extension Color {
    init(_ hex:Int) {
        self.init(red:Double(hex >> 16)/255,green:Double((hex >> 8)&255)/255,blue:Double(hex&255)/255)
    }
}
let navy = Color(0x0D141C), panel = Color(0x151F2B), input = Color(0x192431)
let gold = Color(0xFFB424), amber = Color(0xF59E0B), ink = Color(0xF8FAFC)
let hint = Color(0xA4B3C4), edge = Color(0x2B3847), green = Color(0x55DF92), bad = Color(0xFF927E)

func txt(_ s:String,_ n:CGFloat = 15,_ c:Color = ink,_ bold:Bool = true) -> Text {
    Text(verbatim:s).font(.custom(bold ? "Inter-Bold" : "Inter-Medium",size:n,relativeTo:.body))
        .tracking(-n*0.026).foregroundColor(c)
}
func pic(_ name:String,_ c:Color = hint,_ size:CGFloat = 21) -> some View {
    Image("ic_"+name).renderingMode(.template).resizable().scaledToFit()
        .frame(width:size,height:size).foregroundStyle(c).accessibilityHidden(true)
}
extension View {
    func card(_ bg:Color = panel,_ radius:CGFloat = 18) -> some View {
        background(bg).clipShape(RoundedRectangle(cornerRadius:radius))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(edge,lineWidth:1))
    }
}
func action(_ label:String,_ icon:String,_ go:@escaping ()->Void) -> some View {
    Button(action:go) {
        HStack(spacing:9) { pic(icon,navy); txt(label,16,navy) }
            .padding(10).frame(maxWidth:.infinity,minHeight:55)
            .background(LinearGradient(colors:[Color(0xFFB526),amber],startPoint:.top,endPoint:.bottom))
            .clipShape(RoundedRectangle(cornerRadius:14))
    }
}
func choices(_ labels:[String],_ selected:Int,_ go:@escaping (Int)->Void) -> some View {
    HStack(spacing:0) {
        ForEach(labels.indices,id:\.self) { i in
            Button { go(i) } label: {
                txt(labels[i],14,i == selected ? navy : hint)
                    .minimumScaleFactor(0.75).padding(4).frame(maxWidth:.infinity,minHeight:40)
                    .background(i == selected ? amber : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius:9)).contentShape(Rectangle())
            }.accessibilityAddTraits(i == selected ? .isSelected : [])
        }
    }.padding(4).card(panel,13)
}
func field(_ label:String,_ value:String,_ go:@escaping ()->Void) -> some View {
    Button(action:go) {
        VStack(alignment:.leading,spacing:5) {
            txt(label,12,hint,false)
            HStack(spacing:3) {
                txt(value,18).minimumScaleFactor(0.68).lineLimit(1)
                Spacer(minLength:0)
                pic("chevron",hint,15)
            }
        }.padding(.horizontal,11).padding(.vertical,9).frame(maxWidth:.infinity,minHeight:70,alignment:.leading).card(input,13)
    }
}
func statusBadge(_ pass:Bool,_ label:String) -> some View {
    let c = pass ? green : bad
    return HStack(spacing:4) { pic(pass ? "check" : "close",c,15); txt(label,12,c) }
        .padding(.vertical,5).padding(.horizontal,8).background(c.opacity(0.13)).cornerRadius(7)
}
func num(_ x:Double) -> String { String(x).replacingOccurrences(of:"\\.0$",with:"",options:.regularExpression) }
func adjustment(_ r:Run) -> String {
    if r.factor(r.col) == 0 { return "—" }
    return "\(r.base(r.col)) A × \(fmt(r.factor(r.col))) × \(fmt(r.bundle)) = \(fmt(r.adjusted(r.col))) A"
}

struct Home: View {
    @EnvironmentObject var s: Store
    @State private var page = ""
    @State private var previous = 0
    @State private var selected: SheetRecord?
    @State private var exportURL: URL?
    let tabs = ["bend","voltage","ampacity","runs","Pro"]
    let icons = ["bend","bolt","table","runs","lock"]
    var r: Run { s.run }
    func t(_ key:String) -> String { s.t(key) }
    func go(_ n:Int) {
        if s.tab != 4 { previous = s.tab }
        s.tab = n
        page = ""
    }
    func open(_ key:String,_ paid:Bool = false) {
        if paid && !s.pro { go(4) } else { page = key }
    }
    func add() {
        if r.travel < 0 { s.notice = "short_run" }
        else { open("name",s.rows.count >= 3 || r.advanced) }
    }
    func share(_ item:SheetRecord) {
        guard s.pro else { go(4); return }
        guard item.run.travel >= 0 else { s.notice = "short_run"; return }
        do { exportURL = try s.pdf(item); page = "share" }
        catch { s.notice = "fileerror" }
    }
    var body: some View {
        VStack(spacing:0) {
            ScrollView {
                VStack(spacing:16) {
                    if s.tab == 4 { proPage }
                    else {
                        header
                        switch s.tab {
                        case 0: bending
                        case 1: voltage
                        case 2: ampacity
                        default: sheets
                        }
                        txt(t("warning_note"),12,hint,false).frame(maxWidth:.infinity,alignment:.leading)
                    }
                }.frame(maxWidth:580).padding(.horizontal,20).padding(.vertical,12).frame(maxWidth:.infinity)
            }.id(s.tab)
            navigation
        }
        .buttonStyle(.plain).tint(gold).background(navy.ignoresSafeArea())
        .onChange(of:s.pro,initial:true) { _,pro in
            if !pro && r.advanced { s.run.mode = 0; s.run.ambient = 30; s.run.ccc = 3 }
        }
        .sheet(isPresented:Binding(get:{ !page.isEmpty },set:{ if !$0 { page = "" } })) {
            if page == "share", let url = exportURL {
                SharePanel(url:url)
            } else {
                Editor(page:page,selected:selected,close:{page = ""},pay:{go(4)},saved:{go(3)},draft:r)
                    .environmentObject(s).presentationDetents([.medium,.large])
            }
        }
        .alert("VoltRun",isPresented:Binding(get:{ s.notice != nil && page.isEmpty },set:{ if !$0 { s.notice = nil } })) {
            Button("OK") { s.notice = nil }
        } message: { txt(t(s.notice ?? "")) }
    }
    var navigation: some View {
        HStack(alignment:.top,spacing:0) {
            ForEach(tabs.indices,id:\.self) { i in
                let c = i == s.tab ? gold : hint
                Button { go(i) } label: {
                    VStack(spacing:6) {
                        Capsule().fill(i == s.tab ? amber : .clear).frame(width:44,height:3).padding(.bottom,6)
                        pic(icons[i],c,24)
                        txt(t(tabs[i]),11,c).lineLimit(2).minimumScaleFactor(0.7)
                    }.frame(maxWidth:.infinity).contentShape(Rectangle())
                }.accessibilityAddTraits(i == s.tab ? .isSelected : [])
            }
        }.padding(.bottom,8).background(Color(0x111A24).ignoresSafeArea())
    }
    @ViewBuilder var header: some View {
        HStack(spacing:5) {
            Image(systemName:"bolt.fill").font(.system(size:25)).foregroundStyle(gold)
            txt("VoltRun",24).italic().bold()
            Spacer()
            Button { go(4) } label: {
                HStack(spacing:4) { pic("shield",gold,15); txt(t("zero"),11,gold) }
                    .padding(7).card(amber.opacity(0.07),7)
            }
            Button { open("settings") } label: { pic("gear").frame(width:44,height:44) }.accessibilityLabel(t("settings"))
        }
        HStack {
            txt(t(["title","drop","ampacity","runs"][s.tab]),30).minimumScaleFactor(0.65).lineLimit(2)
            if s.tab == 2 { txt("NEC 310.16",12,hint).padding(6).card(input,7) }
            Spacer()
            let key = ["more","target","warning_note","settings"][s.tab]
            Button { open(key) } label: { pic(s.tab < 2 ? "sliders" : "info").frame(width:40,height:40) }
                .accessibilityLabel(t(key == "target" ? "drop" : key))
        }
    }
    @ViewBuilder var bending: some View {
        choices(modes.prefix(3).map(t),r.mode) { i in
            if i == 1 && !s.pro { go(4) } else { s.run.mode = i }
        }
        if r.mode >= 3 { txt(t(modes[r.mode]),16,gold) }
        HStack(spacing:10) {
            field(t("conduit"),r.conduit) { open("conduit") }.frame(minWidth:115)
            if r.mode == 2 { field(t("deduct"),inches(r.deduct)) { open("deduct") } }
            else if r.mode == 1 { field(t("angle"),"45°") { open("more") } }
            else { field(t("angle"),num(r.angle)+"°") { open("angle") } }
            field(t("height"),inches(r.height)) { open("height") }
        }
        if r.mode == 2 { field(t("radius")+" · "+t("gain")+" "+inches(r.gain),inches(r.radius)) { open("radius") } }
        if r.mode == 3 { field(t("roll"),inches(r.roll)) { open("roll") } }
        if r.mode == 4 { field(t("width"),inches(r.width)) { open("width") } }
        VStack(spacing:0) {
            Blueprint(r:r,mark:t("mark"))
                .overlay(alignment:.topTrailing) {
                    Button { open("blueprint") } label: { pic("expand",hint,16).padding(9).card(input,9) }
                        .padding(11).accessibilityLabel(t("title"))
                }
            HStack(spacing:14) {
                result("travel",r.mode == 1 ? "spacing" : r.mode == 2 ? "mark" : "travel",r.travel)
                Divider().frame(height:60)
                result("shrink",r.mode == 2 ? "deduct" : "shrink",r.shrink)
            }.padding(20)
        }.card()
        action(t("add"),"plus",add)
        Button { open("more") } label: { txt(t("rolling")+"  ·  "+t("four"),14,gold) }
    }
    func result(_ icon:String,_ name:String,_ value:Double) -> some View {
        VStack(alignment:.leading,spacing:4) {
            HStack { pic(icon,hint,17); txt(t(name),14,hint) }
            txt(value < 0 ? t("short_run") : inches(value),32,value < 0 ? bad : gold).minimumScaleFactor(0.5).lineLimit(1)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    @ViewBuilder var voltage: some View {
        HStack(spacing:12) {
            field(t("system"),num(r.volts)+"V \(r.phase)Φ") { open("system") }
            field(t("load"),num(r.load)+"A") { open("load") }
        }
        HStack(spacing:12) {
            field(t("feet"),num(r.feet)+" ft") { open("feet") }
            field(t("wire"),r.conductor) { open("wire") }
        }
        Button { open("target") } label: {
            Dial(r:r).overlay {
                VStack(spacing:2) {
                    txt("VD  ·  "+fmt(r.drop)+" V",12,hint)
                    txt(fmt(r.percent)+"%",r.percent < 10 ? 46 : 32).minimumScaleFactor(0.45).lineLimit(1)
                    HStack {
                        txt("NEC \(r.target)%",14,hint)
                        let ok = r.percent <= Double(r.target)
                        statusBadge(ok,t(ok ? "pass" : "high"))
                    }
                }.padding(.top,32).padding(.horizontal,60)
            }.overlay(alignment:.topTrailing) { pic("info",hint,18).padding(16) }.card()
        }
        Button { open("count",true) } label: { fillCard }
        action(t("add"),"plus",add)
        txt(t("min_area")+" · "+fmt(ceil(r.minCM(r.target)),0)+" cmil",14,hint)
        power
    }
    var fillCard: some View {
        VStack(spacing:10) {
            HStack {
                pic("link",gold)
                txt(t("fill"),20)
                Spacer()
                txt("NEC Ch. 9",12,hint)
            }
            HStack(spacing:12) {
                ZStack {
                    Circle().fill(LinearGradient(colors:[ink,hint,edge,ink],startPoint:.top,endPoint:.bottom))
                    Circle().fill(navy).padding(5)
                    strand(hint).offset(y:-10)
                    strand(ink).offset(x:-9,y:5)
                    strand(Color(0x228951)).offset(x:9,y:5)
                }.frame(width:52,height:52)
                VStack(alignment:.leading,spacing:4) {
                    txt("\(r.count)× "+wireLabel(r.wire)+" THHN",16)
                    txt(r.conduit,14,hint)
                }
                Spacer()
                pic(s.pro ? "chevron" : "lock")
            }
            if s.pro {
                HStack {
                    txt(fmt(r.fill,1)+"%",25)
                    statusBadge(r.fits,r.fits ? "OK" : t("high"))
                    Spacer()
                    txt("\(r.limit)% "+t("max_label"),13,hint)
                }
                GeometryReader { geo in
                    Capsule().fill(edge)
                    Capsule().fill(r.fits ? green : bad).frame(width:geo.size.width*min(1,r.fill/Double(r.limit)))
                }.frame(height:9)
            } else { txt("VoltRun Pro  ›",14,gold).frame(maxWidth:.infinity,alignment:.leading) }
        }.padding(16).card()
    }
    func strand(_ c:Color) -> some View {
        Circle().fill(c).frame(width:18,height:18)
            .overlay(Circle().fill(r.metal == 0 ? gold : hint).frame(width:12,height:12).overlay(Circle().stroke(navy)))
    }
    var power: some View {
        VStack(alignment:.leading,spacing:12) {
            txt(t("ohm")+"  ·  DC",18)
            txt("R = V / I  ·  "+fmt(r.volts/r.load)+" Ω     VI = "+fmt(r.volts*r.load)+" W",14,hint)
            Divider()
            txt(t("power"),18,gold)
            if s.pro {
                txt(num(r.volts)+" V   ·   "+num(r.load)+" A   ·   3Φ",14,hint)
                HStack {
                    field(t("pf"),num(r.pf)) { open("pf") }
                    field(t("eff"),num(r.eff)) { open("eff") }
                }
                field(t("hp"),num(r.hp)+" hp") { open("hp") }
                txt(t("estimate")+"  ·  "+fmt(r.kw)+" kW  ·  FLA "+fmt(r.fla)+" A",16,gold)
            } else { Button { go(4) } label: { txt("VoltRun Pro  ›",15,gold) } }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(16).card()
    }
    @ViewBuilder var ampacity: some View {
        choices([t("cu"),t("al")],r.metal) { i in
            s.run.metal = i
            s.run.wire = max(r.wire,i)
        }
        VStack(spacing:0) {
            HStack(spacing:0) {
                ForEach(["AWG/kcmil"]+temps,id:\.self) { name in
                    txt(name,14,hint).minimumScaleFactor(0.7).lineLimit(1).frame(maxWidth:.infinity)
                }
            }.frame(minHeight:44).background(Color(0x202C3B))
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(gauges.indices,id:\.self) { i in ampRow(i) }
                }
            }.frame(height:390)
        }.card()
        HStack {
            txt("●",12,green)
            txt(t("table_note"),12,hint)
            Spacer()
            txt("14 AWG – 500 kcmil",12,hint)
        }
        action(t("share"),"share") { share(SheetRecord(name:t("current"),run:r)) }
        txt(t("derate")+"  ·  "+r.conductor+"  "+temps[r.col],18)
        if s.pro {
            field(t("ambient"),"\(r.ambient) °C") { open("ambient") }
            field(t("ccc"),String(r.ccc)) { open("ccc") }
            txt(adjustment(r),20,gold)
        } else { Button { go(4) } label: { txt("VoltRun Pro  ›",16,gold) } }
        action(t("add"),"plus",add)
    }
    func ampRow(_ i:Int) -> some View {
        let active = i == r.wire
        return HStack(spacing:0) {
            txt((i < 13 ? "#" : "")+gauges[i],15,active ? gold : ink).frame(maxWidth:.infinity)
            ForEach(0..<3,id:\.self) { j in
                let a = amps[i][r.metal*3+j], cell = active && j == r.col
                Button { s.run.wire = i; s.run.col = j } label: {
                    txt(a == 0 ? "—" : "\(a)A",15,cell ? navy : active ? gold : ink,active)
                        .frame(maxWidth:.infinity,minHeight:32)
                        .background(cell ? amber : .clear).cornerRadius(7).padding(4).contentShape(Rectangle())
                }.disabled(a == 0)
            }
        }.frame(minHeight:43.45).background(active ? amber.opacity(0.14) : panel)
            .overlay(alignment:.bottom) { Divider() }
            .overlay(alignment:.leading) { if active { Rectangle().fill(amber).frame(width:3) } }
    }
    @ViewBuilder var sheets: some View {
        txt(s.pro ? t("unlimited") : t("free_limit")+"  ·  \(s.rows.count)/3",14,hint)
        action(t("add"),"plus",add)
        ForEach(s.rows) { item in
            let job = item.run
            VStack(alignment:.leading,spacing:9) {
                txt(item.name,19)
                txt(job.conduit+"  ·  "+job.conductor+"  ·  "+num(job.feet)+" ft",14,hint)
                txt(t(modes[job.mode])+"   /   VD "+fmt(job.percent)+"%",15,gold)
                HStack {
                    Button {
                        if !s.pro && job.advanced { go(4) } else { s.run = job; go(0) }
                    } label: { txt(t("open_run"),14,gold) }
                    Button { share(item) } label: { pic("share",gold).frame(width:44,height:44) }.accessibilityLabel(t("share"))
                    Spacer()
                    Button { selected = item; open("delete_run") } label: { txt(t("delete_run"),14,bad) }
                }
            }.padding(16).card()
        }
    }
    var proPage: some View {
        VStack(spacing:16) {
            ZStack(alignment:.topTrailing) {
                Hero()
                Button { go(previous) } label: { pic("close",ink,18).padding(9).card(input,20) }.accessibilityLabel(t("close_btn"))
            }
            HStack(spacing:9) { txt("VoltRun",40).italic(); txt("Pro",40,gold).italic() }
            txt(t("forever"),16,hint)
            Divider()
            feature("layers",t("unlimited"))
            feature("bend",t("saddle")+" · "+t("four")+" · "+t("rolling"))
            feature("fill","NEC Ch. 9 · "+t("fill")+" · "+t("derate"))
            feature("bolt",t("power"))
            feature("share",t("share"))
            feature("shield",t("zero"))
            Divider()
            if s.pro { statusBadge(true,t("forever")) }
            else {
                txt(s.product?.displayPrice ?? "$19.99",42)
                txt(t("once"),14,hint)
                action(s.busy ? "…" : t("unlock"),"lock") { Task { await s.buy() } }.disabled(s.busy)
            }
            HStack(spacing:12) {
                Button { Task { await s.restore() } } label: { txt(t("restore"),13,hint) }
                txt("•",12,hint)
                Link(destination:s.privacy) { txt(t("privacy"),13,hint) }
            }.padding(.vertical,8)
        }
    }
    func feature(_ icon:String,_ label:String) -> some View {
        HStack(spacing:14) { pic(icon,gold); txt(label); Spacer() }.padding(.vertical,3)
    }
}
struct Hero: View {
    var body: some View {
        ZStack {
            Canvas { ctx,size in
                for i in -2...2 {
                    for sign: CGFloat in [-1,1] {
                        func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint {
                            CGPoint(x:size.width*(0.5+sign*x),y:size.height*(0.5+sign*y))
                        }
                        var p = Path()
                        let y = CGFloat(i)
                        p.move(to:point(0.5,y*0.09))
                        p.addLine(to:point(0.35,y*0.09))
                        p.addLine(to:point(0.26,y*0.15))
                        p.addLine(to:point(0.05,y*0.15))
                        ctx.stroke(p,with:.color(amber),lineWidth:1.25)
                    }
                }
            }
            Image("Hero").resizable().scaledToFit().frame(width:196,height:196)
                .mask(RadialGradient(colors:[.black,.black,.clear],center:.center,startRadius:60,endRadius:112))
        }.frame(height:196)
    }
}
