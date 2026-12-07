import SwiftUI

/// What the Templates tab should open with when "Make template" is tapped on a calculator.
struct TemplateRequest: Equatable {
    var kind: TemplateKind
    var angle: Double
    var branch: String
    var header: String
}

enum CalcTool: String, CaseIterable, Identifiable {
    case offset, rolling, parallel, elbow, cutLength, slope, calculator
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .offset: return "Offset"
        case .rolling: return "Rolling offset"
        case .parallel: return "Parallel"
        case .elbow: return "Elbow cut"
        case .cutLength: return "Cut length"
        case .slope: return "Slope"
        case .calculator: return "Ft-in calc"
        }
    }

    var icon: String {
        switch self {
        case .offset: return "arrow.turn.right.up"
        case .rolling: return "cube"
        case .parallel: return "line.3.horizontal"
        case .elbow: return "arrow.turn.down.right"
        case .cutLength: return "scissors"
        case .slope: return "angle"
        case .calculator: return "plus.forwardslash.minus"
        }
    }
}

/// First screen = the tool itself (no setup): the offset calculator is open and already showing an answer.
struct CalcHomeView: View {
    @Environment(AppModel.self) private var model
    let onMakeTemplate: (TemplateRequest) -> Void
    @State private var tool: CalcTool = .offset

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    toolChips
                    switch tool {
                    case .offset: OffsetTool(onMakeTemplate: onMakeTemplate)
                    case .rolling: RollingTool()
                    case .parallel: ParallelTool()
                    case .elbow: ElbowTool(onMakeTemplate: onMakeTemplate)
                    case .cutLength: CutLengthTool()
                    case .slope: SlopeTool()
                    case .calculator: FractionCalculatorView()
                    }
                    DisclaimerLine()
                }
                .padding(Theme.s3)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg)
            .navigationTitle(Text("Rootpass"))
            .toolbar { SettingsToolbar() }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                        .accessibilityIdentifier("keyboard-done")
                }
            }
        }
    }

    private var toolChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.s2) {
                ForEach(CalcTool.allCases) { t in
                    Button {
                        Haptics.select()
                        withAnimation(Theme.medium) { tool = t }
                    } label: {
                        Label(t.title, systemImage: t.icon)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).frame(minHeight: 42)
                            .foregroundStyle(tool == t ? Theme.onAccent : Theme.ink)
                            .background(tool == t ? Theme.accent : Theme.surface, in: Capsule())
                            .overlay(Capsule().stroke(Theme.hairline, lineWidth: tool == t ? 0 : 1))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("tool-\(t.rawValue)")
                }
            }
        }
        .accessibilityIdentifier("tool-chips")
    }
}

struct DisclaimerLine: View {
    var body: some View {
        Label("Layout aid only — measure and verify before you cut.", systemImage: "exclamationmark.triangle")
            .font(.caption).foregroundStyle(Theme.sub)
            .padding(.top, Theme.s2)
    }
}

// MARK: - Offset

struct OffsetTool: View {
    @Environment(AppModel.self) private var model
    let onMakeTemplate: (TemplateRequest) -> Void
    @AppStorage("rootpass.offset.offset") private var offset: Double = 24
    @AppStorage("rootpass.offset.angle") private var angle: Double = 45
    @State private var shareItem: ShareItem?

    var result: OffsetMath.Simple? { OffsetMath.simple(offset: offset, angle: angle) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    LengthField(title: "Offset (center to center)", value: $offset, id: "offset-offset")
                    AnglePicker(title: "Fitting angle", angle: $angle, options: [11.25, 22.5, 30, 45, 60], id: "offset-angle")
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 2) {
                    if let r = result {
                        OffsetDiagram(offset: r.offset, run: r.run, angle: r.angle,
                                      labels: (model.format(r.offset), model.format(r.run), model.format(r.travel)))
                        ResultRow(title: "Travel", inches: r.travel, emphasized: true, id: "offset-travel")
                        Divider()
                        ResultRow(title: "Run (setback)", inches: r.run, id: "offset-run")
                        Divider()
                        HStack {
                            Text("Travel multiplier").font(.subheadline).foregroundStyle(Theme.sub)
                            Spacer()
                            Text(verbatim: String(format: "× %.3f", 1 / sin(r.angle * .pi / 180)))
                                .font(Theme.number(20)).foregroundStyle(Theme.ink)
                                .accessibilityIdentifier("offset-mult")
                        }
                        .padding(.vertical, 4)
                    } else {
                        Text("Enter an offset greater than zero.").foregroundStyle(Theme.sub)
                    }
                }
            }
            HStack(spacing: Theme.s2) {
                SecondaryButton(title: "Miter template", systemImage: "printer", id: "offset-make-template") {
                    onMakeTemplate(TemplateRequest(kind: .miter, angle: angle, branch: "4", header: "4"))
                }
                SecondaryButton(title: "Share", systemImage: "square.and.arrow.up", id: "offset-share") {
                    if let r = result {
                        shareItem = ShareCards.result(title: String(localized: "Offset", bundle: .l10n), rows: [
                            (String(localized: "Offset", bundle: .l10n), model.format(r.offset)),
                            (String(localized: "Angle", bundle: .l10n), AnglePicker.label(r.angle)),
                            (String(localized: "Travel", bundle: .l10n), model.format(r.travel)),
                            (String(localized: "Run (setback)", bundle: .l10n), model.format(r.run)),
                        ], highlight: 2)
                    }
                }
            }
        }
        .sheet(item: $shareItem) { ShareSheet(item: $0) }
    }
}

// MARK: - Rolling offset

struct RollingTool: View {
    @Environment(AppModel.self) private var model
    @AppStorage("rootpass.roll.rise") private var rise: Double = 12
    @AppStorage("rootpass.roll.roll") private var roll: Double = 16
    @AppStorage("rootpass.roll.angle") private var angle: Double = 45
    @State private var shareItem: ShareItem?

    var result: OffsetMath.Rolling? { OffsetMath.rolling(rise: rise, roll: roll, angle: angle) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    HStack(alignment: .top, spacing: Theme.s2) {
                        LengthField(title: "Rise", value: $rise, id: "roll-rise")
                        LengthField(title: "Roll", value: $roll, id: "roll-roll")
                    }
                    AnglePicker(title: "Fitting angle", angle: $angle, options: [11.25, 22.5, 30, 45, 60], id: "roll-angle")
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 2) {
                    if let r = result {
                        RollingBoxView(rise: r.rise, roll: r.roll, setback: r.setback,
                                       labels: (model.format(r.rise), model.format(r.roll), model.format(r.travel)))
                        Text("Drag to turn the box").font(.caption2).foregroundStyle(Theme.sub).frame(maxWidth: .infinity)
                        ResultRow(title: "Travel", inches: r.travel, emphasized: true, id: "roll-travel")
                        Divider()
                        ResultRow(title: "True offset", inches: r.trueOffset, id: "roll-true")
                        Divider()
                        ResultRow(title: "Setback (run)", inches: r.setback, id: "roll-setback")
                    } else {
                        Text("Enter a rise or a roll.").foregroundStyle(Theme.sub)
                    }
                }
            }
            SecondaryButton(title: "Share", systemImage: "square.and.arrow.up", id: "roll-share") {
                if let r = result {
                    shareItem = ShareCards.result(title: String(localized: "Rolling offset", bundle: .l10n), rows: [
                        (String(localized: "Rise", bundle: .l10n), model.format(r.rise)),
                        (String(localized: "Roll", bundle: .l10n), model.format(r.roll)),
                        (String(localized: "Angle", bundle: .l10n), AnglePicker.label(r.angle)),
                        (String(localized: "Travel", bundle: .l10n), model.format(r.travel)),
                        (String(localized: "Setback (run)", bundle: .l10n), model.format(r.setback)),
                    ], highlight: 3)
                }
            }
        }
        .sheet(item: $shareItem) { ShareSheet(item: $0) }
    }
}

// MARK: - Parallel

struct ParallelTool: View {
    @Environment(AppModel.self) private var model
    @AppStorage("rootpass.par.spacing") private var spacing: Double = 8
    @AppStorage("rootpass.par.angle") private var angle: Double = 45
    @AppStorage("rootpass.par.count") private var count: Int = 3

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    LengthField(title: "Spacing between pipes", value: $spacing, id: "par-spacing")
                    AnglePicker(title: "Fitting angle", angle: $angle, options: [22.5, 30, 45, 60, 90], id: "par-angle")
                    Stepper(value: $count, in: 2...12) {
                        HStack { Text("Pipes"); Spacer(); Text(verbatim: "\(count)").font(Theme.number(18)) }
                    }
                    .accessibilityIdentifier("par-count")
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 2) {
                    if let c = OffsetMath.parallelCutback(spacing: spacing, angle: angle) {
                        ResultRow(title: "Cutback per pipe", inches: c, emphasized: true, id: "par-cutback")
                        Divider()
                        ForEach(0..<count, id: \.self) { i in
                            ResultRow(title: "Pipe \(i + 1) starts back", inches: c * Double(i), id: "par-pipe-\(i)")
                        }
                    } else {
                        Text("Enter a spacing greater than zero.").foregroundStyle(Theme.sub)
                    }
                }
            }
        }
    }
}

// MARK: - Elbow cut / take-out

struct ElbowTool: View {
    @Environment(AppModel.self) private var model
    let onMakeTemplate: (TemplateRequest) -> Void
    @AppStorage("rootpass.elbow.size") private var sizeNPS: String = "4"
    @AppStorage("rootpass.elbow.angle") private var angle: Double = 45
    @AppStorage("rootpass.elbow.radius") private var radiusKind: Int = 0   // 0 LR, 1 SR, 2 3R

    var size: PipeSize { PipeData.size(sizeNPS) ?? PipeData.size("4")! }
    var radius: Double { [size.longRadius, size.shortRadius, size.threeR][radiusKind] }
    var elbowExists: Bool { [size.hasLongRadius, size.hasShortRadius, size.hasThreeR][radiusKind] }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    SizePicker(title: "Pipe size", size: Binding(get: { size }, set: { sizeNPS = $0.nps }), id: "elbow-size")
                    Picker("Elbow", selection: $radiusKind) {
                        Text("Long radius").tag(0)
                        Text("Short radius").tag(1)
                        Text("3R").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("elbow-radius")
                    AnglePicker(title: "Cut the 90° elbow to", angle: $angle, options: [11.25, 22.5, 30, 45, 60, 90], id: "elbow-angle")
                    if !elbowExists {
                        Label("Butt-weld elbows of this radius aren’t made in this size (ASME B16.9).", systemImage: "info.circle")
                            .font(.footnote).foregroundStyle(Theme.warn)
                    }
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 2) {
                    let arcs = OffsetMath.elbowArcs(radius: radius, outsideDiameter: size.od, angle: angle)
                    let ok = elbowExists
                    ResultRow(title: "Take-out (center to end)", inches: ok ? OffsetMath.elbowTakeout(radius: radius, angle: angle) : nil, emphasized: true, id: "elbow-takeout")
                    Divider()
                    ResultRow(title: "Mark on the heel (outside)", inches: ok ? arcs.heel : nil, id: "elbow-heel")
                    Divider()
                    ResultRow(title: "Mark on the centerline", inches: ok ? arcs.centerline : nil, id: "elbow-center")
                    Divider()
                    ResultRow(title: "Mark on the throat (inside)", inches: ok ? arcs.throat : nil, id: "elbow-throat")
                    Divider()
                    ResultRow(title: "Elbow radius", inches: ok ? radius : nil, id: "elbow-radius-value")
                }
            }
            SecondaryButton(title: "Miter template instead", systemImage: "printer", id: "elbow-make-template") {
                onMakeTemplate(TemplateRequest(kind: .miter, angle: angle, branch: sizeNPS, header: sizeNPS))
            }
        }
    }
}

// MARK: - Cut length

struct CutLengthTool: View {
    @Environment(AppModel.self) private var model
    @AppStorage("rootpass.cut.c2c") private var c2c: Double = 48
    @AppStorage("rootpass.cut.size") private var sizeNPS: String = "4"
    @AppStorage("rootpass.cut.a") private var angleA: Double = 90
    @AppStorage("rootpass.cut.b") private var angleB: Double = 90

    var size: PipeSize { PipeData.size(sizeNPS) ?? PipeData.size("4")! }

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: Theme.s3) {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    LengthField(title: "Center to center", value: $c2c, id: "cut-c2c")
                    SizePicker(title: "Pipe size (long-radius elbows)", size: Binding(get: { size }, set: { sizeNPS = $0.nps }), id: "cut-size")
                    AnglePicker(title: "Fitting A", angle: $angleA, options: [22.5, 45, 90], id: "cut-a")
                    AnglePicker(title: "Fitting B", angle: $angleB, options: [22.5, 45, 90], id: "cut-b")
                    LengthField(title: "Root gap per weld", value: $model.rootGap, id: "cut-gap")
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 2) {
                    let ta = OffsetMath.elbowTakeout(radius: size.longRadius, angle: angleA) ?? 0
                    let tb = OffsetMath.elbowTakeout(radius: size.longRadius, angle: angleB) ?? 0
                    let cut = OffsetMath.cutLength(centerToCenter: c2c, takeoutA: ta, takeoutB: tb, gap: model.rootGap)
                    ResultRow(title: "Cut length", inches: cut, emphasized: true, id: "cut-result")
                    Divider()
                    ResultRow(title: "Take-out A", inches: ta, id: "cut-ta")
                    ResultRow(title: "Take-out B", inches: tb, id: "cut-tb")
                    ResultRow(title: "Two root gaps", inches: model.rootGap * 2, id: "cut-gaps")
                    if cut <= 0 {
                        Label("The fittings take up more than the center-to-center.", systemImage: "exclamationmark.triangle")
                            .font(.footnote).foregroundStyle(Theme.warn)
                    }
                }
            }
        }
    }
}

// MARK: - Slope

struct SlopeTool: View {
    struct Preset { let label: String; let percent: Double }
    static let presets: [Preset] = [
        Preset(label: "1%", percent: 1), Preset(label: "2%", percent: 2),
        Preset(label: "1/8\"/ft", percent: 0.125 / 12 * 100), Preset(label: "1/4\"/ft", percent: 0.25 / 12 * 100),
    ]
    @AppStorage("rootpass.slope.percent") private var percent: Double = 2
    @AppStorage("rootpass.slope.run") private var run: Double = 240

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Plate {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Grade").font(Theme.label).foregroundStyle(Theme.sub).textCase(.uppercase)
                        HStack {
                            Stepper(value: $percent, in: 0...100, step: 0.25) {
                                Text(verbatim: String(format: "%.2f %%", percent)).font(Theme.number(22))
                            }
                            .accessibilityIdentifier("slope-percent")
                        }
                        HStack(spacing: 6) {
                            ForEach(SlopeTool.presets, id: \.label) { preset in
                                Button { percent = preset.percent } label: {
                                    Text(verbatim: preset.label)
                                        .font(.caption.weight(.semibold)).padding(.horizontal, 10).frame(minHeight: 34)
                                        .background(Theme.raised, in: Capsule())
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                    LengthField(title: "Run", value: $run, id: "slope-run")
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 2) {
                    ResultRow(title: "Total drop", inches: OffsetMath.Slope.totalDrop(run: run, percent: percent), emphasized: true, id: "slope-drop")
                    Divider()
                    ResultRow(title: "Drop per foot", inches: OffsetMath.Slope.dropPerFoot(percent: percent), id: "slope-perft")
                    Divider()
                    ResultRow(title: "Angle", inches: nil, degrees: OffsetMath.Slope.degrees(percent: percent), id: "slope-deg")
                }
            }
        }
    }
}
