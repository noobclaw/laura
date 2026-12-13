import SwiftUI

struct Calculator: View {
    @EnvironmentObject var s: Store
    @State private var volume = false
    let w: Water
    var body: some View {
        VStack(spacing:15) {
            HStack {
                txt(s.t("calc"),31)
                Spacer()
                Button { s.metric.toggle() } label: {
                    txt(s.metric ? "L ⇄ gal" : "gal ⇄ L",13,teal).padding(9).panel(12)
                }
                circleButton("info",s.t("info")) { s.notice = "info" }
            }.padding(.top,10)
            HStack(spacing:0) {
                ForEach(0...1,id:\.self) { i in
                    let active = volume == (i == 1)
                    Button { volume = i == 1 } label: {
                        txt(s.t(i == 1 ? "volume" : "chemical"),14,active ? teal : muted)
                            .frame(maxWidth:.infinity,minHeight:38).background(active ? Color.white : .clear,in:RoundedRectangle(cornerRadius:11))
                    }
                }
            }.padding(4).panel(14,Color(0xE0EAF0))
            if volume { VolumeView(w:w) }
            else { ChemicalView(w:w,i:s.productIndex).id(s.productIndex) }
        }.padding(.horizontal,20)
    }
}
struct VolumeView: View {
    @EnvironmentObject var s: Store
    let w: Water
    @State private var spa = false
    @State private var shape = 0
    @State private var dims = ["30","15","4.5","12"]
    var u: String { s.metric ? "m" : "ft" }
    var fields: [Int] { shape == 1 ? [0,2] : shape == 3 ? [0,1,3,2] : [0,1,2] }
    func reset(_ i: Int,_ hot: Bool) {
        shape = i
        let values: [Double] = [hot ? (i == 1 ? 7 : 8) : (i == 1 ? 20 : 30),hot ? 6 : 15,hot ? 3 : 4.5,hot ? 5 : 12]
        dims = values.map { num(s.metric ? $0*0.3048 : $0,5) }
    }
    func label(_ i: Int) -> String {
        switch i {
        case 0: return s.t(shape == 1 ? "diameter" : "lengthval")
        case 1: return s.t("widthval")+(shape == 3 ? " A" : "")
        case 2: return s.t("depth")
        default: return s.t("widthval")+" B"
        }
    }
    var gal: Double? {
        let d = dims.map { (parse($0) ?? 0)/(s.metric ? 0.3048 : 1) }
        let n = Chem.volume(Chem.shapes[shape],d[0],d[1],d[2],d[3])
        guard fields.allSatisfy({d[$0] > 0}), (1...limits[9]).contains(n) else { return nil }
        return n
    }
    var body: some View {
        VStack(spacing:14) {
            HStack {
                txt(s.t("shape"),20)
                Spacer()
                Toggle(s.t("spa"),isOn:$spa).fixedSize().font(inter(14))
                    .onChange(of:spa) { _,hot in reset(hot ? 1 : 0,hot) }
            }
            HStack(spacing:8) {
                ForEach(Chem.shapes.indices,id:\.self) { i in
                    let active = shape == i
                    Button { reset(i,spa) } label: {
                        VStack(spacing:7) {
                            Image("form\(i)").renderingMode(.template).resizable().scaledToFit().frame(width:41,height:32)
                                .foregroundStyle(active ? teal : muted).accessibilityHidden(true)
                            txt(s.t(Chem.shapes[i]),12,active ? teal : muted).lineLimit(1).minimumScaleFactor(0.65)
                        }.frame(maxWidth:.infinity,minHeight:78).panel(14,active ? tintBG : .white,active ? teal : edge)
                    }
                }
            }
            Diagram(shape:shape,dims:dims,u:u)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:shape == 3 ? 2 : fields.count),spacing:10) {
                ForEach(fields,id:\.self) { i in InputField(label:label(i),value:$dims[i],unitName:u) }
            }
            VStack(alignment:.leading,spacing:11) {
                HStack { pic("waves",19,aqua); txt(s.t("estimate"),14,.white,false) }
                HStack {
                    converted(s.metric ? gal.map { $0*Chem.liters } : gal,unit(9,s.metric))
                    Spacer()
                    Button { s.metric.toggle() } label: { pic("swap",22,aqua) }.accessibilityLabel(s.t("metric"))
                    Spacer()
                    converted(s.metric ? gal : gal.map { $0*Chem.liters },unit(9,!s.metric))
                }
            }.padding(18).ocean().padding(.top,5)
            action(s.t("usevol"),"right") {
                guard let gal else { s.notice = "invalid"; return }
                var p = w
                p.v[9] = gal
                if spa != p.spa { p.v[6] = spa ? 102 : 80 }
                p.spa = spa
                if s.save(p,log:false) { s.completed(); s.go("dose") }
            }
        }.onAppear { spa = w.spa; reset(w.spa ? 1 : 0,w.spa) }
        .onChange(of:s.metric) { _,metric in
            dims = dims.map { field in
                guard let value = parse(field) else { return "" }
                return num(metric ? value*0.3048 : value/0.3048,7)
            }
        }
    }
    func converted(_ n: Double?,_ u: String) -> some View {
        let value = n.map { Int($0.rounded()).formatted() } ?? "—"
        return (txt(value,26,.white) + txt(" "+u,14,.white,false)).lineLimit(1).minimumScaleFactor(0.55)
    }
}
struct ChemicalView: View {
    @EnvironmentObject var s: Store
    let w: Water
    let i: Int
    @State private var current = ""
    @State private var target = ""
    @State private var result = false
    var index: Int { keys.firstIndex(of:Chem.fields[i])! }
    func productName(_ j: Int) -> String {
        let field = s.label(keys.firstIndex(of:Chem.fields[j])!)
        return s.t(productKeys[j])+" "+strengths[j]+" · "+field+((4...7).contains(j) ? " ↓" : " ↑")
    }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Button { s.go("edit") } label: {
                HStack {
                    txt(w.name+" · "+num(display(9,w.gal,s.metric),0)+" "+unit(9,s.metric),15,teal)
                    Spacer()
                    pic("pencil",18)
                }
            }
            if w.sample { txt(s.t("sample"),13,teal) }
            VStack(alignment:.leading,spacing:6) {
                txt(s.t("product"),14,muted)
                Menu {
                    ForEach(Chem.products.indices,id:\.self) { j in
                        Button(productName(j)+(j >= 10 && !s.pro ? " · Pro" : "")) {
                            if j >= 10 && !s.pro { s.pay = true } else { s.productIndex = j }
                        }
                    }
                } label: {
                    HStack { txt(productName(i)); Spacer(); pic("down") }.padding(14).panel()
                }
            }
            HStack(spacing:12) {
                InputField(label:s.t("currentval"),value:$current,unitName:unit(index,s.metric))
                InputField(label:s.t("targetval"),value:$target,unitName:unit(index,s.metric))
            }.onChange(of:[current,target]) { _,_ in result = false }
            if i >= 10 && !s.pro { action("PoolDose Pro") { s.pay = true } }
            else {
                VStack(alignment:.leading,spacing:6) {
                    txt(s.t("exact")+" · TA "+num(w.v[2])+" ppm",14,.white,false)
                    if result,let a = parse(current),let b = parse(target) { txt(w.amount(i,a,b,s.metric),34,aqua) }
                    else { txt("—",34,aqua) }
                }.padding(18).frame(maxWidth:.infinity,alignment:.leading).ocean()
                action(s.t("calculate"),"calc") {
                    guard let a = parse(current),let b = parse(target),
                          (0...limits[index]).contains(a),(0...limits[index]).contains(b),
                          index != 1 || (a > 0 && b > 0 && w.v[2] > 0),
                          ((4...7).contains(i) ? b <= a : b >= a) else { s.notice = "invalid"; return }
                    if !result { s.completed() }
                    result = true
                }
            }
            VStack(alignment:.leading,spacing:9) {
                if w.spa { txt("FC 3–5 ppm · "+s.t("bromine")+" 4–6 ppm") }
                else {
                    txt("FC / CYA "+num(w.v[4])+" ppm"+(w.swg ? " · SWG" : ""))
                    txt(s.t("minimum")+" \(w.fc[0]) · "+s.t("targetval")+" \(w.fc[1]) ppm",14,muted,false)
                    Button {
                        if !s.pro { s.pay = true }
                        else if i <= 3 { target = String(w.fc[2]); result = false }
                        else { s.nextShock = true; s.productIndex = 0 }
                    } label: { txt("SLAM · "+(s.pro ? "\(w.fc[2]) ppm" : "Pro"),15,teal) }
                }
            }.padding(15).frame(maxWidth:.infinity,alignment:.leading).panel()
            txt(s.t("safety"),13,muted,false)
        }.onAppear {
            current = num(w.v[index])
            target = s.nextShock && i == 0 ? String(w.fc[2]) : num(w.goal(i))
            s.nextShock = false
        }
    }
}
