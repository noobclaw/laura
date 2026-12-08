import SwiftUI

/// 1080×1350 card: the part drawing, the point table and the first program lines.
struct ProfileShareCard: View {
    let segments: [Seg]
    let tipPath: [Seg]
    let isInternal: Bool
    let stockX: Double
    let program: [String]
    let decimals: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(spacing: 20) {
                BrandMark().frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Lathewise").font(.system(size: 46, weight: .bold)).foregroundStyle(Theme.chalk)
                    Text("Tangent points · nose compensation · programs").font(.system(size: 26)).foregroundStyle(Theme.chalkDim)
                }
            }
            ProfileDrawing(segments: segments, tipPath: tipPath, isInternal: isInternal, stockX: stockX)
                .frame(height: 470)
            let nodes = [segments[0].a] + segments.map(\.b)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(nodes.prefix(9).enumerated()), id: \.offset) { i, n in
                    HStack(spacing: 24) {
                        Text(verbatim: "\(i + 1)").foregroundStyle(Theme.tealOnPlate).frame(width: 44, alignment: .leading)
                        Text(verbatim: "X " + String(format: "%.\(decimals)f", n.x * 2)).frame(width: 300, alignment: .leading)
                        Text(verbatim: "Z " + String(format: "%.\(decimals)f", n.z))
                    }
                    .font(.system(size: 30, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.chalk)
                }
                if nodes.count > 9 { Text(verbatim: "…").font(.system(size: 30)).foregroundStyle(Theme.chalkDim) }
            }
            if !program.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(program.prefix(6).enumerated()), id: \.offset) { _, l in
                        Text(verbatim: l).font(.system(size: 24, design: .monospaced)).foregroundStyle(Theme.tool)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(56)
        .frame(width: 1080, height: 1350, alignment: .topLeading)
        .background(Color(hex: 0x0F1214))
    }
}

struct ProfileShareSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.s3) {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
                        .accessibilityIdentifier("share-card")
                    ShareLink(item: Image(uiImage: image), preview: SharePreview(Text("Lathewise"), image: Image(uiImage: image))) {
                        Label("Share image", systemImage: "square.and.arrow.up")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(Theme.onAccent)
                            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
                    }
                    .accessibilityIdentifier("share-image")
                } else {
                    Notice(text: String(localized: "Fix the profile first — there is nothing to share yet.", bundle: .l10n))
                }
            }
            .padding(Theme.s3)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(Text("Share"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task { render() }
        }
    }

    @MainActor private func render() {
        let job = model.profileJob
        guard let solved = try? ProfileSolver.solve(job.profile) else { return }
        let tip = (model.store.isPro && job.cut.compensation == .manual) ? ((try? NoseComp.tipPath(solved.segments, r: job.cut.noseRadius, isInternal: job.isInternal)) ?? []) : []
        var program: [String] = []
        if model.store.isPro {
            var c = job.cut; c.dialect = model.dialect
            program = (try? ProfileProgram.build(profile: solved, isInternal: job.isInternal, settings: c).lines)?.dropFirst(5).map { $0 } ?? []
        }
        let card = ProfileShareCard(segments: solved.segments, tipPath: tip, isInternal: job.isInternal, stockX: job.cut.stockX,
                                    program: program, decimals: model.decimals)
            .environment(\.locale, model.language.locale)
        let r = ImageRenderer(content: card)
        r.scale = 1
        image = r.uiImage
    }
}

// MARK: - Jobs

struct JobsView: View {
    @Environment(AppModel.self) private var model
    var openProfile: () -> Void
    var openThread: () -> Void
    @State private var editing: SavedJob?
    @State private var newProgram = false

    var body: some View {
        NavigationStack {
            Group {
                if model.jobs.isEmpty {
                    ContentUnavailableView {
                        Label("No saved jobs", systemImage: "tray")
                    } description: {
                        Text("Save a profile or a thread to keep it here. Everything you type is also kept automatically.")
                    }
                } else {
                    List {
                        ForEach(model.jobs) { j in
                            Button { open(j) } label: {
                                HStack(spacing: Theme.s3) {
                                    Image(systemName: icon(j.kind))
                                        .foregroundStyle(Theme.accent).frame(width: 28)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(verbatim: j.name).font(.headline).foregroundStyle(Theme.ink)
                                        Text(j.date, style: .date).font(.caption).foregroundStyle(Theme.sub)
                                    }
                                }
                            }
                            .accessibilityIdentifier("job-\(j.name)")
                        }
                        .onDelete { model.jobs.remove(atOffsets: $0) }
                    }
                }
            }
            .background(Theme.bg)
            .navigationTitle(Text("Jobs"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { newProgram = true } label: { Label("New program", systemImage: "doc.badge.plus") }
                        .accessibilityIdentifier("jobs-new-program")
                }
                SettingsToolbar()
            }
            .fullScreenCover(item: $editing) { j in
                ProgramEditorView(text: j.program?.text ?? "", name: j.name, jobID: j.id)
            }
            .fullScreenCover(isPresented: $newProgram) {
                ProgramEditorView(text: "%\nO0001 (NEW)\nG21 G40 G97 G99\nT0101\nM03 S800\n\nG00 X100. Z100.\nM05\nM30\n%", name: "")
            }
        }
    }

    private func icon(_ k: SavedJob.Kind) -> String {
        switch k {
        case .profile: return "point.topleft.down.to.point.bottomright.curvepath"
        case .thread: return "line.3.horizontal.decrease"
        case .program: return "doc.text"
        }
    }

    private func open(_ j: SavedJob) {
        switch j.kind {
        case .profile:
            if let p = j.profile { model.profileJob = p; openProfile() }
        case .thread:
            if let t = j.thread { model.threadJob = t; openThread() }
        case .program:
            editing = j
        }
        Haptics.light()
    }
}
