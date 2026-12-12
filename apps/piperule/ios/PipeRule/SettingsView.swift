import SwiftUI

struct SettingsView: View {
    @Environment(Model.self) var m
    var body: some View {
        @Bindable var state = m
        VStack(alignment:.leading,spacing:0) {
            Text(m.t("settings")).fitted(27).frame(height:64)
            PrimaryAction(m.store.pro ? "PipeRule Pro · "+m.t("active") : m.t("unlock")) {
                if !m.store.pro { m.paywall = true }
            }
            HStack {
                Text(m.t("language")); Spacer()
                Menu {
                    ForEach(languages.indices,id:\.self) { i in Button(names[i]) { m.lang = languages[i] } }
                } label: { Text(names[languages.firstIndex(of:m.lang) ?? 0]+" ⌄").foregroundStyle(m.blue) }
            }.frame(height:62)
            Divider()
            Link(m.t("privacy")+" ↗",destination:m.privacy).foregroundStyle(m.accent).frame(height:56)
            Divider()
            HStack {
                Text(m.t("precision")); Spacer()
                Menu {
                    ForEach(scales,id:\.self) { d in Button("1/\(d)") { m.precision = d } }
                } label: { Text("1/\(m.precision) ⌄").foregroundStyle(m.blue) }
            }.frame(height:56)
            Divider()
            Toggle(m.t("daylight"),isOn:$state.day).frame(minHeight:60)
            Divider()
            Button(m.t("restore")) { Task { await m.store.restore() } }.frame(height:54)
            Button(m.t("rate")) { m.store.status = "review" }.frame(height:54)
            Button(m.t("terms")) { m.store.status = "legal" }.frame(height:54)
        }
    }
}
