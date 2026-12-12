import SwiftUI

struct PaywallView: View {
    @Environment(Model.self) var m
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Brand()
                Text("PRO").fitted(13,mono:true).padding(4).foregroundStyle(Color.steel)
                    .background(Color.weld,in:RoundedRectangle(cornerRadius:5))
                Spacer()
                Button { m.paywall = false } label: {
                    Image(systemName:"xmark").frame(width:34,height:34).background(m.surface,in:Circle())
                }.accessibilityLabel(m.t("close"))
            }.frame(height:54)
            Canvas { ctx,size in
                ctx.scaleBy(x:size.width/358,y:size.height/190)
                Plot(ctx:ctx).hero()
            }.frame(height:202).clipped()
            Text(m.t("once")).fitted(33).padding(.top,10)
            Text(m.t("offline")).fitted(33).foregroundStyle(m.accent)
            Text(m.store.price+" "+m.t("price")).font(.system(size:13,weight:.semibold))
                .multilineTextAlignment(.center).padding(.vertical,15)
            feature("arrow.triangle.turn.up.right.diamond","rolling",m.t("offset")+" · "+m.t("travel")+" · "+m.t("cut"))
            feature("cylinder","coping",m.t("wrap")+" · 8 / 12 / 16 / 32")
            feature("square.3.layers.3d","full","ASME B36.10M · B16.9 · B16.5")
            feature("list.clipboard","unlimited","PNG 1080 × 1350 · CSV")
            PrimaryAction(m.t("unlock")+" — "+m.store.price) { Task { await m.store.buy() } }
                .disabled(m.store.busy).padding(.top,14)
            HStack {
                Button(m.t("restore")) { Task { await m.store.restore() } }
                Spacer()
                Link(m.t("privacy"),destination:m.privacy)
                Spacer()
                Button(m.t("terms")) { m.store.status = "legal" }
            }.fitted(13).foregroundStyle(m.dim).frame(height:48)
        }
    }
    func feature(_ icon: String,_ title: String,_ detail: String) -> some View {
        VStack(spacing:0) {
            HStack(spacing:16) {
                Image(systemName:icon).font(.system(size:24)).frame(width:28).foregroundStyle(m.accent)
                VStack(alignment:.leading,spacing:4) {
                    Text(m.t(title)).fitted(17)
                    Text(detail).fitted(13).foregroundStyle(m.dim)
                }
                Spacer()
            }.frame(height:61)
            Divider()
        }
    }
}
