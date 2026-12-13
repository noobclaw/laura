import SwiftUI
import StoreKit

@main struct PoolDoseApp: App {
    @StateObject private var s = Store()
    var body: some Scene {
        WindowGroup {
            Root().environmentObject(s)
                .environment(\.locale,Locale(identifier:s.lang))
                .preferredColorScheme(s.page == "dose" || s.pay ? .dark : .light)
                .environment(\.colorScheme,.light)
                .task { await s.listen() }
                .task { await s.refresh(); await s.loadProduct() }
        }
    }
}
struct Root: View {
    @EnvironmentObject var s: Store
    @Environment(\.requestReview) var requestReview
    @Environment(\.scenePhase) var phase
    var body: some View {
        ZStack(alignment:.top) {
            soft.ignoresSafeArea()
            if s.page == "dose" { navy.frame(height:100).ignoresSafeArea(edges:.top) }
            VStack(spacing:0) {
                ScrollView {
                    VStack(spacing:0) {
                        switch s.page {
                        case "dose": Home(w:s.pool)
                        case "calc": Calculator(w:s.pool)
                        case "logbook": History(w:s.pool)
                        default:
                            VStack(spacing:18) {
                                HStack {
                                    txt(s.t(s.page),26)
                                    Spacer()
                                    circleButton("close",s.t("cancel")) { s.page = s.previous }
                                }
                                switch s.page {
                                case "settings": SettingsView()
                                case "pools": Pools()
                                default: Editor(base:s.pool,adding:s.page == "addpool")
                                }
                            }.padding(20)
                        }
                    }.frame(maxWidth:620).padding(.bottom,24).frame(maxWidth:.infinity)
                }.scrollDismissesKeyboard(.interactively).id(s.page+s.pool.id)
                if s.tabs.contains(s.page) {
                    HStack(spacing:0) {
                        ForEach(s.tabs.indices,id:\.self) { i in
                            let key = s.tabs[i]
                            let color = s.page == key ? teal : muted
                            Button { s.go(key) } label: {
                                VStack(spacing:4) {
                                    pic(["drop","calc","log","crown"][i],24,color)
                                    txt(s.t(key),11.5,color).lineLimit(1).minimumScaleFactor(0.75)
                                }.frame(maxWidth:.infinity,minHeight:48).contentShape(Rectangle())
                            }
                        }
                    }.padding(.vertical,6).background(.white).overlay(alignment:.top) { Divider() }
                }
            }.disabled(s.pay).accessibilityHidden(s.pay)
            if s.pay { Paywall() }
        }
        .buttonStyle(.plain).tint(teal)
        .alert("PoolDose",isPresented:Binding(get:{s.notice != nil},set:{if !$0 { s.notice = nil }})) {
            Button("OK") { s.notice = nil }
        } message: {
            if s.notice == "info" { Text(s.t("info")+"\n\n"+s.t("safety")) }
            else { Text(s.t(s.notice ?? "")) }
        }
        .onChange(of:s.review) { _,show in
            if show { s.review = false; requestReview() }
        }
        .onChange(of:phase) { _,p in if p == .active { Task { await s.refresh() } } }
    }
}
struct Home: View {
    @EnvironmentObject var s: Store
    let w: Water
    var body: some View {
        VStack(spacing:0) {
            VStack(spacing:10) {
                HStack {
                    Button { s.go("pools") } label: {
                        HStack(spacing:12) {
                            pic("pool",28,aqua).frame(width:45,height:45).panel(15,Color(0x154660),Color(0x3D6C80))
                            VStack(alignment:.leading,spacing:3) {
                                HStack(spacing:5) { txt(w.name,21,.white).lineLimit(1); pic("down",18,.white) }
                                let kind = w.spa ? s.t("spa") : w.swg ? "SWG" : "FC"
                                let n = Int(display(9,w.gal,s.metric).rounded()).formatted()
                                txt(n+" "+unit(9,s.metric)+" • "+kind,14,Color(0xC1D8E6),false)
                            }
                        }
                    }
                    Spacer()
                    circleButton("gear",s.t("settings"),.white.opacity(0.12),.white) { s.go("settings") }
                }
                Button { s.notice = "info" } label: { Dial(w:w,status:s.t(zones[Chem.zone(w.lsi)+1])) }
            }.padding(.top,8).padding(.horizontal,20).ocean(0)
            VStack(alignment:.leading,spacing:0) {
                if w.sample { txt(s.t("sample"),13,teal).padding(.top,10) }
                HStack {
                    txt(s.t("readings"),20)
                    Spacer()
                    Button { s.go("edit") } label: { HStack(spacing:5) { pic("pencil",16); txt(s.t("edit"),14,teal) } }
                }.frame(minHeight:56)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:9),count:3),spacing:9) {
                    ForEach(0..<6,id:\.self) { i in reading(i) }
                }
                Button { s.notice = "info" } label: {
                    HStack(spacing:7) { txt(s.t("exact"),20); pic("info",17,muted) }
                }.padding(.top,18).padding(.bottom,10)
                VStack(spacing:0) {
                    dose(0,0)
                    Divider()
                    dose(1,w.v[1] >= 7.6 ? 4 : 9)
                }.padding(.horizontal,14).panel()
                action(s.t("addlog"),"plus") { s.go("addlog") }.padding(.top,15)
                
                txt(s.t("safety"),12,muted,false).padding(.top,6)
            }.padding(.horizontal,20)
        }
    }
    func reading(_ i: Int) -> some View {
        let k = w.level(i)
        let value = i == 0 ? String(format:"%.1f",w.v[i]) : w.v[i] >= 1000 ? Int(w.v[i].rounded()).formatted() : num(w.v[i])
        return Button { s.go("edit") } label: {
            VStack(alignment:.leading,spacing:8) {
                HStack(spacing:2) {
                    txt(i == 5 ? s.t("saltreading") : s.label(i),14,muted)
                    Spacer(minLength:1)
                    pic(["low","check","up"][k+1],13,k == 0 ? teal : Color(0xA54B09))
                        .frame(width:17,height:17).background(k == 0 ? tintBG : Color(0xFFF0D8),in:Circle())
                }
                (txt(value,24) + txt(i == 1 ? "" : " ppm",12,muted,false)).lineLimit(1).minimumScaleFactor(0.6)
            }.padding(10).frame(maxWidth:.infinity,minHeight:77).panel(15)
        }
    }
    func dose(_ j: Int,_ i: Int) -> some View {
        Button { s.productIndex = i; s.go("calc") } label: {
            HStack(spacing:9) {
                Image("bottle\(j)").resizable().frame(width:33,height:42).accessibilityHidden(true)
                VStack(alignment:.leading,spacing:3) {
                    txt(s.t(productKeys[i]),15)
                    txt(strengths[i]+" · "+s.label(j)+" → "+num(w.goal(i)),12,muted,false)
                }
                Spacer(minLength:0)
                let parts = w.amount(i,w.v[j],w.goal(i),s.metric).split(separator:" ",maxSplits:1)
                (txt(String(parts[0]),23) + txt(" "+String(parts[1]),13)).lineLimit(1).minimumScaleFactor(0.65)
            }.frame(minHeight:65).contentShape(Rectangle())
        }
    }
}
struct Editor: View {
    @EnvironmentObject var s: Store
    @State private var w: Water
    @State private var inputs = Array(repeating:"",count:10)
    @State private var ready = false
    init(base: Water,adding: Bool) {
        var next = adding ? Water(name:"",swg:false) : base
        if adding { next.v[5] = 0; next.v[7] = 700 }
        _w = State(initialValue:next)
    }
    var body: some View {
        VStack(spacing:13) {
            if w.sample { txt(s.t("sample"),14,teal) }
            InputField(label:s.t("poolname"),value:$w.name,numeric:false)
            HStack(spacing:18) {
                Toggle("SWG",isOn:$w.swg)
                Toggle(s.t("spa"),isOn:$w.spa)
                    .onChange(of:w.spa) { _,spa in inputs[6] = num(display(6,spa ? 102 : 80,s.metric),4) }
            }.font(inter(14))
            LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible())],spacing:14) {
                ForEach(keys.indices,id:\.self) { i in
                    InputField(label:s.label(i),value:$inputs[i],unitName:unit(i,s.metric))
                }
            }
            let log = s.page == "addlog"
            action(s.t(log ? "addlog" : "save")) {
                if log && !s.pro && s.logs >= 10 { s.pay = true; return }
                var edited = w
                edited.sample = false
                edited.name = w.name.trimmingCharacters(in:.whitespacesAndNewlines)
                edited.v = inputs.enumerated().map { i,text in parse(text).map { raw(i,$0,s.metric) } ?? -1 }
                if s.save(edited,log:log) { s.go(log ? "logbook" : "dose") }
            }
        }.onAppear {
            if !ready {
                inputs = w.v.enumerated().map { i,n in num(display(i,n,s.metric),5) }
                ready = true
            }
        }
    }
}
struct Pools: View {
    @EnvironmentObject var s: Store
    var body: some View {
        let profiles = s.rows.isEmpty ? [s.pool] : s.rows.filter { $0.at == 0 }
        ForEach(profiles,id:\.id) { p in
            action(p.name+(p.id == s.pool.id ? " ✓" : ""),"pool",.white,teal) {
                if p.id == s.pool.id || s.pro { s.selected = p.id; s.go("dose") } else { s.pay = true }
            }
        }
        action(s.t("edit")) { s.go("edit") }
        action(s.t("addpool"),"plus") { s.go("addpool") }
    }
}
struct SettingsView: View {
    @EnvironmentObject var s: Store
    var body: some View {
        VStack(spacing:0) {
            Menu {
                ForEach(languages.indices,id:\.self) { i in Button(languageNames[i]) { s.lang = languages[i] } }
            } label: {
                HStack {
                    txt(s.t("language")); Spacer()
                    txt(languageNames[languages.firstIndex(of:s.lang) ?? 0],14,teal); pic("down",17)
                }.frame(minHeight:58)
            }
            Divider()
            Link(destination:s.privacy) {
                HStack { txt(s.t("privacy")); Spacer(); pic("next",18) }.frame(minHeight:58)
            }
            Divider()
            Toggle(isOn:$s.metric) { txt(s.t("metric")) }.frame(minHeight:58)
        }.padding(.horizontal,15).panel()
        action(s.pool.name,"pool",.white,teal) { s.go("pools") }
        action("PoolDose Pro","crown") { s.pay = true }
        Link(destination:URL(string:"https://256btc.com/support/")!) { actionLabel(s.t("support"),nil,.white,teal) }
    }
}
struct Paywall: View {
    @EnvironmentObject var s: Store
    var body: some View {
        ZStack(alignment:.topTrailing) {
            LinearGradient(colors:[navy,Color(0x093554),navy],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing:6) {
                    Image("gem").resizable().scaledToFit().accessibilityHidden(true)
                    txt("PoolDose ",36,.white) + txt("Pro",36,aqua)
                    txt(s.t("forever"),16,.white,false)
                    VStack(spacing:22) {
                        benefit("infinity",s.t("unlimited"),"history")
                        benefit("hot",s.t("spa")+" & SWG","multiple")
                        benefit("restore",s.t("backuprestore"),"offline")
                        Color.white.opacity(0.16).frame(height:1)
                        if s.pro {
                            action("✓ PoolDose Pro",nil,aqua,navy) { s.pay = false }
                        } else {
                            VStack(spacing:5) {
                                txt(s.product?.displayPrice ?? "$14.99",42,.white)
                                txt(s.t("once"),15,.white,false)
                            }
                            action(s.busy ? "…" : s.t("unlock"),"unlock",aqua,navy) { Task { await s.buy() } }.disabled(s.busy)
                        }
                        HStack {
                            Button { Task { await s.restore() } } label: { txt(s.t("restore"),13.5,.white,false) }
                            Spacer()
                            Link(destination:s.privacy) { txt(s.t("privacy"),13.5,.white,false) }
                        }
                    }.padding(26)
                }.frame(maxWidth:520).frame(maxWidth:.infinity)
            }
            circleButton("close",s.t("cancel"),.white.opacity(0.14),.white) { s.pay = false }.padding(12)
        }
    }
    func benefit(_ icon: String,_ title: String,_ detail: String) -> some View {
        HStack(spacing:15) {
            pic(icon,27,aqua).frame(width:48,height:48).panel(15,Color(0x11495D),Color(0x226071))
            VStack(alignment:.leading,spacing:4) {
                txt(title,17,.white)
                txt(s.t(detail),13.5,Color(0xC2D7E6),false)
            }
            Spacer()
        }
    }
}
