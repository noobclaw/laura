import SwiftUI
import UniformTypeIdentifiers

struct Tools: View {
    @EnvironmentObject var store: Store
    @State private var speed = "60 °C/h"
    var body: some View {
        Text(store.t("studio_tools")).screenTitle()
        Shrinkage()
        ArchivePanel()
        VStack(alignment:.leading,spacing:12) {
            Text("Orton · Δ06 – Δ10").font(.titleFace(24))
            Text(store.t("cones")).font(.ui(13)).foregroundStyle(Color.dust)
            Chips(values:["60 °C/h","150 °C/h"],selected:$speed)
            ForEach(Studio.labels,id:\.self) { cone in
                Text(Studio.heat(cone,fast:speed == "150 °C/h")).foregroundStyle(cone == "6" ? Color.clay : Color.ink)
                Divider()
            }
        }.card()
        Action(title:"＋ "+store.t("logs"),color:.leaf,icon:"fire") {
            store.edit(Record(kind:"log",name:Date().formatted(date:.abbreviated,time:.omitted)))
        }
        ForEach(store.rows.filter { $0.kind == "log" }) { log in
            Button(log.name+" · Δ"+log.cone) { store.edit(log) }.foregroundStyle(Color.clay)
        }
    }
}
struct Shrinkage: View {
    @EnvironmentObject var store: Store
    @State private var expanded = false
    @State private var mode = "wet"
    @State private var rate = "12"
    @State private var raw = "4.83"
    @State private var done = "4.25"
    @State private var volume = "17.6"
    @State private var unit = "in"
    @State private var capacity = "fl oz"
    var w: Double { raw.number ?? 0 }
    var f: Double { done.number ?? 0 }
    var percent: Double? {
        if mode == "measured" { return w >= f && f > 0 ? Studio.measured(w,f) : nil }
        guard let value = rate.number, value < 100 else { return nil }
        return value
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(store.t("shrink")).font(.titleFace(24))
                Spacer()
                Button { expanded.toggle() } label: {
                    HStack(spacing:5) {
                        Text(percent.map { num($0)+"%" } ?? "—").font(.ui(15,true))
                        glyph("edit",15)
                    }.foregroundStyle(Color.clay).padding(9).background(Color.peach,in:RoundedRectangle(cornerRadius:10))
                }
            }
            if let s = percent, (mode == "wet" ? f : w) > 0, let v = volume.number, v > 0 {
                Button { expanded.toggle() } label: {
                    VStack(spacing:14) {
                        HStack {
                            jar(true,1,mode == "wet" ? Studio.wet(f,s) : w)
                            Text("→").font(.ui(26)).foregroundStyle(Color.dust)
                            jar(false,CGFloat(1-s/100),mode == "fired" ? Studio.fired(w,s) : f)
                        }
                        Divider()
                        HStack {
                            glyph("cube",19)
                            Text(store.t("volume"))
                            Spacer()
                            Text(num(v,1)+" →")
                            Text(String(format:"%.1f",Studio.volume(v,s))+" "+capacity).font(.ui(16,true)).foregroundStyle(Color.leaf)
                        }
                    }
                }
            } else { Text(store.t("invalid")).foregroundStyle(Color.clay) }
            if expanded { inputs }
        }.card()
    }
    @ViewBuilder var inputs: some View {
        Chips(values:["wet","fired","measured"],selected:$mode,label:{ ($0 == "measured" ? "" : "→ ")+store.t($0) })
        if mode != "measured" { Field(label:store.t("shrink")+" %",value:$rate,numeric:true) }
        if mode != "wet" { Field(label:store.t("wet")+" · "+unit,value:$raw,numeric:true) }
        if mode != "fired" { Field(label:store.t("fired")+" · "+unit,value:$done,numeric:true) }
        Chips(values:["in","mm","cm"],selected:$unit)
            .onChange(of:unit) { old,new in
                let mm = ["in":25.4,"mm":1.0,"cm":10.0]
                let factor = (mm[old] ?? 1)/(mm[new] ?? 1)
                if let x = raw.number { raw = num(x*factor,6) }
                if let x = done.number { done = num(x*factor,6) }
            }
        Field(label:store.t("wet")+" · "+capacity,value:$volume,numeric:true)
        Chips(values:["fl oz","mL"],selected:$capacity)
            .onChange(of:capacity) { _,new in
                let factor = new == "mL" ? 29.5735295625 : 1/29.5735295625
                if let x = volume.number { volume = num(x*factor,6) }
            }
    }
    func jar(_ wet: Bool,_ scale: CGFloat,_ result: Double) -> some View {
        let color = wet ? Color(0xb36441) : Color.leaf
        return VStack(spacing:4) {
            ZStack(alignment:.bottom) {
                Image(wet ? "art_wetjar" : "art_dryjar").resizable().scaledToFit().frame(height:102).scaleEffect(scale,anchor:.bottom)
                Canvas { context,size in
                    let dx = min(size.width*0.42,52)*scale
                    let x = size.width/2
                    let y = size.height-110*scale
                    var line = Path()
                    line.move(to:CGPoint(x:x-dx,y:y))
                    line.addLine(to:CGPoint(x:x+dx,y:y))
                    for edge in [x-dx,x+dx] {
                        line.move(to:CGPoint(x:edge,y:y-4))
                        line.addLine(to:CGPoint(x:edge,y:y+7))
                    }
                    context.stroke(line,with:.color(color),lineWidth:1.3)
                }
            }.frame(height:128)
            Text(store.t(wet ? "wet" : "fired")).font(.ui(14)).foregroundStyle(Color.dust)
            Text(num(result)+(unit == "in" ? "″" : " "+unit)).font(.ui(23,true)).foregroundStyle(wet ? Color.ink : Color.leaf)
        }
    }
}
private struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}
private struct ExportPicker: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        UIDocumentPickerViewController(forExporting:[url],asCopy:true)
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController,context: Context) {}
}
struct ArchivePanel: View {
    @EnvironmentObject var store: Store
    @State private var document: ExportFile?
    @State private var importing = false
    @State private var full = false
    @State private var incoming = [Record]()
    @State private var review = false
    @State private var replacing = false
    var body: some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                glyph("vault",27).padding(11).foregroundStyle(Color.leaf)
                    .background(Color(0xd3e5da),in:RoundedRectangle(cornerRadius:13))
                Text(store.t("vault")).font(.titleFace(22))
            }
            Text(store.t("vaultinfo")).foregroundStyle(Color.dust)
            Action(title:store.t("exportzip"),color:.leaf,icon:"export") { store.premium { export(true) } }
            Action(title:store.t("importzip"),color:.clear,foreground:.leaf,icon:"restore") {
                store.premium { full = true; importing = true }
            }.overlay(RoundedRectangle(cornerRadius:13).stroke(Color(0x93afa0)))
            HStack {
                glyph("shield",17)
                Text("SHA-256 · "+store.t("integrity")).font(.ui(13))
            }.foregroundStyle(Color.leaf).frame(maxWidth:.infinity)
            Divider()
            Text(store.t("metadata")).font(.ui(13)).foregroundStyle(Color.dust)
            HStack {
                Button(store.t("exportjson")) { export(false) }
                Spacer()
                Button(store.t("importjson")) { full = false; importing = true }
            }.foregroundStyle(Color.leaf).frame(minHeight:44)
        }.card(Color(0xe4eee7))
        .sheet(item:$document) { file in ExportPicker(url:file.url) }
        .fileImporter(isPresented:$importing,allowedContentTypes:full ? [.zip] : [.json]) { result in
            switch result {
            case .success(let url): read(url)
            case .failure: store.notice = "fileerror"
            }
        }.confirmationDialog(store.t("verified")+" · \(incoming.count)",isPresented:$review,titleVisibility:.visible) {
            if !store.damaged { Button(store.t("merge")) { restore(false) } }
            if full || store.damaged { Button(store.t("replace"),role:.destructive) { replacing = true } }
            Button(store.t("cancel"),role:.cancel) {}
        } message: { Text(store.t(full ? "vaultinfo" : "metadata")) }
        .alert(store.t("warning"),isPresented:$replacing) {
            Button(store.t("replace"),role:.destructive) { restore(true) }
            Button(store.t("cancel"),role:.cancel) {}
        }
    }
    func restore(_ replace: Bool) {
        let next = replace ? incoming : merged(store.rows,incoming)
        if !store.pro && (next.filter { $0.kind == "piece" }.count > 12 ||
            next.contains { $0.kind != "piece" && !store.rows.contains($0) }) {
            store.pay = true
        } else if store.write(next,replace:replace) {
            store.draft = nil
            store.notice = "success"
        }
    }
    func export(_ zip: Bool) {
        guard !store.damaged else { store.notice = "fileerror"; return }
        let rows = store.rows, vault = store.vault
        store.working = true
        Task {
            defer { store.working = false }
            do {
                let url = try await Task.detached { try vault.export(rows,zip:zip) }.value
                document = ExportFile(url:url)
            } catch { store.notice = "fileerror" }
        }
    }
    func read(_ url: URL) {
        let vault = store.vault, zip = full
        store.working = true
        Task {
            defer { store.working = false }
            do {
                incoming = try await Task.detached {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    var error: NSError?
                    var records: Result<[Record],Error>?
                    NSFileCoordinator().coordinate(readingItemAt:url,options:[],error:&error) { file in
                        records = Result { try vault.read(file,zip:zip) }
                    }
                    if let error { throw error }
                    guard let records else { throw Vault.Failure.invalid }
                    return try records.get()
                }.value
                review = true
            } catch { store.notice = "fileerror" }
        }
    }
}
