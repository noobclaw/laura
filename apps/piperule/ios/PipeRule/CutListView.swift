import SwiftUI

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems:items,applicationActivities:nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
struct CutListView: View {
    @Environment(Model.self) var m
    var body: some View {
        @Bindable var state = m
        LazyVStack(spacing:0) {
            HStack {
                Text(m.t("cuts")).fitted(27); Spacer()
                Text("\(m.cuts.count) / "+(m.store.pro ? "∞" : "3")).foregroundStyle(m.accent)
            }.frame(height:64)
            HStack {
                Text(m.t("project"))
                TextField(m.t("project"),text:$state.project).textFieldStyle(.roundedBorder)
            }.frame(height:56)
            if m.cuts.isEmpty { Text(m.t("empty")).foregroundStyle(m.dim).padding(.top,30) }
            else {
                HStack {
                    Button(m.t("share")+" PNG") { export(true) }
                    Spacer()
                    Button(m.t("share")+" CSV") { export(false) }
                }.foregroundStyle(m.accent).frame(height:60)
                ForEach(m.cuts) { cut in
                    Divider()
                    HStack {
                        VStack(alignment:.leading,spacing:5) {
                            Text(cut.project+" · "+cut.kind+" "+cut.spec).fitted(14).foregroundStyle(m.dim)
                            Text(cut.display+"   "+cut.metric).fitted(18,mono:true).foregroundStyle(m.accent)
                        }
                        Spacer()
                        Button { m.persist(m.cuts.filter { $0.id != cut.id }) } label: {
                            Image(systemName:"trash").frame(width:44,height:44)
                        }.accessibilityLabel(m.t("remove"))
                    }.frame(height:76)
                }
            }
        }
    }
    func export(_ png: Bool) {
        let dir = FileManager.default.temporaryDirectory
        do {
            if png {
                let pages = (m.cuts.count+7)/8
                var items: [URL] = []
                for page in 0..<pages {
                    let list = Array(m.cuts.dropFirst(page*8).prefix(8))
                    let url = dir.appendingPathComponent("PipeRule-\(page+1).png")
                    try autoreleasepool {
                        let renderer = ImageRenderer(content:ShareCard(items:list,page:page,total:pages))
                        renderer.scale = 1
                        renderer.isOpaque = true
                        guard let data = renderer.uiImage?.pngData() else { throw Invalid.input }
                        try data.write(to:url,options:.atomic)
                    }
                    items.append(url)
                }
                m.share = items
            } else {
                let url = dir.appendingPathComponent("PipeRule.csv")
                func quote(_ s: String) -> String {
                    let first = s.trimmingCharacters(in:.whitespacesAndNewlines).first ?? " "
                    let prefix = "=+-@".contains(first) ? "'" : ""
                    return "\""+prefix+s.replacingOccurrences(of:"\"",with:"\"\"")+"\""
                }
                var csv = "project,mode,spec,in,mm\r\n"
                for item in m.cuts {
                    let cols = [quote(item.project),quote(item.kind),quote(item.spec),String(item.length),
                                M.mm(item.length,item.precision).fixed()]
                    csv += cols.joined(separator:",")+"\r\n"
                }
                try csv.write(to:url,atomically:true,encoding:.utf8)
                m.share = [url]
            }
            m.sharing = true
        } catch { m.store.status = "failed" }
    }
}

struct ShareCard: View {
    let items: [Cut]
    let page,total: Int
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            Text("PipeRule    /    \(page+1) · \(total)").fitted(50,mono:true)
                .foregroundStyle(Color.weld).frame(height:120)
            ForEach(items.indices,id:\.self) { i in
                let item = items[i]
                VStack(alignment:.leading,spacing:10) {
                    Text("\(page*8+i+1)   "+item.kind+"   "+item.spec).fitted(32,mono:true).foregroundStyle(Color.signal)
                    Text(item.display+"    "+item.metric).fitted(44,mono:true).foregroundStyle(Color.ink)
                    Rectangle().fill(Color.panel).frame(height:2)
                }.frame(height:143)
            }
            Spacer()
        }.padding(.horizontal,60).padding(.top,24).frame(width:1080,height:1350).background(Color.steel)
    }
}
