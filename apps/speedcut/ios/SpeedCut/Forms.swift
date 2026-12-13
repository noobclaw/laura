import SwiftUI

struct Forms: View {
    @Environment(Shop.self) var s
    @State private var query = ""
    var body: some View {
        switch s.sheet {
        case "settings":
            option(s.t("language"),detail:languageNames[languages.firstIndex(of:s.language) ?? 0]) { s.open("language") }
            Link(destination:s.privacy) { linkRow(s.t("privacy")) }
            option(s.t("machines"),detail:s.machine.name) { s.go(2) }
            option(s.t("reset")) { s.cut = Cut(); s.close() }
            Link(destination:URL(string:"https://256btc.com/support/")!) { linkRow(s.t("support")) }
        case "language":
            ForEach(languages.indices,id:\.self) { i in
                option(languageNames[i],color:s.language == languages[i] ? .active : .paper) {
                    s.language = languages[i]; s.open("settings")
                }
            }
        case "material":
            ForEach(materials.indices,id:\.self) { i in
                option(s.t(materials[i]),"block") {
                    s.cut.material = i
                    s.cut.speed = speeds[i]*(s.cut.metric ? 0.3048 : 1)
                    s.close()
                }
            }
        case "tool":
            ForEach(tools.indices,id:\.self) { i in
                option(s.t(tools[i]),artFor(i)) {
                    if i == 4 && !s.pro { s.go(3) }
                    else { s.cut = s.cut.preset(i); s.close() }
                }
            }
        case "rpm","feed":
            if s.cut.valid {
                let r = s.cut.solve(s.machine,guardPower:s.pro)
                ReverseForm(value:raw(s.sheet == "rpm" ? r.rpm : r.feed),r:r)
            }
        case "search":
            entry("UN · ISO · NPT",$query,text:true)
            let list = Catalog.shared.threads
            let results = list.indices.filter { i in
                query.isEmpty || norm(list[i].name).contains(norm(query)) || (query.lowercased() == "iso" && list[i].metric)
            }
            if results.isEmpty { Text(s.t("nomatch")).foregroundStyle(Color.muted) }
            LazyVStack {
                ForEach(results,id:\.self) { i in
                    option(list[i].label,detail:i >= 15 && !s.pro ? "Pro" : "") {
                        if i >= 15 && !s.pro { s.go(3) }
                        else { s.thread = i; s.close() }
                    }
                }
            }
        case "circle":
            if s.pro { CircleForm(fields:[s.cut.metric ? "100" : "4","6","0","0","0"]) }
        case "add","edit":
            MachineForm(old:s.index < 0 ? Machine(name:"",rpm:8100,hp:30) : s.work.machines[s.index])
        case "delete","removetool":
            let i = s.index
            let machineRow = s.sheet == "delete"
            if machineRow && s.work.machines.indices.contains(i) || !machineRow && s.work.cards.indices.contains(i) {
                Text(machineRow ? s.work.machines[i].name : s.toolName(s.work.cards[i])).font(ui(18))
                Button {
                    if machineRow {
                        s.work.machines.remove(at:i)
                        if s.work.active == i { s.work.active = 0 }
                        else if s.work.active > i { s.work.active -= 1 }
                    } else { s.work.cards.remove(at:i) }
                    s.close()
                } label: { Text(s.t("delete")).primaryAction() }
            }
        default: EmptyView()
        }
    }
    func norm(_ name:String) -> String {
        name.lowercased().replacingOccurrences(of:"×",with:"x").filter { !" \"-".contains($0) }
    }
    func linkRow(_ name:String) -> some View {
        HStack { Text(name).font(ui(16)); Spacer(); glyph("right",.muted,16) }.padding(.horizontal,14).frame(minHeight:56)
    }
}
struct ReverseForm: View {
    @Environment(Shop.self) var s
    @State var value:String
    let r:ResultCut
    var next:Cut {
        var updated = s.cut
        let n = value.decimal ?? 0
        if s.sheet == "rpm" { updated.speed = n*updated.d/updated.rpmConstant }
        else { updated.chip *= n/r.rawFeed }
        return updated
    }
    var body: some View {
        entry(s.sheet == "rpm" ? "RPM" : s.cut.metric ? "mm/min" : "IPM",$value)
        Button { s.cut = next; s.close() } label: { Text(s.t("save")).primaryAction() }
            .disabled(!next.valid).opacity(next.valid ? 1 : 0.5)
    }
}
struct MachineForm: View {
    @Environment(Shop.self) var s
    @State var fields:[String]
    let artIndex:Int
    init(old:Machine) {
        _fields = State(initialValue:[old.name,raw(old.rpm),raw(old.hp),raw(old.torque)])
        artIndex = old.art
    }
    var body: some View {
        let name = fields[0].trimmingCharacters(in:.whitespacesAndNewlines)
        let rpm = fields[1].decimal ?? 0
        let hp = fields[2].decimal ?? 0
        let q = fields[3].decimal ?? -1
        let valid = !name.isEmpty && rpm > 0 && rpm.rounded() == rpm && hp > 0 && q >= 0
        entry(s.t("name"),$fields[0],text:true)
        entry("RPM",$fields[1])
        entry("HP",$fields[2])
        entry(s.t("torque")+" (lb·ft)",$fields[3])
        Button {
            let m = Machine(name:name,rpm:rpm,hp:hp,torque:q,art:artIndex)
            if s.index < 0 {
                if !s.pro && s.work.machines.count >= 2 { s.go(3); return }
                s.work.machines.append(m)
                s.work.active = s.work.machines.count-1
            } else { s.work.machines[s.index] = m; s.work.active = s.index }
            s.close()
        } label: { Text(s.t("activate")).primaryAction() }.disabled(!valid).opacity(valid ? 1 : 0.5)
        if s.index >= 0 && s.work.machines.count > 1 {
            option(s.t("delete"),color:.gold) { s.open("delete",s.index) }
        }
    }
}
