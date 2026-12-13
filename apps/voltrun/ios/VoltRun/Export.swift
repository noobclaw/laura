import SwiftUI
import UIKit

struct SharePanel: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context:Context) -> UIActivityViewController {
        UIActivityViewController(activityItems:[url],applicationActivities:nil)
    }
    func updateUIViewController(_ controller:UIActivityViewController,context:Context) {}
}

extension Store {
    private func lines(_ r:Run) -> [String] {
        let angle = r.mode == 1 ? "22.5° / 45° / 22.5°" : r.mode == 2 ? "90°" : num(r.angle)+"°"
        var rows = [t("conduit")+"    "+r.conduit+"    ·    "+t(modes[r.mode])]
        rows.append("\(t("height"))    \(inches(r.height))    ·    \(t("angle"))    \(angle)")
        switch r.mode {
        case 2: rows.append("\(t("radius"))    \(inches(r.radius))    ·    \(t("gain"))    \(inches(r.gain))")
        case 3: rows.append("\(t("roll"))    \(inches(r.roll))    ·    ↗ \(inches(r.rise))")
        case 4: rows.append("\(t("width"))    \(inches(r.width))")
        default: break
        }
        let first = t(r.mode == 1 ? "spacing" : r.mode == 2 ? "mark" : "travel")
        let second = t(r.mode == 2 ? "deduct" : "shrink")
        rows.append("\(first)    \(inches(r.travel))    ·    \(second)    \(inches(r.shrink))")
        if r.mode == 4 {
            rows.append("\(t("mark"))    0″   /   \(inches(r.travel))   /   \(inches(r.travel+r.width))   /   \(inches(2*r.travel+r.width))")
        }
        rows.append("\(r.conductor)    ·    \(num(r.volts)) V \(r.phase)Φ    ·    \(num(r.load)) A    ·    \(num(r.feet)) ft")
        let pass = t(r.percent <= Double(r.target) ? "pass" : "high")
        rows.append("\(t("drop"))    \(fmt(r.drop)) V    ·    \(fmt(r.percent))%    /    NEC \(r.target)%    \(pass)")
        rows.append("\(t("min_area"))    \(fmt(ceil(r.minCM(r.target)),0)) cmil")
        rows.append("\(t("fill"))    \(r.count) × THHN    ·    \(fmt(r.fill))%    /    \(r.limit)%    \(t(r.fits ? "pass" : "high"))")
        rows.append("NEC 310.16    ·    \(temps[r.col])    ·    \(r.ambient) °C    ·    \(t("ccc"))   \(r.ccc)")
        rows.append(t("derate")+"    "+adjustment(r))
        rows.append(t("power")+"    ·    "+t("estimate"))
        rows.append("\(num(r.hp)) hp    ·    PF \(num(r.pf))    ·    η \(num(r.eff))    ·    \(fmt(r.kw)) kW    ·    FLA \(fmt(r.fla)) A")
        return rows
    }
    func pdf(_ item:SheetRecord) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path:"sheets")
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let url = dir.appending(path:"VoltRun-\(UUID().uuidString).pdf")
        let renderer = UIGraphicsPDFRenderer(bounds:CGRect(x:0,y:0,width:612,height:792))
        try renderer.writePDF(to:url) { context in
            context.beginPage()
            func text(_ str:String,_ y:CGFloat,_ size:CGFloat,_ bold:Bool = false) {
                let s = str as NSString
                let font = UIFont.systemFont(ofSize:size,weight:bold ? .bold : .regular)
                let w = s.size(withAttributes:[.font:font]).width
                let f = font.withSize(size*min(1,528/max(1,w)))
                s.draw(at:CGPoint(x:42,y:y-size),withAttributes:[.font:f,.foregroundColor:UIColor.black])
            }
            text("VoltRun    /    "+t("job"),62,23,true)
            UIColor.systemOrange.setFill()
            context.cgContext.fill(CGRect(x:42,y:76,width:528,height:5))
            text(item.name,112,18,true)
            for (i,line) in lines(item.run).enumerated() {
                text(line,150+CGFloat(i)*36,13)
                UIColor.lightGray.setFill()
                context.cgContext.fill(CGRect(x:42,y:162+CGFloat(i)*36,width:528,height:0.5))
            }
            (t("warning_note") as NSString).draw(in:CGRect(x:42,y:640,width:528,height:75),
                withAttributes:[.font:UIFont.systemFont(ofSize:11),.foregroundColor:UIColor.darkGray])
            text("Made with VoltRun",747,14,true)
        }
        return url
    }
}
