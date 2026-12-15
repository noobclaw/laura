import UIKit

func quotePDF(_ rev:DeckRevision,_ old:DeckRevision?,_ t:(String)->String) throws -> Data {
    let lines = rev.lines
    try rev.verify(lines)
    if let old {
        try old.verify(old.lines)
        guard old.name == rev.name, old.number == rev.number-1 else { throw QuoteError.mismatch }
    }
    let d = rev.deck
    let ink = UIColor(red:28/255,green:36/255,blue:32/255,alpha:1)
    let accent = UIColor(red:180/255,green:83/255,blue:9/255,alpha:1)
    let green = UIColor(red:21/255,green:128/255,blue:61/255,alpha:1)
    func put(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ str:String,_ size:CGFloat,_ color:UIColor) {
        let text = str as NSString
        let font = UIFont.systemFont(ofSize:size,weight:size >= 14 ? .bold : .regular)
        let length = text.size(withAttributes:[.font:font]).width
        let actual = length > width ? font.withSize(size*width/length) : font
        text.draw(at:CGPoint(x:x,y:y-actual.ascender),withAttributes:[.font:actual,.foregroundColor:color])
    }
    let renderer = UIGraphicsPDFRenderer(bounds:CGRect(x:0,y:0,width:612,height:792))
    return renderer.pdfData { context in
        func page(_ n:Int,_ title:String) {
            context.beginPage()
            ink.setFill()
            context.cgContext.fill(CGRect(x:0,y:0,width:612,height:83))
            put(32,35,270,"DeckTakeoff",22,.white)
            put(32,62,270,title,15,.white)
            put(312,40,267,rev.name,16,.white)
            put(312,63,267,t("rev")+" \(rev.number)    ·    \(n) / 2",12,.white)
            put(32,747,548,t("basis"),10,ink)
            put(32,766,548,t("scope"),10,accent)
        }
        page(1,t("quote"))
        put(32,112,540,d.dimensions+"  ·  "+t(d.material)+"  ·  "+d.supplier,16,ink)
        put(32,139,540,t("locked")+"   ✓   "+t("verified"),13,green)
        for (i,l) in lines.enumerated() {
            let y = CGFloat(174+i*35)
            put(32,y,125,t(l.key),11,ink)
            put(162,y,173,l.spec,11,ink)
            put(342,y,124,"\(l.qty) × "+cash(l.cents),11,ink)
            put(471,y,110,cash(l.amount),12,ink)
        }
        for (i,key) in ["subtotal","markup","tax","total"].enumerated() {
            let pct = (key == "markup" || key == "tax") ? " "+num(d[key],100)+"%" : ""
            let size:CGFloat = i == 3 ? 18 : 12
            let amount = [rev.subtotal,rev.markup,rev.tax,rev.total][i]
            put(245,CGFloat(502+32*i),163,t(key)+pct,size,ink)
            put(414,CGFloat(502+32*i),165,cash(amount),size,accent)
        }
        if let old {
            put(32,672,545,t("diff")+"  ·  "+t("rev")+" \(old.number)   "+cash(rev.total-old.total,true),16,green)
        }
        page(2,t("cuts"))
        let direction = t(d.rotated ? "width" : "length")
        put(32,110,545,d.dimensions+"  ·  "+t(d.material)+"  ·  "+t("direction")+" "+direction,14,ink)
        put(32,137,545,t("boards")+"   "+d.cuts,14,accent)
        let gap = t("gap")+" "+num(d["gap"],inch)+"″"
        put(32,160,545,gap+"    "+t("waste")+" "+num(d["waste"],100)+"%",11,ink)
        for (i,l) in lines.enumerated() {
            let y = CGFloat(189+i*22)
            put(32,y,166,t(l.key),12,ink)
            put(204,y,370,"\(l.qty) × \(l.spec)",12,ink)
        }
        if let old {
            put(32,414,546,t("diff")+"  ·  "+t("rev")+" \(old.number)   "+cash(rev.total-old.total,true),16,green)
            for (i,c) in rev.changes(old).enumerated() {
                let y = CGFloat(437+i*26)
                let delta = c.quantity > 0 ? "+\(c.quantity)" : "\(c.quantity)"
                put(32,y,177,t(c.key),12,ink)
                put(215,y,188,"\(c.before) → \(c.after) (\(delta))",12,ink)
                put(415,y,160,cash(c.dollars,true),11,green)
                put(32,y+11,545,rev.changeDetail(old,c.key,t),9,ink)
            }
            let markup = t("markup")+" "+cash(rev.markup-old.markup,true)
            put(32,709,545,markup+"    "+t("tax")+" "+cash(rev.tax-old.tax,true),12,ink)
        }
    }
}
