import SwiftUI
import StoreKit

extension Color {
    init(hex: Int) {
        self.init(red:Double(hex >> 16)/255,green:Double((hex >> 8) & 255)/255,blue:Double(hex & 255)/255)
    }
    static let steel = Color(hex:0x0E1115), panel = Color(hex:0x1A1F26)
    static let weld = Color(hex:0xFF6B1A), signal = Color(hex:0x38BDF8)
    static let ink = Color(hex:0xF4F6F8), quiet = Color(hex:0xA4AFBB)
}
extension Model {
    var bg: Color { day ? .white : .steel }
    var fg: Color { day ? .steel : .ink }
    var surface: Color { day ? Color(hex:0xE5ECF2) : .panel }
    var dim: Color { day ? Color(hex:0x344556) : .quiet }
    var accent: Color { day ? Color(hex:0xA13200) : .weld }
    var blue: Color { day ? Color(hex:0x00527C) : .signal }
}
extension View {
    func fitted(_ size: CGFloat, mono: Bool = false) -> some View {
        font(.custom(mono ? "JetBrainsMono-Regular" : "SpaceGrotesk-Light",fixedSize:size).weight(size > 18 ? .bold : .semibold))
            .lineLimit(1).minimumScaleFactor(0.55)
    }
}
struct Brand: View {
    var body: some View {
        HStack(spacing:8) {
            Canvas { ctx,_ in
                for y: CGFloat in [19,25] {
                    var path = Path()
                    path.addLines([CGPoint(x:0,y:y),CGPoint(x:7,y:y),CGPoint(x:23,y:y-16),CGPoint(x:31,y:y-16)])
                    ctx.stroke(path,with:.color(.weld),lineWidth:4)
                }
            }.frame(width:31,height:28)
            Text("PipeRule").font(.custom("SpaceGrotesk-Light",fixedSize:25).bold()).tracking(-1.25)
        }
    }
}
struct PrimaryAction: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    var body: some View {
        Button(action:action) {
            Text(title).fitted(18).foregroundStyle(Color.steel).frame(maxWidth:.infinity,minHeight:56)
                .background(Color.weld,in:RoundedRectangle(cornerRadius:10))
        }
    }
}
struct Segments: View {
    @Environment(Model.self) var m
    let items: [String]
    let selected: Int
    let choose: (Int) -> Void
    var body: some View {
        HStack(spacing:0) {
            ForEach(items.indices,id:\.self) { i in
                Button { choose(i) } label: {
                    Text(items[i]).fitted(14).frame(maxWidth:.infinity,maxHeight:.infinity)
                        .foregroundStyle(i == selected ? Color.steel : m.dim)
                        .background(i == selected ? Color.weld : .clear,in:RoundedRectangle(cornerRadius:6))
                        .contentShape(Rectangle())
                }
            }
        }.padding(3).frame(height:44).background(m.surface,in:RoundedRectangle(cornerRadius:9))
    }
}
@main struct PipeRuleApp: App {
    @State private var model = Model()
    var body: some Scene {
        WindowGroup {
            RootView().environment(model).preferredColorScheme(model.day ? .light : .dark)
        }
    }
}
struct RootView: View {
    @Environment(Model.self) var m
    @Environment(\.requestReview) var requestReview
    var body: some View {
        @Bindable var state = m
        VStack(spacing:0) {
            ScrollView {
                Group {
                    if m.paywall { PaywallView() }
                    else {
                        switch m.tab {
                        case 1: SpecsView()
                        case 2: CutListView()
                        case 3: SettingsView()
                        default: CalcView()
                        }
                    }
                }.padding(.horizontal,m.tab == 0 && !m.paywall ? 16 : 20).padding(.bottom,10)
            }.id(m.paywall ? 4 : m.tab)
            if !m.paywall {
                Divider()
                HStack(spacing:0) {
                    ForEach(tabs.indices,id:\.self) { i in
                        Button { m.tab = i } label: {
                            VStack(spacing:5) {
                                Image(systemName:["plus.forwardslash.minus","book","list.clipboard","gearshape"][i]).font(.system(size:21))
                                Text(m.t(tabs[i])).fitted(11)
                            }.foregroundStyle(i == m.tab ? m.accent : m.dim)
                             .frame(maxWidth:.infinity,minHeight:56).contentShape(Rectangle())
                        }
                    }
                }.background((m.day ? m.surface : Color(hex:0x13171C)).ignoresSafeArea())
            }
        }
        .foregroundStyle(m.fg).tint(m.accent).buttonStyle(.plain)
        .background(m.bg.ignoresSafeArea())
        .task { await m.store.start() }
        .onChange(of:m.store.pro) { _,pro in
            if pro { m.paywall = false }
            else {
                if Access.locked(m.mode,m.trade) { m.choose(1) }
                if !Access.canUse(false,m.pipe.nps,m.schedule) { m.pipe = Catalog.shared[9]; m.schedule = 40 }
            }
        }
        .sheet(isPresented:$state.sharing) { ShareSheet(items:m.share) }
        .alert(m.store.status.isEmpty ? "" : m.t(m.store.status),isPresented:Binding(
            get:{ !m.store.status.isEmpty },set:{ if !$0 { m.store.status = "" } })) {
            if m.store.status == "review" {
                Button(m.t("rate")) { requestReview() }
                Button(m.t("later"),role:.cancel) {}
            } else { Button(m.t("close"),role:.cancel) {} }
        }
    }
}
