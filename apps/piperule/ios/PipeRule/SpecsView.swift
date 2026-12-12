import SwiftUI

struct SpecsView: View {
    @Environment(Model.self) var m
    @State private var p = Catalog.shared[9]
    @State private var sch = 40
    @State private var cls = 150
    @State private var metric = false
    var flange: Flange { p.flanges[String(cls)]! }
    var wall: Double { (p.wall[String(sch)] ?? nil) ?? 0 }
    func length(_ x: Double,_ fraction: Bool = true) -> String {
        if metric { return (x*25.4).fixed(2)+" mm" }
        return fraction ? M.format(x,16,false) : x.fixed(3)+"″"
    }
    func select(_ next: Pipe,_ s: Int) {
        guard Access.canUse(m.store.pro,next.nps,s) else { m.paywall = true; return }
        p = next; sch = s
    }
    func field(_ key: String,_ value: String) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(m.t(key).uppercased()).fitted(11,mono:true).foregroundStyle(m.dim)
            HStack { Text(value).fitted(21,mono:true); Spacer(); Image(systemName:"chevron.down").font(.caption) }
        }.padding(.horizontal,13).frame(height:66).background(m.surface,in:RoundedRectangle(cornerRadius:10))
    }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text(m.t("pipe_specs")).fitted(27); Spacer()
                Segments(items:["in","mm"],selected:metric ? 1 : 0) { metric = $0 == 1 }.frame(width:96)
            }.frame(height:66)
            HStack(spacing:10) {
                Menu {
                    ForEach(Catalog.shared,id:\.nps) { pipe in
                        Button(M.format(pipe.nps,16,false)) {
                            select(pipe,(pipe.wall[String(sch)] ?? nil) == nil ? 10 : sch)
                        }
                    }
                } label: { field("size",M.format(p.nps,16,false)) }
                Menu {
                    ForEach([10,40,80,160],id:\.self) { s in
                        if (p.wall[String(s)] ?? nil) != nil {
                            Button("Sch \(s)") { select(p,s) }
                        }
                    }
                } label: { field("schedule","Sch \(sch)") }
            }
            section(0,m.t("pipe"),[m.t("outside"),m.t("inside"),m.t("wall")],
                    [length(p.od,false),length(p.od-2*wall,false),length(wall,false)])
            section(1,m.t("elbow"),["90° "+m.t("long_radius"),"45° "+m.t("long_radius"),"90° "+m.t("short_radius")],
                    [length(p.lr90),length(p.lr45),length(p.sr90)])
            section(2,m.t("flange")+" \(cls) ⌄",[m.t("outside"),m.t("circle"),m.t("bolts")],
                    [length(flange.od),length(flange.boltCircle),"\(flange.boltCount) × "+length(flange.boltDiameter)])
            PrimaryAction(m.t("apply_calc")+"   →") {
                m.pipe = p; m.schedule = sch; m.deduct = true
                if !(1...2).contains(m.mode) { m.choose(1) }
                m.tab = 0
            }.padding(.top,8)
        }.onAppear { p = m.pipe; sch = m.schedule }
    }
    func section(_ i: Int,_ title: String,_ labels: [String],_ values: [String]) -> some View {
        VStack(spacing:0) {
            HStack {
                Text(title).fitted(19); Spacer()
                Text("ASME "+["B36.10M","B16.9","B16.5"][i]).fitted(11,mono:true).foregroundStyle(m.dim)
            }.frame(height:50).contentShape(Rectangle()).onTapGesture { if i == 2 { cls = 450-cls } }
            HStack(spacing:15) {
                Canvas { ctx,_ in Plot(ctx:ctx).cad(i,p,wall,flange,m.fg) }.frame(width:110,height:100)
                VStack(spacing:12) {
                    ForEach(0..<3,id:\.self) { j in
                        HStack {
                            Text(labels[j]).fitted(14).foregroundStyle(m.dim); Spacer(minLength:4)
                            Text(values[j]).fitted(16,mono:true).layoutPriority(1)
                        }
                    }
                }
            }.padding(.bottom,12)
            Divider()
        }
    }
}
