import SwiftUI

struct PipeDataView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("rootpass.data.schedule") private var scheduleRaw: String = PipeSize.Schedule.s40.rawValue
    @State private var selected: PipeSize?

    var schedule: PipeSize.Schedule { PipeSize.Schedule(rawValue: scheduleRaw) ?? .s40 }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Schedule", selection: $scheduleRaw) {
                        ForEach(PipeSize.Schedule.allCases) { s in Text(verbatim: s.rawValue).tag(s.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("data-schedule")
                    .listRowBackground(Color.clear)
                }
                Section {
                    ForEach(PipeData.sizes) { s in
                        Button {
                            if model.limits.canUse(size: s) { selected = s } else { model.paywall = .pipeData }
                        } label: { row(s) }
                        .accessibilityIdentifier("data-\(s.nps)")
                    }
                } header: {
                    HStack {
                        Text("NPS"); Spacer(); Text("OD"); Text("Wall").frame(width: 64, alignment: .trailing)
                    }
                } footer: {
                    Text("Nominal carbon-steel pipe dimensions (ASME B36.10M). For reference — check the mill certificate.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(Text("Pipe data"))
            .toolbar { SettingsToolbar() }
            .sheet(item: $selected) { s in PipeDetailView(size: s, schedule: schedule) }
        }
    }

    private func row(_ s: PipeSize) -> some View {
        HStack {
            Text(verbatim: "\(s.nps)\"").font(Theme.number(17)).foregroundStyle(Theme.ink)
            if !model.limits.canUse(size: s) {
                Image(systemName: "lock.fill").font(.caption).foregroundStyle(Theme.sub)
            }
            Spacer()
            Text(verbatim: String(format: "%.3f", s.od)).font(.body.monospacedDigit()).foregroundStyle(Theme.ink)
            Text(verbatim: s.walls[schedule].map { String(format: "%.3f", $0) } ?? "—")
                .font(.body.monospacedDigit()).foregroundStyle(Theme.sub).frame(width: 64, alignment: .trailing)
        }
        .frame(minHeight: 36)
    }
}

struct PipeDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let size: PipeSize
    let schedule: PipeSize.Schedule

    var body: some View {
        NavigationStack {
            List {
                Section {
                    CrossSection(od: size.od, wall: size.walls[schedule] ?? 0).frame(height: 160).listRowBackground(Color.clear)
                }
                Section("Dimensions") {
                    line("Outside diameter", size.od)
                    if let w = size.walls[schedule], let id = size.insideDiameter(schedule) {
                        line("Wall (\(schedule.rawValue))", w)
                        line("Inside diameter", id)
                        HStack { Text("Steel weight per foot"); Spacer(); Text(verbatim: String(format: "%.2f lb", size.weightPerFoot(wall: w))).monospacedDigit() }
                        HStack { Text("Water per foot"); Spacer(); Text(verbatim: String(format: "%.2f lb", size.waterPerFoot(id: id))).monospacedDigit() }
                    } else {
                        Text("Not made in this schedule.").foregroundStyle(Theme.sub)
                    }
                    line("Circumference", .pi * size.od)
                }
                if size.hasLongRadius {
                    Section("Butt-weld elbows (center to end)") {
                        line("90° long radius", size.longRadius)
                        line("45° long radius", OffsetMath.elbowTakeout(radius: size.longRadius, angle: 45) ?? 0)
                        if size.hasShortRadius { line("90° short radius", size.shortRadius) }
                        if size.hasThreeR { line("90° 3R", size.threeR) }
                    }
                }
                if let m = PipeData.threadMakeup[size.nps] {
                    Section("Threaded (NPT)") { line("Thread make-up", m) }
                }
            }
            .navigationTitle(Text(verbatim: "\(size.nps)\""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func line(_ title: LocalizedStringKey, _ v: Double) -> some View {
        HStack {
            Text(title)
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(verbatim: model.format(v)).font(.body.monospacedDigit().weight(.semibold))
                Text(verbatim: String(format: "%.3f in · %.1f mm", v, v * 25.4)).font(.caption2.monospacedDigit()).foregroundStyle(Theme.sub)
            }
        }
    }
}

/// To-scale pipe cross-section: OD ring with the wall drawn true to the schedule.
struct CrossSection: View {
    let od: Double
    let wall: Double
    var body: some View {
        Canvas { ctx, size in
            let d = min(size.width, size.height) - 16
            let r = d / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let inner = r * CGFloat(max(od - 2 * wall, 0) / od)
            var ring = Path()
            ring.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: d, height: d))
            ring.addEllipse(in: CGRect(x: c.x - inner, y: c.y - inner, width: inner * 2, height: inner * 2))
            ctx.fill(ring, with: .color(Theme.soapstone.opacity(0.85)), style: FillStyle(eoFill: true))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: d, height: d)), with: .color(Theme.accent), lineWidth: 2)
        }
        .accessibilityHidden(true)
    }
}
