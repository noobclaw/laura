import SwiftUI
import StoreKit

extension Color {
    init(reef hex: Int) {
        self.init(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
    }
    static let navy = Color(reef: 0x081421)
    static let lagoon = Color(reef: 0x0F2236)
    static let reefTeal = Color(reef: 0x14B8A6)
    static let aqua = Color(reef: 0x3EE3CD)
    static let coral = Color(reef: 0xFB7185)
    static let gold = Color(reef: 0xFBBF24)
    static let violet = Color(reef: 0xB69BFF)
    static let sky = Color(reef: 0x69BAFF)
    static let muted = Color(reef: 0xA0B6C9)
    static let rim = Color(reef: 0x21394E)
}
let inks: [Color] = [.aqua,.sky,.violet,.gold,.coral]
extension View {
    func panel(_ inset: CGFloat = 15) -> some View {
        padding(inset).frame(maxWidth: .infinity,alignment: .leading)
            .background(Color.lagoon).clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.rim))
    }
    func primaryAction(_ color: Color = .reefTeal) -> some View {
        font(.headline).foregroundColor(.navy).frame(maxWidth: .infinity,minHeight: 52)
            .background(LinearGradient(colors: [color == .gold ? .yellow : .aqua,color],startPoint: .leading,endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 16))
    }
    func page() -> some View {
        ScrollView {
            self.padding(18).frame(maxWidth: 680)
        }.frame(maxWidth: .infinity).background(Color.navy.ignoresSafeArea())
    }
    @MainActor func reefFeedback(_ m: ReefModel, inPro: Bool = false) -> some View {
        disabled(m.busy)
            .overlay { if m.busy { ProgressView().padding().background(.regularMaterial,in: Capsule()) } }
            .alert("ReefLedger", isPresented: Binding(
                get: { m.showPro == inPro && !m.message.isEmpty },
                set: { if !$0 { m.message = "" } }
            )) {
                Button("OK") { m.message = "" }
            } message: { Text(m.message) }
    }
}

struct ReefStatusPill: View {
    let key: String
    let value: String
    let color: Color
    var body: some View {
        HStack(spacing: 4) {
            Text(key).foregroundColor(color)
            Text(value)
        }.font(.footnote.bold()).padding(.horizontal,10).padding(.vertical,5)
            .background(color.opacity(0.09),in: Capsule())
            .overlay(Capsule().stroke(color.opacity(0.25)))
    }
}

struct ProButton: View {
    @EnvironmentObject var m: ReefModel
    var body: some View {
        Button { m.showPro = true } label: {
            Label("Pro", systemImage: "gearshape").font(.subheadline.bold())
                .foregroundColor(.gold).padding(.horizontal, 12).padding(.vertical, 7)
                .background(Color.gold.opacity(0.12), in: Capsule())
                .fixedSize().frame(minHeight: 44).contentShape(Rectangle())
        }.accessibilityLabel("Pro · " + m.tr("language"))
    }
}

struct ReefRoot: View {
    @EnvironmentObject var m: ReefModel
    @Environment(\.scenePhase) private var phase
    @State private var pass = ""
    @State private var revision = UUID()
    @State private var showProAfterPreview = false
    var body: some View {
        TabView(selection: $m.tab) {
            TanksView().tabItem { Label(m.tr("tanks"),systemImage: "water.waves") }.tag(0)
            LogView().id(revision).tabItem { Label(m.tr("log"),systemImage: "book.closed") }.tag(1)
            TrendsView().tabItem { Label(m.tr("trends"),systemImage: "chart.xyaxis.line") }.tag(2)
        }
        .tint(Color.aqua)
        .reefFeedback(m)
        .onChange(of: phase) { p in if p == .active { Task { await m.refresh() } } }
        .fileImporter(isPresented: $m.importing, allowedContentTypes: m.inputTypes) { m.receive($0) }
        .fileExporter(isPresented: $m.exporting,document: m.output,contentType: m.outputType,defaultFilename: "ReefLedger") { result in
            if case .failure = result { m.message = m.tr("error") }
            m.output = nil
        }
        .sheet(isPresented: $m.showPro) {
            NavigationStack {
                ProView()
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button { m.showPro = false } label: {
                                Label("Close", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                            }
                        }
                    }
            }
            .tint(Color.gold)
            .reefFeedback(m, inPro: true)
            .interactiveDismissDisabled(m.busy)
        }
        .alert(m.tr(m.passwordAction),isPresented: Binding(get: { !m.passwordAction.isEmpty },set: { if !$0 { m.passwordAction = "" } })) {
            SecureField(m.tr("pass"),text: $pass)
            Button(m.tr("cancel"),role: .cancel) { pass = "" }
            Button(m.tr(m.passwordAction)) { m.process(pass); pass = "" }
                .disabled(pass.unicodeScalars.count < 8)
        } message: { Text(m.tr("pass")) }
        .sheet(isPresented: Binding(get: { m.preview != nil },set: { if !$0 { m.preview = nil } }), onDismiss: {
            if showProAfterPreview {
                showProAfterPreview = false
                m.showPro = true
            }
        }) {
            if let candidate = m.preview {
                VStack(alignment: .leading, spacing: 16) {
                    Text(m.tr("restore")).font(.title.bold())
                    Text(m.jsonImport ? "✓ SHA-256 · AES-256-GCM" : "CSV").foregroundColor(.aqua)
                    ForEach(candidate.tanks) { t in
                        HStack {
                            Text(t.name)
                            Spacer()
                            Text("\(candidate.entries.filter { $0.tank == t.id }.count)").foregroundColor(.aqua)
                        }.panel()
                    }
                    Text(m.tr("replace")).foregroundColor(.gold)
                    Button {
                        guard m.pro else { showProAfterPreview = true; m.preview = nil; return }
                        if m.save(candidate) { revision = UUID(); m.tab = 0 }
                        m.preview = nil
                    } label: { Text(m.tr("save")).primaryAction() }
                    Button(m.tr("cancel")) { m.preview = nil }
                }.page()
            }
        }
    }
}

struct TanksView: View {
    @EnvironmentObject var m: ReefModel
    @State private var editor: Tank?
    @State private var clear = false
    private func add() {
        if canAdd(m.book.tanks.count,m.pro) { editor = Tank() } else { m.showPro = true }
    }
    var body: some View {
        VStack(alignment: .leading,spacing: 16) {
            HStack {
                Text(m.tr("tanks")).font(.largeTitle.bold())
                Spacer()
                ProButton()
                Button(action: add) {
                    Image(systemName: "plus").font(.title2.bold()).foregroundColor(.navy)
                        .frame(width: 40,height: 40).background(Color.aqua,in: Circle())
                }.accessibilityLabel(m.tr("add")).disabled(m.failed)
            }
            if m.failed {
                Text(m.tr("error"))
                Button(m.tr("restore")) { m.transfer("restore") }
            } else if m.book.tanks.isEmpty {
                Button(action: add) { Text(m.tr("add")).primaryAction() }
            } else {
                ForEach(m.book.tanks) { t in
                    Button { editor = t } label: {
                        TankCard(t: t, index: m.book.tanks.firstIndex(of: t) ?? 0)
                    }.buttonStyle(.plain)
                }
                if m.book.entries.contains(where: \.sample) {
                    Button(m.tr("clear")) { clear = true }
                }
            }
        }.page()
        .sheet(item: $editor) { t in TankEditor(initial: t) }
        .alert(m.tr("clear"),isPresented: $clear) {
            Button(m.tr("delete"),role: .destructive) {
                m.save(Ledger(tanks: m.book.tanks, entries: m.book.entries.filter { !$0.sample }))
            }
            Button(m.tr("cancel"), role: .cancel) {}
        }
    }
}

struct TankCard: View {
    @EnvironmentObject var m: ReefModel
    let t: Tank
    let index: Int
    private var specs: [String] {
        let volume = fmt(t.display("volume",t.volume))+" "+t.unit("volume")+" · "+t.unit("temp")
        var salt = t.unit("salt")
        if let v = m.book.latest(t.id,"salt") {
            let a = fmt(sg(v))+" SG", b = fmt(v)+" ppt"
            salt = t.useSG ? a+" / "+b : b+" / "+a
        }
        return [volume,salt]+t.hardware
    }
    private let symbols = ["cube","drop","sun.max","line.3.horizontal.decrease.circle","arrow.triangle.2.circlepath","eyedropper"]
    private func pill(_ i: Int) -> some View {
        let key = parameters[i+2]
        let text = m.book.latest(t.id,key).map { fmt($0) + (i == 0 ? " dKH" : "") } ?? "—"
        return ReefStatusPill(key: key,value: text,color: inks[i])
    }
    var body: some View {
        VStack(spacing: 0) {
            Image(index % 2 == 0 ? "reef0" : "reef1").resizable().scaledToFill().frame(height: 118).clipped()
                .overlay(LinearGradient(colors: [.clear,.navy.opacity(0.9)], startPoint: .center,endPoint: .bottom))
                .overlay(alignment: .bottomLeading) {
                    HStack {
                        Text(t.name).font(.title3.bold()).lineLimit(2)
                        Spacer()
                        if m.book.entries.contains(where: { $0.tank == t.id && $0.sample }) {
                            Text(m.tr("sample")).font(.caption).foregroundColor(.gold)
                        }
                        Image(systemName: "chevron.right")
                    }.padding(12)
                }
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(),alignment: .leading),GridItem(.flexible(),alignment: .leading)],spacing: 10) {
                    ForEach(0..<6,id: \.self) { i in
                        HStack(spacing: 7) {
                            Image(systemName: symbols[i]).foregroundColor(.aqua).frame(width: 20)
                            VStack(alignment: .leading,spacing: 1) {
                                Text(m.tr((["volume","salt"]+gear)[i])).font(.caption).foregroundColor(.muted)
                                Text(specs[i].isEmpty ? "—" : specs[i]).font(.footnote.weight(.semibold))
                            }
                        }
                    }
                }
                Divider()
                ViewThatFits(in: .horizontal) {
                    HStack { pill(0); pill(1); pill(2) }
                    VStack(alignment: .leading) { pill(0); HStack { pill(1); pill(2) } }
                }
                HStack { pill(3); pill(4) }
            }.padding(13)
        }.panel(0)
    }
}

struct TankEditor: View {
    @EnvironmentObject var m: ReefModel
    @Environment(\.dismiss) var dismiss
    @State private var t: Tank
    @State private var volume: String
    @State private var dirty = false
    @State private var deleting = false
    @State private var error = ""
    init(initial: Tank) {
        _t = State(initialValue: initial)
        _volume = State(initialValue: initial.volume > 0 ? fmt(initial.display("volume",initial.volume)) : "")
    }
    private var existing: Bool { m.book.tanks.contains { $0.id == t.id } }
    private func update() throws {
        if dirty { t.volume = try t.canonical("volume",number(volume)); dirty = false }
    }
    private var unit: Binding<Bool> {
        Binding(get: { t.gal },set: { gal in
            do {
                if volume.isEmpty { t.volume = 0; dirty = false } else { try update() }
                t.gal = gal
                volume = t.volume > 0 ? fmt(t.display("volume",t.volume)) : ""
            } catch { self.error = m.tr("invalid") }
        })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(m.tr("name"),text: $t.name)
                    TextField(m.tr("volume"),text: Binding(get: { volume },set: { volume = $0; dirty = true })).keyboardType(.decimalPad)
                    Picker(m.tr("volume"),selection: unit) { Text("gal").tag(true); Text("L").tag(false) }
                    Picker(m.tr("salt"),selection: $t.useSG) { Text("SG").tag(true); Text("ppt").tag(false) }
                    Picker(m.tr("temp"),selection: $t.fahrenheit) { Text("°F").tag(true); Text("°C").tag(false) }
                }.listRowBackground(Color.lagoon)
                Section {
                    ForEach(gear.indices,id: \.self) { i in
                        LabeledContent(m.tr(gear[i])) {
                            TextField(m.tr(gear[i]),text: $t.hardware[i]).multilineTextAlignment(.trailing)
                        }
                    }
                }.listRowBackground(Color.lagoon)
                if !error.isEmpty { Text(error).foregroundColor(.coral) }
                if existing { Button(m.tr("delete"),role: .destructive) { deleting = true } }
            }.scrollContentBackground(.hidden).background(Color.navy)
                .navigationTitle(m.tr(existing ? "edit" : "add"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(m.tr("cancel")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(m.tr("save")) {
                            do {
                                try update()
                                t.name = t.name.clean
                                if try m.save(m.book.put(t,pro: m.pro)) { dismiss() }
                                else { self.error = m.tr("error") }
                            } catch { self.error = m.tr("invalid") }
                        }
                    }
                }
                .alert(m.tr("deleteAll"),isPresented: $deleting) {
                    Button(m.tr("delete"),role: .destructive) { if m.save(m.book.remove(t.id)) { dismiss() } }
                    Button(m.tr("cancel"),role: .cancel) {}
                }
        }
    }
}

struct ProView: View {
    @EnvironmentObject var m: ReefModel
    private let rows = ["features","tanks","log","offline","batch","csvOut","csvIn","backup"]
    var body: some View {
        VStack(spacing: 14) {
            Image("reef2").resizable().scaledToFit().frame(maxHeight: 200).overlay(alignment: .bottom) {
                HStack(spacing: 6) { Text("ReefLedger"); Text("Pro").foregroundColor(.gold) }.font(.largeTitle.bold())
            }
            Text(m.tr("zero")).font(.subheadline.bold()).foregroundColor(.muted)
            Text(m.pro ? "✓ Pro" : m.product?.displayPrice ?? "$12.99").font(.system(size: 44,weight: .heavy))
            Text(m.tr("once")).foregroundColor(.gold).font(.headline)
            Grid(alignment: .leading,horizontalSpacing: 15,verticalSpacing: 11) {
                ForEach(rows.indices,id: \.self) { i in
                    if i > 0 { Divider() }
                    GridRow {
                        Text(m.tr(rows[i])).frame(maxWidth: .infinity,alignment: .leading)
                        Text(i == 0 ? m.tr("free") : i == 1 ? "2" : i <= 3 ? "✓" : "—").foregroundColor(.muted)
                        Text(i == 0 ? "Pro" : i == 1 ? m.tr("unlimited") : "✓").foregroundColor(.gold)
                    }
                }
            }.font(.subheadline.bold()).panel()
            if !m.pro {
                Button { Task { await m.buy(restore: false) } } label: {
                    Label(m.tr("unlock"),systemImage: "lock.open").primaryAction(.gold)
                }
            }
            Button(m.tr("purchases")) { Task { await m.buy(restore: true) } }
            HStack {
                Text(m.tr("language"))
                Spacer()
                Picker(m.tr("language"),selection: $m.language) {
                    ForEach(languages.indices,id: \.self) { i in Text(languageNames[i]).tag(languages[i]) }
                }
            }.panel()
            Link(m.tr("privacy"),destination: URL(string: "https://256btc.com/privacy/reefledger/#"+m.language)!)
        }.page()
    }
}
