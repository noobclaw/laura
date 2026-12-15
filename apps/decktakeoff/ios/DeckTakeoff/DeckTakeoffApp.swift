import SwiftUI
import StoreKit

let paper = Color(red:248/255,green:247/255,blue:244/255)
let slate = Color(red:28/255,green:36/255,blue:32/255)
let cedar = Color(red:180/255,green:83/255,blue:9/255)
let pine = Color(red:21/255,green:128/255,blue:61/255)
let muted = Color(red:88/255,green:105/255,blue:97/255)
let edge = Color(red:224/255,green:228/255,blue:223/255)
let tabs = ["takeoff","bom","quotes","pro"]
let icons = ["plan","layers","quote","crown"]
let art = ["boards":0,"joists":1,"beams":2,"rim":1,"posts":3,"footings":5,"rails":2,"hangers":4,"clips":5,"screws":5]

func labelText(_ value:String,_ size:CGFloat = 16,_ bold:Bool = true,_ color:Color = slate) -> some View {
    Text(verbatim:value).font(.custom(bold ? "Inter-Bold" : "Inter-Medium",size:size,relativeTo:.body))
        .tracking(-0.024*size).foregroundColor(color).fixedSize(horizontal:false,vertical:true)
}
func glyph(_ name:String,_ color:Color = cedar,_ size:CGFloat = 21) -> some View {
    Image("dt_"+name).renderingMode(.template).resizable().scaledToFit().foregroundColor(color)
        .frame(width:size,height:size).accessibilityHidden(true)
}
func sample(_ key:String) -> some View {
    Image("dt_wood\(art[key] ?? 0)").resizable().scaledToFit().frame(width:38,height:38).accessibilityHidden(true)
}
struct DeckStatusPill:View {
    let title:String
    var body:some View {
        labelText(title,14,true,cedar).padding(.horizontal,10).padding(.vertical,6)
            .background(Color(red:0.98,green:0.92,blue:0.86),in:RoundedRectangle(cornerRadius:9))
    }
}
struct Panel<Content:View>:View {
    let bg:Color
    let border:Color
    let content:Content
    init(_ bg:Color = .white,_ border:Color = edge,@ViewBuilder content:()->Content) {
        self.bg = bg
        self.border = border
        self.content = content()
    }
    var body:some View {
        VStack(alignment:.leading,spacing:0) { content }
            .padding(.horizontal,15).padding(.vertical,5).frame(maxWidth:.infinity,alignment:.leading)
            .background(bg,in:RoundedRectangle(cornerRadius:17))
            .overlay(RoundedRectangle(cornerRadius:17).stroke(border))
    }
}
func pair(_ left:String,_ right:String,_ color:Color = slate) -> some View {
    HStack {
        labelText(left,15,false,color == .white ? .white : muted)
        Spacer(minLength:8)
        labelText(right,16,true,color).multilineTextAlignment(.trailing)
    }.frame(minHeight:48).contentShape(Rectangle())
}
func actionButton(_ title:String,_ icon:String,_ tap:@escaping ()->Void) -> some View {
    Button(action:tap) {
        HStack { glyph(icon,.white); labelText(title,17,true,.white) }
            .padding(10).frame(maxWidth:.infinity,minHeight:56)
            .background(cedar,in:RoundedRectangle(cornerRadius:15))
    }.buttonStyle(.plain)
}

@main struct DeckTakeoffApp:App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    var body:some Scene {
        WindowGroup {
            Root(s:store).preferredColorScheme(.light)
                .onChange(of:phase) { state in
                    if state == .inactive { store.rememberWorkspace() }
                }
                .task { await store.listen() }
                .task { await store.refresh(); await store.loadProduct() }
        }
    }
}

struct Field:Identifiable { let id:String }
struct Root:View {
    @ObservedObject var s:Store
    @State private var field:Field?
    func edit(_ key:String) {
        if s.page == 1 && !s.pro { s.page = 3 }
        else { field = Field(id:key) }
    }
    func tool() {
        switch s.page {
        case 0: edit("length")
        case 1: edit("supplier")
        case 2: s.client = ""; s.editing = true
        default: s.page = 0
        }
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                labelText(s.page == 3 ? "DeckTakeoff" : s.t(tabs[s.page]),29,true,.white)
                if s.page == 3 { DeckStatusPill(title:"Pro") }
                Spacer()
                Button(action:tool) {
                    glyph(["settings","edit","plus","close"][s.page],.white)
                        .frame(width:44,height:44).background(.white.opacity(0.12),in:Circle())
                }.accessibilityLabel(s.t(["length","supplier","client","takeoff"][s.page]))
            }.padding(.horizontal,20).padding(.vertical,12).background(slate.ignoresSafeArea(edges:.top))
            ScrollView {
                VStack(spacing:0) {
                    if s.page == 3 {
                        Image("dt_hero").resizable().scaledToFit().frame(maxWidth:560)
                            .frame(maxWidth:.infinity).background(slate).accessibilityHidden(true)
                    }
                    VStack(alignment:.leading,spacing:15) {
                        switch s.page {
                        case 0: Takeoff(s:s,edit:edit)
                        case 1: Costs(s:s,edit:edit)
                        case 2: Quotes(s:s)
                        default: Pro(s:s)
                        }
                    }.padding(17).frame(maxWidth:640)
                }.frame(maxWidth:.infinity)
            }.id(s.page).background(paper).scrollDismissesKeyboard(.interactively)
            Divider()
            HStack(alignment:.top,spacing:0) {
                ForEach(tabs.indices,id:\.self) { index in
                    let color = s.page == index ? cedar : muted
                    Button { s.page = index } label: {
                        VStack(spacing:4) {
                            glyph(icons[index],color,23)
                            labelText(s.t(tabs[index]),11,s.page == index,color)
                        }.frame(maxWidth:.infinity).padding(.vertical,10).contentShape(Rectangle())
                    }.accessibilityAddTraits(s.page == index ? .isSelected : [])
                }
            }.background(Color.white)
        }.tint(cedar)
        .sheet(item:$field) { item in EditValue(s:s,key:item.id) }
        .alert("DeckTakeoff",isPresented:Binding(get:{s.notice != nil},set:{ if !$0 { s.notice = nil } })) {
            Button("OK") { s.notice = nil }
        } message: { labelText(s.t(s.notice ?? "")) }
    }
}

struct EditValue:View {
    @ObservedObject var s:Store
    let key:String
    @Environment(\.dismiss) var dismiss
    @State private var a = ""
    @State private var b = ""
    var d:Deck { s.draft }
    var split:Bool { ["length","width","height"].contains(key) && !d.metric }
    var scale:Int {
        if ["length","width","height"].contains(key) { return split ? ft : metre }
        if ["boardWidth","gap"].contains(key) { return d.metric ? 1000 : inch }
        return 100
    }
    var unit:String {
        if items.contains(key) { return "USD" }
        if key == "supplier" { return s.t(key) }
        if scale == 1000 { return "mm" }
        if scale == inch { return "in" }
        if scale == 100 { return "%" }
        return split ? "ft" : "m"
    }
    var next:Deck? {
        var result = d
        if key == "supplier" {
            result.supplier = a.trimmingCharacters(in:.whitespacesAndNewlines)
            return result.isValid && !result.supplier.isEmpty ? result : nil
        }
        let value:Int
        if split {
            guard let feet = Int(a), (0...100).contains(feet),let inches = parseNumber(b,inch),
                  (0..<ft).contains(inches) else { return nil }
            value = feet*ft+inches
        } else {
            guard let n = parseNumber(a,scale) else { return nil }
            value = n
        }
        guard valid(key,value) else { return nil }
        result[key] = value
        return result
    }
    var body:some View {
        NavigationStack {
            Form {
                Section(unit) {
                    TextField(unit,text:$a).keyboardType(key == "supplier" ? .default : .decimalPad)
                }
                if split { Section("in") { TextField("in",text:$b).keyboardType(.decimalPad) } }
                if let range = limits[key] {
                    let low = split ? d.dim(range.lowerBound) : num(range.lowerBound,scale)+unit
                    let high = split ? d.dim(range.upperBound) : num(range.upperBound,scale)+unit
                    labelText(low+" – "+high,13,false,muted)
                }
                if let next {
                    pair(s.t("total"),cash(DeckRevision(name:"draft",number:1,deck:next).total),pine)
                } else { labelText(s.t("invalid"),14,true,cedar) }
            }.navigationTitle(s.t(key)).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button(s.t("cancel")) { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button(s.t("apply")) { if let next { s.draft = next }; dismiss() }.disabled(next == nil)
                    }
                }
        }.onAppear {
            a = key == "supplier" ? d.supplier : split ? String(d[key]/ft) : num(d[key],scale)
            if split { b = num(d[key]%ft,inch) }
        }
    }
}

struct Takeoff:View {
    @ObservedObject var s:Store
    let edit:(String)->Void
    var d:Deck { s.draft }
    func choice(_ key:String,_ values:[Int],_ names:[String],_ image:String? = nil) -> some View {
        Menu {
            ForEach(values.indices,id:\.self) { index in
                Button(names[index]) { s.draft[key] = values[index] }
            }
        } label: {
            HStack {
                if let image { sample(image) }
                labelText(s.t(key),15,false,muted)
                Spacer()
                labelText(names[values.firstIndex(of:d[key]) ?? 0],15)
            }.frame(minHeight:54).contentShape(Rectangle())
        }
    }
    var body:some View {
        Button { edit("length") } label: {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    labelText(d.dimensions,26)
                    labelText(s.t(d.material),15,false,muted)
                }
                Spacer()
                DeckStatusPill(title:d.area)
            }
        }
        Plan(s:s)
        HStack { glyph("lock",pine,18); labelText(s.t("locked"),19) }
        Panel {
            choice("joist",[0,1,2],sizes,"joists")
            choice("spacing",[12,16,24],["12″ OC","16″ OC","24″ OC"])
            Divider()
            choice("beam",[0,1,2],sizes,"beams")
            choice("ply",[1,2,3,4],["1×","2×","3×","4×"])
            Divider()
            choice("post",[0,1],["4×4","6×6"],"posts")
        }
        Panel {
            Button { s.draft.metric.toggle() } label: { pair(s.t("units"),d.metric ? "m ⇄ ft-in" : "ft-in ⇄ m",cedar) }
            ForEach(["length","width","height"],id:\.self) { k in
                Button { edit(k) } label: { pair(s.t(k),d.dim(d[k]),cedar) }
            }
        }
        Panel {
            choice("material",[0,1,2],materials.map(s.t))
            choice("direction",[0,1],[s.t("length"),s.t("width")])
            ForEach(["boardWidth","gap"],id:\.self) { k in
                Button { edit(k) } label: { pair(s.t(k),d.metric ? num(d[k],1000)+" mm" : num(d[k],inch)+"″",cedar) }
            }
            choice("stock",[12,16,20],["12′","16′","20′"])
            choice("fastener",[0,1],[s.t("clips"),s.t("screws")])
            Button { edit("waste") } label: { pair(s.t("waste"),num(d["waste"],100)+"%",cedar) }
        }
        labelText(s.t("rails"),19)
        Panel {
            ForEach(["left","right","front","back"],id:\.self) { k in
                Toggle(isOn:Binding(get:{s.draft[k] == 1},set:{s.draft[k] = $0 ? 1 : 0})) {
                    labelText(s.t(k),15,false,muted)
                }.frame(minHeight:48).tint(pine)
            }
        }
        Group {
            labelText(s.t("basis"),13,false,muted)
            labelText(s.t("scope"),13,false,muted)
            actionButton(s.t("bom"),"layers") { s.page = 1 }
        }
    }
}
