import SwiftUI

struct Blueprint: View {
    let data: Layout
    @EnvironmentObject var store: Store
    var body: some View {
        Canvas { context, size in
            context.withCGContext { c in
                c.scaleBy(x:size.width/364,y:size.height/276)
                drawBlueprint(c,data,store.metric,store.pro,store.t)
            }
        }
        .aspectRatio(364.0/276,contentMode:.fit)
        .clipShape(RoundedRectangle(cornerRadius:17))
        .accessibilityLabel(store.t(data.kind))
    }
}

func drawBlueprint(_ c: CGContext,_ data: Layout,_ mm: Bool,_ pro: Bool,_ t: (String)->String) {
    UIGraphicsPushContext(c)
    defer { UIGraphicsPopContext() }
    let grid = UIColor.white.withAlphaComponent(0.065)
    let faint = UIColor(rgb:0x708190), light = UIColor(rgb:0xabbBc7)
    let gold = UIColor(rgb:0xffac50), white = UIColor.white
    let colors = [UIColor(rgb:0x202d39).cgColor,UIColor(rgb:0x151c24).cgColor] as CFArray
    c.drawLinearGradient(CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:nil)!,start:.zero,end:CGPoint(x:0,y:276),options:[.drawsAfterEndLocation])
    c.setLineJoin(.round)
    func line(_ x: Double,_ y: Double,_ u: Double,_ v: Double,_ color: UIColor,_ dash: Bool = false) {
        c.setStrokeColor(color.cgColor)
        c.setLineWidth(0.96)
        c.setLineDash(phase:0,lengths:dash ? [4,4] : [])
        c.move(to:CGPoint(x:x,y:y)); c.addLine(to:CGPoint(x:u,y:v)); c.strokePath()
    }
    func label(_ x: Double,_ y: Double,_ s: String,_ size: Double,_ color: UIColor) {
        let attrs: [NSAttributedString.Key:Any] = [.font:UIFont.boldSystemFont(ofSize:size),.foregroundColor:color]
        let box = (s as NSString).size(withAttributes:attrs)
        c.saveGState()
        c.translateBy(x:x,y:y)
        c.scaleBy(x:min(1,115/max(1,box.width)),y:1)
        (s as NSString).draw(at:CGPoint(x:-box.width/2,y:-box.height/2),withAttributes:attrs)
        c.restoreGState()
    }
    func dim(_ x: Double,_ y: Double,_ u: Double,_ v: Double,_ text: String) {
        c.saveGState()
        c.translateBy(x:x,y:y); c.rotate(by:atan2(v-y,u-x))
        let len = hypot(u-x,v-y), gap = Double(text.count)*3.7+6
        if len > 2*gap {
            line(0,0,len/2-gap,0,light); line(len/2+gap,0,len,0,light)
        }
        line(-3,4,3,-4,light); line(len-3,4,len+3,-4,light)
        label(len/2,0,text,13.5,white)
        c.restoreGState()
    }
    func hatch(_ x: Double,_ y: Double,_ w: Double,_ h: Double) {
        let box = CGRect(x:x,y:y,width:w,height:h)
        c.saveGState()
        c.setLineDash(phase:0,lengths:[])
        c.setStrokeColor(faint.cgColor); c.stroke(box); c.clip(to:box)
        for i in stride(from:x-h,to:x+w,by:5) { line(i,y+h,i+h,y,faint) }
        c.restoreGState()
    }
    func polygon(_ pts: [Double]) {
        let path = CGMutablePath()
        path.move(to:CGPoint(x:pts[0],y:pts[1]))
        for i in stride(from:2,to:pts.count,by:2) { path.addLine(to:CGPoint(x:pts[i],y:pts[i+1])) }
        path.closeSubpath()
        c.saveGState()
        c.addPath(path); c.clip()
        c.setFillColor(UIColor(rgb:0xcf7933).cgColor); c.fill(path.boundingBox)
        let slant = pts[2] < pts[0] ? 182.0 : -182.0
        for i in stride(from:-200.0,to:480.0,by:4.2) {
            line(0,i,364,i+slant,gold.withAlphaComponent(0.6))
            line(0,i+2,364,i+slant+1,UIColor.brown.withAlphaComponent(0.5))
        }
        c.restoreGState()
        c.setStrokeColor(gold.cgColor); c.setLineWidth(1.5); c.setLineDash(phase:0,lengths:[])
        c.addPath(path); c.strokePath()
    }
    func wood(_ pts: Double...) { polygon(pts) }
    func arc(_ x: Double,_ y: Double,_ radius: Double,_ angle: Double) {
        c.setStrokeColor(gold.cgColor)
        c.setLineDash(phase:0,lengths:angle == 360 ? [4,3] : [])
        c.addArc(center:CGPoint(x:x,y:y),radius:radius,startAngle:0,endAngle:-angle * .pi/180,clockwise:true)
        c.strokePath()
    }
    let stair = data.stair, n = data.n
    func m(_ k: String) -> String { data.display(k,mm) }
    let seatValue = pro && !stair ? m("seat") : "Pro"
    let hapValue = pro && !stair ? m("hap") : "Pro"
    let bird = t("bird"), seatText = t("seat")
    for index in 0...22 { let i = Double(index); line(i*16,0,i*16,276,grid) }
    for index in 0...17 { let i = Double(index); line(0,i*16,364,i*16,grid) }
    let a = n("angle")
    if (stair) {
        let count = n("treads")
        let scale = min(246.0/n("run"),174.0/n("rise"))
        let w = n("run")*scale
        let h = n("rise")*scale
        let x = 177.0-w/2
        let y = 135.0+h/2
        let top = y-h
        let right = x+w
        let step = w/count
        let v = n("riser")*scale
        let cap = min(step,16.0)*(1.0-n("flush"))
        let depth = min(11.25*scale/cos(a*Double.pi/180),h*0.8)
        line(14,top,345,top,faint,true)
        line(14,y,348,y,faint,true)
        line(x,y,x,256,faint,true)
        line(right,top,right,256,faint,true)
        hatch(right+cap,top,348-right-cap,depth+4)
        hatch(x-9,y,w+45,7)
        var pts = [x,y]
        func point(_ u: Double,_ v: Double) { pts += [u,v] }
        for index in 0..<Int(count) { let i = Double(index);
            let sx = x+i*step
            let sy = y-(i+1)*v
            point(sx,sy)
            point(sx+step,sy)
        }
        point(right,top)
        point(right+cap,top)
        point(right+cap,top+depth-cap*v/step)
        point(x+max(2.0,(depth-v)*step/v),y)
        polygon(pts)
        line(x,y-v,right,top,gold,true)
        line(x-19,y-v-22,x,y-v,faint)
        line(right-19,top-22,right,top,faint)
        dim(x-19,y-v-22,right-19,top-22,m("length"))
        dim(20,y,20,top,m("rise"))
        dim(x,249,right,249,m("run"))
        arc(x+18,y,36,a)
        label(x+96,y-10,degrees(a),13,gold)
    } else {
        let p = n("pitch")
        let slope = p/12
        let half = min(165.0,2.0+92/slope)
        let left = 182.0-half
        let top = 125.0-(half-2)*slope
        let tail = min(half*0.37,(half-2)*n("overhang")/(n("run")+n("overhang")))
        let edge = left+tail
        let base = 139.0-tail*slope
        let bearing = min(16.0,half/5)
        line(182,14,182,base,faint,true)
        line(15,base,349,base,faint,true)
        hatch(179,top,6,27)
        for index in 0...1 { let j = Double(index);
            let s = 1.0-2.0*j
            let e = 364.0*j+s*edge
            line(e,base,e,175,faint,true)
            hatch(e+min(0.0,bearing*s),base,bearing,19)
            wood(182-half*s,125,182-2*s,top,182-2*s,top+14,e+bearing*s,base-bearing*slope,e+bearing*s,base,e,base,182-half*s,139)
        }
        let dx = 22.0*sin(a*Double.pi/180)
        let dy = 22.0*cos(a*Double.pi/180)
        line(edge-dx,base-14-dy,edge,base-14,faint)
        line(180-dx,top-dy,180,top,faint)
        dim(edge-dx,base-14-dy,180-dx,top-dy,m("common"))
        let leg = min(44.0,(half-tail)*0.34)
        let tip = 182.0-leg*0.85
        let py = top+14+(180-tip+leg)*slope
        line(tip-leg,py,tip,py,light)
        line(tip,py,tip,py-leg*slope,light)
        label(tip-leg/2,py+10,"12",12,white)
        label(tip+13,py-leg*slope/2,decimal(p),12,white)
        arc(182,base,min(61.0,(half-tail)*0.48),a)
        label(min(317.0,216.0+max(0.0,125.0-half)*1.3),base-9,degrees(a),13,gold)
        dim(edge,166,364-edge,166,m("span"))
        arc(edge+bearing/2,base-4,18,360)
        line(edge,base+12,24,188,faint,true)
        line(0,188,364,188,faint,true)
        let board = n("depth")*n("unit")/12
        let seat = min(min(54.0,30.0/slope),n("seat")*32/board)
        let heel = seat*slope
        let low = max(16.0,60.0-30/slope)
        let high = min(155.0,60.0+51/slope)
        wood(low,211+(60-low)*slope,min(high,60.0+19/slope),max(192.0,211.0-(high-60)*slope),high,max(192.0,211.0-(high-60)*slope),high,243-(high-60)*slope,60+seat,243-heel,60+seat,243,60,243,low,243+(60-low)*slope)
        hatch(60,243,seat,12)
        line(60+seat/6,255,60+seat/6,276,light)
        line(60+seat*5/6,255,60+seat*5/6,276,light)
        line(60+seat/2,239,116,214,gold)
        line(116,214,155,214,gold)
        label(238,212,bird,15,white)
        label(208,237,seatText,12,light)
        label(304,237,seatValue,14,gold)
        label(208,260,"HAP",12,light)
        label(304,260,hapValue,14,gold)
    }
}
