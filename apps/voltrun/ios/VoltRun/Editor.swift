import SwiftUI

struct Editor: View {
    @EnvironmentObject var s: Store
    let page: String
    let selected: SheetRecord?
    let close: () -> Void
    let pay: () -> Void
    let saved: () -> Void
    @State var draft: Run
    @State private var raw = ""
    @State private var error = false
    func t(_ key:String) -> String { s.t(key) }
    var key: String { page == "system" ? "volts" : page }
    var value: String? {
        switch key {
        case "count": return num(Double(draft.count))
        case "ambient": return num(Double(draft.ambient))
        case "ccc": return num(Double(draft.ccc))
        case "height": return num(Double(draft.height))
        case "deduct": return num(Double(draft.deduct))
        case "radius": return num(Double(draft.radius))
        case "roll": return num(Double(draft.roll))
        case "width": return num(Double(draft.width))
        case "volts": return num(Double(draft.volts))
        case "load": return num(Double(draft.load))
        case "feet": return num(Double(draft.feet))
        case "pf": return num(Double(draft.pf))
        case "eff": return num(Double(draft.eff))
        case "hp": return num(Double(draft.hp))
        default: return nil
        }
    }
    var unit: String {
        switch key {
        case "height","roll","radius","width","deduct": return " (in)"
        case "volts": return " (V)"
        case "load": return " (A)"
        case "feet": return " (ft)"
        case "ambient": return " (°C)"
        case "hp": return " (hp)"
        default: return ""
        }
    }
    var range: String {
        switch key {
        case "count","ccc": return "1 – 999"
        case "ambient": return "−50 – 85"
        case "pf","eff": return "0.01 – 1"
        default: return "0.001 – 1000000"
        }
    }
    var heading: String {
        let names = ["target":"drop","blueprint":"title","warning_note":"ampacity"]
        return t(names[page] ?? page)+unit
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    txt(heading,23)
                    Spacer()
                    Button(action:close) { pic("close",ink,18).padding(10).card(input,20) }.accessibilityLabel(t("close_btn"))
                }
                content
                if page == "count" || page == "conduit" {
                    choices(Array(races.prefix(3)),draft.race) { draft.race = $0 }
                    choices(Array(races.suffix(2)),draft.race-3) { draft.race = $0+3 }
                    ForEach([0,3],id:\.self) { start in
                        choices(Array(sizes[start..<(start+3)]),draft.size-start) { draft.size = start+$0 }
                    }
                }
                if value != nil || page == "name" {
                    TextField(heading,text:$raw).keyboardType(page == "name" ? .default : page == "ambient" ? .numbersAndPunctuation : .decimalPad)
                        .padding().card(input,13)
                        .onChange(of:raw) { _,text in
                            if text.count > 48 { raw = String(text.prefix(48)) }
                            error = false
                        }
                    if page != "name" { txt(range,14,hint) }
                    if error { txt(t("invalid"),14,bad) }
                }
                if value != nil || ["name","delete_run","conduit","target"].contains(page) {
                    action(t(page == "delete_run" ? page : page == "name" ? "save" : "apply"),"check",apply)
                }
            }.padding(20)
        }.background(navy.ignoresSafeArea()).buttonStyle(.plain).tint(gold)
            .onAppear { raw = value ?? (t("job")+" \(s.rows.count+1)") }
    }
    @ViewBuilder var content: some View {
        switch page {
        case "settings":
            Menu {
                ForEach(languages.indices,id:\.self) { i in
                    Button(languageNames[i]) { s.lang = languages[i] }
                }
            } label: {
                HStack {
                    txt(t("language"))
                    Spacer()
                    txt(languageNames[languages.firstIndex(of:s.lang) ?? 0],16,gold)
                    pic("chevron",hint,16)
                }.padding().card(input,13)
            }
            Link(destination:s.privacy) { txt(t("privacy"),16,gold).padding(.vertical,8) }
            Link(destination:URL(string:"https://256btc.com/support/")!) { txt(t("support"),16,gold) }
            txt("VoltRun 1.0.0",14,hint)
        case "warning_note":
            txt("NEC 310.16 · 310.15(B)(1) · 310.15(C)(1)\n30°C · ≤ 3\n\n"+t("warning_note"))
        case "blueprint": Blueprint(r:draft,mark:t("mark"))
        case "delete_run": txt(selected?.name ?? "")
        case "more":
            ForEach([3,4],id:\.self) { i in
                Button {
                    if s.pro { s.run.mode = i; close() } else { pay() }
                } label: { txt(t(modes[i])+(s.pro ? "" : " · Pro"),17,gold).padding(.vertical,10) }
            }
            txt(t("warning_note"),14,hint)
        case "target":
            choices([t("branch")+" 3%",t("total")+" 5%"],draft.target == 3 ? 0 : 1) { draft.target = 3+2*$0 }
            txt(t("warning_note"),14,hint)
        case "wire":
            choices([t("cu"),t("al")],draft.metal) { draft.metal = $0; draft.wire = max($0,draft.wire) }
            ForEach(draft.metal..<gauges.count,id:\.self) { i in
                Button { draft.wire = i; s.run = draft; close() } label: {
                    txt(wireLabel(i),16,i == draft.wire ? gold : ink).frame(maxWidth:.infinity,minHeight:40,alignment:.leading).contentShape(Rectangle())
                }
            }
        case "angle":
            ForEach(angles,id:\.self) { a in
                Button { s.run.angle = a; close() } label: {
                    txt(num(a)+"°",18,a == draft.angle ? gold : ink).frame(maxWidth:.infinity,minHeight:40,alignment:.leading).contentShape(Rectangle())
                }
            }
        case "system":
            choices(["1Φ","3Φ"],draft.phase == 1 ? 0 : 1) { draft.phase = 1+$0*2 }
        default: EmptyView()
        }
    }
    func apply() {
        if page == "delete_run" {
            _ = s.write(s.rows.filter { $0.id != selected?.id })
            close()
            return
        }
        if page == "name" {
            let name = raw.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !name.isEmpty else { error = true; return }
            guard s.pro || (s.rows.count < 3 && !s.run.advanced) else { pay(); return }
            if s.write([SheetRecord(name:name,run:s.run)]+s.rows) { saved() } else { close() }
            return
        }
        var next = draft
        if value != nil {
            guard let d = Double(raw.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")),
                  d.isFinite, abs(d) <= 1000000 else { error = true; return }
            if ["ccc","count","ambient"].contains(key) && d.rounded() != d { error = true; return }
            switch key {
            case "count": next.count = Int(d)
            case "ambient": next.ambient = Int(d)
            case "ccc": next.ccc = Int(d)
            case "height": next.height = d
            case "deduct": next.deduct = d
            case "radius": next.radius = d
            case "roll": next.roll = d
            case "width": next.width = d
            case "volts": next.volts = d
            case "load": next.load = d
            case "feet": next.feet = d
            case "pf": next.pf = d
            case "eff": next.eff = d
            case "hp": next.hp = d
            default: return
            }
        }
        guard next.valid else { error = true; return }
        if !s.pro && next.advanced { pay(); return }
        s.run = next
        close()
    }
}
