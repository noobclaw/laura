import SwiftUI

struct Projects: View {
    @EnvironmentObject var s: Store
    @State private var history = false
    @State private var estimate = false
    @State private var deleting = false
    @State private var zoom = false
    var body: some View {
        VStack(spacing:14) {
            HStack {
                txt(s.t("projects"),30)
                Spacer()
                Menu {
                    ForEach(["stair","roof"],id:\.self) { kind in
                        Button(s.t(kind)) { s.title = ""; s.layout = Layout(kind:kind); s.page = kind }
                    }
                } label: { icon("add").frame(width:39,height:39).background(amber,in:Circle()) }
                .accessibilityLabel(s.t("newjob"))
            }.frame(height:56)
            if s.jobs.isEmpty { txt(s.t("empty"),16,false,gray).padding(20).panel() }
            ForEach(s.jobs,id:\.name) { job in card(job) }
            if let job = s.project {
                let d = job.versions[0]
                HStack {
                    txt(s.t("sheet"),19)
                    Spacer()
                    Button { zoom = true } label: { icon("expand",19) }.accessibilityLabel(s.t("expand"))
                }.padding(.top,12)
                paper(job,d)
                Button { if s.pro { estimate = true } else { s.pay = true } } label: {
                    HStack {
                        icon("lumber",26,rust)
                        txt(s.t("lumber"),15,false)
                        Spacer()
                        let stock = d.stock()
                        txt(s.pro ? decimal(stock.lumber()["count"]!)+"× 2×"+decimal(stock.n("boardWidth"))+"×"+stock.display("stock",s.metric) : "Pro",15)
                    }.padding(15).panel(color(0xf5eee5),color(0xe9d8c6))
                }
                Button { export(job,false) } label: {
                    HStack { icon("share"); txt(s.t("export"),17) }.actionStyle()
                }
                HStack {
                    Button(s.t("openjob")) { s.open(job,d) }
                    Spacer()
                    Button(s.t("history")) { if s.pro { history.toggle() } else { s.pay = true } }
                    Spacer()
                    Button(s.t("print")) { export(job,true) }
                }.foregroundStyle(rust)
                if history && s.pro {
                    ForEach(job.versions.indices,id:\.self) { i in
                        let item = job.versions[i]
                        Button { s.open(job,item) } label: {
                            HStack {
                                txt(s.t("rev")+" "+String(job.number-i))
                                Spacer()
                                txt(s.t(item.kind)+" · "+item.display(item.stair ? "length" : "common",s.metric),14,false)
                            }.padding(14).panel()
                        }
                    }
                }
                Button(s.t("deletejob"),role:.destructive) { deleting = true }.padding()
                    .alert(job.name,isPresented:$deleting) {
                        Button(s.t("deletejob"),role:.destructive) { s.delete(job) }
                        Button(s.t("cancel"),role:.cancel) {}
                    }
            }
        }.sheet(isPresented:$estimate) {
            if let job = s.project { Estimator(data:job.versions[0].stock()) }
        }.sheet(isPresented:$zoom) {
            if let job = s.project { Zoom(data:job.versions[0]) }
        }
    }
    func card(_ job: Job) -> some View {
        let selected = job.name == s.project?.name
        return Button { s.selected = job.name; history = false } label: {
            HStack(spacing:14) {
                icon(job.versions[0].stair ? "stairs" : "rafters",37,amber).frame(width:56,height:56).background(ink,in:RoundedRectangle(cornerRadius:10))
                VStack(alignment:.leading,spacing:7) {
                    txt(job.name,17).lineLimit(2)
                    txt(s.t("rev")+" \(job.number)  •  "+job.at.formatted(date:.abbreviated,time:.shortened),13,false,gray)
                }
                Spacer()
                if selected { icon("check",16,.white).padding(3).background(amber,in:Circle()) }
                else { icon("next",18,gray) }
            }.padding(13).frame(minHeight:86).panel(selected ? color(0xfff6ea) : .white,selected ? amber : panelEdge)
        }
    }
    func paper(_ job: Job,_ d: Layout) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                icon("stairs",18,rust); txt("FrameCut",14)
                Spacer()
                txt(s.t("sheet").uppercased()+"  /  "+s.t("rev")+" \(job.number)",10)
            }
            Divider()
            txt(job.name,16)
            HStack {
                Blueprint(data:d)
                VStack(alignment:.trailing,spacing:9) {
                    ForEach(Array(d.cuts(s.metric,s.pro,s.t).prefix(3)),id:\.label) { row in
                        HStack { txt(row.label,10,false); Spacer(); txt(row.value,10) }.lineLimit(1).minimumScaleFactor(0.55)
                        Divider()
                    }
                }
            }
            Divider()
            HStack { txt("Made with FrameCut",11,false,gray); Spacer(); txt("1 / 1",11,false,gray) }
        }.padding(18).panel(.white,panelEdge,6).shadow(color:.black.opacity(0.05),radius:5,y:4)
    }
    func export(_ job: Job,_ printSheet: Bool) {
        guard s.pro else { s.pay = true; return }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where:{$0.activationState == .foregroundActive}),
              var presenter = scene.keyWindow?.rootViewController else { s.notice = "fileerror"; return }
        while let presented = presenter.presentedViewController { presenter = presented }
        let pdf = sheetPDF(job,s)
        let rect = CGRect(x:presenter.view.bounds.midX,y:presenter.view.bounds.midY,width:1,height:1)
        if printSheet {
            let printer = UIPrintInteractionController.shared
            printer.printingItem = pdf
            printer.present(from:rect,in:presenter.view,animated:true,completionHandler:nil)
        } else {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("FrameCut-\(job.number).pdf")
            do { try pdf.write(to:file,options:.atomic) } catch { s.notice = "fileerror"; return }
            let share = UIActivityViewController(activityItems:[file],applicationActivities:nil)
            share.popoverPresentationController?.sourceView = presenter.view
            share.popoverPresentationController?.sourceRect = rect
            presenter.present(share,animated:true)
        }
    }
}
struct Estimator: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    @State var data: Layout
    var body: some View {
        ScrollView {
            VStack(spacing:18) {
                HStack { txt(s.t("lumber"),22); Spacer(); Button("OK") { dismiss() } }
                ForEach([data.stair ? "width" : "count","stock","nominal","boardWidth"],id:\.self) { key in
                    DimensionField(data:$data,key:key)
                }
                Toggle(s.t("waste"),isOn:Binding(get:{data.n("waste") == 1},set:{data.values["waste"] = $0 ? 1 : 0}))
                let r = data.lumber()
                txt(s.t("count")+"  "+decimal(r["count"]!),18)
                txt(s.t("estimate")+"  "+decimal(r["estimate"]!),22,true,rust)
            }.padding(20)
        }
    }
}

@MainActor func sheetPDF(_ job: Job,_ s: Store) -> Data {
    let d = job.versions[0]
    return UIGraphicsPDFRenderer(bounds:CGRect(x:0,y:0,width:612,height:792)).pdfData { context in
        context.beginPage()
        func write(_ str: String,_ x: CGFloat,_ y: CGFloat,_ size: CGFloat,_ width: CGFloat = 535) {
            let font = UIFont.boldSystemFont(ofSize:size)
            let w = (str as NSString).size(withAttributes:[.font:font]).width
            let fitted = font.withSize(size*min(1,width/max(w,1)))
            (str as NSString).draw(at:CGPoint(x:x,y:y),withAttributes:[.font:fitted,.foregroundColor:UIColor.black])
        }
        write("FrameCut   /   "+s.t("sheet")+"   /   "+s.t("rev")+" \(job.number)",36,27,15)
        write(job.name,36,54,23)
        let c = context.cgContext
        c.saveGState()
        c.translateBy(x:124,y:98)
        c.clip(to:CGRect(x:0,y:0,width:364,height:276))
        drawBlueprint(c,d,s.metric,true,s.t)
        c.restoreGState()
        write(s.t(d.kind)+"   ·   "+s.t(d.stair ? (d.n("flush")==1 ? "flush" : "standard") : d.mode),36,391,16)
        let fields = d.fields.map { Cut("",s.t($0),d.display($0,s.metric)) }
        let rows = fields + d.cuts(s.metric,true,s.t)
        for (i,row) in rows.enumerated() {
            let x = CGFloat(36+(i/9)*274), y = CGFloat(428+(i%9)*31)
            write(row.label,x,y,11,118)
            write(row.value,x+121,y,12,136)
        }
        if d.stair { write(s.t("limit"),36,714,11) }
        write("Made with FrameCut",36,750,13)
    }
}
