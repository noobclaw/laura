import SwiftUI

struct DimensionField: View {
    @EnvironmentObject var s: Store
    @Binding var data: Layout
    let key: String
    var locked = false
    @State private var editing = false
    var body: some View {
        Button {
            if locked { s.pay = true } else { editing = true }
        } label: {
            VStack(alignment:.leading,spacing:7) {
                txt(s.t(key),14,false).lineLimit(1).minimumScaleFactor(0.62)
                HStack {
                    txt(locked ? "Pro" : data.display(key,s.metric),19).monospacedDigit().lineLimit(1).minimumScaleFactor(0.58)
                    Spacer(minLength:2)
                    icon(locked ? "lock" : "edit",16,gray)
                }.frame(height:52).padding(.horizontal,13).panel(.white,color(0xcecec9),11)
            }
        }.buttonStyle(.plain)
        .sheet(isPresented:$editing) { Entry(data:$data,key:key).presentationDetents([.medium,.large]) }
    }
}
struct Entry: View {
    @EnvironmentObject var s: Store
    @Environment(\.dismiss) var dismiss
    @Binding var data: Layout
    let key: String
    @State private var feet = "0"
    @State private var whole = "0"
    @State private var part = 0
    @State private var edited = false
    var scalar: Bool { key == "pitch" || key == "count" }
    var imperial: Bool { !scalar && !s.metric }
    var showFeet: Bool { imperial && ["rise","span","stock","width","overhang"].contains(key) }
    var value: Double? {
        guard let v = Double(whole.replacingOccurrences(of:",",with:".")),v.isFinite,v >= 0,
              let f = Int(feet),f >= 0 else { return nil }
        if !edited { return data.n(key) }
        if imperial && (v.rounded() != v || (showFeet && v >= 12)) { return nil }
        if key == "count" && v.rounded() != v { return nil }
        let inches = imperial ? Double(f)*12 + v + Double(part)/16 : v/25.4
        let result = scalar ? v : inches
        return (minimum[key]! ... maximum[key]!).contains(result) ? result : nil
    }
    func box(_ title: String,_ binding: Binding<String>,_ decimal: Bool) -> some View {
        VStack(alignment:.leading) {
            txt(title,14)
            TextField(title,text:Binding(get:{binding.wrappedValue},set:{binding.wrappedValue = String($0.prefix(10)); edited = true}))
                .keyboardType(decimal ? .decimalPad : .numberPad).font(.title2).textFieldStyle(.roundedBorder)
        }
    }
    var body: some View {
        ScrollView {
            VStack(spacing:16) {
                HStack { txt(s.t(key),22); Spacer(); Button(s.t("cancel")) { dismiss() } }
                HStack {
                    if showFeet { box(s.t("feet"),$feet,false) }
                    box(scalar ? (key == "pitch" ? "/ 12" : s.t("count")) : imperial ? s.t("inch") : "mm",$whole,!imperial && key != "count")
                }
                if imperial {
                    txt(s.t("fraction"),14)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:4)) {
                        ForEach(0..<16,id:\.self) { i in
                            Button { part = i; edited = true } label: {
                                txt(i == 0 ? "0" : fraction(i),16,true,i == part ? .white : ink)
                                    .frame(maxWidth:.infinity,minHeight:40).panel(i == part ? ink : .white,panelEdge,9)
                            }
                        }
                    }
                }
                if value == nil { txt(s.t("invalid")+" · "+range,14,true,rust) }
                Button {
                    if let v = value { data.values[key] = v; dismiss() }
                } label: { txt(s.t("apply"),17).actionStyle() }.disabled(value == nil).opacity(value == nil ? 0.5 : 1)
            }.padding(22)
        }.buttonStyle(.plain).onAppear {
            let v = data.n(key)
            let ticks = Int((v*16).rounded())
            feet = showFeet ? String(ticks/192) : "0"
            whole = scalar ? decimal(v) : imperial ? String(showFeet ? ticks/16%12 : ticks/16) : decimal(v*25.4)
            part = ticks%16
        }
    }
    var range: String {
        [minimum[key]!,maximum[key]!].map { scalar ? decimal($0) : measure($0,s.metric,showFeet) }.joined(separator:" – ")
    }
}
