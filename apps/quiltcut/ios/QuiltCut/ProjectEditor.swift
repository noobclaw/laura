import SwiftUI

struct ProjectEditor:View {
    @ObservedObject var book:Book
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    let key:String, index:Int
    @State private var name:String
    @State private var w:String
    @State private var h:String
    @State private var qty:String
    @State private var wof:String
    @State private var border:String
    @State private var color:Int
    @State private var rotate:Bool
    @State private var quarter:Bool
    @State private var block:Block
    @State private var bad=false
    @State private var confirm=false
    @State private var pending:Project?
    @State private var creating=false

    @MainActor init(book:Book,key:String,index:Int) {
        self.book=book; self.key=key; self.index=index
        let p=book.p, m=book.m
        let b=key=="blocks" && index>=0 ? p.blocks[index] : Block("square",6,6,1,0)
        _block=State(initialValue:b)
        _name=State(initialValue:key=="size" ? book.title(p) : (key=="fabrics" && index>=0 ? book.fabric(index) : ""))
        _w=State(initialValue:display(key=="blocks" ? b.w : p.w,m))
        _h=State(initialValue:display(key=="blocks" ? b.h : p.h,m))
        _qty=State(initialValue:String(b.count))
        _wof=State(initialValue:display(p.wof,m))
        _border=State(initialValue:display(p.border,m))
        _rotate=State(initialValue:p.rotate)
        _quarter=State(initialValue:p.quarter)
        _color=State(initialValue:key=="fabrics" && index>=0 ? p.fabrics[index].color : 0)
    }
    var freeHeight:Bool { ["panel","rectangle","border","sashing"].contains(block.type) }
    var body:some View {
        let t=book.t
        NavigationStack {
            Form {
                if key=="projects" && !creating {
                    ForEach(book.library.projects.indices,id:\.self) { i in
                        Button((i==book.library.index ? "✓ " : "")+book.title(book.library.projects[i])) {
                            book.gated(i==0 || store.pro) { book.library.index=i; dismiss() }
                        }
                    }
                    Button("+ "+t("newproject")) { book.gated(store.pro) { creating=true } }
                    Button(t(book.library.index==0 ? "restart" : "delete"),role:.destructive) { confirm=true }
                } else if key != "blocks" {
                    TextField(t("name"),text:$name)
                }
                if key=="fabrics" {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            ForEach(palette.indices,id:\.self) { i in
                                Button { color=i } label: {
                                    Image("cloth\(i)").resizable().frame(width:46,height:46).cornerRadius(6)
                                        .overlay(RoundedRectangle(cornerRadius:6).stroke(Color.clay,lineWidth:color==i ? 4 : 0))
                                }.buttonStyle(.plain).accessibilityLabel(t(["indigo","clay","linen","sage","gold"][i]))
                            }
                        }
                    }
                }
                if key=="blocks" {
                    Picker(t("blocks"),selection:$block.type) {
                        ForEach(types,id:\.self) { Text(t($0)).tag($0) }
                    }
                    field("qty",$qty)
                }
                if key=="blocks" || key=="size" {
                    field("width",$w)
                    if freeHeight || key=="size" { field("height",$h) }
                }
                if key=="blocks" {
                    fabricPicker("A",$block.a)
                    if block.paired { fabricPicker("B",$block.b) }
                    if block.type=="geese" { Text("2 ∶ 1") }
                    if index>=0 { Button(t("delete"),role:.destructive) { save(remove:true) } }
                }
                if key=="size" {
                    field("wof",$wof)
                    HStack {
                        ForEach([40.0,42.0,44.0],id:\.self) { x in
                            Button(length(x,book.m)) { wof=display(x,book.m) }.buttonStyle(.bordered)
                        }
                    }
                    field("border",$border)
                    Toggle(t("grain"),isOn:$rotate)
                    Picker(t("round"),selection:$quarter) {
                        Text("⅛ yd").tag(false); Text("¼ yd").tag(true)
                    }
                }
                if bad { Text(t("invalid")).foregroundColor(.clay) }
            }
            .navigationTitle(t(creating ? "newproject" : key)).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button(t("cancel")) { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    if key != "projects" || creating { Button(t("save")) { save() } }
                }
            }
            .alert(t(key=="projects" ? (book.library.index==0 ? "replaceTutorial" : "discard") : "confirm"),isPresented:$confirm) {
                Button(t("cancel"),role:.cancel) {}
                Button(t(key=="projects" ? (book.library.index==0 ? "restart" : "delete") : "reset"),role:.destructive) {
                    if let pending { book.p=pending }
                    else if book.library.index==0 { book.p=Project() }
                    else {
                        var lib=book.library
                        lib.projects.remove(at:lib.index)
                        lib.index=0
                        book.library=lib
                    }
                    dismiss()
                }
            }
        }
    }
    private func field(_ key:String,_ text:Binding<String>) -> some View {
        HStack {
            Text(book.t(key))
            TextField("",text:text).multilineTextAlignment(.trailing).keyboardType(key=="qty" ? .numberPad : .decimalPad)
            if key != "qty" { Text(book.m ? "cm" : "in") }
        }
    }
    private func fabricPicker(_ title:String,_ selection:Binding<Int>) -> some View {
        Picker(title,selection:selection) {
            ForEach(book.p.fabrics.indices,id:\.self) { Text(book.fabric($0)).tag($0) }
        }
    }
    private func save(remove:Bool=false) {
        var p=book.p
        let text=name.trimmingCharacters(in:.whitespacesAndNewlines)
        let m=book.m
        func parse(_ input:String,_ original:Double) -> Double? {
            input==display(original,m) ? original : inches(input,m)
        }
        var reset=false
        bad=true
        if key != "blocks" && (text.isEmpty || text.count>40) { return }
        switch key {
        case "size":
            guard let width=parse(w,p.w),let height=parse(h,p.h),let roll=parse(wof,p.wof),roll>=10,
                  let edge=parse(border,p.border),edge+0.5<=roll-1 else { return }
            reset=roll != p.wof || rotate != p.rotate || quarter != p.quarter
            if name != book.title(p) { p.name=text }
            p.w=width; p.h=height; p.wof=roll; p.rotate=rotate; p.quarter=quarter; p.border=edge
        case "blocks":
            if remove { p.blocks.remove(at:index) }
            else {
                guard let x=parse(w,block.w), let n=Int(qty), (1...999).contains(n) else { return }
                var b=block
                b.w=x; b.count=n
                if freeHeight {
                    guard let y=parse(h,block.h) else { return }
                    b.h=y
                } else { b.h=b.type=="geese" ? x/2 : x }
                if index<0 { p.blocks.append(b) } else { p.blocks[index]=b }
            }
            reset=true
        case "fabrics":
            let item=Fabric(name:text,color:color,custom:true)
            if index<0 { p.fabrics.append(item) }
            else if name==book.fabric(index) { p.fabrics[index].color=color }
            else { p.fabrics[index]=item }
        case "projects":
            book.gated(store.pro) {
                var q=Project()
                q.name=text; q.blocks=[]
                book.library.projects.append(q)
                book.library.index=book.library.projects.count-1
                dismiss()
                book.milestone()
            }
            return
        default: return
        }
        bad=false
        if reset && !p.stocks.isEmpty {
            p.stocks=[]
            pending=p; confirm=true
        } else {
            book.p=p; dismiss()
            if key=="size" { book.milestone() }
        }
    }
}
