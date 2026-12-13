import SwiftUI
import PhotosUI
import ImageIO

private struct CardFile: Identifiable {
    let id = UUID()
    let image: UIImage
}
private struct CardShare: UIViewControllerRepresentable {
    let image: UIImage
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems:[image],applicationActivities:nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController,context: Context) {}
}

private let swatches = [0x79a69a,0x365f8a,0xc68446,0xede5d4]
func thumbnail(_ url: URL, pixels: Int) -> UIImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil }
    let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
        kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:pixels]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else { return nil }
    return UIImage(cgImage:image)
}
struct Picture: View {
    let row: Record
    let vault: Vault
    @State private var image: UIImage?
    var body: some View {
        LinearGradient(colors:[Color(0xfaf4e8),Color(0xe7dccc)],startPoint:.top,endPoint:.bottom)
            .aspectRatio(1.2,contentMode:.fit)
            .overlay {
                if let image { Image(uiImage:image).resizable().scaledToFill() }
                else { Image("art_"+row.art).resizable().scaledToFit() }
            }.clipped().task(id:row.photos.last?.hash) {
                guard let photo = row.photos.last else { image = nil; return }
                let url = vault.photo(photo.hash)
                let result = await Task.detached { thumbnail(url,pixels:720) }.value
                if !Task.isCancelled { image = result }
            }
    }
}
struct Gallery: View {
    @EnvironmentObject var store: Store
    @State private var stage = "all"
    let filters = ["all","thrown","trimmed","bisque","glazed","fired","leather","bone","completed"]
    var body: some View {
        Header()
        VStack(alignment:.leading,spacing:6) {
            Text(store.t("studio")).screenTitle()
            HStack(spacing:6) {
                glyph("shield",17)
                Text(store.t("local")).font(.ui(13))
            }.foregroundStyle(Color.leaf)
        }
        Chips(values:filters,selected:$stage,label:store.t)
        let rows = store.gallery
        LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible())],spacing:14) {
            ForEach(rows.filter { stage == "all" || $0.stage == stage }) { row in
                Button { store.edit(row) } label: { tile(row) }
            }
        }
        Action(title:"＋  "+store.t("newpiece")) { store.edit(Record()) }
        if store.pieces.isEmpty { Text(store.t("examples")).font(.ui(13)).foregroundStyle(Color.dust) }
        else if !store.pro { Text("\(store.pieces.count) / 12").foregroundStyle(Color.dust) }
    }
    func tile(_ row: Record) -> some View {
        let dot = ["fired":0x477866,"completed":0x477866,"glazed":0x527b98,"bisque":0xc7724e][row.stage] ?? 0x9b8271
        return VStack(alignment:.leading,spacing:0) {
            Picture(row:row,vault:store.vault).overlay(alignment:.topLeading) {
                HStack(spacing:5) {
                    Circle().fill(Color(dot)).frame(width:7,height:7)
                    Text(store.t(row.stage)).font(.ui(11,true))
                }.padding(.horizontal,8).frame(minHeight:22).background(Color.milk.opacity(0.94),in:Capsule()).padding(9)
            }
            VStack(alignment:.leading,spacing:4) {
                Text(row.name).font(.titleFace(19)).tracking(-0.55).lineLimit(2)
                HStack {
                    Text(row.clay).font(.ui(13)).foregroundStyle(Color.dust).lineLimit(1)
                    Spacer()
                    Text(" Δ"+row.cone+" ").font(.ui(12,true)).foregroundStyle(Color(0x785339))
                        .background(Color(0xf6eee2),in:RoundedRectangle(cornerRadius:6))
                }
                HStack(spacing:5) {
                    Circle().fill(Color(swatches[shapes.firstIndex(of:row.art) ?? 0])).frame(width:11,height:11)
                    Text(row.finish).font(.ui(12)).lineLimit(1)
                }
            }.padding(12)
        }.card(inset:0,radius:17)
    }
}
struct Editor: View {
    @EnvironmentObject var store: Store
    @State var row: Record
    @State private var picker: PhotosPickerItem?
    @State private var confirm = false
    @State private var cardImage: CardFile?
    var body: some View {
        HStack {
            Round(icon:"back",label:store.t("back")) { store.editing = nil }
            Text(store.t(row.kind)).font(.titleFace(26))
        }
        Field(label:store.t("name"),value:$row.name)
        if row.kind == "piece" { pieceFields }
        Text("Orton  "+Studio.heat(row.cone)).foregroundStyle(Color.clay)
        Chips(values:Studio.labels,selected:$row.cone,label:{ "Δ"+$0 })
        if row.kind == "recipe" { Materials(items:$row.materials) }
        Field(label:store.t("notes"),value:$row.notes)
        if row.kind == "recipe" && !store.pro {
            Action(title:store.t("scaled"),color:.leaf) {
                if row.valid { store.draft = row; store.editing = nil } else { store.notice = "invalid" }
            }
        }
        Action(title:store.t("save")) { store.save(row) }
        if row.kind == "piece" {
            Action(title:store.t("share"),color:.leaf) {
                store.premium { renderCard() }
            }.sheet(item:$cardImage) { file in CardShare(image:file.image) }
        }
        if store.rows.contains(where:{ $0.id == row.id }) {
            Button(store.t("remove"),role:.destructive) { confirm = true }
                .confirmationDialog(row.name,isPresented:$confirm,titleVisibility:.visible) {
                    Button(store.t("remove"),role:.destructive) {
                        if store.write(store.rows.filter { $0.id != row.id }) { store.editing = nil }
                    }
                }
        }
    }
    @ViewBuilder var pieceFields: some View {
        Chips(values:stages,selected:$row.stage,label:store.t)
        HStack {
            ForEach(shapes,id:\.self) { shape in
                Button { row.art = shape } label: {
                    Image("art_"+shape).resizable().scaledToFit().padding(2)
                        .overlay(RoundedRectangle(cornerRadius:12).stroke(row.art == shape ? Color.clay : Color.line))
                }.accessibilityLabel(store.t(shape))
            }
        }
        ForEach(row.photos.indices,id:\.self) { n in
            HStack {
                let item = row.photos[n]
                Picture(row:Record(art:row.art,photos:[item]),vault:store.vault).frame(width:95).clipShape(RoundedRectangle(cornerRadius:12))
                Text(store.t(item.stage))
                Spacer()
                Button(store.t("remove")) { row.photos.remove(at:n) }
            }
        }
        PhotosPicker(selection:$picker,matching:.images,preferredItemEncoding:.current) {
            Label(store.t("attach"),systemImage:"photo").foregroundStyle(Color.leaf).frame(maxWidth:.infinity,minHeight:44)
        }.onChange(of:picker) { _,item in
            guard let item else { return }
            store.working = true
            let vault = store.vault
            Task {
                defer { store.working = false; picker = nil }
                do {
                    guard let data = try await item.loadTransferable(type:Data.self) else { throw Vault.Failure.invalid }
                    let hash = try await Task.detached { try vault.attach(data) }.value
                    row.photos.append(Photo(stage:row.stage,hash:hash))
                } catch { store.notice = "fileerror" }
            }
        }
        Field(label:store.t("clay"),value:$row.clay)
        Field(label:store.t("wet")+" · "+store.t("dimensions"),value:$row.wet)
        Field(label:store.t("fired")+" · "+store.t("dimensions"),value:$row.fired)
        Field(label:store.t("base"),value:$row.base)
        Field(label:store.t("dip"),value:$row.dip)
        Field(label:store.t("accent"),value:$row.accent)
    }
    @MainActor func renderCard() {
        let photo = row.photos.last.flatMap { thumbnail(store.vault.photo($0.hash),pixels:1080) }
        let art = photo.map { Image(uiImage:$0) } ?? Image("art_"+row.art)
        let subtitle = [row.clay,row.finish,"Δ"+row.cone,store.t(row.stage)].filter { !$0.isEmpty }.joined(separator:" · ")
        let renderer = ImageRenderer(content:VStack(spacing:18) {
            art.resizable().scaledToFit().frame(width:336,height:275)
            Text(row.name).font(.titleFace(29)).foregroundStyle(Color.ink)
            Text(subtitle).font(.ui(15)).foregroundStyle(Color.leaf)
            Text("Made with KilnKeep").font(.titleFace(16)).foregroundStyle(Color.clay)
        }.lineLimit(1).minimumScaleFactor(0.5).frame(width:360,height:450).background(Color.paper))
        renderer.scale = 3
        if let image = renderer.uiImage { cardImage = CardFile(image:image) }
        else { store.notice = "fileerror" }
    }
}
