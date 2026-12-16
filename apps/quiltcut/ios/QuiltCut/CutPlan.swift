import SwiftUI

extension Book {
    func rowLabel(_ r:RowCut) -> String {
        "\(r.n) × "+r.size.label(m)+" · "+t("scrap")+" "+length(r.tail,m)
    }
    func basicLines() -> [(String,String)] {
        let b=p.basics()
        let direction=t(p.horizontal ? "horizontal" : "vertical")
        let panelLength=length(p.horizontal ? b.back.w : b.back.h,m)
        let binding=b.binding>0 ? yards(b.bindBuy,m) : t("tooWide")
        var lines = [
            (t("backing"),yards(b.backing,m)),
            (direction,"\(b.panels) × "+panelLength),
            (t("batting"),b.back.label(m)),
            (t("binding"),binding),
            (t(p.bias ? "bias" : "straight"),"\(b.binding) × "+length(p.strip,m)),
            (t("border"),yards(b.borderBuy,m)),
            (t("strips"),"\(b.borders) × "+length(p.border+0.5,m)),
            ("2 + 2",length(b.side,m)+" / "+length(b.top,m))
        ]
        if p.bias { lines.append((t("square")+" · 45°",String(b.squares)+" × "+length(b.squareSize,m))) }
        return lines
    }
}
struct CutPage:View {
    @EnvironmentObject var book:Book
    @EnvironmentObject var store:Store
    @State private var open:Int?
    @State private var confirm=false
    var body:some View {
        let plans=book.p.plan(), t=book.t
        Text(t("order")).foregroundColor(.secondary)
        if plans.isEmpty {
            Action("+ "+t("blocks")) { book.tab=0; book.open("blocks") }
        }
        ForEach(plans,id:\.f) { plan in
            let f=plan.f, expanded=(open ?? plans.first?.f)==f
            Paper {
                Button { open=expanded ? -1 : f } label: {
                    HStack {
                        Image("cloth\(book.p.fabrics[f].color)").resizable().frame(width:46,height:46).cornerRadius(10)
                        Line(book.fabric(f),plan.base.invalid ? "!" : yards(plan.buy,book.m),.indigoInk,true)
                        Image(systemName:expanded ? "chevron.up" : "chevron.down")
                    }
                }
                if expanded {
                    Divider()
                    if plan.base.invalid {
                        Text(t("tooWide")).foregroundColor(.clay)
                        Button(t("edit")) { book.open("size") }
                    } else { CuttingSteps(plan:plan) }
                }
            }
        }
        if !book.p.stocks.isEmpty {
            Button(t("reset")) { confirm=true }
                .alert(t("confirm"),isPresented:$confirm) {
                    Button(t("cancel"),role:.cancel) {}
                    Button(t("reset"),role:.destructive) { book.p.stocks=[] }
                }
        }
        Action("⇩  "+t("export")) { book.export(store.pro) }
    }
}
struct CuttingSteps:View {
    @EnvironmentObject var book:Book
    @EnvironmentObject var store:Store
    let plan:Plan
    @State private var show=false
    struct Run {
        var row:RowCut
        var count:Int
    }
    var groups:[Run] {
        var result=[Run]()
        for r in plan.left.rows {
            if let last=result.last?.row,last.size==r.size,last.width==r.width,last.n==r.n {
                result[result.count-1].count += 1
            } else { result.append(Run(row:r,count:1)) }
        }
        return result
    }
    var body:some View {
        let t=book.t, m=book.m, rows=plan.left.rows, done=plan.stock.done
        Line(t("wof"),length(book.p.wof,m))
        Line(t("total"),length(plan.base.extra,m))
        Line(t("left"),"\(rows.reduce(0) { $0+$1.n }) · \(rows.count) "+t("strips"))
        if let first=rows.first {
            StripCanvas(rows:Array(rows.prefix(8)),wof:book.p.wof,color:palette[book.p.fabrics[plan.f].color])
            let runs=groups
            ForEach(0..<(show ? runs.count : min(3,runs.count)),id:\.self) { i in
                let run=runs[i]
                Text("\(run.count) × "+length(run.row.width,m)+" → "+book.rowLabel(run.row)).font(.footnote)
            }
            if runs.count>3 { Button(t(show ? "close" : "show")) { show.toggle() } }
            HStack {
                Button("✓ "+t("cut")+" 1") { book.p.cut(plan,all:false) }.buttonStyle(.borderedProminent)
                if first.n>1 {
                    Button(t("cut")+" × \(first.n)") { book.p.cut(plan,all:true) }.buttonStyle(.bordered)
                }
            }
        } else { Text("✓ "+t("done")).foregroundColor(.sage) }
        if !done.isEmpty {
            Line(t("bought"),yards(plan.stock.bought,m))
            ForEach(done,id:\.size) { d in
                Line(t("done")+" · \(d.good)",d.size.label(m))
                if d.good>0 {
                    Button("✂ "+t("recut")) { book.gated(store.pro) { book.p.ruin(plan,d) } }.foregroundColor(.sage)
                }
            }
            let ruined=done.reduce(0) { $0+$1.ruined }
            if ruined>0 {
                Line(t("ruined"),String(ruined),.clay)
                Text(plan.more>0 ? t("more")+" "+yards(plan.more,m) : "✓ "+t("covered"))
                    .foregroundColor(plan.more>0 ? .clay : .sage)
            }
        }
        if let spare=plan.left.scraps.max(by: { $0.w * $0.h < $1.w * $1.h }) {
            Line(t("scrap"),spare.label(m),.sage)
        }
    }
}
struct BasicsPage:View {
    @EnvironmentObject var book:Book
    @EnvironmentObject var store:Store
    var body:some View {
        let p=book.p, m=book.m, t=book.t, data=book.basicLines()
        Paper {
            HStack {
                VStack(alignment:.leading) {
                    Text(t("size")+"  ✎")
                    Text(Size(p.w,p.h).label(m)).font(.system(size:23,weight:.bold,design:.serif))
                        .foregroundColor(.indigoInk)
                }
                Spacer()
                Image("bundle").resizable().scaledToFit().frame(maxWidth:135)
            }
        }.contentShape(Rectangle()).onTapGesture { book.open("size") }.accessibilityAddTraits(.isButton)
        Paper {
            Line(data[0].0,data[0].1,.sage,true,"qc_roll")
            Divider()
            Text(t("over"))
            Picker(t("over"),selection:$book.p.over) {
                Text("+"+length(4,m)).tag(4.0)
                Text("+"+length(8,m)).tag(8.0)
            }.pickerStyle(.segmented)
            Picker(t("backing"),selection:$book.p.horizontal) {
                Text(t("vertical")).tag(false); Text(t("horizontal")).tag(true)
            }.pickerStyle(.segmented)
            Line(data[1].0,data[1].1)
            Line(data[2].0,data[2].1,.sage,true)
        }
        Paper {
            Line(data[3].0,data[3].1,.clay,true,"qc_spool")
            Picker(t("binding"),selection:$book.p.bias) {
                Text(t("straight")).tag(false); Text(t("bias")).tag(true)
            }.pickerStyle(.segmented)
            HStack {
                Text(t("strip"))
                Spacer()
                Picker(t("strip"),selection:$book.p.strip) {
                    ForEach([2.0,2.25,2.5,2.75,3.0],id:\.self) { Text(length($0,m)).tag($0) }
                }
            }
            Line(t("strips"),data[4].1)
            if p.bias { Line(data[8].0,data[8].1) }
        }
        Action("⇩  "+t("export")) { book.export(store.pro) }
        Paper {
            Line(t("border")+" ✎",data[5].1,.sage,true)
            Line(t("width"),length(p.border,m))
            Line(data[6].0,data[6].1)
            Line(data[7].0,data[7].1)
        }.contentShape(Rectangle()).onTapGesture { book.open("size") }.accessibilityAddTraits(.isButton)
    }
}
