import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red:Double(rgb >> 16)/255,green:Double(rgb >> 8 & 255)/255,blue:Double(rgb & 255)/255)
    }
    static let base = Color(0x11161C), panel = Color(0x1B222C), control = Color(0x202833)
    static let edge = Color(0x303A46), muted = Color(0xA7B4C4), paper = Color(0xF7F9FB)
    static let coolant = Color(0x0EA5E9), active = Color(0x39C6FF), gold = Color(0xFFB52E)
    static let safe = Color(0x36DCAB), ink = Color(0x031722)
}
func ui(_ size:CGFloat,_ bold:Bool = true) -> Font { .custom(bold ? "Inter-Bold" : "Inter-Medium",size:size) }
func jet(_ size:CGFloat) -> Font { .custom("JetBrainsMono-Bold",size:size) }
func num(_ v:Double,_ k:Int = 0) -> String {
    let n = abs(v) < 0.5*pow(10.0,-Double(k)) ? 0 : v
    return n.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(k)))
}
func raw(_ v:Double) -> String {
    v.formatted(.number.locale(Locale(identifier:"en_US")).grouping(.never).precision(.fractionLength(0...8)))
}
extension String {
    var decimal: Double? {
        guard let v = Double(trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")),
              v.isFinite, abs(v) < 1e7 else { return nil }
        return v
    }
}
extension View {
    func box(_ bg:Color = .panel,_ border:Color = .edge,_ r:CGFloat = 16) -> some View {
        background(bg).clipShape(RoundedRectangle(cornerRadius:r))
            .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(border,lineWidth:1))
    }
    func primaryAction() -> some View {
        font(ui(16)).foregroundStyle(Color.ink).padding(8).frame(maxWidth:.infinity,minHeight:54)
            .box(.coolant,.active,14)
    }
}
func art(_ name:String,_ size:CGFloat) -> some View {
    Image("sc_"+name).resizable().scaledToFit().frame(width:size,height:size).accessibilityHidden(true)
}
func glyph(_ name:String,_ c:Color = .active,_ size:CGFloat = 22) -> some View {
    Image("sc_"+name).renderingMode(.template).resizable().scaledToFit().frame(width:size,height:size)
        .foregroundStyle(c).accessibilityHidden(true)
}
func circleButton(_ icon:String,_ label:String,_ click:@escaping () -> Void) -> some View {
    Button(action:click) {
        glyph(icon,icon == "plus" ? .ink : .paper,20).frame(width:37,height:37)
            .background(icon == "plus" ? Color.coolant : Color.control,in:Circle())
            .overlay(Circle().stroke(Color.edge)).frame(width:44,height:44).contentShape(Rectangle())
    }.accessibilityLabel(label)
}
func header(_ title:String,_ icon:String,_ label:String,_ click:@escaping () -> Void) -> some View {
    HStack {
        Text(title).font(ui(26)).tracking(-1).minimumScaleFactor(0.8)
        Spacer(minLength:4)
        circleButton(icon,label,click)
    }.frame(minHeight:54)
}
func choice(_ items:[String],_ index:Int,mini:Bool = false,dark:Bool = false,
            select:@escaping (Int) -> Void) -> some View {
    HStack(spacing:2) {
        ForEach(items.indices,id:\.self) { i in
            let on = i == index
            let bg:Color = !on ? .clear : dark ? Color(0x32465A) : mini ? Color(0x123E55) : .coolant
            let fg:Color = !on ? .muted : dark ? .paper : mini ? .active : .ink
            Button { select(i) } label: {
                Text(items[i]).font(ui(mini ? 13 : 15)).foregroundStyle(fg).minimumScaleFactor(0.72)
                    .frame(maxWidth:.infinity,minHeight:mini ? 24 : 37)
                    .background(bg,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
            }.accessibilityAddTraits(on ? .isSelected : [])
        }
    }.padding(4).box(dark ? .base : .control,.edge,12).frame(width:mini ? 96 : nil)
}
func option(_ title:String,_ image:String = "",detail:String = "",color:Color = .paper,
            click:@escaping () -> Void) -> some View {
    Button(action:click) {
        HStack(spacing:12) {
            if !image.isEmpty { art(image,34) }
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(ui(16)).foregroundStyle(color)
                if !detail.isEmpty { Text(detail).font(ui(13,false)).foregroundStyle(Color.muted) }
            }.multilineTextAlignment(.leading)
            Spacer(minLength:0)
            glyph("right",.muted,16)
        }.padding(.horizontal,14).padding(.vertical,8).frame(minHeight:56).contentShape(Rectangle())
    }
}
struct StatusBadge: View {
    let text: String
    var body: some View {
        Text(text).font(ui(12)).foregroundStyle(Color.safe).padding(.horizontal,6).padding(.vertical,3)
            .box(.safe.opacity(0.11),.safe.opacity(0.35),7)
    }
}
func rule() -> some View { Rectangle().fill(Color.edge).frame(height:1) }
func entry(_ label:String,_ value:Binding<String>,text:Bool = false) -> some View {
    VStack(alignment:.leading,spacing:2) {
        Text(label).font(ui(13,false)).foregroundStyle(Color.muted).lineLimit(2).minimumScaleFactor(0.75)
        TextField("",text:value).accessibilityLabel(label).font(text ? ui(19) : jet(19))
            .keyboardType(text ? .default : .decimalPad).autocorrectionDisabled().frame(minHeight:27)
    }.padding(.horizontal,11).padding(.vertical,8).box(Color(0x1A212B),Color(0x35414E),11)
}
func artFor(_ i:Int) -> String { [2,3].contains(i) ? "bit" : "mill" }
