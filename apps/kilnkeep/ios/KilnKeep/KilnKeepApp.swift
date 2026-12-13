import SwiftUI
import StoreKit

extension Color {
    init(_ hex: Int) {
        self.init(.sRGB,red:Double((hex >> 16) & 255)/255,green:Double((hex >> 8) & 255)/255,blue:Double(hex & 255)/255)
    }
    static let paper = Color(0xfaf6ee), milk = Color(0xfffdf9), ink = Color(0x2c2621)
    static let dust = Color(0x6e645b), line = Color(0xe7ded2), clay = Color(0xac492d)
    static let leaf = Color(0x35645b), peach = Color(0xf6e4d9), cream = Color(0xfff6e8)
}
extension Font {
    static func titleFace(_ size: CGFloat) -> Font { .custom("KKfraunces",size:size,relativeTo:.title2) }
    static func ui(_ size: CGFloat, _ bold: Bool = false) -> Font {
        .custom(bold ? "KKdmbold" : "KKdmsans",size:size,relativeTo:.body).monospacedDigit()
    }
}
func num(_ value: Double, _ places: Int = 2, groups: Bool = false) -> String {
    value.formatted(.number.locale(Locale(identifier:"en_US")).grouping(groups ? .automatic : .never).precision(.fractionLength(0...places)))
}
extension String {
    var number: Double? {
        guard let value = Double(replacingOccurrences(of:",",with:".")), value.isFinite, (0...1e9).contains(value) else { return nil }
        return value
    }
}
func glyph(_ name: String, _ size: CGFloat = 22) -> some View {
    Image("art_"+name).renderingMode(.template).resizable().scaledToFit().frame(width:size,height:size).accessibilityHidden(true)
}
struct Round: View {
    let icon: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action:action) {
            glyph(icon,21).frame(width:38,height:38).overlay(Circle().stroke(Color.line)).frame(width:44,height:44)
        }.accessibilityLabel(label).foregroundStyle(Color.ink)
    }
}
struct Action: View {
    let title: String
    var color = Color.clay
    var foreground = Color.white
    var icon: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action:action) {
            HStack(spacing:8) {
                if let icon { glyph(icon) }
                Text(title).font(.ui(16,true))
            }.padding(8).frame(maxWidth:.infinity,minHeight:52)
                .foregroundStyle(foreground).background(color,in:RoundedRectangle(cornerRadius:15))
        }
    }
}
extension View {
    func card(_ color: Color = .milk, inset: CGFloat = 18, radius: CGFloat = 20) -> some View {
        let shape = RoundedRectangle(cornerRadius:radius)
        return padding(inset).frame(maxWidth:.infinity,alignment:.leading).background(color)
            .clipShape(shape).overlay(shape.stroke(Color.line,lineWidth:1))
            .shadow(color:Color(0x553314).opacity(0.065),radius:4,y:2)
    }
    func screenTitle() -> some View { font(.titleFace(37)).tracking(-1.55) }
}
struct Chips: View {
    let values: [String]
    @Binding var selected: String
    var label: (String) -> String = { $0 }
    var body: some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:6) {
                ForEach(values,id:\.self) { item in
                    Button { selected = item } label: {
                        Text(label(item)).font(.ui(13,selected == item))
                            .padding(.horizontal,14).frame(minHeight:34)
                            .foregroundStyle(selected == item ? Color.white : Color.dust)
                            .background(selected == item ? Color.clay : Color.milk.opacity(0.4),in:Capsule())
                            .overlay(Capsule().stroke(selected == item ? Color.clay : Color.line))
                            .frame(minHeight:44)
                    }
                }
            }.padding(.horizontal,1)
        }
    }
}
struct Field: View {
    let label: String
    @Binding var value: String
    var numeric = false
    var body: some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.ui(13)).foregroundStyle(Color.dust)
            TextField(label,text:$value,axis:.vertical).keyboardType(numeric ? .decimalPad : .default)
                .padding(12).background(Color.milk,in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(Color.line))
        }
    }
}
struct Header: View {
    @EnvironmentObject var store: Store
    var body: some View {
        HStack(spacing:7) {
            glyph("brand",33).foregroundStyle(Color.clay)
            Text("KilnKeep").font(.titleFace(24)).tracking(-1)
            Spacer()
            Round(icon:"settings",label:store.t("settings")) { store.page = "settings" }
        }
        if store.damaged { Text(store.t("fileerror")).foregroundStyle(Color.clay) }
    }
}
@main struct KilnKeepApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            Root().environmentObject(store).preferredColorScheme(.light)
                .task { await store.listen() }
                .task { await store.refresh(); await store.loadProduct() }
        }
    }
}
struct Root: View {
    @EnvironmentObject var store: Store
    let tabs = ["pieces","glazes","tools","pro"]
    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            VStack(spacing:0) {
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        if let row = store.editing { Editor(row:row).id(row.id) }
                        else {
                            switch store.page {
                            case "glazes": Glazes()
                            case "tools": Header(); Tools()
                            case "settings": SettingsScreen()
                            default: Gallery()
                            }
                        }
                    }.padding(.horizontal,20).padding(.vertical,10).frame(maxWidth:690)
                }.scrollDismissesKeyboard(.interactively).id(store.editing?.id ?? store.page)
                if store.editing == nil && tabs.contains(store.page) { tabBar }
            }.accessibilityHidden(store.pay).allowsHitTesting(!store.pay)
            if store.pay { ProScreen() }
            if store.working {
                Color.black.opacity(0.2).ignoresSafeArea()
                ProgressView().padding(24).background(.regularMaterial,in:RoundedRectangle(cornerRadius:18))
            }
        }
        .font(.ui(15)).foregroundStyle(Color.ink).buttonStyle(.plain).tint(.clay)
        .alert("KilnKeep",isPresented:Binding(get:{store.notice != nil},set:{if !$0 { store.notice = nil }})) {
            Button("OK") { store.notice = nil }
        } message: { Text(store.t(store.notice ?? "")) }
    }
    var tabBar: some View {
        HStack(spacing:0) {
            ForEach(tabs,id:\.self) { key in
                Button {
                    if key == "pro" { store.pay = true } else { store.page = key }
                } label: {
                    VStack(spacing:4) {
                        glyph(key,25)
                        Text(store.t(key)).font(.ui(12,store.page == key))
                    }.frame(maxWidth:.infinity,minHeight:62).contentShape(Rectangle())
                        .foregroundStyle(store.page == key ? Color.clay : Color.dust)
                }
            }
        }.background(Color.milk).overlay(alignment:.top) { Divider() }
    }
}
struct SettingsScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        HStack {
            Round(icon:"back",label:store.t("back")) { store.page = "pieces" }
            Text(store.t("settings")).screenTitle()
        }
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text(store.t("language"))
                Spacer()
                Picker(store.t("language"),selection:$store.lang) {
                    ForEach(languages.indices,id:\.self) { n in Text(languageNames[n]).tag(languages[n]) }
                }.labelsHidden()
            }
            Divider()
            Link(store.t("privacy")+"  ↗",destination:store.privacy)
            Divider()
            Link(store.t("support")+"  ↗",destination:URL(string:"https://256btc.com/support/")!)
            Divider()
            Button(store.t("restorebuy")) { Task { await store.restore() } }
        }.card()
        Action(title:store.pro ? store.t("forever") : "KilnKeep Pro") { store.pay = true }
        Text("KilnKeep  1.0.0").foregroundStyle(Color.dust)
    }
}
struct ProScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(0x241f1c),Color(0x201f1d),Color(0x27211e)],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing:16) {
                    Image("art_hero").resizable().scaledToFit().frame(maxHeight:278)
                    HStack(spacing:8) {
                        Text("KilnKeep").font(.titleFace(46))
                        Text("Pro").font(.custom("KKitalic",size:46)).foregroundStyle(Color(0xf4a17c))
                    }.tracking(-2).padding(.bottom,18)
                    benefit("pieces","unlimited")
                    benefit("photo","fullres")
                    benefit("fire","logs")
                    Text(store.pro ? store.t("forever") : (store.product?.displayPrice ?? "$19.99"))
                        .font(.ui(40,true)).padding(.top,16)
                    Text(store.t("once")).font(.ui(14))
                    if !store.pro {
                        Action(title:store.t("unlock"),color:Color(0xed895e),foreground:.ink,icon:"unlock") {
                            Task { await store.buy() }
                        }.disabled(store.busy)
                    }
                    HStack(spacing:18) {
                        Button(store.t("restorebuy")) { Task { await store.restore() } }
                        Link(store.t("privacy"),destination:store.privacy)
                    }.font(.ui(14)).frame(minHeight:44)
                }.padding(20).frame(maxWidth:600).foregroundStyle(Color.cream)
            }
            VStack {
                HStack {
                    Spacer()
                    Button { store.pay = false } label: {
                        glyph("close",18).frame(width:44,height:44).background(Color.white.opacity(0.08),in:Circle())
                    }.foregroundStyle(Color.cream).accessibilityLabel(store.t("back"))
                }
                Spacer()
            }.padding(12)
        }
    }
    func benefit(_ icon: String,_ key: String) -> some View {
        HStack(spacing:14) {
            glyph(icon,27).foregroundStyle(Color(0xa5cec1))
            Text(store.t(key)).font(.ui(16))
            Spacer()
        }.frame(minHeight:52).overlay(alignment:.bottom) { Color.white.opacity(0.09).frame(height:1) }
    }
}
