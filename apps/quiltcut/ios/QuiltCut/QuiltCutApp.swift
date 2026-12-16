import SwiftUI
import StoreKit

let languages=["en","zh-Hans","es","de","fr","ja","ko","pt","it","zh-Hant"]
let languageNames=["English","简体中文","Español","Deutsch","Français","日本語","한국어","Português","Italiano","繁體中文"]
let tabs=["sampler","cuts","basics"]
extension Color {
    init(rgb:Int) {
        self.init(red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
    static let linen=Color(rgb:0xFAF7F2)
    static let indigoInk=Color(rgb:0x1E3A5F)
    static let clay=Color(rgb:0xC85A3A)
    static let sage=Color(rgb:0x4A7C6F)
    static let edge=Color(rgb:0xE9DDCF)
}
let palette:[Color]=[.indigoInk,.clay,Color(rgb:0xeeddbd),.sage,Color(rgb:0xdfa130)]

struct Library:Codable {
    var projects=[Project()]
    var index=0
    var metric=false
}
enum Modal:Identifiable {
    case editor(String,Int)
    case pdf(URL)
    case pro
    var id:String {
        switch self {
        case .editor(let key,let index): return key+String(index)
        case .pdf(let file): return file.path
        case .pro: return "pro"
        }
    }
}
@MainActor
final class Book: ObservableObject {
    @Published var library:Library {
        didSet {
            do { UserDefaults.standard.set(try JSONEncoder().encode(library),forKey:"projects") }
            catch { failed=true }
        }
    }
    @Published var lang:String {
        didSet { UserDefaults.standard.set(lang,forKey:"lang") }
    }
    @Published var tab=0
    @Published var modal:Modal?
    @Published var failed=false
    init() {
        library=UserDefaults.standard.data(forKey:"projects").flatMap { try? JSONDecoder().decode(Library.self,from:$0) } ?? Library()
        lang=UserDefaults.standard.string(forKey:"lang") ?? Bundle.main.preferredLocalizations.first ?? "en"
    }
    var p:Project {
        get { library.projects[library.index] }
        set { library.projects[library.index]=newValue }
    }
    var m:Bool { library.metric }
    func t(_ key:String) -> String {
        guard let path=Bundle.main.path(forResource:lang,ofType:"lproj"),let bundle=Bundle(path:path) else { return key }
        return bundle.localizedString(forKey:key,value:nil,table:nil)
    }
    func fabric(_ i:Int) -> String {
        let f=p.fabrics[i]
        return f.custom ? f.name : t(f.name)
    }
    func title(_ q:Project) -> String { q.name.isEmpty ? t("sample") : q.name }
    func open(_ key:String,_ index:Int = -1) { modal = .editor(key,index) }
    func gated(_ allowed:Bool,action:()->Void) {
        if allowed { action() } else { modal = .pro }
    }
    func milestone() {
        let defaults=UserDefaults.standard
        let count=defaults.integer(forKey:"milestones")+1
        defaults.set(count,forKey:"milestones")
        guard count==3 else { return }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.8) {
            if let scene=UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                SKStoreReviewController.requestReview(in:scene)
            }
        }
    }
    func export(_ pro:Bool) {
        gated(pro) {
            do { modal = .pdf(try sheetURL()) }
            catch { failed=true }
        }
    }
}
@main
struct QuiltCutApp:App {
    @StateObject private var book=Book()
    @StateObject private var store=Store()
    @Environment(\.scenePhase) private var phase
    init() {
        UISegmentedControl.appearance().selectedSegmentTintColor = UIColor(Color.indigoInk)
        UISegmentedControl.appearance().setTitleTextAttributes([.foregroundColor:UIColor.white],for:.selected)
        UITabBar.appearance().backgroundColor = .white
        UITabBar.appearance().isTranslucent=false
    }
    var body:some Scene {
        WindowGroup {
            QuiltRoot()
                .environmentObject(book).environmentObject(store)
                .preferredColorScheme(.light)
                .task { await store.load() }
                .onChange(of:phase) { value in if value == .active { Task { await store.refresh() } } }
        }
    }
}
struct QuiltRoot:View {
    @EnvironmentObject var book:Book
    @EnvironmentObject var store:Store
    var body:some View {
        TabView(selection:$book.tab) {
            ForEach(tabs.indices,id:\.self) { i in
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        HStack {
                            Text(book.t(tabs[i])).font(.system(size:33,weight:.bold,design:.serif))
                                .foregroundColor(.indigoInk).minimumScaleFactor(0.7)
                            Spacer()
                            if i==1 {
                                Button { book.export(store.pro) } label: {
                                    Image("qc_share").padding(12).background(.white,in:Circle())
                                }.accessibilityLabel(book.t("export"))
                            }
                            Button { book.modal = .pro } label: {
                                HStack(spacing:6) {
                                    Image("qc_star").resizable().frame(width:18,height:18).accessibilityHidden(true)
                                    Text(book.t("pro")).font(.headline)
                                }.foregroundColor(.white).padding(.horizontal,16).frame(minHeight:44)
                                    .background(Color.indigoInk,in:Capsule())
                            }.fixedSize()
                        }
                        if i != 1 {
                            Picker("",selection:$book.library.metric) {
                                Text("in / yd").tag(false)
                                Text("cm / m").tag(true)
                            }.pickerStyle(.segmented).frame(maxWidth:150)
                        }
                        switch i {
                        case 0: SamplerPage()
                        case 1: CutPage()
                        default: BasicsPage()
                        }
                    }.padding(18).frame(maxWidth:680).frame(maxWidth:.infinity).tint(.indigoInk)
                }.background(Color.linen.ignoresSafeArea())
                .tabItem { Label(book.t(tabs[i]),image:["qc_grid","qc_cut","qc_calc"][i]) }
                .tag(i)
            }
        }.tint(.clay)
        .sheet(item:$book.modal) { item in
            switch item {
            case .editor(let key,let index):
                ProjectEditor(book:book,key:key,index:index).tint(.indigoInk)
            case .pdf(let url):
                ShareSheet(url:url) { completed in if completed { book.milestone() } }
            case .pro:
                ProSheet()
            }
        }
        .alert(book.t("error"),isPresented:$book.failed) { Button(book.t("close")) {} }
    }
}

struct Paper<Content:View>:View {
    @ViewBuilder var content:()->Content
    var body:some View {
        VStack(alignment:.leading,spacing:12,content:content)
            .frame(maxWidth:.infinity,alignment:.leading).padding(16)
            .background(.white,in:RoundedRectangle(cornerRadius:20))
            .overlay(RoundedRectangle(cornerRadius:20).stroke(Color.edge,lineWidth:1))
            .shadow(color:.black.opacity(0.035),radius:3,y:2)
    }
}
struct QuiltStatusPill:View {
    let text:String
    var body:some View {
        Text(text).font(.subheadline.bold()).foregroundColor(.indigoInk)
            .padding(9).background(Color(rgb:0xF2EDE5),in:RoundedRectangle(cornerRadius:10))
    }
}
struct Line:View {
    let label:String,value:String,color:Color,big:Bool,symbol:String?
    init(_ label:String,_ value:String,_ color:Color = .indigoInk,_ big:Bool = false,_ symbol:String? = nil) {
        self.symbol=symbol
        self.label=label; self.value=value; self.color=color; self.big=big
    }
    var body:some View {
        HStack {
            if let symbol { Image(symbol).foregroundColor(color).padding(8).background(color.opacity(0.12),in:RoundedRectangle(cornerRadius:10)) }
            Text(label).font(big ? .headline : .subheadline)
            Spacer()
            Text(value).foregroundColor(color).bold().multilineTextAlignment(.trailing)
        }
    }
}
struct Action:View {
    let title:String, color:Color, action:()->Void
    init(_ title:String,_ color:Color = .indigoInk,action:@escaping ()->Void) {
        self.title=title; self.color=color; self.action=action
    }
    var body:some View {
        Button(action:action) {
            Text(title).font(.headline).foregroundColor(.white).frame(maxWidth:.infinity,minHeight:30)
                .padding(12).background(color,in:RoundedRectangle(cornerRadius:14))
        }
    }
}
struct SamplerPage:View {
    @EnvironmentObject var book:Book
    var body:some View {
        let p=book.p, t=book.t, m=book.m
        let tiles=p.layout()
        Paper {
            HStack {
                VStack(alignment:.leading) {
                    Text(book.title(p)).font(.headline)
                    Text(t(p.blocks.contains { $0.type=="panel" } ? "panel" : "size")).font(.subheadline).foregroundColor(.secondary)
                }
                Spacer()
                QuiltStatusPill(text:Size(p.w,p.h).label(m))
            }
            QuiltCanvas(p:p,tiles:tiles)
            let hidden=p.blocks.reduce(0) { $0+$1.count }-tiles.count
            if hidden>0 { Line(t("overflow"),String(hidden),.clay) }
        }.contentShape(Rectangle()).onTapGesture { book.open("size") }.accessibilityAddTraits(.isButton)
        HStack {
            Text(t("fabrics")).font(.title3.bold())
            Spacer()
            Button("+ "+t("add")) { book.open("fabrics") }.foregroundColor(.clay)
        }
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(alignment:.top,spacing:10) {
                ForEach(p.fabrics.indices,id:\.self) { i in
                    Button { book.open("fabrics",i) } label: {
                        VStack {
                            Image("cloth\(p.fabrics[i].color)").resizable().frame(width:60,height:60).cornerRadius(10)
                            Text(book.fabric(i)).font(.caption).lineLimit(2).frame(width:65)
                        }
                    }
                }
            }
        }
        if book.library.index==0 {
            Paper {
                Line(t("tutorial"),"\(p.step+1) / 3",.sage,true)
                Text(t("step\(p.step+1)")).font(.subheadline)
                Button(t(p.step==2 ? "cuts" : "next")+" →") {
                    book.p.step=(p.step+1)%3
                    if p.step==2 { book.tab=1 }
                }
            }
        }
        Paper {
            Line(t("blocks"),String(p.blocks.reduce(0) { $0+$1.count }),.indigoInk,true)
            ForEach(p.blocks.indices,id:\.self) { i in
                let b=p.blocks[i]
                Divider()
                Button { book.open("blocks",i) } label: {
                    VStack(alignment:.leading) {
                        Line(t(b.type)+" × \(b.count)",Size(b.w,b.h).label(m))
                        Text(book.fabric(b.a)+(b.paired ? " + "+book.fabric(b.b) : "")).font(.footnote).foregroundColor(.sage)
                    }
                }
            }
            Action("+ "+t("add"),.clay) { book.open("blocks") }
        }
        Action(t("projects")) { book.open("projects") }
    }
}
struct ProSheet:View {
    @EnvironmentObject var book:Book
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) { ProPage() }
                    .padding(18).frame(maxWidth:680).frame(maxWidth:.infinity)
            }
            .background(Color.linen.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) {
                    Button(book.t("close")) { dismiss() }
                }
            }
        }.tint(.indigoInk).presentationDragIndicator(.visible)
    }
}
struct ProPage:View {
    @EnvironmentObject var book:Book
    @EnvironmentObject var store:Store
    var body:some View {
        let t=book.t
        Image("hero").resizable().scaledToFit().background(Color.indigoInk).cornerRadius(18)
        VStack {
            Text("QuiltCut Pro").font(.system(size:32,weight:.bold,design:.serif)).foregroundColor(.indigoInk)
            Text(t("forever")).font(.system(.title3,design:.serif)).italic().foregroundColor(.clay)
        }.frame(maxWidth:.infinity)
        Paper {
            ForEach(0..<6,id:\.self) { i in
                if i>0 { Divider() }
                HStack {
                    Text(t(["features","basics","tutorial","unlimited","recut","export"][i])).font(.subheadline)
                    Spacer()
                    Text(i==0 ? t("free") : (i<=2 ? "✓" : "—")).frame(minWidth:48)
                    Text(i==0 ? "Pro" : "✓").foregroundColor(.sage).bold().frame(width:40)
                }
            }
        }
        if store.pro { Line("QuiltCut Pro","✓",.sage,true) }
        else {
            Action(t("unlock")+" · "+store.price,.clay) { Task { await store.purchasePro() } }.disabled(store.busy)
        }
        Text(t("once")).font(.footnote).foregroundColor(.secondary).frame(maxWidth:.infinity)
        Button(t("restore")) { Task { await store.restore() } }.disabled(store.busy).frame(maxWidth:.infinity)
        if store.busy { ProgressView() }
        if !store.status.isEmpty { Text(t(store.status)) }
        Paper {
            HStack {
                Text(t("language"))
                Spacer()
                Picker(t("language"),selection:$book.lang) {
                    ForEach(languages.indices,id:\.self) { i in Text(languageNames[i]).tag(languages[i]) }
                }
            }
            Link(t("privacy")+" ↗",destination:URL(string:"https://256btc.com/privacy/quiltcut/?lang=\(book.lang)")!)
            Text("✓ "+t("offline")).foregroundColor(.sage)
        }
    }
}
