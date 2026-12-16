import SwiftUI
import UIKit

struct ShareSheet:UIViewControllerRepresentable {
    let url:URL
    let completion:(Bool)->Void
    func makeUIViewController(context:Context) -> UIActivityViewController {
        let controller=UIActivityViewController(activityItems:[url],applicationActivities:nil)
        controller.completionWithItemsHandler={ _,completed,_,_ in
            DispatchQueue.main.async { completion(completed) }
        }
        return controller
    }
    func updateUIViewController(_ controller:UIActivityViewController,context:Context) {}
}

extension Book {
    func sheetURL() throws -> URL {
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("QuiltCut.pdf")
        let pdf=UIGraphicsPDFRenderer(bounds:CGRect(x:0,y:0,width:595,height:842))
        let plans=p.plan()
        try pdf.writePDF(to:file) { ctx in
            var y:CGFloat=850
            var page=0
            func line(_ text:String,_ heading:Bool=false) {
                let attrs:[NSAttributedString.Key:Any]=[
                    .font:heading ? UIFont.boldSystemFont(ofSize:16) : UIFont.systemFont(ofSize:11),
                    .foregroundColor:heading ? UIColor(Color.indigoInk) : UIColor.black
                ]
                let value=text as NSString
                let bounds=value.boundingRect(with:CGSize(width:516,height:800),options:.usesLineFragmentOrigin,attributes:attrs,context:nil)
                let height=ceil(bounds.height)+6
                if y+height>810 {
                    page+=1
                    ctx.beginPage()
                    ("QuiltCut     /     \(page)" as NSString).draw(at:CGPoint(x:38,y:22),withAttributes:attrs)
                    y=54
                }
                value.draw(in:CGRect(x:38,y:y,width:516,height:height),withAttributes:attrs)
                y+=height
            }
            line(title(p)+" · "+Size(p.w,p.h).label(m),true)
            line(t("wof")+" "+length(p.wof,m)+"    "+t("round")+" "+(p.quarter ? "¼ yd" : "⅛ yd"))
            for plan in plans {
                let qty=plan.base.invalid ? t("tooWide") : yards(plan.buy,m)+"    "+t("more")+" "+yards(plan.more,m)
                line(fabric(plan.f)+"    "+qty)
            }
            line(t("basics"),true)
            for (key,value) in basicLines() { line(key+"    "+value) }
            line(t("order"),true)
            for plan in plans {
                line(fabric(plan.f)+" · "+t("left"),true)
                if plan.base.invalid { line(t("tooWide")) }
                for d in plan.stock.done {
                    line(t("done")+" \(d.good) × "+d.size.label(m)+"    "+t("ruined")+" \(d.ruined)")
                }
                for (i,r) in plan.left.rows.enumerated() {
                    line("[  ]  \(i+1)    "+length(r.width,m)+" → "+rowLabel(r))
                }
            }
        }
        return file
    }
}
