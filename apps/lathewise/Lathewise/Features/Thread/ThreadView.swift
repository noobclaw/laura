import SwiftUI

extension ThreadFamily {
    var title: LocalizedStringKey {
        switch self {
        case .metric: return "Metric"
        case .unified: return "UNC / UNF"
        case .bspParallel: return "G (55° parallel)"
        case .bspTaper: return "R / Rc (55° taper)"
        case .npt: return "NPT"
        case .trapezoidal: return "Trapezoidal Tr"
        case .custom60: return "Custom 60°"
        }
    }
}

struct ThreadView: View {
    @Environment(AppModel.self) private var model
    @State private var showProgram = false

    private var job: ThreadJob { model.threadJob }

    /// Size names for the chosen family.
    private var sizes: [String] {
        switch job.family {
        case .metric: return MetricTable.rows.map(\.name)
        case .unified: return UnifiedTable.sizes.map(\.name)
        case .bspParallel, .bspTaper: return PipeTable.bsp.map(\.name)
        case .npt: return PipeTable.npt.map(\.name)
        case .trapezoidal: return ["Tr10×2", "Tr12×3", "Tr14×3", "Tr16×4", "Tr18×4", "Tr20×4", "Tr22×5", "Tr24×5", "Tr26×5", "Tr28×5",
                                   "Tr30×6", "Tr32×6", "Tr36×6", "Tr40×7", "Tr44×7", "Tr48×8", "Tr50×8", "Tr52×8", "Tr60×9", "Tr70×10", "Tr80×10"]
        case .custom60: return []
        }
    }

    var spec: ThreadSpec {
        switch job.family {
        case .metric:
            if let r = MetricTable.rows.first(where: { $0.name == job.sizeName }) { return .metric(d: r.d, p: r.p, name: r.name) }
            return .metric(d: 20, p: 2.5, name: "M20")
        case .unified:
            return .unified(UnifiedTable.sizes.first { $0.name == job.sizeName } ?? UnifiedTable.sizes[10])
        case .bspParallel:
            return .bsp(PipeTable.bsp.first { $0.name == job.sizeName } ?? PipeTable.bsp[4], taper: false)
        case .bspTaper:
            return .bsp(PipeTable.bsp.first { $0.name == job.sizeName } ?? PipeTable.bsp[4], taper: true)
        case .npt:
            return .npt(PipeTable.npt.first { $0.name == job.sizeName } ?? PipeTable.npt[3])
        case .trapezoidal:
            let parts = job.sizeName.dropFirst(2).split(separator: "×").compactMap { Double($0) }
            return parts.count == 2 ? .trapezoidal(d: parts[0], p: parts[1]) : .trapezoidal(d: 20, p: 4)
        case .custom60:
            var s = ThreadSpec.metric(d: job.customD, p: job.customP)
            s.family = .custom60
            s.name = "Ø\(NC.plain(job.customD))×P\(NC.plain(job.customP))"
            return s
        }
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Plate {
                        VStack(alignment: .leading, spacing: Theme.s2) {
                            Chips(options: ThreadFamily.allCases, selection: Binding(get: { job.family }, set: { f in
                                model.threadJob.family = f
                                model.threadJob.sizeName = defaultSize(f)
                                if f == .npt { model.threadJob.cut.isInternal = false }
                            }), label: { Text($0.title) }, id: "family")
                            if job.family == .custom60 {
                                HStack(spacing: 8) {
                                    ReqField(title: "Major Ø", value: $model.threadJob.customD, allowNegative: false, id: "custom-d")
                                    ReqField(title: "Pitch", value: $model.threadJob.customP, allowNegative: false, id: "custom-p")
                                }
                            } else {
                                Picker(selection: $model.threadJob.sizeName) {
                                    ForEach(sizes, id: \.self) { Text(verbatim: $0).tag($0) }
                                } label: { Text("Size") }
                                .pickerStyle(.menu)
                                .accessibilityIdentifier("size")
                            }
                            Chips(options: [false, true], selection: $model.threadJob.cut.isInternal, label: { $0 ? Text("Internal") : Text("External") }, id: "int-ext")
                                .disabled(job.family == .npt)
                        }
                    }
                    basics
                    tolerance
                    cutting
                    PrimaryButton(title: "Generate program", systemImage: "chevron.left.forwardslash.chevron.right", id: "thread-generate") {
                        if model.requirePro(.program) { showProgram = true; model.noteProgram() }
                    }
                    if showProgram && model.store.isPro {
                        if depth <= 0 || job.cut.length <= 0 {
                            Notice(text: String(localized: "Thread depth and length must be greater than 0.", bundle: .l10n))
                        } else if ThreadProgram.supported(spec, isInternal: job.cut.isInternal) {
                            ProgramView(lines: ThreadProgram.build(spec: spec, cut: job.cut, dialect: model.dialect, tool: 3, spindle: 500,
                                                                   retreatX: 100, retreatZ: 100))
                        } else {
                            Notice(text: String(localized: "Internal NPT is not supported yet: its hand-tight length table is not in the app.", bundle: .l10n))
                        }
                    }
                    Button { model.saveThreadJob(named: spec.name); Haptics.success() } label: {
                        Label("Save job", systemImage: "tray.and.arrow.down").font(.subheadline.weight(.semibold))
                    }
                    .accessibilityIdentifier("thread-save")
                }
                .padding(Theme.s3)
            }
            .background(Theme.bg)
            .scrollDismissesKeyboard(.interactively)
            .pageHeader("Threads")
            .toolbar { SettingsToolbar() }
        }
    }

    private func defaultSize(_ f: ThreadFamily) -> String {
        switch f {
        case .metric: return "M20"
        case .unified: return "1/2-13"
        case .bspParallel, .bspTaper, .npt: return "1/2"
        case .trapezoidal: return "Tr20×4"
        case .custom60: return ""
        }
    }

    private var depth: Double { job.cut.depthOverride ?? (job.cut.isInternal ? spec.depthInternal : spec.depthExternal) }

    /// Limits for the readouts (metric, Pro).
    private var shownLimits: Limits? {
        guard job.family == .metric, model.store.isPro else { return nil }
        let cls = job.cut.isInternal == job.tolerance.isInternal ? job.tolerance : (job.cut.isInternal ? .H6 : .g6)
        return MetricTolerance.limits(d: spec.major, p: spec.pitch, cls: cls)
    }

    private var basics: some View {
        let lim = shownLimits
        return VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: spec.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.chalk)
                        .accessibilityIdentifier("thread-name")
                    Text(verbatim: "\(spec.family.flankAngle)° · P \(model.num(spec.pitch))" + (spec.family == .unified || spec.family.isTaper || spec.family == .bspParallel ? " · \(NC.plain(25.4 / spec.pitch)) TPI" : ""))
                        .font(.system(size: 12, design: .monospaced)).foregroundStyle(Theme.chalkDim)
                }
                Spacer()
                ThreadDrawing(spec: spec, isInternal: job.cut.isInternal, compact: true).frame(width: 130, height: 40)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(Theme.plate)
            readout(LocalizedStringKey("Major Ø"), spec.major, lim?.majorMax, lim?.majorMin, id: "thread-major")
            Divider().overlay(Theme.hairline).padding(.leading, 16)
            readout(LocalizedStringKey("Pitch Ø"), spec.pitchDia, lim?.pitchMax, lim?.pitchMin, id: "thread-pitch")
            Divider().overlay(Theme.hairline).padding(.leading, 16)
            readout(job.cut.isInternal ? "Minor Ø (D1)" : "Minor Ø (d3)", job.cut.isInternal ? spec.minorInternal : spec.minorExternal,
                    lim?.minorMax, lim?.minorMin, id: "thread-minor")
            VStack(alignment: .leading, spacing: 2) {
                ValueRow(title: "Thread depth (radius)", value: model.num(depth), id: "thread-depth")
                ValueRow(title: job.cut.isInternal ? "Program to major Ø" : "Program to minor Ø",
                         value: model.num(job.cut.isInternal ? spec.minorInternal + 2 * depth : spec.major - 2 * depth),
                         emphasized: true, id: "thread-target")
                if job.cut.isInternal {
                    ValueRow(title: "Drill / bore before threading", value: model.num(spec.minorInternal), id: "thread-hole")
                } else {
                    ValueRow(title: "Turn OD before threading", value: model.num(spec.major - 0.1 * spec.pitch), id: "thread-od")
                }
                if let l = spec.taperLength {
                    ValueRow(title: spec.family == .npt ? "Effective length L2" : "Gauge length", value: model.num(l))
                    Text("Taper 1:16 on the diameter").font(.caption).foregroundStyle(Theme.sub)
                }
                if let ac = spec.extra["ac"] {
                    ValueRow(title: "Crest clearance ac", value: model.num(ac))
                    ValueRow(title: "Nut major Ø D4", value: model.num(spec.extra["D4"] ?? 0))
                    ValueRow(title: "Tool tip width", value: model.num(spec.extra["tipWidth"] ?? 0), emphasized: true)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Theme.field)
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
    }

    /// Big readout: basic size on the right, tolerance limits under the title when known.
    private func readout(_ title: LocalizedStringKey, _ value: Double, _ hi: Double?, _ lo: Double?, id: String) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                if let hi, let lo {
                    (Text("Upper") + Text(verbatim: " \(model.num(hi))   ") + Text("Lower") + Text(verbatim: " \(model.num(lo))"))
                        .font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.sub)
                        .accessibilityIdentifier("limits-row")
                } else {
                    Text("Basic size").font(.system(size: 11)).foregroundStyle(Theme.sub)
                }
            }
            Spacer(minLength: 8)
            Text(verbatim: model.num(value))
                .font(.system(size: 29, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier(id)
        }
        .padding(.horizontal, 16).frame(minHeight: 64)
    }

    @ViewBuilder private var tolerance: some View {
        @Bindable var model = model
        if job.family == .metric {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    HStack {
                        Text("Tolerance limits").font(.headline).foregroundStyle(Theme.ink)
                        if !model.store.isPro { ProBadge() }
                    }
                    Chips(options: job.cut.isInternal ? [ToleranceClass.H6, .G6] : [.g6, .h6], selection: Binding(get: {
                        job.cut.isInternal == job.tolerance.isInternal ? job.tolerance : (job.cut.isInternal ? .H6 : .g6)
                    }, set: { model.threadJob.tolerance = $0 }), label: { Text(verbatim: $0.rawValue) }, id: "tolerance")
                    if model.store.isPro {
                        if shownLimits != nil {
                            Text("Limits are shown under each diameter above.").font(.caption).foregroundStyle(Theme.sub)
                            Text("ISO 965-2 / GB/T 197 values (ASME B1.13M table).").font(.caption2).foregroundStyle(Theme.sub)
                        } else {
                            Notice(text: String(localized: "Tolerance data for this size is not in the app yet. Basic sizes above are exact.", bundle: .l10n), warning: false)
                        }
                    } else {
                        Button { model.paywall = .tolerance } label: {
                            Label("Show upper and lower limits", systemImage: "lock").font(.subheadline.weight(.semibold))
                        }
                        .accessibilityIdentifier("tolerance-unlock")
                    }
                }
            }
        }
    }

    private func limitsRow(_ title: LocalizedStringKey, _ hi: Double?, _ lo: Double?) -> some View {
        HStack {
            Text(title).font(.subheadline).foregroundStyle(Theme.sub)
            Spacer()
            Text(verbatim: hi.map { model.num($0) } ?? "—").font(Theme.number(17)).foregroundStyle(Theme.ink)
            Text(verbatim: "/").foregroundStyle(Theme.sub)
            Text(verbatim: lo.map { model.num($0) } ?? "—").font(Theme.number(17)).foregroundStyle(Theme.ink)
        }
        .accessibilityIdentifier("limits-row")
    }

    private var cutting: some View {
        @Bindable var model = model
        let passes = Infeed.plan(depth: depth, pitch: spec.pitch, firstMax: job.cut.firstMax)
        return Plate {
            VStack(alignment: .leading, spacing: Theme.s2) {
                Text("Cutting").font(.headline).foregroundStyle(Theme.ink)
                HStack(spacing: 8) {
                    ReqField(title: "Start Z", value: $model.threadJob.cut.startZ, id: "th-z0")
                    ReqField(title: "Length", value: $model.threadJob.cut.length, allowNegative: false, id: "th-len")
                    Stepper(value: $model.threadJob.cut.starts, in: 1...8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Starts").font(Theme.label).foregroundStyle(Theme.sub)
                            Text(verbatim: "\(job.cut.starts)").font(Theme.number(19))
                        }
                    }
                }
                HStack(spacing: 8) {
                    ReqField(title: "Lead-in δ1", value: $model.threadJob.cut.leadIn, allowNegative: false, id: "th-in")
                    ReqField(title: "Run-out δ2", value: $model.threadJob.cut.runOut, allowNegative: false, id: "th-out")
                    NumField(title: "Depth", value: $model.threadJob.cut.depthOverride, placeholder: NC.plain(job.cut.isInternal ? spec.depthInternal : spec.depthExternal), allowNegative: false, id: "th-depth")
                }
                Chips(options: [false, true], selection: $model.threadJob.cut.useG76, label: { $0 ? Text(verbatim: "G76") : Text(verbatim: "G92") }, id: "th-cycle")
                if !job.cut.useG76 {
                    Toggle(isOn: $model.threadJob.cut.springPass) { Text("Spring pass").font(.subheadline) }
                }
                if model.store.isPro {
                    NumField(title: "1st pass max (radius)", value: $model.threadJob.cut.firstMax,
                             placeholder: NC.plain(Infeed.defaultFirstMax(pitch: spec.pitch)), allowNegative: false, id: "th-first")
                    Text("Infeed (radius, cumulative)").font(.caption.weight(.bold)).foregroundStyle(Theme.sub)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(passes.enumerated()), id: \.offset) { i, c in
                                VStack(spacing: 2) {
                                    Text(verbatim: "\(i + 1)").font(.caption2.weight(.bold)).foregroundStyle(Theme.sub)
                                    Text(verbatim: NC.plain(c)).font(.callout.monospacedDigit()).foregroundStyle(Theme.ink)
                                }
                                .padding(6).background(Theme.raised, in: RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }
                    .accessibilityIdentifier("infeed")
                }
            }
        }
    }
}

/// Profile sketch of one thread form with the depth marked.
struct ThreadDrawing: View {
    let spec: ThreadSpec
    let isInternal: Bool
    var compact = false

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.plate))
            let teeth = compact ? 3 : 4
            let w = Double(size.width) - (compact ? 0 : 40)
            let pitchW = w / Double(teeth)
            let h = Double(size.height) * 0.5
            let top = Double(size.height) * 0.25
            let half = Double(spec.family.flankAngle) / 2 * .pi / 180
            let flank = min(h * tan(half), pitchW * 0.45)
            var p = Path()
            var x = compact ? 0.0 : 20.0
            p.move(to: CGPoint(x: x, y: top + h))
            for _ in 0..<teeth {
                let flat = (pitchW - 2 * flank) / 2
                p.addLine(to: CGPoint(x: x + flat / 2, y: top + h))
                p.addLine(to: CGPoint(x: x + flat / 2 + flank, y: top))
                p.addLine(to: CGPoint(x: x + flat / 2 + flank + flat, y: top))
                p.addLine(to: CGPoint(x: x + flat / 2 + 2 * flank + flat, y: top + h))
                p.addLine(to: CGPoint(x: x + pitchW, y: top + h))
                x += pitchW
            }
            ctx.stroke(p, with: .color(Theme.chalk), lineWidth: compact ? 1.6 : 2)
            if compact { return }
            var dim = Path()
            dim.move(to: CGPoint(x: 12, y: top)); dim.addLine(to: CGPoint(x: 12, y: top + h))
            ctx.stroke(dim, with: .color(Theme.tool), lineWidth: 1.2)
            let label = ctx.resolve(Text(verbatim: "\(spec.family.flankAngle)°  P\(NC.plain(spec.pitch))").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Theme.tealOnPlate))
            ctx.draw(label, at: CGPoint(x: size.width / 2, y: 14))
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
        .accessibilityHidden(true)
    }
}
