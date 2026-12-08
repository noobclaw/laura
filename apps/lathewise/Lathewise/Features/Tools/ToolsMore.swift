import SwiftUI

// Worm, dovetail, knurling, oil groove, deep-hole drilling, ISO fits.

private struct ProgramGate: View {
    @Environment(AppModel.self) private var model
    let id: String
    var body: some View {
        PrimaryButton(title: "Generate program", systemImage: "lock", id: id) { model.paywall = .program }
    }
}

// MARK: - Worm

struct WormView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let w = model.worm
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Text("Axial module worm, 20° (40° included), ha = m, c = 0.2m").font(.caption).foregroundStyle(Theme.sub)
                    HStack(spacing: 8) {
                        ReqField(title: "Module m", value: $model.worm.module, allowNegative: false, id: "worm-m")
                        ReqField(title: "Pitch Ø d1", value: $model.worm.pitchDiameter, allowNegative: false, id: "worm-d1")
                        Stepper(value: $model.worm.starts, in: 1...6) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Starts").font(Theme.label).foregroundStyle(Theme.sub)
                                Text(verbatim: "\(w.starts)").font(Theme.number(19))
                            }
                        }
                        .accessibilityIdentifier("worm-starts")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Start Z", value: $model.worm.startZ, id: "worm-z")
                        ReqField(title: "Length", value: $model.worm.length, allowNegative: false, id: "worm-len")
                        ReqField(title: "Tool tip width", value: $model.worm.toolTip, allowNegative: false, id: "worm-tool")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Lead-in δ1", value: $model.worm.leadIn, allowNegative: false, id: "worm-in")
                        ReqField(title: "Run-out δ2", value: $model.worm.runOut, allowNegative: false, id: "worm-out")
                        ReqField(title: "Depth per pass", value: $model.worm.macroStep, allowNegative: false, id: "worm-step")
                    }
                }
            }
            switch Result(catching: { try WormCalc.solve(w) }) {
            case let .success(r):
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "Axial pitch πm", value: model.num(r.axialPitch), id: "worm-px")
                        ValueRow(title: "Lead", value: model.num(r.lead), id: "worm-lead")
                        ValueRow(title: "Tip Ø da1", value: model.num(r.tipDiameter), emphasized: true, id: "worm-da")
                        ValueRow(title: "Root Ø df1", value: model.num(r.rootDiameter), id: "worm-df")
                        ValueRow(title: "Tooth depth 2.2m", value: model.num(r.depth), id: "worm-h")
                        ValueRow(title: "Tooth thickness (pitch line)", value: model.num(r.thickness), id: "worm-s")
                        ValueRow(title: "Top land", value: model.num(r.topLand), id: "worm-top")
                        ValueRow(title: "Root space (max tool tip)", value: model.num(r.rootSpace), id: "worm-root")
                        ValueRow(title: "Lead angle γ", value: String(format: "%.4f°", r.leadAngle), id: "worm-gamma")
                        ValueRow(title: "Normal thickness (caliper)", value: model.num(r.normalThickness), id: "worm-sn")
                        ValueRow(title: "Caliper height", value: model.num(r.normalHeight), id: "worm-ha")
                    }
                }
                if model.store.isPro {
                    switch Result(catching: { try WormCalc.program(w, dialect: model.dialect) }) {
                    case let .success(lines):
                        ProgramView(lines: lines, title: model.dialect.supportsMacroB ? "Macro (B), left-right cutting" : "Left-right cutting (G92)",
                                    name: "WORM M\(NC.plain(w.module))")
                    case let .failure(e):
                        Plate { Notice(text: (e as? WormCalc.Failure) == .toolTooWide
                            ? String(localized: "The tool tip is wider than the root space — use a narrower tool.", bundle: .l10n)
                            : String(localized: "Check the values.", bundle: .l10n)) }
                    }
                } else {
                    ProgramGate(id: "worm-unlock")
                }
            case .failure:
                Plate { Notice(text: String(localized: "Check the values: the pitch Ø must be larger than 2.4 × module.", bundle: .l10n)) }
            }
        }
    }
}

// MARK: - Dovetail

struct DovetailView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let d = model.dovetail
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Chips(options: [false, true], selection: $model.dovetail.isInternal, label: { $0 ? Text("Bore (ID)") : Text("Outer (OD)") }, id: "dt-mode")
                    HStack(spacing: 8) {
                        ReqField(title: "Surface Ø", value: $model.dovetail.surfaceD, allowNegative: false, id: "dt-d")
                        ReqField(title: "Depth", value: $model.dovetail.depth, allowNegative: false, id: "dt-h")
                        ReqField(title: "Angle α°", value: $model.dovetail.angle, allowNegative: false, id: "dt-a")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Opening width", value: $model.dovetail.topWidth, allowNegative: false, id: "dt-b")
                        ReqField(title: "Right edge Z", value: $model.dovetail.zRight, id: "dt-z")
                        ReqField(title: "Tool tip width", value: $model.dovetail.tool, allowNegative: false, id: "dt-tool")
                    }
                    Text("α is measured between the flank and the groove bottom. Tool reference: left tip corner.")
                        .font(.caption).foregroundStyle(Theme.sub)
                }
            }
            switch Result(catching: { try DovetailCalc.solve(d) }) {
            case let .success(r):
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "Bottom width", value: model.num(r.bottomWidth), emphasized: true, id: "dt-bw")
                        ValueRow(title: "Bottom Ø", value: model.num(r.bottomD), id: "dt-bd")
                        ValueRow(title: "Undercut per side", value: model.num(r.undercut), id: "dt-u")
                        ValueRow(title: "Left bottom corner Z", value: model.num(r.zLeftBottom), id: "dt-zl")
                        ValueRow(title: "Right bottom corner Z", value: model.num(r.zRightBottom), id: "dt-zr")
                    }
                }
                if model.store.isPro {
                    switch Result(catching: { try DovetailCalc.program(d, dialect: model.dialect) }) {
                    case let .success(lines): ProgramView(lines: lines, name: "DOVETAIL")
                    case let .failure(e):
                        Plate { Notice(text: dovetailError(e)) }
                    }
                } else {
                    ProgramGate(id: "dt-unlock")
                }
            case .failure:
                Plate { Notice(text: String(localized: "Check the values.", bundle: .l10n)) }
            }
        }
    }

    private func dovetailError(_ e: Error) -> String {
        switch e as? DovetailCalc.Failure {
        case .toolWiderThanOpening?: return String(localized: "The tool is wider than the opening — it cannot enter the groove.", bundle: .l10n)
        case .toolNeckTooThin?: return String(localized: "The tool is too narrow for this undercut: its neck would be under 0.5 mm.", bundle: .l10n)
        default: return String(localized: "Check the values.", bundle: .l10n)
        }
    }
}

// MARK: - Knurling

struct KnurlView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let k = model.knurl
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Text("Module m (GB/T 6403.3)").font(Theme.label).foregroundStyle(Theme.sub)
                    Chips(options: KnurlCalc.modules, selection: $model.knurl.module, label: { Text(verbatim: "m" + NC.plain($0)) }, id: "kn-m")
                    HStack(spacing: 8) {
                        ReqField(title: "Finished Ø", value: $model.knurl.diameter, allowNegative: false, id: "kn-d")
                        ReqField(title: "Length", value: $model.knurl.length, allowNegative: false, id: "kn-len")
                        ReqField(title: "Start Z", value: $model.knurl.startZ, id: "kn-z")
                    }
                }
            }
            if let r = KnurlCalc.solve(k) {
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "Pitch P = πm", value: model.num(r.pitch), id: "kn-p")
                        ValueRow(title: "Pattern depth h", value: model.num(r.height), id: "kn-h")
                        ValueRow(title: "Blank Ø (turn first)", value: model.num(r.blankLow) + " – " + model.num(r.blankHigh), id: "kn-range")
                        ValueRow(title: "Suggested blank Ø", value: model.num(r.suggestedBlank), emphasized: true, id: "kn-blank")
                        ValueRow(title: "Teeth around", value: r.suggestedTeeth.map { "\($0)" } ?? "—", id: "kn-z")
                    }
                }
                if r.suggestedTeeth == nil {
                    Plate { Notice(text: String(localized: "No whole number of teeth fits this range: the middle of the range is shown. Try the next module.", bundle: .l10n)) }
                }
                Text("A blank that holds a whole number of teeth stops the pattern from double-tracking. Knurling raises the surface: the blank is turned 0.8m–1.6m under size (shop practice); confirm with a trial.")
                    .font(.caption).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
                if model.store.isPro {
                    ProgramView(lines: KnurlCalc.program(k, blank: r.suggestedBlank, dialect: model.dialect), name: "KNURL")
                } else {
                    ProgramGate(id: "kn-unlock")
                }
            } else {
                Plate { Notice(text: String(localized: "Check the values.", bundle: .l10n)) }
            }
        }
    }
}

// MARK: - Figure-8 oil groove

struct OilGrooveView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let o = model.oilGroove
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    HStack(spacing: 8) {
                        ReqField(title: "Bore Ø", value: $model.oilGroove.boreD, allowNegative: false, id: "oil-d")
                        ReqField(title: "Groove depth", value: $model.oilGroove.depth, allowNegative: false, id: "oil-t")
                        ReqField(title: "Depth per pass", value: $model.oilGroove.passDepth, allowNegative: false, id: "oil-pass")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Groove length", value: $model.oilGroove.length, allowNegative: false, id: "oil-len")
                        ReqField(title: "Lead", value: $model.oilGroove.lead, allowNegative: false, id: "oil-lead")
                        ReqField(title: "Start Z", value: $model.oilGroove.startZ, id: "oil-z")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "Lead-in δ1", value: $model.oilGroove.leadIn, allowNegative: false, id: "oil-in")
                        ReqField(title: "S", value: $model.oilGroove.spindle, allowNegative: false, id: "oil-s")
                    }
                    Text("G32 runs in and straight back out at the same lead; on the way back the helix turns the other way, so the two grooves cross in an 8.")
                        .font(.caption).foregroundStyle(Theme.sub)
                }
            }
            let passes = OilGrooveCalc.passes(o)
            Plate {
                VStack(spacing: 0) {
                    ValueRow(title: "Passes", value: "\(passes.count)", id: "oil-n")
                    ValueRow(title: "Bottom Ø", value: model.num(o.boreD + 2 * o.depth), emphasized: true, id: "oil-bottom")
                    ValueRow(title: "Turns over the length", value: String(format: "%.2f", o.lead > 0 ? o.length / o.lead : 0), id: "oil-turns")
                }
            }
            if model.store.isPro {
                switch Result(catching: { try OilGrooveCalc.program(o, dialect: model.dialect) }) {
                case let .success(lines): ProgramView(lines: lines, name: "OIL GROOVE")
                case .failure: Plate { Notice(text: String(localized: "Check the values.", bundle: .l10n)) }
                }
            } else {
                ProgramGate(id: "oil-unlock")
            }
        }
    }
}

// MARK: - Deep-hole drilling

struct DrillView: View {
    @Environment(AppModel.self) private var model
    @State private var deep = true
    var body: some View {
        @Bindable var model = model
        let d = model.drill
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    HStack(spacing: 8) {
                        ReqField(title: "Drill Ø", value: $model.drill.diameter, allowNegative: false, id: "dr-d")
                        ReqField(title: "Full-Ø depth", value: $model.drill.depth, allowNegative: false, id: "dr-depth")
                        ReqField(title: "Point angle°", value: $model.drill.pointAngle, allowNegative: false, id: "dr-angle")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "First peck", value: $model.drill.peck, allowNegative: false, id: "dr-peck")
                        ReqField(title: "Min peck", value: $model.drill.minPeck, allowNegative: false, id: "dr-min")
                        ReqField(title: "Shrink ×", value: $model.drill.shrink, allowNegative: false, id: "dr-shrink")
                    }
                    HStack(spacing: 8) {
                        ReqField(title: "F", value: $model.drill.feed, allowNegative: false, id: "dr-f")
                        ReqField(title: "S", value: $model.drill.spindle, allowNegative: false, id: "dr-s")
                        ReqField(title: "Re-entry gap", value: $model.drill.clearance, allowNegative: false, id: "dr-gap")
                    }
                    Chips(options: [true, false], selection: $deep, label: { $0 ? Text("Full retract (deep holes)") : Text("G74 chip-break") }, id: "dr-mode")
                }
            }
            switch Result(catching: { try DrillCalc.solve(d) }) {
            case let .success(r):
                Plate {
                    VStack(spacing: 0) {
                        ValueRow(title: "Point length", value: model.num(r.tipLength), id: "dr-tip")
                        ValueRow(title: "Program Z (drill tip)", value: model.num(r.zEnd), emphasized: true, id: "dr-z")
                        ValueRow(title: "Pecks", value: "\(r.pecks.count)", id: "dr-n")
                        ValueRow(title: "Depth / Ø", value: String(format: "%.1f × D", d.depth / d.diameter), id: "dr-ratio")
                    }
                }
                if model.store.isPro {
                    if let lines = try? (deep ? DrillCalc.deep(d, dialect: model.dialect) : DrillCalc.g74(d, dialect: model.dialect)) {
                        ProgramView(lines: lines, title: deep && model.dialect.supportsMacroB ? "Macro (B)" : "Program", name: "DRILL")
                    }
                } else {
                    ProgramGate(id: "dr-unlock")
                }
            case .failure:
                Plate { Notice(text: String(localized: "Check the values.", bundle: .l10n)) }
            }
        }
    }
}

// MARK: - ISO fits

struct FitsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let f = model.fits
        ToolPage {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    ReqField(title: "Nominal size (mm)", value: $model.fits.size, allowNegative: false, id: "fit-size")
                    HStack(spacing: Theme.s2) {
                        classPicker(title: "Hole", options: FitsData.holes, selection: $model.fits.hole, id: "fit-hole")
                        classPicker(title: "Shaft", options: FitsData.shafts, selection: $model.fits.shaft, id: "fit-shaft")
                    }
                    Text("Common fits").font(Theme.label).foregroundStyle(Theme.sub)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(Fits.common.enumerated()), id: \.offset) { _, pair in
                                let on = f.hole == pair.0 && f.shaft == pair.1
                                Button { model.fits.hole = pair.0; model.fits.shaft = pair.1; Haptics.select() } label: {
                                    Text(verbatim: "\(pair.0)/\(pair.1)").font(.subheadline.weight(.semibold).monospacedDigit())
                                        .padding(.horizontal, 12).frame(minHeight: 34)
                                        .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                                        .background(on ? Theme.accent : Theme.field, in: Capsule())
                                        .overlay(Capsule().stroke(on ? Color.clear : Theme.hairline, lineWidth: 1))
                                }
                                .buttonStyle(PressStyle())
                                .accessibilityIdentifier("fit-\(pair.0)-\(pair.1)")
                            }
                        }
                    }
                }
            }
            if let r = Fits.fit(f) {
                Plate {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "Ø\(NC.plain(f.size)) \(f.hole)").font(.headline).foregroundStyle(Theme.ink)
                        ValueRow(title: "Upper / lower (µm)", value: dev(r.hole.upper) + " / " + dev(r.hole.lower), id: "fit-hole-dev")
                        ValueRow(title: "Max Ø", value: model.num(r.hole.max), emphasized: true, id: "fit-hole-max")
                        ValueRow(title: "Min Ø", value: model.num(r.hole.min), emphasized: true, id: "fit-hole-min")
                    }
                }
                Plate {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "Ø\(NC.plain(f.size)) \(f.shaft)").font(.headline).foregroundStyle(Theme.ink)
                        ValueRow(title: "Upper / lower (µm)", value: dev(r.shaft.upper) + " / " + dev(r.shaft.lower), id: "fit-shaft-dev")
                        ValueRow(title: "Max Ø", value: model.num(r.shaft.max), emphasized: true, id: "fit-shaft-max")
                        ValueRow(title: "Min Ø", value: model.num(r.shaft.min), emphasized: true, id: "fit-shaft-min")
                    }
                }
                Plate {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(kindText(r.kind)).font(.headline).foregroundStyle(Theme.accent).accessibilityIdentifier("fit-kind")
                        if r.maxClearance > 0 { ValueRow(title: "Max clearance", value: model.num(r.maxClearance), id: "fit-maxc") }
                        if r.minClearance > 0 { ValueRow(title: "Min clearance", value: model.num(r.minClearance), id: "fit-minc") }
                        if r.minClearance < 0 { ValueRow(title: "Max interference", value: model.num(-r.minClearance), id: "fit-maxi") }
                        if r.maxClearance < 0 { ValueRow(title: "Min interference", value: model.num(-r.maxClearance), id: "fit-mini") }
                    }
                }
                Text("ISO 286-2 / GB/T 1800.2 limit deviations, sizes up to 500 mm.").font(.caption).foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("js/JS are ±IT/2 exactly (for example ±12.5 µm); some printed tables round down to the even µm.").font(.caption).foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Plate { Notice(text: String(localized: "Sizes from just above 0 up to 500 mm.", bundle: .l10n)) }
            }
        }
    }

    private func dev(_ v: Double) -> String {
        let s = v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
        return v > 0 ? "+" + s : s
    }

    private func kindText(_ k: FitResult.Kind) -> LocalizedStringKey {
        switch k {
        case .clearance: return "Clearance fit"
        case .transition: return "Transition fit"
        case .interference: return "Interference fit"
        }
    }

    private func classPicker(title: LocalizedStringKey, options: [String], selection: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(Theme.label).foregroundStyle(Theme.sub)
            Menu {
                Picker(selection: selection) {
                    ForEach(options, id: \.self) { Text(verbatim: $0).tag($0) }
                } label: { EmptyView() }
            } label: {
                HStack {
                    Text(verbatim: selection.wrappedValue).font(Theme.number(20)).foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(Theme.sub)
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rField, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
            }
            .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity)
    }
}
