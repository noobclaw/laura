import SwiftUI

struct Calculator: View {
    @EnvironmentObject var s: Store
    @State private var settings = false
    @State private var save = false
    @State private var name = ""
    @State private var large = false
    var d: Layout { s.layout }
    var cuts: [Cut] { d.cuts(s.metric,s.pro,s.t) }
    var body: some View {
        VStack(spacing:16) {
            HStack(spacing:0) {
                txt(s.t(d.kind),30).lineLimit(1).minimumScaleFactor(0.55)
                Spacer(minLength:2)
                Button {
                    if !d.stair && d.n("hap") <= 0 { s.notice = "badSeat" }
                    else { name = s.title; save = true }
                } label: { icon("save").frame(width:40,height:44) }.accessibilityLabel(s.t("save"))
                Button { settings = true } label: { icon("dots").frame(width:40,height:44) }.accessibilityLabel(s.t("settings"))
            }.frame(height:54)
            Blueprint(data:d).overlay(alignment:.topTrailing) {
                Button { large = true } label: {
                    icon("expand",18,.white).frame(width:36,height:36).panel(.white.opacity(0.08),.white.opacity(0.2),10)
                }.padding(10).accessibilityLabel(s.t("expand"))
            }
            if !d.stair { switcher }
            fields(Array(d.fields.prefix(2)))
            HStack {
                txt(s.t(d.stair ? "cuts" : d.mode+"Title"),19)
                Spacer()
                Button {
                    if !d.stair && d.n("hap") <= 0 { s.notice = "badSeat"; return }
                    UIPasteboard.general.string = cuts.filter { !$0.locked }.map { $0.label+"  "+$0.value }.joined(separator:"\n")
                    s.notice = "copied"
                } label: { HStack(spacing:6) { icon("copy",16,rust); txt(s.t("copy"),14,false,rust) } }
            }.padding(.top,6)
            rows(Array(cuts.prefix(d.stair ? 3 : 4)))
            if d.stair { guardCard }
            Toggle(isOn:$s.metric) { txt(s.t("metric")) }
            fields(Array(d.fields.dropFirst(2)))
            if d.stair {
                Picker(s.t("layout"),selection:Binding(get:{d.n("flush")},set:{s.layout.values["flush"] = $0})) {
                    Text(s.t("standard")).tag(0.0)
                    Text(s.t("flush")).tag(1.0)
                }.pickerStyle(.segmented)
            }
            rows(Array(cuts.dropFirst(d.stair ? 3 : 4)))
            details
        }
        .alert(s.t("save"),isPresented:$save) {
            TextField(s.t("name"),text:$name)
            Button(s.t("cancel"),role:.cancel) {}
            Button(s.t("save")) { s.save(clean) }.disabled(clean.isEmpty || clean.count > 40)
        } message: { Text(s.pro ? s.t("history") : s.t("overwrite")) }
        .sheet(isPresented:$settings) { Settings() }
        .sheet(isPresented:$large) { Zoom(data:d) }
    }
    var clean: String { name.trimmingCharacters(in:.whitespacesAndNewlines) }
    func fields(_ keys: [String]) -> some View {
        LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible())],spacing:12) {
            ForEach(keys,id:\.self) { k in
                DimensionField(data:$s.layout,key:k,locked:!s.pro && ["seat","spacing","depth","overhang"].contains(k))
            }
        }
    }
    var switcher: some View {
        HStack(spacing:0) {
            ForEach(modes,id:\.self) { k in
                let selected = d.mode == k
                Button {
                    if k == "common" || s.pro { s.layout.mode = k } else { s.pay = true }
                } label: {
                    txt(s.t(k),14,true,selected ? .white : gray).lineLimit(1).minimumScaleFactor(0.65)
                        .frame(maxWidth:.infinity,minHeight:34).background(selected ? ink : .clear,in:RoundedRectangle(cornerRadius:8))
                }
            }
        }.padding(3).background(color(0xe9e7e2),in:RoundedRectangle(cornerRadius:11))
    }
    func rows(_ values: [Cut]) -> some View {
        VStack(spacing:0) {
            ForEach(values.indices,id:\.self) { i in
                let c = values[i]
                let accent = !d.stair && d.mode != "common" && (d.mode == "jack" ? c.icon == "jack" : c.icon == "hip")
                if i > 0 { Divider() }
                HStack(spacing:10) {
                    icon(c.icon,21,rust)
                    txt(c.label,16,false).minimumScaleFactor(0.75)
                    Spacer(minLength:0)
                    if c.locked { icon("lock",15,rust) }
                    txt(c.value,18,true,c.locked || accent ? rust : ink).lineLimit(1).minimumScaleFactor(0.57).monospacedDigit().layoutPriority(1)
                }.frame(minHeight:d.stair ? 52 : 48).contentShape(Rectangle()).onTapGesture { if c.locked { s.pay = true } }
            }
        }.padding(.horizontal,15).panel()
    }
    var guardCard: some View {
        let pass = d.n("pass") == 1
        let tone = color(pass ? 0x116635 : 0xae351c)
        return HStack(spacing:12) {
            icon(pass ? "shield" : "ruler",32,tone)
            VStack(alignment:.leading,spacing:6) {
                HStack {
                    txt("IRC R311.7",15,true,tone)
                    txt(s.t(pass ? "pass" : "check"),12,true,.white).padding(4).background(tone,in:RoundedRectangle(cornerRadius:5))
                }
                txt(s.t("throat")+"  "+d.display("throat",s.metric)+"  "+(d.n("throat") >= 3.5 ? "OK" : s.t("check")),14,false,tone)
            }
            Spacer()
        }.padding(.horizontal,15).frame(minHeight:72).panel(color(pass ? 0xe9f6ed : 0xffece0),color(pass ? 0xbedfc9 : 0xffb18f))
    }
    @ViewBuilder var details: some View {
        if d.stair {
            txt("R ≤ 7-3/4″   ·   T ≥ 10″   ·   "+s.t("throat")+" ≥ 3-1/2″\n2R + T   24″ – 25″",14,false,gray)
            txt(s.t("limit"),14,false,gray)
            DisclosureGroup(s.t("marks")) {
                ForEach(1...Int(d.n("risers")),id:\.self) { i in
                    HStack { txt("#\(i)"); Spacer(); txt(measure(Double(i)*d.n("unit"),s.metric,true)) }
                }
            }
        } else if s.pro && d.n("hap") <= 0 { txt(s.t("badSeat"),16,true,rust) }
    }
}

struct Zoom: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    let data: Layout
    @State private var scale = 1.0
    var body: some View {
        VStack {
            HStack { Slider(value:$scale,in:1...3); Button("OK") { dismiss() } }.padding()
            GeometryReader { geo in
                ScrollView([.horizontal,.vertical]) {
                    Blueprint(data:data).frame(width:geo.size.width*scale)
                }
            }
        }
    }
}
