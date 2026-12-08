import SwiftUI

enum ToolKind: String, CaseIterable, Identifiable {
    case taper, groove, dovetail, worm, curve, knurl, oilGroove, deepHole, fits, rightTriangle, triangle, polygon, weight, speed, roughness, codes, tipNumbers
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .taper: return "Taper"
        case .groove: return "Grooving"
        case .dovetail: return "Dovetail groove"
        case .worm: return "Worm"
        case .knurl: return "Knurling"
        case .oilGroove: return "Figure-8 oil groove"
        case .deepHole: return "Deep-hole drilling"
        case .fits: return "Fits ISO 286"
        case .curve: return "Ellipse & parabola"
        case .rightTriangle: return "Right triangle"
        case .triangle: return "Any triangle"
        case .polygon: return "Across corners"
        case .weight: return "Weight"
        case .speed: return "Speed & feed"
        case .roughness: return "Roughness"
        case .codes: return "G & M codes"
        case .tipNumbers: return "Tip numbers"
        }
    }
    var subtitle: LocalizedStringKey {
        switch self {
        case .taper: return "Any three of D, d, L, angle"
        case .groove: return "G75 / G74 peck programs"
        case .dovetail: return "Bottom width, corners, program"
        case .worm: return "Module worm, left-right cutting"
        case .knurl: return "Blank Ø for a clean pattern"
        case .oilGroove: return "G32 in and out, bushings"
        case .deepHole: return "Shrinking pecks, full retract"
        case .fits: return "Hole/shaft limits, clearance"
        case .curve: return "Macro or point list"
        case .rightTriangle: return "Any two values"
        case .triangle: return "SSS · SAS · ASA"
        case .polygon: return "Square, hex, any polygon"
        case .weight: return "Bar, tube, hex, plate"
        case .speed: return "rpm, cutting speed, feed"
        case .roughness: return "Ra from feed and nose R"
        case .codes: return "Lathe G & M reference"
        case .tipNumbers: return "Imaginary tip 0–9"
        }
    }
    var titleText: String { String(localized: String.LocalizationValue(titleKey), bundle: .l10n) }
    var subtitleText: String { String(localized: String.LocalizationValue(subtitleKey), bundle: .l10n) }
    private var titleKey: String {
        switch self {
        case .taper: return "Taper"
        case .groove: return "Grooving"
        case .dovetail: return "Dovetail groove"
        case .worm: return "Worm"
        case .knurl: return "Knurling"
        case .oilGroove: return "Figure-8 oil groove"
        case .deepHole: return "Deep-hole drilling"
        case .fits: return "Fits ISO 286"
        case .curve: return "Ellipse & parabola"
        case .rightTriangle: return "Right triangle"
        case .triangle: return "Any triangle"
        case .polygon: return "Across corners"
        case .weight: return "Weight"
        case .speed: return "Speed & feed"
        case .roughness: return "Roughness"
        case .codes: return "G & M codes"
        case .tipNumbers: return "Tip numbers"
        }
    }
    private var subtitleKey: String {
        switch self {
        case .taper: return "Any three of D, d, L, angle"
        case .groove: return "G75 / G74 peck programs"
        case .dovetail: return "Bottom width, corners, program"
        case .worm: return "Module worm, left-right cutting"
        case .knurl: return "Blank Ø for a clean pattern"
        case .oilGroove: return "G32 in and out, bushings"
        case .deepHole: return "Shrinking pecks, full retract"
        case .fits: return "Hole/shaft limits, clearance"
        case .curve: return "Macro or point list"
        case .rightTriangle: return "Any two values"
        case .triangle: return "SSS · SAS · ASA"
        case .polygon: return "Square, hex, any polygon"
        case .weight: return "Bar, tube, hex, plate"
        case .speed: return "rpm, cutting speed, feed"
        case .roughness: return "Ra from feed and nose R"
        case .codes: return "Lathe G & M reference"
        case .tipNumbers: return "Imaginary tip 0–9"
        }
    }
    var icon: String {
        switch self {
        case .taper: return "triangle.lefthalf.filled"
        case .groove: return "rectangle.split.3x1"
        case .dovetail: return "trapezoid.and.line.vertical"
        case .worm: return "tornado"
        case .knurl: return "grid"
        case .oilGroove: return "infinity"
        case .deepHole: return "arrow.down.to.line"
        case .fits: return "circle.circle"
        case .curve: return "oval"
        case .rightTriangle: return "triangle"
        case .triangle: return "triangle.fill"
        case .polygon: return "hexagon"
        case .weight: return "scalemass"
        case .speed: return "speedometer"
        case .roughness: return "waveform.path"
        case .codes: return "text.book.closed"
        case .tipNumbers: return "scope"
        }
    }
}

struct ToolsView: View {
    private let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
    @State private var query = ""

    private var shown: [ToolKind] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return ToolKind.allCases }
        return ToolKind.allCases.filter { t in
            [t.titleText, t.subtitleText, t.rawValue].contains { $0.lowercased().contains(q) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.sub)
                        TextField(String(localized: "Search tools", bundle: .l10n), text: $query)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("tools-search")
                        if !query.isEmpty {
                            Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.sub) }
                                .accessibilityLabel(Text("Clear"))
                        }
                    }
                    .font(.system(size: 16))
                    .padding(.horizontal, 14).frame(minHeight: 46)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.rField, style: .continuous).stroke(Theme.hairline, lineWidth: 1))

                    HStack(alignment: .firstTextBaseline) {
                        Text("Shop tools").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                        Spacer()
                        Text(verbatim: "\(ToolKind.allCases.count) ").font(.system(size: 12)).foregroundStyle(Theme.sub)
                            + Text("tools · all offline").font(.system(size: 12)).foregroundStyle(Theme.sub)
                    }
                    LazyVGrid(columns: cols, spacing: 8) {
                        ForEach(shown) { t in
                            NavigationLink(value: t) {
                                HStack(spacing: 12) {
                                    Image(systemName: t.icon).font(.system(size: 20, weight: .regular))
                                        .foregroundStyle(Theme.accentInk).frame(width: 26)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(t.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                                            .lineLimit(1).minimumScaleFactor(0.75)
                                        Text(t.subtitle).font(.system(size: 10.5)).foregroundStyle(Theme.sub)
                                            .lineLimit(1).minimumScaleFactor(0.8)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 12)
                                .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: Theme.rField, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityIdentifier("tool-\(t.rawValue)")
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .background(Theme.bg)
            .scrollDismissesKeyboard(.interactively)
            .pageHeader("Tools")
            .toolbar { SettingsToolbar() }
            .navigationDestination(for: ToolKind.self) { t in
                Group {
                    switch t {
                    case .taper: TaperView()
                    case .groove: GrooveView()
                    case .dovetail: DovetailView()
                    case .worm: WormView()
                    case .knurl: KnurlView()
                    case .oilGroove: OilGrooveView()
                    case .deepHole: DrillView()
                    case .fits: FitsView()
                    case .curve: CurveView()
                    case .rightTriangle: RightTriangleView()
                    case .triangle: TriangleView()
                    case .polygon: PolygonView()
                    case .weight: WeightView()
                    case .speed: SpeedView()
                    case .roughness: RoughnessView()
                    case .codes: CodesView()
                    case .tipNumbers: TipNumbersView()
                    }
                }
                .navigationTitle(Text(t.title))
                .navigationBarTitleDisplayMode(.inline)
            }
        }
    }
}

/// Common scroll page for a tool.
struct ToolPage<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView { VStack(spacing: Theme.s3) { content }.padding(Theme.s3) }
            .background(Theme.bg)
            .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Taper

struct TaperView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let result = Result { try TaperCalc.solve(model.taper) }
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Chips(options: [false, true], selection: $model.taper.isInternal, label: { $0 ? Text("Bore (ID)") : Text("Outer (OD)") }, id: "taper-mode")
                    Text("Enter any three; leave the rest empty.").font(.caption).foregroundStyle(Theme.sub)
                    HStack(spacing: 8) {
                        NumField(title: "D (large Ø)", value: $model.taper.bigD, allowNegative: false, id: "taper-D")
                        NumField(title: "d (small Ø)", value: $model.taper.smallD, allowNegative: false, id: "taper-d")
                        NumField(title: "L", value: $model.taper.length, allowNegative: false, id: "taper-L")
                    }
                    HStack(spacing: 8) {
                        NumField(title: "Cone angle α°", value: $model.taper.angle, allowNegative: false, id: "taper-a")
                        NumField(title: "Taper C (0.05 = 1:20)", value: $model.taper.ratio, allowNegative: false, id: "taper-c")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Nose R", value: $model.taper.noseRadius, allowNegative: false, id: "taper-r")
                        ReqField(title: "Start Z", value: $model.taper.startZ, id: "taper-z")
                        ReqField(title: "Lead-in", value: $model.taper.approach, allowNegative: false, id: "taper-in")
                        ReqField(title: "Run-out", value: $model.taper.exit, allowNegative: false, id: "taper-out")
                    }
                }
            }
            switch result {
            case let .success(r):
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "D (large Ø)", value: model.num(r.bigD), id: "taper-res-D")
                        ValueRow(title: "d (small Ø)", value: model.num(r.smallD), id: "taper-res-d")
                        ValueRow(title: "L", value: model.num(r.length), id: "taper-res-L")
                        ValueRow(title: "Cone angle α", value: String(format: "%.4f°", r.angle), id: "taper-res-a")
                        ValueRow(title: "Half angle α/2", value: String(format: "%.4f°", r.halfAngle), emphasized: true, id: "taper-res-half")
                        ValueRow(title: "Taper", value: "1 : " + String(format: "%.3f", r.oneTo), id: "taper-res-ratio")
                    }
                }
                Plate {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Program points").font(.headline).foregroundStyle(Theme.ink)
                        ValueRow(title: "Start (with lead-in)", value: "X\(model.num(r.start.x * 2)) Z\(model.num(r.start.z))", id: "taper-start")
                        ValueRow(title: "End (with run-out)", value: "X\(model.num(r.end.x * 2)) Z\(model.num(r.end.z))", id: "taper-end")
                        Divider()
                        Text("With nose R compensation (tip coordinates)").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.tool)
                        ValueRow(title: "Start", value: "X\(model.num(r.compStart.x * 2)) Z\(model.num(r.compStart.z))", id: "taper-cstart")
                        ValueRow(title: "End", value: "X\(model.num(r.compEnd.x * 2)) Z\(model.num(r.compEnd.z))", id: "taper-cend")
                        ValueRow(title: "ΔZ = r(1 − tan(α/4))", value: model.num(r.deltaZ))
                        ValueRow(title: "ΔX (Ø)", value: model.num(r.deltaX))
                    }
                }
            case let .failure(e):
                Plate { Notice(text: taperError(e)) }
            }
        }
    }

    private func taperError(_ e: Error) -> String {
        switch e as? TaperCalc.Failure {
        case .needThree?: return String(localized: "Enter at least three values.", bundle: .l10n)
        case .inconsistent?: return String(localized: "The values do not agree with each other — clear one.", bundle: .l10n)
        default: return String(localized: "Check the values: D must be larger than d and L above zero.", bundle: .l10n)
        }
    }
}

// MARK: - Grooving

struct GrooveView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let g = model.groove
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Chips(options: GrooveInput.Kind.allCases, selection: $model.groove.kind, label: { k in
                        switch k {
                        case .outer: return Text("Outer G75")
                        case .inner: return Text("Inner G75")
                        case .face: return Text("Face G74")
                        }
                    }, id: "groove-kind")
                    HStack(spacing: 8) {
                        ReqField(title: g.kind == .face ? "Outer Ø" : "Surface Ø", value: $model.groove.diameter, allowNegative: false, id: "g-d")
                        ReqField(title: g.kind == .face ? "Inner Ø" : "Bottom Ø", value: $model.groove.bottom, allowNegative: false, id: "g-b")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: g.kind == .face ? "Face Z" : "Right wall Z", value: $model.groove.zRight, id: "g-z")
                        ReqField(title: g.kind == .face ? "Depth" : "Width", value: $model.groove.width, allowNegative: false, id: "g-w")
                        ReqField(title: "Tool width", value: $model.groove.tool, allowNegative: false, id: "g-t")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Peck", value: $model.groove.peck, allowNegative: false, id: "g-peck")
                        ReqField(title: "Step (0 = 80 %)", value: $model.groove.stepOver, allowNegative: false, id: "g-step")
                        ReqField(title: "F", value: $model.groove.feed, allowNegative: false, id: "g-f")
                    }
                    if g.kind != .face {
                        Chips(options: [true, false], selection: $model.groove.refLeft, label: { $0 ? Text("Reference: left corner") : Text("Reference: right corner") }, id: "g-ref")
                    } else {
                        Chips(options: [true, false], selection: $model.groove.refLeft, label: { $0 ? Text("Reference: inner corner") : Text("Reference: outer corner") }, id: "g-ref")
                    }
                }
            }
            if model.store.isPro {
                switch Result(catching: { try GrooveProgram.build(g, dialect: model.dialect, toolNo: 2, spindle: 400, retreatX: 100, retreatZ: 100) }) {
                case let .success(lines): ProgramView(lines: lines)
                case let .failure(e):
                    Plate { Notice(text: (e as? GrooveProgram.Failure) == .toolWiderThanGroove
                        ? String(localized: "The tool is wider than the groove.", bundle: .l10n)
                        : String(localized: "Check the groove sizes.", bundle: .l10n)) }
                }
            } else {
                PrimaryButton(title: "Generate program", systemImage: "lock", id: "groove-unlock") { model.paywall = .program }
            }
        }
    }
}

// MARK: - Ellipse / parabola

struct CurveView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let c = model.curve
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Chips(options: CurveInput.Kind.allCases, selection: $model.curve.kind, label: { $0 == .ellipse ? Text("Ellipse") : Text("Parabola") }, id: "curve-kind")
                    if c.kind == .ellipse {
                        HStack(spacing: 8) {
                            ReqField(title: "a (along Z)", value: $model.curve.a, allowNegative: false, id: "c-a")
                            ReqField(title: "b (radius)", value: $model.curve.b, allowNegative: false, id: "c-b")
                        }
                        Chips(options: [true, false], selection: $model.curve.convex, label: { $0 ? Text("Convex") : Text("Concave") }, id: "c-convex")
                    } else {
                        ReqField(title: "p in x² = −2p·z", value: $model.curve.p, allowNegative: false, id: "c-p")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: c.kind == .ellipse ? "Centre X (Ø)" : "Apex X (Ø)", value: $model.curve.centerX, id: "c-cx")
                        ReqField(title: c.kind == .ellipse ? "Centre Z" : "Apex Z", value: $model.curve.centerZ, id: "c-cz")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "From Z", value: $model.curve.zFrom, id: "c-z1")
                        ReqField(title: "To Z", value: $model.curve.zTo, id: "c-z2")
                        ReqField(title: "Step", value: $model.curve.step, allowNegative: false, id: "c-step")
                    }
                }
            }
            let pts = CurveProgram.points(c)
            if pts.count >= 2 {
                ProfileDrawing(segments: zip(pts, pts.dropFirst()).map { Seg.line($0, $1) }, stockX: (pts.map(\.x).max() ?? 1) * 2 + 2, showNumbers: false)
                    .frame(height: 160)
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "Start", value: "X\(model.num(pts.first!.x * 2)) Z\(model.num(pts.first!.z))", id: "curve-start")
                        ValueRow(title: "End", value: "X\(model.num(pts.last!.x * 2)) Z\(model.num(pts.last!.z))", id: "curve-end")
                    }
                }
                if model.store.isPro {
                    ProgramView(lines: CurveProgram.build(c, dialect: model.dialect),
                                title: model.dialect.supportsMacroB ? "Macro (B)" : "Point list")
                } else {
                    PrimaryButton(title: "Generate program", systemImage: "lock", id: "curve-unlock") { model.paywall = .program }
                }
            } else {
                Plate { Notice(text: String(localized: "The Z range is outside the curve.", bundle: .l10n)) }
            }
        }
    }
}

// MARK: - Triangles

struct RightTriangleView: View {
    @State private var a: Double? = 10
    @State private var b: Double? = 20
    @State private var c: Double?
    @State private var angle: Double?
    @Environment(AppModel.self) private var model

    var body: some View {
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Text("Enter any two (one side at least).").font(.caption).foregroundStyle(Theme.sub)
                    HStack(spacing: 8) {
                        NumField(title: "a (opposite A)", value: $a, allowNegative: false, id: "rt-a")
                        NumField(title: "b (adjacent)", value: $b, allowNegative: false, id: "rt-b")
                    }
                    HStack(spacing: 8) {
                        NumField(title: "c (hypotenuse)", value: $c, allowNegative: false, id: "rt-c")
                        NumField(title: "Angle A°", value: $angle, allowNegative: false, id: "rt-angle")
                    }
                }
            }
            let given = [a, b, c, angle].compactMap { $0 }.count
            if given == 2, let t = Shop.rightTriangle(a: a, b: b, c: c, angleA: angle) {
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "a", value: model.num(t.a), id: "rt-res-a")
                        ValueRow(title: "b", value: model.num(t.b), id: "rt-res-b")
                        ValueRow(title: "c", value: model.num(t.c), id: "rt-res-c")
                        ValueRow(title: "Angle A", value: String(format: "%.4f°", t.angleA), emphasized: true, id: "rt-res-A")
                        ValueRow(title: "Angle B", value: String(format: "%.4f°", t.angleB), id: "rt-res-B")
                        ValueRow(title: "tan A", value: String(format: "%.5f", t.a / t.b))
                    }
                }
            } else {
                Plate { Notice(text: String(localized: "Enter exactly two values.", bundle: .l10n), warning: given != 2) }
            }
        }
    }
}

struct TriangleView: View {
    enum Mode: String, CaseIterable { case sss, sas, asa }
    @State private var mode: Mode = .sss
    @State private var v1 = 30.0
    @State private var v2 = 40.0
    @State private var v3 = 50.0
    @Environment(AppModel.self) private var model

    var body: some View {
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Chips(options: Mode.allCases, selection: $mode, label: { Text(verbatim: $0.rawValue.uppercased()) }, id: "tri-mode")
                    HStack(spacing: 8) {
                        switch mode {
                        case .sss:
                            ReqField(title: "a", value: $v1, allowNegative: false, id: "tri-1")
                            ReqField(title: "b", value: $v2, allowNegative: false, id: "tri-2")
                            ReqField(title: "c", value: $v3, allowNegative: false, id: "tri-3")
                        case .sas:
                            ReqField(title: "b", value: $v1, allowNegative: false, id: "tri-1")
                            ReqField(title: "c", value: $v2, allowNegative: false, id: "tri-2")
                            ReqField(title: "Angle A°", value: $v3, allowNegative: false, id: "tri-3")
                        case .asa:
                            ReqField(title: "Angle A°", value: $v1, allowNegative: false, id: "tri-1")
                            ReqField(title: "Angle B°", value: $v2, allowNegative: false, id: "tri-2")
                            ReqField(title: "c", value: $v3, allowNegative: false, id: "tri-3")
                        }
                    }
                }
            }
            let t: Shop.Triangle? = {
                switch mode {
                case .sss: return Shop.triangleSSS(v1, v2, v3)
                case .sas: return Shop.triangleSAS(b: v1, c: v2, angleA: v3)
                case .asa: return Shop.triangleASA(angleA: v1, angleB: v2, c: v3)
                }
            }()
            if let t {
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "a", value: model.num(t.a)); ValueRow(title: "b", value: model.num(t.b)); ValueRow(title: "c", value: model.num(t.c))
                        ValueRow(title: "A", value: String(format: "%.4f°", t.A), id: "tri-A")
                        ValueRow(title: "B", value: String(format: "%.4f°", t.B))
                        ValueRow(title: "C", value: String(format: "%.4f°", t.C))
                        ValueRow(title: "Area", value: model.num(t.area))
                    }
                }
            } else {
                Plate { Notice(text: String(localized: "These values cannot form a triangle.", bundle: .l10n)) }
            }
        }
    }
}

// MARK: - Across corners

struct PolygonView: View {
    @State private var flats = 24.0
    @State private var sides = 6
    @State private var roundStock = 30.0
    @Environment(AppModel.self) private var model

    var body: some View {
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Chips(options: [3, 4, 6, 8], selection: $sides, label: { Text(verbatim: "\($0)") }, id: "poly-n")
                    HStack(spacing: 8) {
                        ReqField(title: sides % 2 == 0 ? "Across flats S" : "Inscribed Ø", value: $flats, allowNegative: false, id: "poly-s")
                        ReqField(title: "Bar Ø", value: $roundStock, allowNegative: false, id: "poly-bar")
                    }
                }
            }
            let e = Shop.acrossCorners(flats: flats, sides: sides)
            let side = flats * tan(.pi / Double(sides))
            Plate {
                VStack(spacing: 0) {
                    ValueRow(title: "Across corners e", value: model.num(e), emphasized: true, id: "poly-e")
                    ValueRow(title: "Side length", value: model.num(side))
                    ValueRow(title: "Largest flats from this bar", value: model.num(Shop.flatsFromCorners(roundStock, sides: sides)), id: "poly-max")
                }
            }
        }
    }
}

// MARK: - Weight

struct WeightView: View {
    @State private var shape: Shop.Shape = .round
    @State private var material: Shop.Material = .steel
    @State private var a = 50.0
    @State private var b = 30.0
    @State private var length = 100.0
    @State private var qty = 1.0
    @Environment(AppModel.self) private var model

    var body: some View {
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Chips(options: Shop.Shape.allCases, selection: $shape, label: shapeTitle, id: "w-shape")
                    Picker(selection: $material) {
                        ForEach(Shop.Material.allCases) { m in Text(materialTitle(m)).tag(m) }
                    } label: { Text("Material") }
                    .pickerStyle(.menu)
                    HStack(spacing: 8) {
                        ReqField(title: aTitle, value: $a, allowNegative: false, id: "w-a")
                        if shape == .tube || shape == .plate { ReqField(title: shape == .tube ? "ID" : "Width", value: $b, allowNegative: false, id: "w-b") }
                        ReqField(title: "Length", value: $length, allowNegative: false, id: "w-l")
                        ReqField(title: "Qty", value: $qty, allowNegative: false, id: "w-q")
                    }
                }
            }
            let kg = Shop.weight(shape, a: a, b: b, length: length, material: material)
            Plate {
                VStack(spacing: 0) {
                    ValueRow(title: "Weight each", value: String(format: "%.3f kg", kg), emphasized: true, id: "w-kg")
                    ValueRow(title: "Total", value: String(format: "%.3f kg", kg * qty))
                    ValueRow(title: "Density", value: String(format: "%.2f g/cm³", material.density))
                }
            }
        }
    }

    private var aTitle: LocalizedStringKey {
        switch shape {
        case .round: return "Ø"
        case .tube: return "OD"
        case .hex: return "Across flats"
        case .square: return "Side"
        case .plate: return "Thickness"
        }
    }

    private func shapeTitle(_ s: Shop.Shape) -> Text {
        switch s {
        case .round: return Text("Round bar")
        case .tube: return Text("Tube")
        case .hex: return Text("Hex bar")
        case .square: return Text("Square bar")
        case .plate: return Text("Plate")
        }
    }

    private func materialTitle(_ m: Shop.Material) -> LocalizedStringKey {
        switch m {
        case .steel: return "Carbon steel"
        case .stainless: return "Stainless steel"
        case .castIron: return "Cast iron"
        case .aluminum: return "Aluminium"
        case .brass: return "Brass"
        case .copper: return "Copper"
        case .titanium: return "Titanium"
        case .pom: return "POM (acetal)"
        }
    }
}

// MARK: - Speed & feed

struct SpeedView: View {
    @State private var diameter = 50.0
    @State private var vc = 120.0
    @State private var fr = 0.2
    @Environment(AppModel.self) private var model

    var body: some View {
        ToolPage {
            Plate {
                HStack(spacing: 8) {
                    ReqField(title: "Ø", value: $diameter, allowNegative: false, id: "sp-d")
                    ReqField(title: "Vc m/min", value: $vc, allowNegative: false, id: "sp-vc")
                    ReqField(title: "f mm/r", value: $fr, allowNegative: false, id: "sp-f")
                }
            }
            let n = Shop.rpm(vc: vc, diameter: diameter)
            Plate {
                VStack(spacing: 0) {
                    ValueRow(title: "Spindle speed", value: String(format: "%.0f rpm", n), emphasized: true, id: "sp-n")
                    ValueRow(title: "Feed per minute", value: String(format: "%.1f mm/min", Shop.feedPerMinute(fr, rpm: n)), id: "sp-fm")
                    ValueRow(title: "G96 / G50", value: "G96 S\(NC.plain(vc))  ·  G50 S\(Int(n.rounded()))")
                }
            }
        }
    }
}

// MARK: - Roughness

struct RoughnessView: View {
    @State private var feed = 0.15
    @State private var nose = 0.8
    @State private var target: Double? = 1.6
    @Environment(AppModel.self) private var model

    var body: some View {
        ToolPage {
            Plate {
                HStack(spacing: 8) {
                    ReqField(title: "f mm/r", value: $feed, allowNegative: false, id: "ra-f")
                    ReqField(title: "Nose R", value: $nose, allowNegative: false, id: "ra-r")
                    NumField(title: "Target Ra", value: $target, allowNegative: false, id: "ra-target")
                }
            }
            Plate {
                VStack(spacing: 0) {
                    ValueRow(title: "Theoretical Ra", value: String(format: "%.2f µm", Shop.theoreticalRa(feed: feed, nose: nose)), emphasized: true, id: "ra-ra")
                    ValueRow(title: "Theoretical Rt", value: String(format: "%.2f µm", Shop.theoreticalRt(feed: feed, nose: nose)))
                    if let target, target > 0 {
                        ValueRow(title: "Max feed for target", value: String(format: "%.3f mm/r", Shop.feedFor(ra: target, nose: nose)), id: "ra-feed")
                    }
                    Text("Geometry only; real finish also depends on the material, insert and machine.").font(.caption).foregroundStyle(Theme.sub)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4)
                }
            }
            Plate {
                VStack(spacing: 4) {
                    HStack { Text("Old grade").frame(maxWidth: .infinity, alignment: .leading); Text(verbatim: "Ra µm").frame(maxWidth: .infinity, alignment: .trailing) }
                        .font(.caption.weight(.bold)).foregroundStyle(Theme.sub)
                    ForEach(Shop.roughnessTable, id: \.grade) { row in
                        HStack {
                            Text(verbatim: row.grade).frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: NC.plain(row.ra)).frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .font(.callout.monospacedDigit())
                    }
                }
            }
        }
    }
}

// MARK: - Codes

struct CodesView: View {
    @State private var query = ""
    var body: some View {
        List {
            ForEach(CodeReference.codes.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) || codeText($0).localizedCaseInsensitiveContains(query) }, id: \.self) { c in
                HStack(alignment: .top, spacing: 12) {
                    Text(verbatim: c).font(.system(.body, design: .monospaced).weight(.bold)).foregroundStyle(Theme.accent).frame(width: 48, alignment: .leading)
                    Text(verbatim: codeText(c)).font(.subheadline).foregroundStyle(Theme.ink)
                }
            }
        }
        .searchable(text: $query)
    }

    private func codeText(_ c: String) -> String { String(localized: String.LocalizationValue("code." + c), bundle: .l10n) }
}

// MARK: - Tip numbers

struct TipNumbersView: View {
    var body: some View {
        ToolPage {
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.plate))
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r: CGFloat = 46
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(Theme.chalk), lineWidth: 2)
                // FANUC imaginary tip numbers, drawn with +X up and +Z to the right.
                let pos: [(Int, CGFloat, CGFloat)] = [(1, 1, 1), (2, -1, 1), (3, -1, -1), (4, 1, -1), (5, 1, 0), (6, 0, 1), (7, -1, 0), (8, 0, -1), (0, 0, 0), (9, 0, 0)]
                for (n, dz, dx) in pos where n != 9 {
                    let p = CGPoint(x: c.x + dz * r * 1.5, y: c.y - dx * r * 1.5)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(n == 0 ? Theme.chalkDim : Theme.tool))
                    let t = ctx.resolve(Text(verbatim: n == 0 ? "0/9" : "\(n)").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(Theme.chalk))
                    ctx.draw(t, at: CGPoint(x: p.x + dz * 16, y: p.y - dx * 16 + (n == 0 ? 18 : 0)))
                }
                let ax = ctx.resolve(Text(verbatim: "+X ↑   +Z →").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.chalkDim))
                ctx.draw(ax, at: CGPoint(x: size.width - 60, y: 16))
            }
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
            Plate {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Rear-turret view: outer turning toward the chuck is tip 3, boring toward the chuck is tip 2.").font(.subheadline).foregroundStyle(Theme.ink)
                    Text("Numbers follow FANUC's chart drawn with +X up (rear-turret view). On a front-turret lathe, confirm with your control's manual.").font(.caption).foregroundStyle(Theme.sub)
                }
            }
        }
    }
}
