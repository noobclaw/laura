import SwiftUI
import StoreKit

struct Costs:View {
    @ObservedObject var s:Store
    let edit:(String)->Void
    var d:Deck { s.draft }
    var rev:DeckRevision { DeckRevision(name:"draft",number:1,deck:d) }
    func row(_ line:Line) -> some View {
        Button { edit(line.key) } label: {
            HStack(spacing:9) {
                sample(line.key)
                VStack(alignment:.leading,spacing:3) {
                    labelText(s.t(line.key),15)
                    if line.key == "boards" { labelText(s.t(d.material),13,false,muted) }
                    if !line.spec.isEmpty { labelText(line.spec,12,false,muted) }
                    labelText("\(line.qty) × "+cash(line.cents),14,false,cedar)
                }
                Spacer(minLength:0)
                labelText(cash(line.amount),15)
            }.padding(.vertical,11).contentShape(Rectangle())
        }
    }
    var body:some View {
        Panel {
            Button { edit("supplier") } label: {
                HStack(spacing:12) {
                    glyph("store")
                    VStack(alignment:.leading,spacing:3) {
                        labelText(s.t("supplier"),13,false,muted)
                        labelText(d.supplier,17)
                    }
                    Spacer()
                    glyph(s.pro ? "edit" : "lock")
                }.padding(.vertical,10).contentShape(Rectangle())
            }
        }
        labelText(s.t("list"),19)
        Panel {
            ForEach(rev.lines,id:\.key) { line in
                if line.key != "boards" { Divider() }
                row(line)
            }
        }
        Panel {
            pair(s.t("subtotal"),cash(rev.subtotal))
            ForEach(["markup","tax"],id:\.self) { key in
                Button { edit(key) } label: {
                    pair(s.t(key)+" "+num(d[key],100)+"%",cash(key == "tax" ? rev.tax : rev.markup),cedar)
                }
            }
        }
        Panel(slate,slate) { pair(s.t("total"),cash(rev.total),.white) }
        actionButton(s.t("save"),"quote") { s.page = 2; s.editing = true }
        labelText(s.t("pricing"),13,false,muted)
    }
}

struct SharedQuote:Identifiable {
    let id = UUID()
    let url:URL
}
struct ShareSheet:UIViewControllerRepresentable {
    let url:URL
    func makeUIViewController(context:Context) -> UIActivityViewController {
        UIActivityViewController(activityItems:[url],applicationActivities:nil)
    }
    func updateUIViewController(_ controller:UIActivityViewController,context:Context) {}
}
struct Quotes:View {
    @ObservedObject var s:Store
    @State private var shared:SharedQuote?
    var editor:some View {
        let name = s.client.trimmingCharacters(in:.whitespacesAndNewlines)
        let n = (s.history.first { $0.name == name }?.number ?? 0)+1
        return Panel {
            labelText(s.t("quote"),18).padding(.vertical,10)
            TextField(s.t("client"),text:Binding(get:{s.client},set:{
                if $0.utf16.count <= 60 && $0.rangeOfCharacter(from:.controlCharacters) == nil { s.client = $0 }
            })).textFieldStyle(.roundedBorder)
            pair(s.draft.dimensions,cash(DeckRevision(name:"draft",number:1,deck:s.draft).total))
            actionButton(s.t("save")+" · "+s.t("rev")+" \(n)",s.pro ? "plus" : "lock") { s.save() }
            if let current = s.current {
                Button(s.t("cancel")) { s.editing = false; s.client = current.name }.padding(12)
            }
            Spacer().frame(height:6)
        }
    }
    func diff(_ rev:DeckRevision,_ old:DeckRevision) -> some View {
        Panel(Color(red:0.92,green:0.97,blue:0.94),pine.opacity(0.32)) {
            pair(s.t("diff"),"Δ "+s.t("rev")+" \(old.number)",pine)
            labelText(cash(rev.total-old.total,true),30,true,pine)
            ForEach(rev.changes(old),id:\.key) { c in
                let delta = c.quantity > 0 ? "+\(c.quantity)" : "\(c.quantity)"
                pair(s.t(c.key)+"  \(c.before) → \(c.after) (\(delta))",cash(c.dollars,true),pine)
                let detail = rev.changeDetail(old,c.key,s.t)
                if !detail.isEmpty { labelText(detail,13,false,muted) }
            }
            if old.markup != rev.markup { pair(s.t("markup"),cash(rev.markup-old.markup,true),pine) }
            if old.tax != rev.tax { pair(s.t("tax"),cash(rev.tax-old.tax,true),pine) }
            Divider()
            pair(s.t("beam")+" "+rev.deck.beam,s.t("verified")+" ✓",pine)
        }
    }
    @ViewBuilder func details(_ rev:DeckRevision) -> some View {
        let old = s.history.first { $0.name == rev.name && $0.number == rev.number-1 }
        Panel {
            Rectangle().fill(cedar).frame(height:3)
            pair(s.t("quote"),s.t("rev")+" \(rev.number)",cedar)
            Divider()
            labelText(rev.name,23).padding(.top,15)
            labelText(rev.deck.dimensions+" · "+s.t(rev.deck.material),14,false,muted).padding(.bottom,15)
            Divider()
            pair(s.t("total"),cash(rev.total))
        }
        if let old, s.pro { diff(rev,old) }
        actionButton(s.t("export"),"export") {
            guard s.pro else { s.page = 3; return }
            do {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("DeckTakeoff-Rev\(rev.number)-\(UUID().uuidString).pdf")
                try quotePDF(rev,old,s.t).write(to:url,options:[.atomic,.completeFileProtection])
                shared = SharedQuote(url:url)
                s.recordAction()
            } catch { s.notice = "fileerror" }
        }
        Button(s.t("save")+" · "+s.draft.dimensions) { s.client = rev.name; s.editing = true }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            if let rev = s.current, !s.editing { details(rev) } else { editor }
            if !s.history.isEmpty {
                labelText(s.t("history"),19)
                Panel {
                    ForEach(s.history) { rev in
                        Button {
                            s.open(rev)
                            s.page = 2
                        } label: { pair(rev.name+" · "+s.t("rev")+" \(rev.number)",cash(rev.total),cedar) }
                    }
                }
            }
        }.sheet(item:$shared,onDismiss:{ s.requestReview() }) { item in
            ShareSheet(url:item.url).onDisappear { try? FileManager.default.removeItem(at:item.url) }
        }
    }
}

struct Pro:View {
    @ObservedObject var s:Store
    var price:String { s.product?.displayPrice ?? "$19.99" }
    let features = ["features","takeoff","list","supplier","diff","export"]
    var body:some View {
        VStack(spacing:9) {
            labelText(s.t("once"),22)
            HStack(spacing:12) {
                labelText(price,33,true,cedar)
                VStack(alignment:.leading) {
                    labelText(s.t("lifetime"),14)
                    labelText(s.t("zero"),13,false,muted)
                }
            }
        }.frame(maxWidth:.infinity)
        Panel {
            ForEach(features.indices,id:\.self) { index in
                if index > 0 { Divider() }
                HStack {
                    labelText(s.t(features[index]),14,index == 0)
                    Spacer()
                    labelText(index == 0 ? s.t("free") : index <= 2 ? "✓" : "–",14,true,muted).frame(width:64)
                    labelText(index == 0 ? "Pro" : "✓",14,true,pine)
                        .frame(width:48).frame(minHeight:45).background(pine.opacity(0.07))
                }
            }
        }
        if s.pro { labelText("✓ "+s.t("forever"),18,true,pine) }
        else {
            actionButton(s.t("unlock")+" · "+price,"unlock") { Task { await s.buy() } }.disabled(s.busy)
        }
        Button(s.t("restore")) { Task { await s.restore() } }.disabled(s.busy).frame(maxWidth:.infinity)
        Panel {
            Menu {
                ForEach(languages.indices,id:\.self) { index in
                    Button(languageNames[index]) { s.lang = languages[index] }
                }
            } label: { pair(s.t("language"),languageNames[languages.firstIndex(of:s.lang) ?? 0],cedar) }
            Link(s.t("privacy"),destination:s.privacy).padding(.vertical,12)
        }
    }
}
