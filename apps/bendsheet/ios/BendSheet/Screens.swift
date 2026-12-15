import SwiftUI
import StoreKit

struct Calibration:View {
    @EnvironmentObject var s:Store
    @State private var save=false
    @State private var chart=false
    @State private var name=""
    @State private var remove:Press?
    var c:[Double] { s.coupon }
    var result:Solved? { solve(c[0],c[2],c[3],c[1],c[4],c[5]) }
    var body:some View {
        Panel {
            HStack {
                Image(systemName:"angle").foregroundColor(orange)
                Text(s.t("solver")).bold()
                Spacer()
                BendStatusPill(text:"K")
            }
            MaterialChoice(m:s.metal,t:c[1]){ s.metal=$0; s.coupon[1]=$1 }
            HStack {
                Field(label:s.t("blank"),value:c[0]){s.coupon[0]=$0}
                Field(label:s.t("thick"),value:c[1]){s.coupon[1]=$0}
            }
            HStack {
                Field(label:s.t("flange")+" A",value:c[2]){s.coupon[2]=$0}
                Field(label:s.t("flange")+" B",value:c[3]){s.coupon[3]=$0}
            }
            HStack {
                Field(label:s.t("radius"),value:c[4],range:0...1e7){s.coupon[4]=$0}
                Field(label:s.t("angle"),value:c[5],unit:"°",range:1...179){s.coupon[5]=$0}
            }
            Divider()
            if !s.pro {
                Action(title:s.t("unlock"),icon:"lock"){ s.page=3 }
            } else if let v=result {
                HStack {
                    Field(label:"V",value:c[6],unit:"mm"){s.coupon[6]=$0}
                    Text("K "+fmt(v.k,5)).font(.title2.monospaced().bold()).foregroundColor(cyan)
                }
                Text("BD "+s.dim(v.bd)+"   BA "+s.dim(v.ba)+" "+units(s.metric)).font(.footnote.monospaced()).foregroundColor(muted)
                Action(title:s.t("save"),icon:"square.and.arrow.down"){ name=""; save=true }
                    .alert(s.t("machine"),isPresented:$save){
                        TextField(s.t("machine"),text:$name)
                        Button(s.t("cancel"),role:.cancel){}
                        Button(s.t("save")){
                            let card=Press(name:name.trimmingCharacters(in:.whitespacesAndNewlines),material:s.metal,t:c[1],r:c[4],die:c[6],k:v.k)
                            var next=s.library
                            next.cards.removeAll { $0==card }
                            next.cards.insert(card,at:0)
                            s.write(next)
                        }.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || name.count>64)
                    }
            } else { Text(s.t("invalid")).foregroundColor(orange) }
        }
        Text(s.t("press")).font(.headline)
        ForEach(s.library.cards.indices,id:\.self) { i in
            let card=s.library.cards[i]
            Panel {
                HStack {
                    Button {
                        s.premium { s.part=card.apply(to:s.part); s.page=0 }
                    } label:{
                        Image(systemName:"chevron.down.square").font(.title).foregroundColor(cyan)
                        VStack(alignment:.leading,spacing:4){
                            Text(card.name).bold()
                            Text(s.stock(card.material,card.t)).font(.caption).foregroundColor(muted)
                            Text("V\(fmt(card.die)) · R\(fmt(card.r)) mm   K \(fmt(card.k))").font(.caption.monospaced()).foregroundColor(cyan)
                        }
                    }
                    Spacer()
                    Button {remove=card} label:{Image(systemName:"trash").foregroundColor(muted)}
                }
            }
        }.confirmationDialog(s.t("delete"),isPresented:Binding(get:{remove != nil},set:{if !$0 {remove=nil}}),presenting:remove){ card in
            Button(s.t("delete")+" · "+card.name,role:.destructive){
                var next=s.library
                next.cards.removeAll { $0==card }
                s.write(next)
            }
        }
        Action(title:s.t("gauge"),icon:"ruler",primary:false){chart.toggle()}
        if chart { GaugeTable() }
    }
}
struct GaugeTable:View {
    @EnvironmentObject var s:Store
    var body:some View {
        Panel {
            Choice(title:s.t(materials[s.metal]),items:materials.map(s.t)){ i in
                s.metal=i; s.coupon[1]=thickness(i,16)
            }
            Text(s.t("guide")).font(.caption).foregroundColor(muted)
            Grid(horizontalSpacing:10,verticalSpacing:10) {
                GridRow {
                    Text("ga"); Text("in"); Text("mm"); Text("R min ≈"); Text("V ≈ 8T")
                }.foregroundColor(cyan)
                ForEach(gauges,id:\.self){ ga in
                    let t=thickness(s.metal,ga)
                    GridRow {
                        Text(String(ga)); Text(fmt(t/25.4)); Text(fmt(t,3))
                        Text(fmt(minRadius(s.metal,t),2)); Text(fmt(8*t,2))
                    }.contentShape(Rectangle()).onTapGesture { s.coupon[1]=t }
                }
            }.font(.caption.monospaced()).minimumScaleFactor(0.6)
        }
    }
}
func signed(_ x:Double) -> String { (x>0 ? "+" : "")+fmt(x,6) }
struct Jobs:View {
    @EnvironmentObject var s:Store
    @State private var filter=""
    @State private var revision:Int?
    var body:some View {
        if let job=s.project {
            JobPanel(job:job,revision:$revision)
        }
        HStack {
            Text(s.t("saved")).font(.headline)
            Spacer()
            Button { s.part=Part(); s.title=""; s.page=0 } label:{Image(systemName:"plus.circle.fill").font(.title2).foregroundColor(cyan)}
                .accessibilityLabel(s.t("newjob"))
        }
        if s.library.jobs.isEmpty {
            Action(title:s.t("newjob"),icon:"plus"){s.page=0}
        } else {
            TextField(s.t("search"),text:$filter).textFieldStyle(.roundedBorder)
        }
        ForEach(s.library.jobs.filter { filter.isEmpty || $0.name.localizedCaseInsensitiveContains(filter) },id:\.name){ job in
            let p=job.versions.last!
            Button {
                s.selected=job.name; revision=nil
            } label:{
                Panel {
                    HStack {
                        Metal(part:p).frame(width:52,height:44)
                        VStack(alignment:.leading,spacing:4){
                            Text(job.name).bold()
                            Text(s.stock(p.material,p.t)).font(.caption).foregroundColor(muted)
                        }
                        Spacer()
                        BendStatusPill(text:"Rev \(job.versions.count)")
                        Image(systemName:"chevron.right").foregroundColor(muted)
                    }
                }
            }
        }
    }
}
struct JobPanel:View {
    @EnvironmentObject var s:Store
    let job:Job
    @Binding var revision:Int?
    @State private var blueprint=false
    @State private var deleting=false
    @State private var file:SharedFile?
    var index:Int { min(revision ?? Int.max,job.versions.count-1) }
    var p:Part { job.versions[index] }
    func export(_ cad:Bool){
        s.premium {
            do { file=SharedFile(url:try s.export(job,index,cad)) }
            catch { s.notice="fileerror" }
        }
    }
    var body:some View {
        Panel {
            HStack {
                VStack(alignment:.leading){
                    Text(job.name).font(.headline)
                    Text(s.stock(p.material,p.t)).font(.caption).foregroundColor(muted)
                }
                Spacer()
                Choice(title:"Rev \(index+1)",items:job.versions.indices.map{"Rev \($0+1)"}){revision=$0}
                Button { deleting=true } label:{Image(systemName:"trash").foregroundColor(muted)}
                    .confirmationDialog(s.t("delete"),isPresented:$deleting){
                        Button(s.t("delete")+" · "+job.name,role:.destructive){
                            var next=s.library
                            next.jobs.removeAll { $0.name==job.name }
                            if s.write(next) {
                                revision=nil
                                if s.title==job.name { s.title="" }
                            }
                        }
                    }
            }
            ZStack(alignment:.topTrailing){
                if blueprint { Diagram(p:p,g:p.pattern()!) }
                else {
                    Metal(part:p).frame(height:168).contentShape(Rectangle()).onTapGesture { blueprint=true }
                }
                Button { blueprint.toggle() } label:{ Image(systemName:"cube").padding(5).foregroundColor(muted) }
                    .accessibilityLabel(s.t("pattern"))
            }
            Text(s.t("flat")+"  "+s.dim(p.pattern()!.flat)+" "+units(s.metric)+"    K "+fmt(p.k))
                .font(.subheadline.monospaced().bold()).foregroundColor(cyan)
            if index>0 { changes }
            Action(title:s.t("dxf"),icon:"square.and.arrow.up"){export(true)}
            Action(title:s.t("pdf"),icon:"doc.text",primary:false){export(false)}
            Action(title:s.t("edit"),icon:"pencil",primary:false){
                if s.pro || p.free { s.part=p; s.title=job.name; s.page=0 } else { s.page=3 }
            }
        }.sheet(item:$file){ item in SharePanel(url:item.url){ s.milestone() } }
    }
    var changes:some View {
        let d=diff(job.versions[index-1],p)
        let lines=d.lines.indices.map { i -> String in
            let amount=d.lines[i].map { signed($0/scale(s.metric)) } ?? (i<p.angles.count ? "+" : "−")
            return "Δ B\(i+1) "+amount
        }
        return VStack(alignment:.leading,spacing:5) {
            Text("Δ \(s.t("flat")) \(signed(d.flat/scale(s.metric))) \(units(s.metric))   Δ K \(signed(d.k))")
                .foregroundColor(cyan)
            Text(lines.joined(separator:"   ")).foregroundColor(muted)
        }.font(.caption.monospaced().bold())
    }
}
struct Pro:View {
    @EnvironmentObject var s:Store
    let rows=["features","basic","gauge","multi","solver","saved","dxf","pdf"]
    var body:some View {
        VStack(spacing:14) {
            Image("brand").resizable().frame(width:112,height:112).clipShape(RoundedRectangle(cornerRadius:26))
            (Text("BendSheet ")+Text("Pro").foregroundColor(cyan)).font(.system(size:30,weight:.heavy))
            Text(s.t("once")).font(.footnote).foregroundColor(muted)
            Panel {
                ForEach(rows.indices,id:\.self){ i in
                    HStack {
                        Text(s.t(rows[i]))
                        Spacer()
                        Text(i==0 ? s.t("free") : i<=2 ? "✓" : i==5 ? "3" : "—").foregroundColor(muted)
                        Text(i==0 ? "Pro" : i==5 ? "∞" : "✓").frame(width:44).foregroundColor(cyan)
                    }.font(.subheadline.bold())
                    if i != rows.count-1 { Divider() }
                }
            }
            if s.pro { BendStatusPill(text:s.t("forever")) }
            else {
                Action(title:s.t("unlock")+" · "+(s.product?.displayPrice ?? "$19.99"),icon:"lock.open"){
                    Task { await s.buy() }
                }.disabled(s.busy)
            }
            Button(s.t("restore")){Task { await s.restore() }}.foregroundColor(cyan).disabled(s.busy)
            Choice(title:"◎  "+languageNames[languages.firstIndex(of:s.lang) ?? 0],items:languageNames){ s.lang=languages[$0] }
            Link(s.t("privacy"),destination:s.privacy).foregroundColor(muted)
        }.padding(.vertical)
    }
}
