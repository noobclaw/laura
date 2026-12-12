import SwiftUI

struct CalcView: View {
    @Environment(Model.self) var m
    var body: some View {
        let r = m.reading
        VStack(spacing:0) {
            HStack(spacing:22) {
                Brand(); Spacer()
                Button { m.tab = 2 } label: { Image(systemName:"clock.arrow.circlepath") }.accessibilityLabel(m.t("cuts"))
                Button {
                    if let r {
                        m.share = ["PipeRule · "+M.format(r.value,m.precision)+" · "+M.mm(r.value,m.precision).fixed()+" mm"]
                        m.sharing = true
                    }
                } label: { Image(systemName:"square.and.arrow.up") }.accessibilityLabel(m.t("share"))
            }.font(.system(size:21)).frame(height:54)
            Segments(items:modes.map(m.t),selected:m.mode) { m.choose($0) }
            if m.mode == 4 { Segments(items:trades.map(m.t),selected:m.trade) { m.choose(4,$0) } }
            VStack(spacing:0) {
                LiveBlueprintCanvas(reading:r).frame(height:190).overlay {
                    if m.mode == 1 {
                        HStack(spacing:0) {
                            ForEach(0..<2,id:\.self) { i in
                                Color.clear.contentShape(Rectangle()).onTapGesture { m.select(i) }
                            }
                        }
                    }
                }
                if (1...2).contains(m.mode) { fittings(r) }
                Divider()
                HStack {
                    Text(m.t(m.mode == 3 ? "depth" : (1...2).contains(m.mode) ? "cut" : "result")).fitted(14,mono:true)
                    VStack(spacing:0) {
                        Text(r.map { M.format($0.value,m.precision) } ?? "—").fitted(34,mono:true).tracking(-1.5)
                        if let r { Text(M.mm(r.value,m.precision).fixed()+" mm").fitted(13,mono:true).foregroundStyle(m.blue) }
                    }.frame(maxWidth:.infinity)
                    Button { m.save() } label: {
                        Image(systemName:"bookmark.badge.plus").font(.title3).foregroundStyle(m.fg).frame(width:36,height:44)
                    }.accessibilityLabel(m.t("save"))
                }.foregroundStyle(m.accent).padding(.horizontal,12).frame(height:68)
            }.background(m.surface).clipShape(RoundedRectangle(cornerRadius:12)).padding(.top,12)
            if m.mode == 1 && r?.angle == 45 && m.replace && !m.editing && m.op.isEmpty {
                Color.clear.frame(height:12)
            } else { HStack {
                ForEach(m.labels.indices,id:\.self) { i in
                    let value = (i == m.field ? m.left+m.op : "") + m.values[i]
                    Button { m.select(i) } label: {
                        Text(m.t(m.labels[i])+" "+value+(m.labels[i] == "angle" ? "°" : ""))
                            .fitted(14,mono:true).foregroundStyle(m.field == i ? m.blue : m.dim)
                            .frame(maxWidth:.infinity,minHeight:40).contentShape(Rectangle())
                    }
                }
            } }
            Keypad()
            if m.mode == 3 {
                let counts = [8,12,16,32]
                Segments(items:counts.map { String($0) },selected:counts.firstIndex(of:m.points)!) { m.points = counts[$0] }.padding(.vertical,12)
                HStack { Text("#"); Spacer(); Text(m.t("wrap")); Spacer(); Text(m.t("depth")) }
                if let r {
                    ForEach(r.table.indices,id:\.self) { i in
                        Divider()
                        HStack {
                            Text(String(i)); Spacer()
                            Text(M.format(r.table[i].0,m.precision)); Spacer()
                            Text(M.format(r.table[i].1,m.precision))
                        }.fitted(15,mono:true).frame(height:36)
                    }
                }
            }
        }
    }
    func fittings(_ r: Reading?) -> some View {
        HStack {
            Menu {
                Button(m.t("specs")) { m.tab = 1 }
                Button("LR") { m.short = false; m.deduct = true }
                Button("SR") { m.short = true; m.deduct = true }
                Button("− 0″") { m.deduct = false }
            } label: { Text(m.spec+" ⌄").fitted(14) }
            Spacer()
            Text(m.t("take")).foregroundStyle(m.dim).fitted(13)
            Text((r?.geometry.map { M.format($0.take,m.precision,false) } ?? "—")+" × 2").fitted(15,mono:true)
        }.padding(.horizontal,12).frame(height:45).background(m.day ? m.surface : Color(hex:0x141A21))
    }
}
struct Keypad: View {
    @Environment(Model.self) var m
    let keys = ["ft","in","/","scale","CLR","7","8","9","÷","±","4","5","6","×","A","1","2","3","−","B","0",".","⌫","+","="]
    func label(_ k: String) -> String {
        switch k {
        case "scale": return "1/\(m.precision)"
        case "CLR": return m.t("clear")
        case "A","B":
            if m.mode == 0 { return k == "A" ? "⅛" : "¼" }
            return m.t(m.labels[k == "A" ? 0 : 1])
        default: return k
        }
    }
    func press(_ k: String) {
        switch k {
        case "scale": m.precision = scales[((scales.firstIndex(of:m.precision) ?? 0)+1)%4]
        case "A","B":
            if m.mode == 0 { m.key(k == "A" ? "1/8" : "1/4") }
            else { m.select(k == "A" ? 0 : 1) }
        default: m.key(k)
        }
    }
    func tile(_ k: String) -> some View {
        let digit = Int(k) != nil || k == "."
        let dark = digit ? [Color(hex:0x3C434C),Color(hex:0x363D46)] : [Color(hex:0x252C34),Color(hex:0x21272E)]
        let light = digit ? [Color.white,Color(hex:0xD6DFE8)] : [Color(hex:0xC9D4E0),Color(hex:0xAFC0D1)]
        let colors = k == "=" ? [Color.weld,Color.weld] : m.day ? light : dark
        let color = k == "=" ? Color.steel : (operators.contains(k) || k == "CLR") ? m.accent : ["ft","in","/"].contains(k) ? m.blue : m.fg
        return Button { press(k) } label: {
            Text(label(k)).fitted(label(k).count > 1 ? 17 : 25,mono:digit).foregroundStyle(color)
                .padding(.horizontal,3).frame(maxWidth:.infinity,minHeight:50.4)
                .background(LinearGradient(colors:colors,startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(Color.white.opacity(0.1)))
                .shadow(color:.black.opacity(0.34),radius:1,y:2)
        }
    }
    var body: some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:7),count:5),spacing:7) {
            ForEach(keys,id:\.self) { tile($0) }
        }
    }
}
