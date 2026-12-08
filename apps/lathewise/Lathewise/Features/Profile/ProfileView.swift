import SwiftUI

extension ProfileError.Code {
    var message: String {
        switch self {
        case .empty: return String(localized: "Add at least one element.", bundle: .l10n)
        case .missingValue: return String(localized: "A required value is empty.", bundle: .l10n)
        case .zeroLength: return String(localized: "This element has zero length — it ends where it starts.", bundle: .l10n)
        case .radiusTooSmall: return String(localized: "R is smaller than half the distance between the arc's ends.", bundle: .l10n)
        case .needsKnownStart: return String(localized: "The previous element has no end point, so this one must be fixed on its own (diameter, face, centre, or angle through a point).", bundle: .l10n)
        case .lastNeedsEnd: return String(localized: "The last element needs an end point.", bundle: .l10n)
        case .nextMustBeIndependent: return String(localized: "This element has no end point, so the next one must be fixed on its own (diameter, face, centre, or angle through a point).", bundle: .l10n)
        case .noIntersection: return String(localized: "These two elements never meet — check the sizes.", bundle: .l10n)
        case .startNotOnElement: return String(localized: "This element does not pass through the end of the previous one — check the sizes.", bundle: .l10n)
        case .chamferNeedsLines: return String(localized: "A chamfer only works between two straight elements.", bundle: .l10n)
        case .cornerTooBig: return String(localized: "The corner R or C is too big for the elements next to it.", bundle: .l10n)
        case .noseTooBigForArc: return String(localized: "The nose radius is bigger than a concave arc — this tool cannot cut it.", bundle: .l10n)
        case .noseTooBig: return String(localized: "The nose radius is too big for this shape — a groove or step is narrower than the tool.", bundle: .l10n)
        case .tooManyElements: return String(localized: "Too many elements.", bundle: .l10n)
        case .badSettings: return String(localized: "Depth per pass, feeds and spindle speed must be greater than 0.", bundle: .l10n)
        case .stockTooSmall: return String(localized: "The part goes past the stock: make the stock Ø bigger (OD) or the drilled hole smaller (ID).", bundle: .l10n)
        }
    }
}

struct LegendLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) { configuration.icon; configuration.title }
    }
}

extension ElementKind {
    var title: LocalizedStringKey {
        switch self {
        case .point: return "Line to point"
        case .zLine: return "Diameter (along Z)"
        case .xLine: return "Face (along X)"
        case .angle: return "Taper (angle)"
        case .arcTo: return "Arc to point"
        case .arcCenter: return "Arc by centre"
        }
    }
    var icon: String {
        switch self {
        case .point: return "line.diagonal"
        case .zLine: return "arrow.left"
        case .xLine: return "arrow.up"
        case .angle: return "angle"
        case .arcTo: return "arrow.turn.up.left"
        case .arcCenter: return "circle.dashed"
        }
    }
}

extension ProfileTemplate {
    var title: LocalizedStringKey {
        switch self {
        case .stepFillet: return "Step with R and chamfers"
        case .ballEnd: return "Ball end meets diameter"
        case .taperToArc: return "Taper with R both ends"
        case .outerArcGroove: return "Outer R groove"
        case .innerArcGroove: return "Inner R ring groove"
        case .blindBoreCorner: return "Blind bore, corner R"
        case .twoArcs: return "Convex arc into concave arc"
        }
    }
}

struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var showProgram = false
    @State private var saving = false
    @State private var jobName = ""
    @State private var sharing = false

    private var job: ProfileJob { model.profileJob }

    private var solved: Result<SolvedProfile, ProfileError> {
        do { return .success(try ProfileSolver.solve(job.profile)) } catch let e as ProfileError { return .failure(e) } catch { return .failure(ProfileError(code: .missingValue)) }
    }

    private var compOn: Bool { job.cut.compensation == .manual && job.cut.noseRadius > 0 && model.store.isPro }

    private var tip: Result<[Seg], ProfileError>? {
        guard compOn, case let .success(s) = solved else { return nil }
        do { return .success(try NoseComp.tipPath(s.segments, r: job.cut.noseRadius, isInternal: job.isInternal)) }
        catch let e as ProfileError { return .failure(e) } catch { return nil }
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.s3) {
                    drawing
                    modeBar
                    startRow
                    ForEach(Array(job.profile.elements.enumerated()), id: \.element.id) { index, element in
                        ElementCard(index: index, element: binding(for: element.id), count: job.profile.elements.count,
                                    onDelete: { delete(element.id) }, onMoveUp: { move(element.id, by: -1) })
                    }
                    addButton
                    errorView
                    results
                    programSection
                    Text("Results are calculated from the numbers you enter. Check them against the drawing before cutting.")
                        .font(.caption).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(Theme.s3)
            }
            .background(Theme.bg)
            .scrollDismissesKeyboard(.interactively)
            .pageHeader("Tangent points", badge: true)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { templateMenu }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { sharing = true } label: { Image(systemName: "square.and.arrow.up") }
                        .accessibilityLabel(Text("Share"))
                        .accessibilityIdentifier("profile-share")
                }
                SettingsToolbar()
            }
            .sheet(isPresented: $sharing) { ProfileShareSheet() }
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("-UITourRing") { applyTemplate(.innerArcGroove) }
            }
            .alert(Text("Save job"), isPresented: $saving) {
                TextField(String(localized: "Name", bundle: .l10n), text: $jobName)
                Button(String(localized: "Save", bundle: .l10n)) {
                    model.saveProfileJob(named: jobName.isEmpty ? String(localized: "Profile", bundle: .l10n) : jobName)
                    Haptics.success()
                }
                Button(String(localized: "Cancel", bundle: .l10n), role: .cancel) {}
            }
        }
    }

    // MARK: Sections

    private var drawing: some View {
        let segs = (try? solved.get())?.segments ?? []
        let tipSegs = (try? tip?.get()) ?? []
        let passes = model.store.isPro && !segs.isEmpty
            ? ProfileProgram.roughPasses(path: tipSegs.isEmpty ? segs : tipSegs, isInternal: job.isInternal, settings: job.cut) : []
        return ProfileDrawing(segments: segs, tipPath: tipSegs, passes: passes, isInternal: job.isInternal, stockX: job.cut.stockX)
            .frame(height: 230)
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 12) {
                    Label { Text("Tangent point") } icon: { Circle().fill(Theme.tealOnPlate).frame(width: 6, height: 6) }
                    if !tipSegs.isEmpty {
                        Label { Text("Tool tip path") } icon: {
                            Capsule().fill(Theme.tool).frame(width: 12, height: 2)
                        }
                    }
                    Spacer()
                    if !segs.isEmpty {
                        Text(job.isInternal ? "ID" : "OD") + Text(verbatim: " · \(segs.count + 1) ") + Text("nodes")
                    }
                }
                .labelStyle(LegendLabelStyle())
                .font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.chalkDim)
                .padding(.horizontal, 12).padding(.bottom, 9)
            }
            .overlay(alignment: .top) {
                HStack(spacing: 6) {
                    Text("Profile preview").foregroundStyle(Theme.chalkDim)
                    if compOn {
                        Text(verbatim: "R\(NC.plain(job.cut.noseRadius)) · T\(NoseComp.tipNumber(isInternal: job.isInternal))")
                            .monospacedDigit().foregroundStyle(Theme.tool)
                    }
                    Spacer()
                    Text(verbatim: "mm").foregroundStyle(Theme.chalkDim)
                }
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 12).padding(.top, 9)
            }
    }

    private var modeBar: some View {
        @Bindable var model = model
        return Plate {
            VStack(alignment: .leading, spacing: Theme.s2) {
                Chips(options: [false, true], selection: $model.profileJob.isInternal,
                      label: { Text($0 ? "Bore (ID)" : "Outer (OD)") }, id: "mode")
                HStack(alignment: .bottom, spacing: Theme.s2) {
                    Toggle(isOn: Binding(get: { model.profileJob.cut.compensation != .none }, set: { on in
                        if on && !model.requirePro(.noseComp) { return }
                        if on { if model.profileJob.cut.compensation == .none { model.profileJob.cut.compensation = .manual } }
                        else { model.profileJob.cut.compensation = .none }
                    })) {
                        HStack(spacing: 6) {
                            Text("Nose radius compensation").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            if !model.store.isPro { ProBadge() }
                        }
                    }
                    .accessibilityIdentifier("comp-toggle")
                }
                if model.profileJob.cut.compensation != .none {
                    HStack(alignment: .bottom, spacing: Theme.s2) {
                        ReqField(title: "Nose R", value: $model.profileJob.cut.noseRadius, allowNegative: false, id: "nose-r")
                            .frame(maxWidth: 140)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Method").font(Theme.label).foregroundStyle(Theme.sub)
                            Chips(options: [Compensation.manual, .g4x], selection: $model.profileJob.cut.compensation,
                                  label: { $0 == .manual ? Text("Tip coordinates") : Text(verbatim: "G41/G42") }, id: "comp-method")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private var startRow: some View {
        @Bindable var model = model
        return Plate {
            VStack(alignment: .leading, spacing: Theme.s2) {
                Label("Start point", systemImage: "smallcircle.filled.circle").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                HStack(spacing: Theme.s2) {
                    ReqField(title: "X (Ø)", value: $model.profileJob.profile.startX, id: "start-x")
                    ReqField(title: "Z", value: $model.profileJob.profile.startZ, id: "start-z")
                }
            }
        }
    }

    private var addButton: some View {
        Menu {
            ForEach(ElementKind.allCases) { k in
                Button { add(k) } label: { Label(k.title, systemImage: k.icon) }
            }
        } label: {
            Label("Add element", systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 46)
                .foregroundStyle(Theme.accent)
                .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
        }
        .accessibilityIdentifier("add-element")
    }

    @ViewBuilder private var errorView: some View {
        if case let .failure(e) = solved {
            Plate { Notice(text: e.message(prefix: e.index)) }
        } else if case let .failure(e)? = tip {
            Plate { Notice(text: e.message(prefix: e.index)) }
        }
    }

    @ViewBuilder private var results: some View {
        if case let .success(s) = solved {
            let tipSegs = (try? tip?.get()) ?? []
            ResultTable(segments: s.segments, tipSegments: tipSegs)
                .onAppear { model.noteCalculation() }
        }
    }

    @ViewBuilder private var programSection: some View {
        @Bindable var model = model
        if case let .success(s) = solved {
            CutSettingsCard(cut: $model.profileJob.cut, isInternal: job.isInternal)
            HStack(spacing: Theme.s2) {
                SecondaryButton(title: "Save job", systemImage: "tray.and.arrow.down", id: "save-job") { jobName = ""; saving = true }
                PrimaryButton(title: "Generate program", systemImage: "chevron.left.forwardslash.chevron.right", id: "generate") {
                    if model.requirePro(.program) { showProgram = true; model.noteProgram() }
                }
            }
            if showProgram && model.store.isPro {
                switch Result(catching: { try ProfileProgram.build(profile: s, isInternal: job.isInternal, settings: settingsWithDialect) }) {
                case let .success(out):
                    if out.cycle == .g73 && job.cut.cycle == .auto {
                        Notice(text: String(localized: "The contour dips (not monotonic), so G73 pattern repeat is used instead of G71.", bundle: .l10n), warning: false)
                    }
                    ForEach(out.warnings, id: \.self) { w in Notice(text: warningText(w)) }
                    ProgramView(lines: out.lines)
                case let .failure(e):
                    Notice(text: (e as? ProfileError)?.message(prefix: nil) ?? e.localizedDescription)
                }
            }
        }
    }

    private var settingsWithDialect: CutSettings {
        var c = job.cut
        c.dialect = model.dialect
        if !model.store.isPro { c.compensation = .none }
        return c
    }

    private func warningText(_ key: String) -> String {
        switch key {
        case "warn.notMonotonic": return String(localized: "G71 type I needs a contour that only grows (OD) or only shrinks (ID). Use G73 for this shape.", bundle: .l10n)
        case "warn.setNoseInOffsets": return String(localized: "Enter the nose radius and tip number in the tool offset page.", bundle: .l10n)
        default: return key
        }
    }

    private var templateMenu: some View {
        Menu {
            ForEach(ProfileTemplate.allCases) { t in
                Button { applyTemplate(t) } label: { Text(t.title) }
            }
        } label: {
            Label("Templates", systemImage: "square.stack.3d.up")
        }
        .accessibilityIdentifier("templates")
    }

    // MARK: Editing

    private func binding(for id: UUID) -> Binding<Element> {
        Binding(get: { model.profileJob.profile.elements.first { $0.id == id } ?? Element(kind: .point) },
                set: { new in
                    if let i = model.profileJob.profile.elements.firstIndex(where: { $0.id == id }) { model.profileJob.profile.elements[i] = new }
                })
    }

    private func add(_ k: ElementKind) {
        let n = model.profileJob.profile.elements.count + 1
        guard model.limits.canUse(elements: n) else { model.paywall = .elements; return }
        let last = (try? solved.get())?.segments.last?.b ?? Vec(model.profileJob.profile.startZ, model.profileJob.profile.startX / 2)
        let x = last.x * 2, z = last.z
        let e: Element
        switch k {
        case .point: e = .point(x + 4, z - 10)
        case .zLine: e = .zLine(x, to: z - 10)
        case .xLine: e = .xLine(z, to: x + 10)
        case .angle: e = .angled(15, toX: x + 6)
        case .arcTo: e = .arcTo(x + 10, z - 5, r: 5, cw: false)
        case .arcCenter: e = .arcCenter(cx: x, cz: z - 5, r: 5, cw: true, toZ: z - 10)
        }
        model.profileJob.profile.elements.append(e)
        model.profileJob.template = nil
        Haptics.light()
    }

    private func delete(_ id: UUID) {
        model.profileJob.profile.elements.removeAll { $0.id == id }
        model.profileJob.template = nil
    }

    private func move(_ id: UUID, by d: Int) {
        guard let i = model.profileJob.profile.elements.firstIndex(where: { $0.id == id }) else { return }
        let j = i + d
        guard j >= 0, j < model.profileJob.profile.elements.count else { return }
        model.profileJob.profile.elements.swapAt(i, j)
    }

    private func applyTemplate(_ t: ProfileTemplate) {
        var j = ProfileJob.from(t, base: model.profileJob.cut)
        j.cut.stockX = t.stock
        if t != .innerArcGroove { j.cut.noseRadius = model.profileJob.cut.noseRadius }
        model.profileJob = j
        Haptics.success()
    }
}

extension ProfileError {
    func message(prefix index: Int?) -> String {
        guard let index else { return code.message }
        return String(format: String(localized: "Element %lld: %@", bundle: .l10n), index + 1, code.message)
    }
}

// MARK: - Element card

struct ElementCard: View {
    let index: Int
    @Binding var element: Element
    let count: Int
    let onDelete: () -> Void
    let onMoveUp: () -> Void

    var body: some View {
        Plate(padding: 12) {
            VStack(alignment: .leading, spacing: Theme.s2) {
                HStack(spacing: Theme.s2) {
                    Text(verbatim: String(format: "%02d", index + 1))
                        .font(.system(size: 14, weight: .medium, design: .monospaced)).foregroundStyle(Theme.sub)
                    Menu {
                        ForEach(ElementKind.allCases) { k in
                            Button { element.kind = k } label: { Label(k.title, systemImage: k.icon) }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(element.kind.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.sub)
                        }
                    }
                    .accessibilityIdentifier("element-\(index)-kind")
                    Spacer()
                    if index > 0 {
                        Button(action: onMoveUp) { Image(systemName: "arrow.up") }.accessibilityLabel(Text("Move up"))
                    }
                    Button(role: .destructive, action: onDelete) { Image(systemName: "trash").foregroundStyle(Theme.sub) }
                        .accessibilityLabel(Text("Delete"))
                        .accessibilityIdentifier("element-\(index)-delete")
                }
                fields
                if index < count - 1 { cornerRow }
            }
        }
    }

    @ViewBuilder private var fields: some View {
        let id = "el\(index)"
        switch element.kind {
        case .point:
            HStack(spacing: 8) {
                NumField(title: "X (Ø)", value: $element.x, allowEmpty: false, id: "\(id)-x")
                NumField(title: "Z", value: $element.z, allowEmpty: false, id: "\(id)-z")
            }
        case .zLine:
            HStack(spacing: 8) {
                NumField(title: "X (Ø)", value: $element.x, allowEmpty: false, id: "\(id)-x")
                NumField(title: "End Z", value: $element.z, placeholder: String(localized: "auto", bundle: .l10n), id: "\(id)-z")
            }
            alternateToggle
        case .xLine:
            HStack(spacing: 8) {
                NumField(title: "Z", value: $element.z, allowEmpty: false, id: "\(id)-z")
                NumField(title: "End X (Ø)", value: $element.x, placeholder: String(localized: "auto", bundle: .l10n), id: "\(id)-x")
            }
            alternateToggle
        case .angle:
            HStack(spacing: 8) {
                NumField(title: "Angle °", value: $element.angle, allowEmpty: false, id: "\(id)-a")
                NumField(title: "End X (Ø)", value: $element.x, placeholder: String(localized: "auto", bundle: .l10n), id: "\(id)-x")
                NumField(title: "End Z", value: $element.z, placeholder: String(localized: "auto", bundle: .l10n), id: "\(id)-z")
            }
            HStack(spacing: 8) {
                NumField(title: "Through X (Ø)", value: $element.thruX, placeholder: String(localized: "start", bundle: .l10n), id: "\(id)-tx")
                NumField(title: "Through Z", value: $element.thruZ, placeholder: String(localized: "start", bundle: .l10n), id: "\(id)-tz")
            }
            Text("Angle to the Z axis; positive = diameter grows toward the chuck.").font(.caption2).foregroundStyle(Theme.sub)
            alternateToggle
        case .arcTo:
            HStack(spacing: 8) {
                NumField(title: "X (Ø)", value: $element.x, allowEmpty: false, id: "\(id)-x")
                NumField(title: "Z", value: $element.z, allowEmpty: false, id: "\(id)-z")
                NumField(title: "R", value: $element.r, allowEmpty: false, allowNegative: false, id: "\(id)-r")
            }
            directionChips
        case .arcCenter:
            HStack(spacing: 8) {
                NumField(title: "Centre X (Ø)", value: $element.cx, allowEmpty: false, id: "\(id)-cx")
                NumField(title: "Centre Z", value: $element.cz, allowEmpty: false, id: "\(id)-cz")
                NumField(title: "R", value: $element.r, allowEmpty: false, allowNegative: false, id: "\(id)-r")
            }
            HStack(spacing: 8) {
                NumField(title: "End X (Ø)", value: $element.x, placeholder: String(localized: "auto", bundle: .l10n), id: "\(id)-x")
                NumField(title: "End Z", value: $element.z, placeholder: String(localized: "auto", bundle: .l10n), id: "\(id)-z")
            }
            directionChips
            alternateToggle
        }
    }

    private var directionChips: some View {
        Chips(options: [true, false], selection: $element.clockwise,
              label: { $0 ? Text("G02 clockwise") : Text("G03 counter-clockwise") }, id: "el\(index)-dir")
    }

    private var alternateToggle: some View {
        Toggle(isOn: $element.alternate) { Text("Use the other intersection").font(.footnote).foregroundStyle(Theme.sub) }
            .accessibilityIdentifier("el\(index)-alt")
    }

    private var cornerRow: some View {
        HStack(spacing: 8) {
            Chips(options: CornerKind.allCases, selection: $element.corner, label: { k in
                switch k {
                case .sharp: return Text("Sharp")
                case .round: return Text(verbatim: "R")
                case .chamfer: return Text(verbatim: "C")
                }
            }, id: "el\(index)-corner")
            if element.corner != .sharp {
                ReqField(title: element.corner == .round ? "R" : "C", value: $element.cornerSize, allowNegative: false, id: "el\(index)-corner-size")
                    .frame(width: 92)
            }
        }
    }
}

// MARK: - Results

struct ResultTable: View {
    @Environment(AppModel.self) private var model
    let segments: [Seg]
    let tipSegments: [Seg]

    var body: some View {
        Plate {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Points").font(.headline).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("X is diameter").font(.caption).foregroundStyle(Theme.sub)
                }
                header
                let nodes = [segments[0].a] + segments.map(\.b)
                ForEach(Array(nodes.enumerated()), id: \.offset) { i, n in
                    row(i, n)
                }
                if !tipSegments.isEmpty {
                    Divider().padding(.vertical, 4)
                    Text("Tool tip path (program these)").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.tool)
                    let tn = [tipSegments[0].a] + tipSegments.map(\.b)
                    ForEach(Array(tn.enumerated()), id: \.offset) { i, n in
                        HStack {
                            Text(verbatim: "P\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(Theme.sub).frame(width: 34, alignment: .leading)
                            Text(verbatim: model.num(n.x * 2)).frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: model.num(n.z)).frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: i == 0 ? "—" : pathWord(tipSegments[i - 1]))
                                .foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .font(.system(.callout, design: .monospaced))
                        .accessibilityIdentifier("tip-\(i + 1)")
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("results")
    }

    private func pathWord(_ s: Seg) -> String {
        s.kind == .line ? "G01" : "\(s.cw ? "G02" : "G03") R\(model.num(s.r))"
    }

    private var header: some View {
        HStack {
            Text(verbatim: "#").frame(width: 34, alignment: .leading)
            Text(verbatim: "X").frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: "Z").frame(maxWidth: .infinity, alignment: .leading)
            Text("Path").frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.caption.weight(.bold)).foregroundStyle(Theme.sub)
    }

    private func row(_ i: Int, _ n: Vec) -> some View {
        HStack {
            Text(verbatim: "\(i + 1)").font(.caption.weight(.heavy)).foregroundStyle(Theme.accent).frame(width: 34, alignment: .leading)
            Text(verbatim: model.num(n.x * 2)).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("node-\(i + 1)-x")
            Text(verbatim: model.num(n.z)).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("node-\(i + 1)-z")
            Text(verbatim: i == 0 ? "—" : pathWord(segments[i - 1]))
                .foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .font(.system(.callout, design: .monospaced))
        .foregroundStyle(Theme.ink)
    }
}

// MARK: - Cutting settings

struct CutSettingsCard: View {
    @Environment(AppModel.self) private var model
    @Binding var cut: CutSettings
    let isInternal: Bool
    @State private var open = false

    var body: some View {
        Plate {
            DisclosureGroup(isExpanded: $open) {
                VStack(spacing: Theme.s2) {
                    Chips(options: RoughCycle.allCases, selection: $cut.cycle, label: { c in
                        c == .auto ? Text("Auto") : Text(verbatim: c.rawValue.uppercased())
                    }, id: "cycle")
                    HStack(spacing: 8) {
                        ReqField(title: isInternal ? "Hole Ø" : "Stock Ø", value: $cut.stockX, allowNegative: false, id: "stock")
                        ReqField(title: "Depth/pass", value: $cut.roughDepth, allowNegative: false, id: "depth")
                        ReqField(title: "Retract", value: $cut.retract, allowNegative: false, id: "retract")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Allow. X (Ø)", value: $cut.allowanceX, allowNegative: false, id: "allow-x")
                        ReqField(title: "Allow. Z", value: $cut.allowanceZ, id: "allow-z")
                        ReqField(title: "Safe Z", value: $cut.safeZ, id: "safe-z")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Rough F", value: $cut.roughFeed, allowNegative: false, id: "rough-f")
                        ReqField(title: "Finish F", value: $cut.finishFeed, allowNegative: false, id: "finish-f")
                        ReqField(title: "S rpm", value: $cut.spindle, allowNegative: false, id: "rpm")
                    }
                    Stepper(value: $cut.tool, in: 1...20) { Text(verbatim: String(format: "T%02d%02d", cut.tool, cut.tool)).font(.callout.monospacedDigit()) }
                }
                .padding(.top, Theme.s2)
            } label: {
                HStack {
                    Text("Cutting data").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(verbatim: "\(model.dialect.displayName) · Ø\(NC.plain(cut.stockX)) · \(NC.plain(cut.roughDepth))")
                        .font(.caption.monospacedDigit()).foregroundStyle(Theme.sub)
                }
            }
            .accessibilityIdentifier("cut-settings")
        }
    }
}
