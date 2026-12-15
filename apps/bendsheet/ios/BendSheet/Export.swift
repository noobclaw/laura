import SwiftUI
import UIKit

struct SharedFile:Identifiable {
    let id=UUID()
    let url:URL
}
struct SharePanel:UIViewControllerRepresentable {
    let url:URL
    let completed:()->Void
    func makeUIViewController(context:Context) -> UIActivityViewController {
        let vc=UIActivityViewController(activityItems:[url],applicationActivities:nil)
        vc.completionWithItemsHandler={ _,ok,_,_ in
            if ok { DispatchQueue.main.async { completed() } }
        }
        return vc
    }
    func updateUIViewController(_ vc:UIActivityViewController,context:Context){}
}
extension Store {
    func export(_ job:Job,_ index:Int,_ cad:Bool) throws -> URL {
        guard pro else { throw CocoaError(.fileWriteNoPermission) }
        let stem=String(job.name.prefix(40).map { $0.isLetter || $0.isNumber ? $0 : Character("_") })
        let name="\(stem)_R\(index+1)_\(units(metric))."+(cad ? "dxf" : "pdf")
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(name)
        if cad { try dxf(job.versions[index],metric).write(to:url,atomically:true,encoding:.ascii) }
        else { try pdf(job,index).write(to:url,options:.atomic) }
        return url
    }
    private func pdf(_ job:Job,_ index:Int) -> Data {
        let part=job.versions[index]
        let g=part.pattern()!
        let old=index>0 ? diff(job.versions[index-1],part) : nil
        let page=CGRect(x:0,y:0,width:612,height:792)
        let rows=24
        return UIGraphicsPDFRenderer(bounds:page).pdfData { doc in
            for pageIndex in 0...((part.legs.count-1)/rows) {
                doc.beginPage()
                let c=doc.cgContext
                func text(_ s:String,_ x:Int,_ y:Int,_ size:CGFloat=11,_ maxWidth:Int=540) {
                    let attrs:[NSAttributedString.Key:Any]=[.font:UIFont.systemFont(ofSize:size),
                        .foregroundColor:UIColor(red:0.07,green:0.15,blue:0.2,alpha:1)]
                    let width=(s as NSString).size(withAttributes:attrs).width
                    c.saveGState()
                    c.translateBy(x:CGFloat(x),y:CGFloat(y)-size)
                    c.scaleBy(x:min(1,CGFloat(maxWidth)/max(1,width)),y:1)
                    (s as NSString).draw(at:.zero,withAttributes:attrs)
                    c.restoreGState()
                }
                text("BendSheet   /   \(job.name)   ·   Rev \(index+1)",36,43,19)
                let machine=part.die>0 ? part.press+" V"+fmt(part.die)+" mm" : ""
                let data="T \(dim(part.t))    R \(dim(part.r))    K \(fmt(part.k,6))    \(units(metric))"
                text(stock(part.material,part.t)+"    "+data+"    "+machine,36,65)
                text(t("flat")+"   "+dim(g.flat)+" × "+dim(part.width)+" "+units(metric)+"     ·    CUT / BEND",36,92,15)
                let z=min(514/g.flat,140/part.width)
                let w=g.flat*z,h=part.width*z
                let x=306-w/2,y=178-h/2
                c.saveGState()
                c.setLineWidth(1.5)
                c.setStrokeColor(UIColor(red:0,green:0.5,blue:0.61,alpha:1).cgColor)
                c.stroke(CGRect(x:x,y:y,width:w,height:h))
                c.setStrokeColor(UIColor(red:0.86,green:0.38,blue:0.06,alpha:1).cgColor)
                c.setLineDash(phase:0,lengths:[6,3])
                for v in g.lines {
                    c.move(to:CGPoint(x:x+v*z,y:y))
                    c.addLine(to:CGPoint(x:x+v*z,y:y+h))
                    c.strokePath()
                }
                c.restoreGState()
                text(t("stops")+"     ·     "+units(metric),36,277,13)
                let cols=[36,72,154,224,305,388,476,535,585]
                func row(_ values:[String],_ y:Int){
                    for (i,value) in values.enumerated(){ text(value,cols[i],y,10,cols[i+1]-cols[i]-4) }
                }
                row(["#",t("flange"),"θ °","BA","OSSB","BD","X","Δ X"],298)
                for i in (pageIndex*rows)..<min((pageIndex+1)*rows,part.legs.count) {
                    var cells=[String(i+1),dim(part.legs[i])]
                    if i<g.bends.count {
                        let b=g.bends[i]
                        let delta=old.flatMap { $0.lines[i] }.map { dim($0) } ?? "—"
                        cells += [fmt(part.angles[i]),dim(b.ba),dim(b.ossb),dim(b.bd),dim(g.lines[i]),delta]
                    }
                    row(cells,316+i%rows*16)
                }
                if let old { text("Δ L "+dim(old.flat)+"   Δ K "+fmt(old.k,6),36,710) }
                let end=36.0+100*72/25.4
                c.setStrokeColor(UIColor.black.cgColor)
                c.move(to:CGPoint(x:36,y:737)); c.addLine(to:CGPoint(x:end,y:737))
                for v in [36,end] { c.move(to:CGPoint(x:v,y:733)); c.addLine(to:CGPoint(x:v,y:741)) }
                c.strokePath()
                text("100 mm   ·   1:1",36,757)
                text("BendSheet     /     \(pageIndex+1)",470,757)
            }
        }
    }
}
