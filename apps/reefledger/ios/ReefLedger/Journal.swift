import SwiftUI

struct LogView: View {
    @EnvironmentObject var m: ReefModel
    @State private var selected = Set<String>()
    @State private var mode = 0
    @State private var when: Date?
    @State private var fields = [String:String]()
    @State private var pending: Session?
    @State private var saved = false
    @FocusState private var focus: String?
    private var current: [Tank] {
        let tanks = m.book.tanks.filter { selected.contains($0.id) }
        return tanks.isEmpty ? Array(m.book.tanks.prefix(1)) : tanks
    }
    private var keys: [String] { mode == 0 ? parameters : mode == 1 ? ["%"] : [] }
    private func field(_ t: Tank, _ key: String) -> String {
        [t.id,modes[mode],key,t.unit(key)].joined(separator: "/")
    }
    private func binding(_ t: Tank, _ key: String) -> Binding<String> {
        let id = field(t,key)
        return Binding(get: { fields[id,default: ""] },set: { fields[id] = $0; saved = false })
    }
    private func select(_ t: Tank) {
        let ids = Set(current.map(\.id))
        if !m.pro { selected = [t.id] }
        else if !ids.contains(t.id) { selected = ids.union([t.id]) }
        else if ids.count > 1 { selected = ids.subtracting([t.id]) }
    }
    private func commit(_ result: Session) {
        if m.save(result.next,session: true) {
            pending = nil
            fields = [:]
            when = nil
            saved = true
            focus = nil
        }
    }
    private func submit() {
        let drafts = current.map { t -> Draft in
            let pairs = keys.map { ($0,fields[field(t,$0)] ?? "") }
            return Draft(tank: t.id,fields: Dictionary(uniqueKeysWithValues: pairs),note: fields[field(t,"note")] ?? "")
        }
        do {
            let result = try m.book.session(drafts,kind: modes[mode],at: millis(when ?? Date()),pro: m.pro)
            if result.duplicates.isEmpty { commit(result) } else { pending = result }
        } catch { m.message = m.tr("invalid") }
    }
    private func inputs(_ t: Tank) -> some View {
        VStack(alignment: .leading,spacing: 11) {
            Text(t.name).font(.headline).foregroundColor(.aqua)
            ForEach(keys.indices,id: \.self) { i in
                let k = keys[i]
                Divider()
                HStack {
                    Image(systemName: k == "temp" ? "thermometer" : k == "salt" || k == "%" ? "drop" : "testtube.2")
                        .foregroundColor(inks[i%5]).frame(width: 32,height: 36)
                        .background(inks[i%5].opacity(0.1),in: RoundedRectangle(cornerRadius: 10))
                    Text(k == "%" ? m.tr("water") : m.tr(k)).font(.subheadline.bold())
                    Spacer()
                    HStack {
                        TextField("—",text: binding(t,k)).keyboardType(.decimalPad)
                            .focused($focus,equals: field(t,k)).multilineTextAlignment(.trailing)
                        Text(k == "%" ? "%" : t.unit(k)).font(.caption.bold()).foregroundColor(.muted)
                    }.padding(10).frame(width: 124).background(Color.navy,in: RoundedRectangle(cornerRadius: 12))
                }
            }
            TextField(m.tr("note")+(keys.isEmpty ? " *" : ""),text: binding(t,"note"))
                .focused($focus,equals: field(t,"note")).textFieldStyle(.roundedBorder)
        }.panel()
    }
    var body: some View {
        VStack(alignment: .leading,spacing: 16) {
            HStack {
                Text(m.tr("log")).font(.largeTitle.bold())
                Spacer()
                ProButton()
            }
            if current.isEmpty {
                Button(m.tr("add")) { m.tab = 0 }
            } else {
                DatePicker("",selection: Binding(get: { when ?? Date() },set: { when = $0 })).labelsHidden().datePickerStyle(.compact)
                Text(m.tr("session")+" · "+String(current.count)).font(.headline)
                ScrollView(.horizontal,showsIndicators: false) {
                    HStack {
                        ForEach(m.book.tanks) { t in
                            let on = current.contains(t)
                            Button { select(t) } label: {
                                Label(t.name,systemImage: on ? "checkmark.circle.fill" : "circle")
                                    .font(.subheadline.bold()).padding(12)
                                    .background(on ? Color.reefTeal.opacity(0.18) : .lagoon,in: RoundedRectangle(cornerRadius: 14))
                            }.foregroundColor(on ? .aqua : .muted)
                        }
                    }
                }
                if !m.pro { Button(m.tr("batch")+" · Pro") { m.showPro = true }.foregroundColor(.gold) }
                LazyVGrid(columns: [GridItem(.flexible()),GridItem(.flexible())]) {
                    ForEach(modes.indices,id: \.self) { i in
                        Button { mode = i; saved = false } label: {
                            Text(m.tr(modes[i])).font(.subheadline.bold()).frame(maxWidth: .infinity,minHeight: 42)
                                .foregroundColor(mode == i ? .aqua : .muted)
                                .background(mode == i ? Color.reefTeal.opacity(0.18) : .lagoon,in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                if current.count == 1, let t = current.first { inputs(t) }
                else {
                    ScrollView(.horizontal) {
                        HStack { ForEach(current) { t in inputs(t).frame(width: 280) } }
                    }
                }
                Label(m.tr("guard")+" · 15 min",systemImage: "checkmark.shield").font(.footnote.bold()).foregroundColor(.aqua)
                Button(action: submit) {
                    Label(m.tr(saved ? "saved" : "saveSession"),systemImage: "checkmark").primaryAction()
                }
            }
        }.page()
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { focus = nil } } }
        .alert(m.tr("warning"),isPresented: Binding(get: { pending != nil },set: { if !$0 { pending = nil } })) {
            Button(m.tr("cancel"),role: .cancel) {}
            Button(m.tr("save")) { if let pending { commit(pending) } }
        } message: { Text(pending?.duplicates.sorted().joined(separator: "\n") ?? "") }
    }
}

struct TrendsView: View {
    @EnvironmentObject var m: ReefModel
    @State private var tankID = ""
    @State private var range = 1
    @State private var limit = 10
    @State private var deleting: Entry?
    private var tank: Tank? { m.book.tanks.first { $0.id == tankID } ?? m.book.tanks.first }
    private let actions = ["csvOut","csvIn","backup","restore","pdf"]
    private let icons = ["square.and.arrow.up","square.and.arrow.down","lock","clock.arrow.circlepath","doc.richtext"]
    private var timeline: [Entry] {
        m.book.entries.filter { $0.tank == tank?.id }.sorted { $0.time > $1.time }
    }
    private func chart(_ t: Tank) -> some View {
        let days: Int64 = [7,30,90,365,0][range]
        let start = days == 0 ? 0 : millis()-days*day
        let records = timeline.filter { $0.time >= start }.reversed()
        return TrendPlot(t: t,data: Array(records)).id(t.id+String(range))
    }
    private var files: some View {
        VStack(spacing: 10) {
            ForEach(actions.indices,id: \.self) { i in
                let k = actions[i]
                if k != "pdf" || tank != nil {
                    Button { m.transfer(k,tank: tank) } label: {
                        HStack {
                            Image(systemName: icons[i]).frame(width: 30)
                            Text(m.tr(k)).foregroundColor(.white).font(.subheadline.bold())
                            Spacer()
                            if k != "pdf" && !m.pro { Text("Pro").foregroundColor(.gold).font(.caption.bold()) }
                            Image(systemName: "chevron.right").foregroundColor(.muted)
                        }.frame(minHeight: 36)
                    }
                    if i < 4 { Divider() }
                }
            }
        }.panel()
    }
    private func history(_ t: Tank) -> some View {
        LazyVStack(alignment: .leading,spacing: 12) {
            Text(m.tr("history")).font(.headline)
            ForEach(timeline.prefix(limit)) { e in
                HStack {
                    VStack(alignment: .leading) {
                        Text(date(e.time)+" · "+m.tr(e.kind)+(e.sample ? " · "+m.tr("sample") : ""))
                            .font(.caption).foregroundColor(.muted)
                        Text(m.describe(e,t)).font(.subheadline)
                    }
                    Spacer()
                    Button { deleting = e } label: { Image(systemName: "trash").padding(8) }
                }
                Divider()
            }
            if limit < timeline.count { Button(m.tr("more")) { limit += 20 } }
        }
    }
    var body: some View {
        VStack(alignment: .leading,spacing: 16) {
            HStack {
                Text(m.tr("trends")).font(.largeTitle.bold())
                Spacer()
                ProButton()
            }
            if let t = tank {
                Menu(t.name+" ▾") {
                    ForEach(m.book.tanks) { option in
                        Button(option.name) { tankID = option.id; limit = 10 }
                    }
                }
                Picker("",selection: $range) {
                    ForEach(0..<5,id: \.self) { i in Text(["7D","30D","90D","1Y",m.tr("all")][i]).tag(i) }
                }.pickerStyle(.segmented)
                chart(t)
            } else { Button(m.tr("add")) { m.tab = 0 } }
            Text(m.tr("data")).font(.headline)
            files
            if let t = tank { history(t) }
        }.page()
        .alert(m.tr("delete")+"?",isPresented: Binding(get: { deleting != nil },set: { if !$0 { deleting = nil } })) {
            Button(m.tr("delete"),role: .destructive) {
                if let deleting { m.save(Ledger(tanks: m.book.tanks, entries: m.book.entries.filter { $0.id != deleting.id })) }
            }
            Button(m.tr("cancel"),role: .cancel) {}
        }
    }
}

struct TrendPlot: View {
    @EnvironmentObject var m: ReefModel
    let t: Tank
    let data: [Entry]
    @State private var lines = ["Alk","PO4"]
    @State private var cursor: Int64?
    private let colors: [Color] = [.aqua,.coral]
    private var start: Int64 { data.first?.time ?? 0 }
    private var end: Int64 { data.last?.time ?? 1 }
    private var events: [Entry] { data.filter { $0.kind != "tests" } }
    private func color(_ e: Entry) -> Color { e.kind == "water" ? .gold : e.kind == "addition" ? .sky : .violet }
    private func x(_ stamp: Int64, _ width: CGFloat) -> CGFloat {
        start == end ? width/2 : CGFloat(stamp-start)/CGFloat(end-start)*width
    }
    private func series(_ key: String) -> [(Int64,Double)] {
        data.compactMap { e in e.values[key].map { (e.time,t.display(key,$0)) } }
    }
    private func legend(_ i: Int) -> some View {
        let key = lines[i]
        let value = series(key).last { $0.0 <= (cursor ?? end) }?.1
        return VStack(alignment: .leading) {
            Menu(m.tr(key)+" ▾") {
                ForEach(parameters.filter { !lines.contains($0) },id: \.self) { p in
                    Button(m.tr(p)) { lines[i] = p }
                }
            }.foregroundColor(colors[i])
            Text((value.map(fmt) ?? "—")+" "+t.unit(key)).font(.title3.bold())
        }.frame(maxWidth: .infinity,alignment: .leading)
    }
    private func bounds(_ upper: Bool) -> some View {
        HStack {
            ForEach(0..<2,id: \.self) { i in
                let values = series(lines[i]).map { $0.1 }
                if i == 1 { Spacer() }
                Text((upper ? values.max() : values.min()).map(fmt) ?? "—").foregroundColor(colors[i]).font(.caption)
            }
        }
    }
    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        func vertical(_ time: Int64, _ ink: Color) {
            let xx = x(time,w)
            var path = Path()
            path.move(to: CGPoint(x: xx,y: 0))
            path.addLine(to: CGPoint(x: xx,y: h))
            ctx.stroke(path,with: .color(ink),style: StrokeStyle(lineWidth: 1.3,dash: [4,4]))
        }
        for i in 0...4 {
            let y = h*CGFloat(i)/4
            var grid = Path()
            grid.move(to: CGPoint(x: 0,y: y))
            grid.addLine(to: CGPoint(x: w,y: y))
            ctx.stroke(grid,with: .color(.rim))
        }
        for e in events { vertical(e.time,color(e)) }
        for i in 0..<2 {
            let points = series(lines[i])
            let values = points.map { $0.1 }
            guard let low = values.min(),let high = values.max() else { continue }
            var line = Path()
            for (index,pair) in points.enumerated() {
                let y = low == high ? h/2 : CGFloat((high-pair.1)/(high-low))*h
                let p = CGPoint(x: x(pair.0,w),y: y)
                if index == 0 { line.move(to: p) } else { line.addLine(to: p) }
                let r: CGFloat = pair.0 == cursor || index == points.count-1 ? 4 : 1.5
                ctx.fill(Path(ellipseIn: CGRect(x: p.x-r,y: y-r,width: r*2,height: r*2)),with: .color(colors[i]))
            }
            ctx.stroke(line,with: .color(colors[i]),lineWidth: 2)
        }
        if let cursor { vertical(cursor,.white) }
    }
    private var plot: some View {
        GeometryReader { geo in
            Canvas { ctx,size in draw(&ctx,size) }.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    let f = min(1,max(0,value.location.x / max(1,geo.size.width)))
                    let time = start + Int64(f*CGFloat(end-start))
                    cursor = data.min { abs($0.time-time) < abs($1.time-time) }?.time
                })
        }.frame(height: 164).padding(.horizontal,4)
    }
    private var nearby: [Entry] {
        let at = cursor ?? end
        return Array(events.sorted { abs($0.time-at) < abs($1.time-at) }.prefix(3))
    }
    var body: some View {
        VStack(alignment: .leading,spacing: 10) {
            HStack { legend(0); legend(1) }
            if data.isEmpty { Text(m.tr("empty")).foregroundColor(.muted) }
            else {
                bounds(true)
                plot
                bounds(false)
                HStack {
                    Text(instant(start),style: .date)
                    Spacer()
                    Text(date(cursor ?? end))
                }.font(.caption).foregroundColor(.muted)
                Divider()
                ForEach(nearby) { e in
                    Button { cursor = e.time } label: {
                        Text("●  "+date(e.time)+" · "+m.tr(e.kind)+" "+m.describe(e,t)).font(.footnote).foregroundColor(color(e))
                    }
                }
            }
        }.panel().onChange(of: data) { _ in cursor = nil }
    }
}
