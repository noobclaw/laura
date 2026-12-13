import SwiftUI
import UniformTypeIdentifiers

struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json,.commaSeparatedText] }
    var data: Data
    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw Backup.Failure.invalid }
        data = bytes
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:data)
    }
}

struct History: View {
    @EnvironmentObject var s: Store
    let w: Water
    @State private var filter = 0
    @State private var days = 7
    @State private var limit = 10
    @State private var expanded: Water?
    @State private var deleting: Water?
    @State private var pending: [Water]?
    @State private var confirm = false
    @State private var importing = false
    @State private var exporting = false
    @State private var document: ExportDocument?
    @State private var type: UTType = .json
    var entries: [Water] {
        s.rows.filter { $0.at > 0 && $0.id == w.id }.sorted { $0.at > $1.at }
    }
    func date(_ p: Water,_ format: String = "MMM d") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:s.lang)
        f.setLocalizedDateFormatFromTemplate(format)
        return f.string(from:Date(timeIntervalSince1970:Double(p.at)/1000))
    }
    func details(_ p: Water) -> [String] {
        keys.indices.map { j in
            s.label(j)+" "+num(display(j,p.v[j],s.metric))+" "+unit(j,s.metric)
        }
    }
    func report(_ p: Water) -> String {
        let head = p.name+" · "+(p.at == 0 ? s.t("readings") : date(p,"yyyyMMMddHHmm"))
        let zone = "LSI "+p.score+" · "+s.t(zones[Chem.zone(p.lsi)+1])
        return ([head,zone]+details(p)+[s.t("safety"),"Made with PoolDose"]).joined(separator:"\n")
    }
    func export(_ csv: Bool) {
        do {
            let data = try Backup.encode(s.rows.isEmpty ? [w] : s.rows,csv:csv)
            type = csv ? .commaSeparatedText : .json
            document = ExportDocument(data)
            exporting = true
        } catch { s.notice = "fileerror" }
    }
    func load(_ result: Result<URL,Error>) {
        guard case .success(let url) = result else { return }
        Task {
            do {
                let rows = try await Task.detached(priority:.userInitiated) {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let handle = try FileHandle(forReadingFrom:url)
                    defer { try? handle.close() }
                    let limit = 32*1024*1024
                    guard let data = try handle.read(upToCount:limit+1), data.count <= limit else { throw Backup.Failure.invalid }
                    return try Backup.decode(data)
                }.value
                pending = rows
                confirm = true
            } catch { s.notice = "fileerror" }
        }
    }
    var body: some View {
        let logs = entries
        let recent = filter == 0 ? logs : logs.filter { Chem.zone($0.lsi) == filter-2 }
        VStack(alignment:.leading,spacing:0) {
            HStack {
                txt(s.t("logbook"),31)
                Spacer()
                circleButton("plus",s.t("addlog"),teal,.white) { s.go("addlog") }
            }.padding(.top,10)
            HStack(spacing:6) {
                pic("device",17)
                txt(s.t("saved")+(s.pro ? "" : " · \(s.logs)/10"),14,muted,false)
            }.padding(.bottom,19)
            trends(logs)
            HStack {
                txt(s.t("recent"),20)
                Spacer()
                Menu {
                    ForEach(0...3,id:\.self) { i in
                        Button(s.t(i == 0 ? "alltests" : zones[i-1])) { filter = i }
                    }
                } label: {
                    HStack(spacing:5) { pic("filter",18); txt(s.t(filter == 0 ? "filter" : zones[filter-1]),13,teal) }
                }
            }.frame(minHeight:58)
            VStack(spacing:0) {
                if recent.isEmpty { txt(s.t("emptylog"),14,muted,false).padding(16) }
                ForEach(0..<min(limit,recent.count),id:\.self) { i in
                    if i > 0 { Divider() }
                    entry(recent[i])
                }
                if limit < recent.count { Button { limit += 20 } label: { txt(s.t("nextpage"),14,teal).padding(12) } }
            }.padding(.horizontal,14).frame(maxWidth:.infinity).panel()
            VStack(spacing:10) {
                if s.pro {
                    Menu {
                        Button("JSON") { export(false) }
                        Button("CSV") { export(true) }
                        Button(s.t("importfile")) { importing = true }
                    } label: { actionLabel(s.t("backup"),"backup") }
                } else { action(s.t("backup"),"backup") { s.pay = true } }
                ShareLink(item:report(logs.first ?? w)) { actionLabel(s.t("share"),"share",.white,teal) }
            }.padding(.top,18)
        }.padding(.horizontal,20)
        .fileExporter(isPresented:$exporting,document:document,contentType:type,defaultFilename:"PoolDose") {
            if case .failure = $0 { s.notice = "fileerror" }
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json,.commaSeparatedText,.plainText],onCompletion:load)
        .alert(s.t(deleting == nil ? "replaceall" : "confirmdelete"),isPresented:$confirm) {
            Button(s.t("cancel"),role:.cancel) { deleting = nil; pending = nil }
            Button(s.t(deleting == nil ? "importfile" : "removeitem"),role:.destructive) {
                if let pending,s.pro,s.write(pending,restoring:true) { s.selected = pending.first { $0.at == 0 }?.id ?? "" }
                if let deleting,let j = s.rows.firstIndex(of:deleting) {
                    var next = s.rows
                    next.remove(at:j)
                    s.write(next)
                }
                pending = nil
                deleting = nil
                expanded = nil
            }
        }
    }
    func trends(_ logs: [Water]) -> some View {
        let cutoff = Date().timeIntervalSince1970-Double(days)*86400
        let trend = Array(logs.prefix { Double($0.at)/1000 >= cutoff }.reversed())
        return VStack(alignment:.leading,spacing:10) {
            HStack {
                txt(s.t("trends"),18)
                Spacer()
                Button { if s.pro { days = days == 7 ? 30 : 7 } else { s.pay = true } } label: {
                    txt(s.pro ? "\(days) "+s.t("days")+" ⌄" : "Pro",13,teal).padding(8).panel(10,soft)
                }
            }
            if s.pro,let last = trend.last,let first = trend.first {
                HStack(spacing:14) {
                    txt("● FC "+num(last.v[0])+" ppm",14,Color(0x0383CB))
                    txt("● pH "+num(last.v[1]),14,Color(0xEB7835))
                }
                TrendChart(entries:trend)
                HStack { txt(date(first),12,muted,false); Spacer(); txt(date(last),12,muted,false) }
            } else if s.pro { txt(s.t("emptylog"),14,muted,false) }
            else { Button { s.pay = true } label: { txt(s.t("history"),14,muted,false) } }
        }.padding(15).panel()
    }
    @ViewBuilder func entry(_ p: Water) -> some View {
        Button { expanded = expanded == p ? nil : p } label: {
            HStack(spacing:4) {
                VStack(alignment:.leading,spacing:4) { txt(date(p)); txt(date(p,"HHmm"),12,muted,false) }
                Spacer()
                VStack(alignment:.leading) { txt("FC",12,muted,false); txt(num(p.v[0])) }
                Spacer()
                VStack(alignment:.leading) { txt("pH",12,muted,false); txt(num(p.v[1])) }
                Spacer()
                let good = Chem.zone(p.lsi) == 0
                VStack(alignment:.leading) {
                    txt("LSI",12,muted,false)
                    txt(p.score,14,good ? teal : ink).padding(4).panel(7,good ? tintBG : soft)
                }
                pic("next",18,muted)
            }.frame(minHeight:72).contentShape(Rectangle())
        }
        if expanded == p {
            txt(details(p).joined(separator:" · "),13,muted,false)
            HStack {
                ShareLink(item:report(p)) { txt(s.t("share"),14,teal) }
                Spacer()
                Button { deleting = p; confirm = true } label: { txt(s.t("removeitem"),14,Color(0xA54B09)) }
            }.padding(.vertical,12)
        }
    }
}
