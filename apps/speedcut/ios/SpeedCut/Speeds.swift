import SwiftUI

struct Parameter: View {
    @Environment(Shop.self) var s
    let i:Int
    @State private var draft:String?
    var body: some View {
        entry(s.label(i),Binding(get:{ draft ?? raw(s.cut.values[i]) },set:{
            draft = String($0.prefix(16))
            s.cut.edit(i,draft?.decimal ?? 0)
        }))
    }
}
struct Speeds: View {
    @Environment(Shop.self) var s
    var body: some View {
        let c = s.cut
        let result = c.valid ? c.solve(s.machine,guardPower:s.pro) : nil
        header(s.t("speedtitle"),"gear",s.t("settings")) { s.open("settings") }
        choice(operations.map(s.t),c.mode) { i in
            if i == 2 && !s.pro { s.go(3) }
            else if i != c.mode { s.cut = c.preset([0,2,4][i]); s.revision += 1 }
        }
        VStack(spacing:0) {
            option(s.t(materials[c.material]),"block") { s.open("material") }
            rule().padding(.leading,56)
            option(s.toolName(c),artFor(c.tool)) { s.open("tool") }
        }.box()
        if let result { Readout(r:result) }
        else { Text(s.t("invalid")).foregroundStyle(Color.gold).padding().frame(maxWidth:.infinity).box() }
        HStack {
            Text(s.t("parameters")).font(ui(18))
            Spacer()
            choice(["in","mm"],c.metric ? 1 : 0,mini:true) { s.cut.units($0 == 1); s.revision += 1 }
        }
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:c.mode == 0 ? 3 : 2),spacing:10) {
            ForEach(c.fields,id:\.self) { Parameter(i:$0) }
        }.id(s.revision)
        HStack(spacing:8) {
            Text(s.t(["thinning","perrev","css"][c.mode])).font(ui(15))
            Spacer(minLength:2)
            Text(detail(result)).font(jet(13)).foregroundStyle(Color.gold)
            if c.mode == 0 {
                Toggle(s.t("thinning"),isOn:Binding(get:{ s.cut.thin },set:{ value in
                    if s.pro { s.cut.thin = value } else { s.go(3) }
                })).labelsHidden().tint(.coolant)
            }
        }.padding(.horizontal,14).frame(minHeight:62).box()
        option(s.machine.name,detail:"\(num(s.machine.rpm)) RPM · \(raw(s.machine.hp)) HP") { s.go(2) }
        Button { s.saveTool() } label: { Text(s.t("savetool")).primaryAction() }.disabled(!c.valid)
        option(s.t("circle"),color:.active) { if s.pro { s.open("circle") } else { s.go(3) } }
        Text(s.t("note")).font(ui(13,false)).foregroundStyle(Color.muted)
    }
    func detail(_ r:ResultCut?) -> String {
        guard let r else { return "—" }
        switch s.cut.mode {
        case 0: return "RCTF "+num(r.factor,2)+"×"
        case 1: return num(s.cut.chip*s.cut.z*r.scale,4)+" "+s.cut.unit
        default: return "CSS"
        }
    }
}
struct Readout: View {
    @Environment(Shop.self) var s
    let r:ResultCut
    var metric:Bool { s.cut.metric }
    let line = Color(0x285065)
    var body: some View {
        VStack(spacing:0) {
            Canvas { context,size in
                for x in stride(from:CGFloat.zero,to:size.width,by:9) {
                    context.fill(Path(CGRect(x:x,y:0,width:1,height:6)),with:.color(Color(0x2683AC).opacity(0.6)))
                }
            }.frame(height:6)
            HStack(spacing:0) {
                primary("rpm","RPM",num(r.rpm))
                line.frame(width:1)
                primary("feed",metric ? "mm/min" : "IPM",num(r.feed,metric ? 0 : 1))
            }.fixedSize(horizontal:false,vertical:true).padding(.vertical,16)
            line.frame(height:1)
            HStack(spacing:0) {
                secondary("MRR",num(r.mrr,2),metric ? "cm³/min" : "in³/min",false)
                line.frame(width:1)
                secondary(s.t("spindle"),num(r.displayPower,2),metric ? "kW" : "HP",true)
            }.fixedSize(horizontal:false,vertical:true).padding(.vertical,14)
            if r.rpmLimited || r.powerLimited {
                let flags = (r.rpmLimited ? "RPM ↑  " : "")+(r.powerLimited ? "HP ↑  " : "")
                let key = r.powerLimited && !s.pro ? "exceeded" : "limited"
                Text(flags+s.machine.name+" · "+s.t(key)).font(ui(13)).foregroundStyle(Color.gold)
                    .padding(.horizontal,12).padding(.bottom,12)
            }
        }.background(LinearGradient(colors:[Color(0x112938),Color(0x13222F),Color(0x102634)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .box(.clear,Color(0x205776),17)
    }
    func primary(_ icon:String,_ name:String,_ value:String) -> some View {
        Button { s.open(icon) } label: {
            VStack(alignment:.leading,spacing:2) {
                HStack(spacing:7) { glyph(icon,.active,18); Text(name).font(ui(14)).foregroundStyle(Color.active) }
                Text(value).font(jet(52)).tracking(-3.5).lineLimit(1).minimumScaleFactor(0.2)
            }.padding(.leading,17).padding(.trailing,5).frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    func secondary(_ name:String,_ value:String,_ unit:String,_ check:Bool) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(name).font(ui(13)).foregroundStyle(Color.muted)
            HStack(spacing:4) {
                Text(value).font(jet(19)).tracking(-0.7).lineLimit(1).minimumScaleFactor(0.4)
                Text(unit).font(ui(12))
                if check && !r.rpmLimited && !r.powerLimited { StatusBadge(text:"OK") }
            }
        }.padding(.leading,17).padding(.trailing,4).frame(maxWidth:.infinity,alignment:.leading)
    }
}
