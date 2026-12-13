import SwiftUI

@main
struct SpeedCutApp: App {
    @State private var shop = Shop()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Root().environment(shop).preferredColorScheme(.dark)
                .task { await shop.listen() }
                .task { await shop.refresh(); await shop.fetch() }
                .onChange(of:phase) { _,value in
                    if value == .active { Task { await shop.refresh() } }
                    else { shop.persist() }
                }
        }
    }
}
struct Root: View {
    @Environment(Shop.self) var s
    let tabs = ["speeds","threads","setups","Pro"]
    let icons = ["gauge","thread","cards","crown"]
    var body: some View {
        VStack(spacing:0) {
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    switch s.tab {
                    case 0: Speeds()
                    case 1: Threads()
                    case 2: Setups()
                    default: Pro()
                    }
                }.padding(.horizontal,18).padding(.vertical,6).frame(maxWidth:620).frame(maxWidth:.infinity)
            }.scrollDismissesKeyboard(.interactively).id(s.tab)
            if s.tab != 3 {
                HStack(spacing:0) {
                    ForEach(tabs.indices,id:\.self) { i in
                        let on = i == s.tab
                        let color:Color = on ? .active : Color(0x92A1B4)
                        Button { s.go(i) } label: {
                            VStack(spacing:5) {
                                Rectangle().fill(on ? Color.active : Color.clear).frame(width:44,height:2)
                                glyph(icons[i],i == 3 ? .gold : color,24)
                                Text(s.t(tabs[i])).font(ui(12.5)).foregroundStyle(color).minimumScaleFactor(0.72)
                            }.padding(.bottom,8).frame(maxWidth:.infinity).contentShape(Rectangle())
                        }.accessibilityAddTraits(on ? .isSelected : [])
                    }
                }.background(Color(0x151B23).ignoresSafeArea())
            }
        }
        .background(Color.base.ignoresSafeArea())
        .sheet(isPresented:Binding(get:{ !s.sheet.isEmpty },set:{ if !$0 { s.close() } })) {
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    header(s.t(s.sheet),"x",s.t("close")) { s.close() }
                    Forms().id(s.sheet)
                }.padding(20)
            }.scrollDismissesKeyboard(.interactively)
                .presentationBackground(Color(0x18212B)).presentationDragIndicator(.visible)
                .presentationDetents([.medium,.large])
                .buttonStyle(.plain).foregroundStyle(Color.paper).tint(.active).environment(s)
        }
        .alert(s.t(s.message),isPresented:Binding(get:{ !s.message.isEmpty },set:{ if !$0 { s.message = "" } })) {
            Button("OK") { s.message = "" }
        }
        .buttonStyle(.plain).foregroundStyle(Color.paper).tint(.active)
    }
}
