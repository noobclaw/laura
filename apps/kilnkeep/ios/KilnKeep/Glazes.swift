import SwiftUI

struct Materials: View {
    @EnvironmentObject var store: Store
    @Binding var items: [Material]
    var body: some View {
        Text(store.t("ingredients")).font(.titleFace(24))
        ForEach(items.indices,id:\.self) { n in
            HStack {
                Field(label:store.t("material"),value:$items[n].name)
                VStack(alignment:.leading,spacing:4) {
                    Text(items[n].extra ? "+ %" : "%").font(.ui(13))
                    TextField("%",value:$items[n].parts,format:.number.grouping(.never))
                        .keyboardType(.decimalPad).padding(12).background(Color.milk,in:RoundedRectangle(cornerRadius:12))
                }.frame(width:90)
                Button { items.remove(at:n) } label: { glyph("close",18).frame(width:44,height:44) }
                    .accessibilityLabel(store.t("remove"))
            }
        }
        HStack {
            ForEach(["material","extra"],id:\.self) { key in
                Button("＋ "+store.t(key)) { items.append(Material("",1,key == "extra")) }.frame(maxWidth:.infinity,minHeight:44)
            }
        }.foregroundStyle(Color.clay)
    }
}
struct Glazes: View {
    @EnvironmentObject var store: Store
    @State private var target = "2000"
    @State private var sg = "1.45"
    @State private var unit = "g"
    @State private var custom = false
    @State private var dragStart: Double?
    let minerals = [0xebe2cd,0xd6bfa3,0xf8f6ef,0xe9dcce,0xbf8a4f,0xa84427,0x314865]
    var recipe: Record { store.recipe }
    var batch: Double { target.number ?? 0 }
    func mass(_ value: Double) -> String {
        num(unit == "g" ? value : Studio.oz(value),groups:true)+" "+unit
    }
    var body: some View {
        HStack {
            Round(icon:"back",label:store.t("back")) { store.page = "pieces" }
            Spacer()
            Text(store.t("recipe")).font(.titleFace(22))
            Spacer()
            Round(icon:"edit",label:store.t("edit")) { store.edit(recipe) }
        }
        if !store.recipes.isEmpty {
            Chips(values:store.recipes.map(\.id),selected:$store.recipeID,label:{ id in
                store.recipes.first { $0.id == id }?.name ?? ""
            })
        }
        HStack(spacing:14) {
            Image("art_sample").resizable().scaledToFit().frame(maxWidth:110)
                .shadow(color:Color.black.opacity(0.18),radius:4,x:1,y:4)
            VStack(alignment:.leading,spacing:8) {
                Text(recipe.name).font(.titleFace(32)).tracking(-1.25)
                Text(recipe.id == "blue" && recipe.notes.isEmpty ? store.t("gloss") : recipe.notes).font(.ui(14)).foregroundStyle(Color.dust)
                HStack(spacing:3) {
                    glyph("fire",16)
                    Text("Orton "+Studio.heat(recipe.cone)).font(.ui(12,true)).minimumScaleFactor(0.8)
                }.foregroundStyle(Color(0x904326)).padding(7).background(Color.peach,in:RoundedRectangle(cornerRadius:9))
            }
        }
        scaler
        HStack {
            Text(store.t("ingredients")).font(.titleFace(24))
            Spacer()
            HStack(spacing:5) { glyph("scaled",16); Text(store.t("scaled")).font(.ui(12,true)) }.foregroundStyle(Color.leaf)
        }
        if batch > 0 { ingredientTable } else { Text(store.t("invalid")).foregroundStyle(Color.clay) }
        Action(title:"＋ "+store.t("recipe")) { store.edit(Record(kind:"recipe")) }
    }
    func step(_ delta: Double) -> some View {
        Button { target = num(min(1e9,max(1,batch+delta))) } label: {
            Text(delta < 0 ? "−" : "+").font(.ui(24)).frame(width:44,height:44).foregroundStyle(Color.clay)
                .background(Color.peach,in:Circle())
        }
    }
    var scaler: some View {
        VStack(spacing:12) {
            Text(store.t("batch")).font(.ui(15,true))
            HStack {
                step(-100)
                Button { custom.toggle() } label: {
                    HStack(alignment:.firstTextBaseline,spacing:5) {
                        Text(num(batch,groups:true)).font(.ui(43,true)).tracking(-2)
                        Text("g").font(.ui(26)).foregroundStyle(Color.dust)
                    }.lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth:.infinity)
                }
                step(100)
            }
            Canvas { context,size in
                for n in 0...50 {
                    let x = size.width*CGFloat(n)/50
                    var path = Path()
                    path.move(to:CGPoint(x:x,y:n == 25 ? 0 : n%5 == 0 ? 9 : 19))
                    path.addLine(to:CGPoint(x:x,y:28))
                    context.stroke(path,with:.color(n == 25 ? Color.clay : Color(0xa89178)),lineWidth:n == 25 ? 3 : 1)
                }
            }.frame(height:28).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:8).onChanged { gesture in
                    if dragStart == nil { dragStart = batch }
                    let delta = (Double(gesture.translation.width)/6.4).rounded()*10
                    target = num(min(1e9,max(1,(dragStart ?? batch)+delta)))
                }.onEnded { _ in dragStart = nil })
            if custom || batch == 0 { Field(label:store.t("batch")+" (g)",value:$target,numeric:true) }
        }.card()
    }
    @ViewBuilder var ingredientTable: some View {
        let amounts = Studio.scale(batch,recipe.materials)
        let sum = amounts.reduce(0,+)
        VStack(spacing:0) {
            line(store.t("material"),"%",store.t("weight"),-1)
            ForEach(amounts.indices,id:\.self) { n in
                let item = recipe.materials[n]
                line(item.name,(item.extra ? "+" : "")+num(amounts[n]/batch*100)+"%",mass(amounts[n]),n)
            }
            line(store.t("total"),num(sum/batch*100)+"%",mass(sum),-2)
        }
        Chips(values:["g","oz"],selected:$unit)
        VStack(alignment:.leading,spacing:10) {
            Field(label:store.t("gravity"),value:$sg,numeric:true)
            if let density = sg.number, density > 1, density < 2.5 {
                Text(store.t("water")+" ≈ "+num(Studio.water(sum,density),1)+" mL").foregroundStyle(Color.leaf)
            } else { Text(store.t("invalid")).foregroundStyle(Color.clay) }
            Text(store.t("density")).font(.ui(13)).foregroundStyle(Color.dust)
        }.card()
    }
    func line(_ name: String,_ ratio: String,_ mass: String,_ n: Int) -> some View {
        HStack {
            if n >= 0 {
                Circle().fill(Color(minerals[n%7])).overlay(Circle().stroke(Color.line)).frame(width:15,height:15)
            }
            Text(name).frame(maxWidth:.infinity,alignment:.leading)
            Text(ratio).foregroundStyle(Color.dust).frame(width:62,alignment:.trailing)
            Text(mass).foregroundStyle(n == -2 ? Color.clay : Color.ink).frame(width:90,alignment:.trailing)
        }.font(.ui(n == -1 ? 11 : 14,n < 0)).frame(minHeight:n == -2 ? 47 : 37)
            .overlay(alignment:.bottom) { Divider() }
    }
}
