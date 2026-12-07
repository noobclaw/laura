import SwiftUI

enum TemplateKind: String, CaseIterable, Identifiable {
    case cope, lateral, saddle, miter
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .cope: return "Fish-mouth"
        case .lateral: return "Lateral"
        case .saddle: return "Saddle hole"
        case .miter: return "Miter"
        }
    }

    var blurb: LocalizedStringKey {
        switch self {
        case .cope: return "Wrap it around the branch pipe and trace the cut where it meets the header."
        case .lateral: return "A branch joining at an angle (Y). Wrap it around the branch pipe."
        case .saddle: return "Lay it on the header, line up the crossing lines with the header centerline, and trace the hole."
        case .miter: return "Wrap it around the pipe to cut a mitered turn without an elbow."
        }
    }
}

struct TemplatesView: View {
    @Environment(AppModel.self) private var model
    @Binding var request: TemplateRequest?

    @AppStorage("rootpass.tpl.kind") private var kindRaw: String = TemplateKind.cope.rawValue
    @AppStorage("rootpass.tpl.branch") private var branchNPS: String = "4"
    @AppStorage("rootpass.tpl.header") private var headerNPS: String = "4"
    @AppStorage("rootpass.tpl.angle") private var angle: Double = 90
    @AppStorage("rootpass.tpl.miterAngle") private var miterAngle: Double = 90
    @AppStorage("rootpass.tpl.joints") private var joints: Int = 1
    @AppStorage("rootpass.tpl.setOn") private var setOn: Bool = true
    @AppStorage("rootpass.tpl.wall") private var wallRaw: String = PipeSize.Schedule.std.rawValue

    @State private var shareItem: ShareItem?
    @State private var pdfURL: URL?
    @State private var printFailed = false
    @State private var confirmPages: Int?

    var kind: TemplateKind { TemplateKind(rawValue: kindRaw) ?? .cope }
    var branch: PipeSize { PipeData.size(branchNPS) ?? PipeData.size("4")! }
    var header: PipeSize { PipeData.size(headerNPS) ?? PipeData.size("6")! }
    /// Branch bore used for set-on cuts: the chosen schedule, or STD if that schedule isn't made in this size.
    var wallSchedule: PipeSize.Schedule {
        let s = PipeSize.Schedule(rawValue: wallRaw) ?? .std
        return branch.walls[s] != nil ? s : .std
    }
    var branchBore: Double { branch.insideDiameter(wallSchedule) ?? branch.standardID }

    var curve: TemplateCurve? {
        switch kind {
        case .cope, .lateral:
            // Set-on: the branch's inside wall sits on the header's outside; set-in: the branch OD goes through the hole.
            return TemplateGeometry.branch(branchOD: branch.od, headerOD: header.od, angle: angle,
                                           cutRadius: setOn ? branchBore / 2 : nil)
        case .miter: return TemplateGeometry.miter(outsideDiameter: branch.od, deflection: miterAngle, joints: joints)
        case .saddle: return nil
        }
    }

    var hole: [CGPoint]? {
        kind == .saddle ? TemplateGeometry.saddleHole(branchOD: setOn ? branchBore : branch.od, headerOD: header.od, angle: angle) : nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    Picker("Template", selection: $kindRaw) {
                        ForEach(TemplateKind.allCases) { k in Text(k.title).tag(k.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("tpl-kind")

                    Text(kind.blurb).font(.footnote).foregroundStyle(Theme.sub)

                    Plate {
                        VStack(alignment: .leading, spacing: Theme.s3) {
                            if kind == .miter {
                                SizePicker(title: "Pipe size", size: bind($branchNPS), id: "tpl-branch")
                                AnglePicker(title: "Total turn", angle: $miterAngle, options: [22.5, 30, 45, 60, 90], id: "tpl-turn")
                                Stepper(value: $joints, in: 1...5) {
                                    HStack { Text("Welds in the turn"); Spacer(); Text(verbatim: "\(joints)").font(Theme.number(18)) }
                                }
                                .accessibilityIdentifier("tpl-joints")
                            } else {
                                HStack(alignment: .top, spacing: Theme.s2) {
                                    SizePicker(title: "Branch", size: bind($branchNPS), id: "tpl-branch")
                                    SizePicker(title: "Header", size: bind($headerNPS), id: "tpl-header")
                                }
                                AnglePicker(title: "Angle between pipes", angle: $angle, options: kind == .lateral ? [30, 45, 60] : [45, 60, 90], id: "tpl-angle")
                                Picker("Branch fit", selection: $setOn) {
                                    Text("Set-on").tag(true)
                                    Text("Set-in").tag(false)
                                }
                                .pickerStyle(.segmented)
                                .accessibilityIdentifier("tpl-fit")
                                Text(setOn ? "Set-on (sits on the header)" : "Set-in (branch OD meets the header)")
                                    .font(.caption).foregroundStyle(Theme.sub)
                                if setOn {
                                    Picker("Branch wall", selection: $wallRaw) {
                                        ForEach(PipeSize.Schedule.allCases.filter { branch.walls[$0] != nil }) { sch in
                                            Text(verbatim: "\(sch.rawValue) · ID \(String(format: "%.3f", branch.insideDiameter(sch) ?? 0))\"").tag(sch.rawValue)
                                        }
                                    }
                                    .accessibilityIdentifier("tpl-wall")
                                }
                                if branch.od > header.od + 1e-9 {
                                    Label("The branch can’t be larger than the header.", systemImage: "exclamationmark.triangle")
                                        .font(.footnote).foregroundStyle(Theme.warn)
                                }
                            }
                        }
                    }

                    Plate(padding: Theme.s2) {
                        VStack(alignment: .leading, spacing: Theme.s2) {
                            if let curve {
                                TemplatePreview(curve: curve).frame(height: 180)
                                ResultRow(title: "Wrap length (circumference)", inches: curve.width, id: "tpl-wrap")
                                Divider()
                                ResultRow(title: "Deepest point of the cut", inches: curve.height, emphasized: true, id: "tpl-depth")
                                if kind == .miter {
                                    Divider()
                                    HStack {
                                        Text("Each cut").font(.subheadline).foregroundStyle(Theme.sub)
                                        Spacer()
                                        Text(verbatim: AnglePicker.label(miterAngle / Double(joints) / 2)).font(Theme.number(20))
                                    }.padding(.vertical, 4)
                                }
                            } else if let hole {
                                HolePreview(points: hole).frame(height: 180)
                                let xs = hole.map { Double($0.x) }, ys = hole.map { Double($0.y) }
                                ResultRow(title: "Hole width around the header", inches: (xs.max() ?? 0) - (xs.min() ?? 0), id: "tpl-hole-w")
                                Divider()
                                ResultRow(title: "Hole length along the header", inches: (ys.max() ?? 0) - (ys.min() ?? 0), emphasized: true, id: "tpl-hole-l")
                            } else {
                                Text("Choose a branch no larger than the header.").foregroundStyle(Theme.sub).padding()
                            }
                        }
                    }

                    VStack(spacing: Theme.s2) {
                        PrimaryButton(title: "Print 1:1", systemImage: "printer", id: "tpl-print") { printTemplate() }
                        HStack(spacing: Theme.s2) {
                            SecondaryButton(title: "Save PDF", systemImage: "doc.richtext", id: "tpl-pdf") { exportPDF() }
                            SecondaryButton(title: "Share", systemImage: "square.and.arrow.up", id: "tpl-share") { shareCard() }
                        }
                        if let drawing {
                            let pages = TemplateRenderer.pageCount(drawing)
                            Text(pages == 1 ? String(localized: "Prints on 1 sheet", bundle: .l10n)
                                            : String(format: String(localized: "Prints on %lld sheets — overlap them on the ◆ lines", bundle: .l10n), pages))
                                .font(.caption.weight(.semibold)).foregroundStyle(pages > 12 ? Theme.warn : Theme.sub)
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("tpl-pages")
                        }
                        if !model.store.isPro {
                            Text("Free: print 2\"–4\" pipe. Pro unlocks every size and PDF export.")
                                .font(.caption).foregroundStyle(Theme.sub).frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(drawing == nil)

                    DisclaimerLine()
                }
                .padding(Theme.s3)
            }
            .background(Theme.bg)
            .navigationTitle(Text("Templates"))
            .toolbar { SettingsToolbar() }
            .sheet(item: $shareItem) { ShareSheet(item: $0) }
            .sheet(isPresented: Binding(get: { pdfURL != nil }, set: { if !$0 { pdfURL = nil } })) {
                if let pdfURL { ActivitySheet(items: [pdfURL]) }
            }
            .alert(String(localized: "Couldn’t make the PDF", bundle: .l10n), isPresented: $printFailed) { Button("OK") {} }
            .alert(String(format: String(localized: "Print %lld sheets?", bundle: .l10n), confirmPages ?? 0),
                   isPresented: Binding(get: { confirmPages != nil }, set: { if !$0 { confirmPages = nil } })) {
                Button(String(localized: "Print", bundle: .l10n)) { confirmPages = nil; startPrint() }
                Button(String(localized: "Cancel", bundle: .l10n), role: .cancel) { confirmPages = nil }
            } message: {
                Text("This template is large. Check the page count in the print preview before you start.")
            }
            .onChange(of: request) { _, r in apply(r) }
            .onAppear { apply(request) }
        }
    }

    private func bind(_ s: Binding<String>) -> Binding<PipeSize> {
        Binding(get: { PipeData.size(s.wrappedValue) ?? PipeData.size("4")! }, set: { s.wrappedValue = $0.nps })
    }

    private func apply(_ r: TemplateRequest?) {
        guard let r else { return }
        kindRaw = r.kind.rawValue
        branchNPS = r.branch
        headerNPS = r.header
        if r.kind == .miter { miterAngle = r.angle } else { angle = r.angle }
        request = nil
    }

    // MARK: Output

    var titleText: String {
        switch kind {
        case .cope: return String(localized: "Fish-mouth", bundle: .l10n)
        case .lateral: return String(localized: "Lateral", bundle: .l10n)
        case .saddle: return String(localized: "Saddle hole", bundle: .l10n)
        case .miter: return String(localized: "Miter", bundle: .l10n)
        }
    }

    var details: [String] {
        if kind == .miter {
            return ["\(branch.nps)\" \(String(localized: "OD", bundle: .l10n)) \(String(format: "%.3f", branch.od))\"",
                    String(localized: "Total turn", bundle: .l10n) + " " + AnglePicker.label(miterAngle),
                    String(localized: "Welds in the turn", bundle: .l10n) + " \(joints)"]
        }
        let od = String(localized: "OD", bundle: .l10n)
        return [String(localized: "Branch", bundle: .l10n) + " \(branch.nps)\" (\(od) \(String(format: "%.3f", branch.od))\")",
                String(localized: "Header", bundle: .l10n) + " \(header.nps)\" (\(od) \(String(format: "%.3f", header.od))\")",
                AnglePicker.label(angle),
                setOn ? String(localized: "Set-on (sits on the header)", bundle: .l10n) + " · " + String(localized: "Branch wall", bundle: .l10n) + " \(wallSchedule.rawValue) (ID \(String(format: "%.3f", branchBore))\")"
                      : String(localized: "Set-in (branch OD meets the header)", bundle: .l10n)]
    }

    var drawing: TemplateDrawing? {
        if let curve {
            switch kind {
            case .lateral: return .wrap(curve, title: titleText, details: details,
                                        zeroLabel: String(localized: "0° TOE", bundle: .l10n), halfLabel: String(localized: "180° HEEL", bundle: .l10n))
            case .miter: return .wrap(curve, title: titleText, details: details,
                                      zeroLabel: String(localized: "0° THROAT", bundle: .l10n), halfLabel: String(localized: "180° HEEL", bundle: .l10n))
            default: return .wrap(curve, title: titleText, details: details)
            }
        }
        if let hole { return .hole(hole, title: titleText, details: details) }
        return nil
    }

    private var allowedToPrint: Bool {
        model.limits.canPrintTemplate(branch: branch, header: kind == .miter ? nil : header)
    }

    private func printTemplate() {
        guard let drawing else { return }
        guard allowedToPrint else { model.paywall = .templateSize; return }
        let pages = TemplateRenderer.pageCount(drawing)
        if pages > 12 { confirmPages = pages; return }
        startPrint()
    }

    private func startPrint() {
        guard let drawing else { return }
        TemplatePrintRenderer.print(drawing, jobName: "Rootpass \(titleText) \(branch.nps)") { done in
            if done { model.noteTemplate() }
        }
    }

    private func exportPDF() {
        guard let drawing else { return }
        guard model.limits.canExportPDF else { model.paywall = .pdf; return }
        do {
            pdfURL = try TemplateRenderer.pdfFile(drawing, name: "Rootpass \(titleText) \(branch.nps)")
            model.noteTemplate()
        } catch {
            printFailed = true
        }
    }

    private func shareCard() {
        if let curve {
            shareItem = ShareCards.template(title: titleText, details: details, curve: curve,
                                            depth: model.format(curve.height), wrap: model.format(curve.width))
        } else if let hole {
            shareItem = ShareCards.hole(title: titleText, details: details, points: hole)
        }
    }
}

struct HolePreview: View {
    let points: [CGPoint]
    var body: some View {
        Canvas { ctx, size in
            let xs = points.map(\.x), ys = points.map(\.y)
            let minX = xs.min() ?? 0, maxX = xs.max() ?? 1, minY = ys.min() ?? 0, maxY = ys.max() ?? 1
            let s = min((size.width - 40) / max(maxX - minX, 0.01), (size.height - 40) / max(maxY - minY, 0.01))
            let ox = size.width / 2 - (minX + maxX) / 2 * s
            let oy = size.height / 2 - (minY + maxY) / 2 * s
            var axes = Path()
            axes.move(to: CGPoint(x: size.width / 2, y: 8)); axes.addLine(to: CGPoint(x: size.width / 2, y: size.height - 8))
            axes.move(to: CGPoint(x: 8, y: size.height / 2)); axes.addLine(to: CGPoint(x: size.width - 8, y: size.height / 2))
            ctx.stroke(axes, with: .color(Theme.dim), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            var p = Path()
            for (i, pt) in points.enumerated() {
                let q = CGPoint(x: ox + pt.x * s, y: oy + pt.y * s)
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            p.closeSubpath()
            ctx.fill(p, with: .color(Theme.accent.opacity(0.12)))
            ctx.stroke(p, with: .color(Theme.accent), lineWidth: 2.5)
        }
        .accessibilityIdentifier("hole-preview")
    }
}
