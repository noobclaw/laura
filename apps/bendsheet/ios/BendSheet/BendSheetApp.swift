import SwiftUI
import StoreKit

let ink=Color(red:0.067,green:0.082,blue:0.102)
let panel=Color(red:0.106,green:0.133,blue:0.165)
let cyan=Color(red:0.157,green:0.843,blue:0.937)
let orange=Color(red:1,green:0.51,blue:0.12)
let muted=Color(red:0.65,green:0.70,blue:0.76)
let rule=Color(red:0.19,green:0.24,blue:0.29)
let tabs=["bend","calibrate","jobs","pro"]

@main struct BendSheetApp:App {
    @StateObject private var store=Store()
    var body:some Scene {
        WindowGroup {
            Bench().environmentObject(store)
                .task { await store.listen() }
                .task { await store.refresh(); await store.loadProduct() }
        }
    }
}
extension Store {
    func dim(_ x:Double) -> String { fmt(x/scale(metric)) }
    func stock(_ m:Int,_ value:Double) -> String {
        let g=gauges.first { abs(thickness(m,$0)-value)<1e-8 }
        return (g.map { "\($0) ga" } ?? (dim(value)+" "+units(metric)))+" · "+t(materials[m])
    }
}
struct BendStatusPill:View {
    let text:String
    var body:some View {
        Text(text).font(.system(size:13,weight:.bold,design:.monospaced))
            .foregroundColor(cyan).padding(7).background(cyan.opacity(0.12),in:RoundedRectangle(cornerRadius:7))
    }
}
struct Panel<Content:View>:View {
    var color:Color=panel
    @ViewBuilder var content:()->Content
    var body:some View {
        VStack(alignment:.leading,spacing:11,content:content)
            .frame(maxWidth:.infinity,alignment:.leading).padding(15)
            .background(LinearGradient(colors:[color.opacity(0.86),color],startPoint:.bottomTrailing,endPoint:.topLeading))
            .clipShape(RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).stroke(rule))
    }
}
struct Action:View {
    let title:String
    let icon:String
    var primary=true
    let action:()->Void
    var body:some View {
        Button(action:action) {
            Label(title,systemImage:icon).font(.system(size:16,weight:.bold))
                .foregroundColor(primary ? ink : .white).padding(11)
                .frame(maxWidth:.infinity,minHeight:49)
                .background(LinearGradient(colors:primary ? [cyan,Color(red:0.02,green:0.72,blue:0.83)] : [rule,rule],
                                           startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:12))
        }
    }
}
struct Choice:View {
    let title:String
    let items:[String]
    let select:(Int)->Void
    var body:some View {
        Menu {
            ForEach(items.indices,id:\.self) { i in Button(items[i]) { select(i) } }
        } label:{
            HStack(spacing:7) {
                Text(title).foregroundColor(.white)
                Image(systemName:"chevron.down").font(.caption).foregroundColor(cyan)
            }.font(.subheadline.bold()).padding(9).background(ink,in:RoundedRectangle(cornerRadius:9))
        }
    }
}
struct Field:View {
    @EnvironmentObject var s:Store
    let label:String
    let value:Double
    var unit:String?
    var range:ClosedRange<Double> = 0.000001...1e7
    let update:(Double)->Void
    @State private var open=false
    @State private var text=""
    var suffix:String { unit ?? units(s.metric) }
    var factor:Double { suffix=="in" ? 25.4 : 1 }
    var parsed:Double? {
        guard let v=parseValue(text,factor),range.contains(v) else { return nil }
        return v
    }
    var body:some View {
        Button {
            text=fmt(value/factor,10)
            open=true
        } label:{
            VStack(alignment:.leading,spacing:5){
                Text(label).foregroundColor(muted).font(.caption.bold())
                HStack {
                    Text(fmt(value/factor,6)).font(.system(size:15,weight:.bold,design:.monospaced)).minimumScaleFactor(0.6)
                    Spacer(minLength:1)
                    Text(suffix).font(.caption.monospaced()).foregroundColor(muted)
                }.padding(10).background(ink,in:RoundedRectangle(cornerRadius:8))
                    .overlay(RoundedRectangle(cornerRadius:8).stroke(rule))
            }.frame(maxWidth:.infinity)
        }
        .alert(label+"  "+suffix,isPresented:$open){
            TextField(label,text:$text).keyboardType(.numbersAndPunctuation)
            Button(s.t("cancel"),role:.cancel){}
            Button(s.t("save")){
                if text != fmt(value/factor,10),let v=parsed { update(v) }
            }.disabled(parsed==nil)
        } message:{ Text("1.25   •   1-1/4   •   3/32") }
    }
}
struct Bench:View {
    @EnvironmentObject var s:Store
    let icons=["shippingbox","ruler","folder","crown"]
    var body:some View {
        VStack(spacing:0) {
            if s.page != 3 {
                HStack {
                    Text(s.t(tabs[s.page])).font(.system(size:29,weight:.heavy)).minimumScaleFactor(0.7)
                    Spacer()
                    HStack(spacing:1){
                        ForEach([false,true],id:\.self){ value in
                            Button(value ? "mm" : "in (1/16″)"){ s.metric=value }
                                .font(.system(size:13,weight:.bold,design:.monospaced))
                                .foregroundColor(s.metric==value ? ink : muted)
                                .padding(9).background(s.metric==value ? cyan : panel,in:RoundedRectangle(cornerRadius:7))
                        }
                    }.padding(4).background(panel,in:RoundedRectangle(cornerRadius:10))
                }.padding(.horizontal,18).padding(.vertical,12).frame(maxWidth:680)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:13) {
                    switch s.page {
                    case 0: BendScreen()
                    case 1: Calibration()
                    case 2: Jobs()
                    default: Pro()
                    }
                }.frame(maxWidth:644).padding(.horizontal,18).padding(.vertical,8)
            }.id(s.page)
            Divider()
            HStack(spacing:0) {
                ForEach(tabs.indices,id:\.self) { i in
                    Button { s.page=i } label:{
                        VStack(spacing:6) {
                            Rectangle().fill(s.page==i ? cyan : Color.clear).frame(width:46,height:2)
                            Image(systemName:icons[i]).font(.system(size:21))
                            Text(s.t(tabs[i])).font(.caption2.bold()).minimumScaleFactor(0.65)
                        }.frame(maxWidth:.infinity).padding(.bottom,8).contentShape(Rectangle())
                    }.foregroundColor(s.page==i ? cyan : muted)
                }
            }.background(panel)
        }.foregroundColor(.white).buttonStyle(.plain).tint(cyan)
            .background(ink.ignoresSafeArea()).preferredColorScheme(.dark)
            .environment(\.locale,Locale(identifier:s.lang))
            .alert("BendSheet",isPresented:Binding(get:{s.notice != nil},set:{if !$0 {s.notice=nil}})){
                Button("OK"){s.notice=nil}
            } message:{Text(s.t(s.notice ?? ""))}
    }
}
struct BendScreen:View {
    @EnvironmentObject var s:Store
    @State private var editing=false
    @State private var saving=false
    @State private var name=""
    var p:Part { s.part }
    var body:some View {
        Panel {
            HStack {
                Metal(part:p).frame(width:58,height:48)
                VStack(alignment:.leading,spacing:4) {
                    Choice(title:s.t(profiles[p.profile]),items:profiles.indices.map {
                        s.t(profiles[$0])+($0 != 0 && !s.pro ? "  · Pro" : "")
                    }) { i in
                        if i==0 || s.pro { s.part=p.preset(i); editing=true } else { s.page=3 }
                    }
                    Text(s.stock(p.material,p.t)).font(.caption).foregroundColor(muted)
                }
                Spacer()
                Button { editing.toggle() } label:{
                    Image(systemName:"slider.horizontal.3").foregroundColor(cyan).padding(8)
                }.accessibilityLabel(s.t("edit"))
            }
            if editing { Inputs() }
        }
        if let g=p.pattern() {
            Panel(color:Color(red:0.10,green:0.16,blue:0.2)) {
                HStack {
                    Text(s.t("flat"))
                    Spacer()
                    Button { UIPasteboard.general.string=fmt(g.flat/scale(s.metric),8) } label:{
                        Image(systemName:"doc.on.doc")
                    }.accessibilityLabel(s.t("copy"))
                }.foregroundColor(muted).font(.subheadline.bold())
                HStack(alignment:.firstTextBaseline){
                    Text(s.metric ? fmt(g.flat,3)+" mm" : fraction(g.flat)).font(.system(size:34,weight:.bold,design:.monospaced))
                        .foregroundColor(cyan).lineLimit(1).minimumScaleFactor(0.45)
                    Spacer()
                    Text(s.metric ? fraction(g.flat) : fmt(g.flat,3)+" mm").foregroundColor(muted).font(.footnote.monospaced())
                }
                Divider()
                HStack {
                    Text("Σ BD").foregroundColor(muted)
                    Text(s.dim(g.bends.reduce(0){$0+$1.bd}))
                    Spacer()
                    Text("K").foregroundColor(muted)
                    Text(fmt(p.k))
                }.font(.subheadline.monospaced().bold())
            }
            Diagram(p:p,g:g)
            Action(title:s.t("sheet"),icon:"square.and.arrow.down") { name=s.title; saving=true }
                .alert(s.t("sheet"),isPresented:$saving) {
                    TextField(s.t("sheet"),text:$name)
                    Button(s.t("cancel"),role:.cancel){}
                    Button(s.t("save")){ s.save(name.trimmingCharacters(in:.whitespacesAndNewlines)) }
                        .disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || name.count>64)
                }
            Panel {
                Text(s.t("stops")+" · "+units(s.metric)).bold()
                ForEach(g.bends.indices,id:\.self) { i in
                    let b=g.bends[i]
                    Text("B\(i+1)   \(fmt(p.angles[i]))°   →   \(s.dim(g.lines[i]))").foregroundColor(orange)
                    Text("BA \(s.dim(b.ba))   OSSB \(s.dim(b.ossb))   BD \(s.dim(b.bd))").font(.caption.monospaced()).foregroundColor(muted)
                }.font(.subheadline.monospaced().bold())
            }
        } else { Text(s.t("invalid")).foregroundColor(orange) }
    }
}
struct MaterialChoice:View {
    @EnvironmentObject var s:Store
    let m:Int
    let t:Double
    let change:(Int,Double)->Void
    var body:some View {
        let ga=gauges.first { abs(thickness(m,$0)-t)<1e-8 }
        HStack {
            Choice(title:s.t(materials[m]),items:materials.map(s.t)) { i in change(i,thickness(i,ga ?? 16)) }
            Spacer()
            Choice(title:ga.map{"\($0) ga"} ?? s.t("manual"),items:gauges.map{"\($0) ga · "+s.dim(thickness(m,$0))}) { i in
                change(m,thickness(m,gauges[i]))
            }
        }
    }
}
struct Inputs:View {
    @EnvironmentObject var s:Store
    var p:Part { s.part }
    func reset(){ s.part.press=""; s.part.die=0 }
    var body:some View {
        MaterialChoice(m:p.material,t:p.t){ m,t in reset(); s.part.material=m; s.part.t=t }
        HStack {
            Field(label:s.t("thick"),value:p.t){ reset(); s.part.t=$0 }
            Field(label:s.t("radius"),value:p.r,range:0...1e7){ reset(); s.part.r=$0 }
        }
        HStack {
            Field(label:s.t("width"),value:p.width){ s.part.width=$0 }
            Field(label:"K",value:p.k,unit:"",range:0...1){ reset(); s.part.k=$0 }
        }
        if !s.library.cards.isEmpty {
            Choice(title:p.press.isEmpty ? s.t("press") : p.press,items:s.library.cards.map{
                $0.name+" · "+s.stock($0.material,$0.t)+" · V"+fmt($0.die)+" · K "+fmt($0.k)
            }){ i in s.premium { s.part=s.library.cards[i].apply(to:p) } }
        }
        ForEach(p.legs.indices,id:\.self) { i in
            HStack {
                Field(label:s.t("flange")+" \(i+1)",value:p.legs[i]){ s.part.legs[i]=$0 }
                if i<p.angles.count {
                    let a=p.angles[i]
                    Field(label:s.t("angle")+" \(i+1)",value:abs(a),unit:"°",range:1...179){ v in
                        s.premium { s.part.angles[i]=a<0 ? -v : v }
                    }
                    Button(a>0 ? "↑" : "↓"){ s.premium { s.part.angles[i] = -a } }.foregroundColor(orange).font(.title2)
                }
            }
        }
        if p.profile==4 {
            HStack {
                Button("+ "+s.t("bend")){ s.part.legs.append(50.8); s.part.angles.append(90) }
                Spacer()
                if p.angles.count>1 {
                    Button("− "+s.t("bend")){ s.part.legs.removeLast(); s.part.angles.removeLast() }
                }
            }.foregroundColor(cyan)
        }
    }
}
