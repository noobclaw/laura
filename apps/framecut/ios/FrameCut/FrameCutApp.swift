import SwiftUI
import StoreKit

extension UIColor {
    convenience init(rgb: Int) {
        self.init(red:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
    }
}
func color(_ rgb: Int) -> Color { Color(uiColor: UIColor(rgb:rgb)) }
let ink = color(0x14191F), canvas = color(0xFAF8F4), gray = color(0x62686F)
let amber = color(0xF68A29), rust = color(0xB95009), panelEdge = color(0xDFDED9)
func txt(_ s: String,_ size: CGFloat = 16,_ bold: Bool = true,_ tint: Color = ink) -> Text {
    Text(verbatim:s).font(.custom(bold ? "Inter-Bold" : "Inter-Medium",size:size,relativeTo:.body))
        .tracking(-size*0.026).foregroundColor(tint)
}
func icon(_ key: String,_ size: CGFloat = 22,_ tint: Color = ink) -> some View {
    Image("fc_"+key).renderingMode(.template).resizable().frame(width:size,height:size).foregroundStyle(tint)
}
extension View {
    func panel(_ bg: Color = .white,_ edge: Color = panelEdge,_ radius: CGFloat = 15) -> some View {
        self.background(bg).clipShape(RoundedRectangle(cornerRadius:radius))
            .overlay(RoundedRectangle(cornerRadius:radius).stroke(edge,lineWidth:1))
    }
    func actionStyle() -> some View {
        self.frame(maxWidth:.infinity,minHeight:55).background(amber,in:RoundedRectangle(cornerRadius:14))
    }
    @MainActor func notices(_ s: Store) -> some View {
        alert("FrameCut",isPresented:Binding(get:{s.notice != nil},set:{if !$0 {s.notice = nil}})) {
            Button("OK") { s.notice = nil }
        } message: { Text(s.t(s.notice ?? "")) }
    }
}

@main struct FrameCutApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) var phase
    var body: some Scene {
        WindowGroup {
            Root().environmentObject(store).preferredColorScheme(.light)
                .task { await store.listen() }
                .task { await store.refresh(); await store.loadProduct() }
                .onChange(of:phase) { _,p in if p == .active { Task { await store.refresh() } } }
        }
    }
}
struct Root: View {
    @EnvironmentObject var s: Store
    var body: some View {
        VStack(spacing:0) {
            ScrollView {
                Group {
                    if s.page == "projects" { Projects() }
                    else { Calculator() }
                }.id(s.page).padding(.horizontal,20).padding(.bottom,28).frame(maxWidth:650)
            }.id(s.page)
            Divider()
            HStack(spacing:0) {
                tab("stair","stairs")
                tab("roof","rafters")
                tab("projects","projects")
                tab("pro","pro")
            }.padding(.vertical,10).background(Color.white.ignoresSafeArea())
        }.background(canvas.ignoresSafeArea()).buttonStyle(.plain).tint(rust)
            .fullScreenCover(isPresented:$s.pay) { Offer().notices(s) }
            .notices(s)
    }
    func tab(_ page: String,_ key: String) -> some View {
        let active = s.page == page
        return Button {
            if page == "pro" { s.pay = true; return }
            if page != "projects" && s.layout.kind != page {
                s.layout.kind = page
                s.title = ""
            }
            s.page = page
        } label: {
            VStack(spacing:5) {
                icon(key,25,active ? amber : gray)
                txt(key == "pro" ? "Pro" : s.t(key),12,active,active ? rust : gray).lineLimit(1).minimumScaleFactor(0.65)
            }.frame(maxWidth:.infinity).contentShape(Rectangle())
        }
    }
}

struct Settings: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Picker(s.t("language"),selection:$s.lang) {
                    ForEach(languages.indices,id:\.self) { i in Text(languageNames[i]).tag(languages[i]) }
                }
                Link(s.t("privacy"),destination:s.privacy)
                Toggle(s.t("metric"),isOn:$s.metric)
                Button(s.t("reset")) {
                    s.layout = Layout(kind:s.layout.kind)
                    s.title = ""; dismiss()
                }
                Link(s.t("support"),destination:URL(string:"https://256btc.com/support/")!)
            }.navigationTitle(s.t("settings")).toolbar {
                Button("OK") { dismiss() }
            }
        }
    }
}
struct Offer: View {
    @EnvironmentObject var s: Store
    var body: some View {
        ZStack(alignment:.topTrailing) {
            ink.ignoresSafeArea()
            ScrollView {
                VStack(spacing:0) {
                    Image("hero").resizable().aspectRatio(contentMode:.fit)
                        .background(LinearGradient(colors:[color(0x202D39),ink],startPoint:.top,endPoint:.bottom))
                        .overlay(LinearGradient(colors:[.clear,ink],startPoint:UnitPoint(x:0.5,y:0.6),endPoint:.bottom))
                    HStack(spacing:7) { txt("FrameCut",40,true,.white); txt("Pro",40,true,amber) }.padding(.top,-28)
                    VStack(spacing:20) {
                        feature("rafters","featureRoof")
                        feature("projects","featureJobs")
                        feature("file","featurePrint")
                        feature("lumber","featureWood")
                        Rectangle().fill(.white.opacity(0.15)).frame(height:1)
                        if !s.pro {
                            txt(s.product?.displayPrice ?? "$19.99",48,true,.white)
                            txt(s.t("once"),16,false,.white)
                            Button { Task { await s.buy() } } label: {
                                HStack { icon("lock"); txt(s.t("unlock"),17) }.actionStyle()
                            }.disabled(s.busy)
                        }
                        HStack { icon(s.pro ? "check" : "offline",18,amber); txt(s.t("forever"),15,true,.white) }
                        HStack(spacing:15) {
                            Button { Task { await s.restore() } } label: { txt(s.t("restore"),14,false,.white) }
                            Link(destination:s.privacy) { txt(s.t("privacy"),14,false,.white) }
                        }
                    }.padding(24)
                }.frame(maxWidth:520)
            }
            Button { s.pay = false } label: {
                icon("close",21,.white).frame(width:40,height:40).background(.white.opacity(0.15),in:Circle())
            }.padding(16).accessibilityLabel(s.t("cancel"))
        }.buttonStyle(.plain)
    }
    func feature(_ glyph: String,_ key: String) -> some View {
        HStack(spacing:14) { icon(glyph,24,amber); txt(s.t(key),16,true,.white); Spacer() }
    }
}
