import SwiftUI
import UIKit

/// In-app editor for NC programs: edit freely, renumber blocks (G70–G73 references follow), check before
/// sending to the control, save to Jobs, copy or share.
struct ProgramEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var text: String
    @State var name: String
    var jobID: UUID?
    @State private var savedID: UUID?
    @State private var issues: [ProgramEdit.Issue] = []
    @State private var checked = false
    @State private var sharing = false
    @State private var copied = false
    @State private var saved = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: Theme.s2) {
                    Image(systemName: "doc.text").foregroundStyle(Theme.accent)
                    TextField(String(localized: "Program name", bundle: .l10n), text: $name)
                        .font(.headline)
                        .accessibilityIdentifier("editor-name")
                    Text(verbatim: "\(lineCount)").font(.caption.monospacedDigit()).foregroundStyle(Theme.sub)
                    Text("lines").font(.caption).foregroundStyle(Theme.sub)
                }
                .padding(.horizontal, Theme.s3).padding(.vertical, 10)
                .background(Theme.surface)

                TextEditor(text: $text)
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(Theme.chalk)
                    .scrollContentBackground(.hidden)
                    .background(Theme.plate)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .keyboardType(.asciiCapable)
                    .accessibilityIdentifier("editor-text")
                    .onChange(of: text) { _, _ in checked = false; saved = false }

                if checked {
                    issuesPanel
                }
                toolBar
            }
            .background(Theme.bg)
            .navigationTitle(Text("Program editor"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Close", bundle: .l10n)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        savedID = model.saveProgram(named: name.isEmpty ? String(localized: "Program", bundle: .l10n) : name,
                                                    text: text, id: savedID ?? jobID)
                        saved = true; Haptics.success()
                    } label: { Text(saved ? LocalizedStringKey("Saved") : LocalizedStringKey("Save")) }
                    .accessibilityIdentifier("editor-save")
                }
            }
            .sheet(isPresented: $sharing) { ActivitySheet(items: [text]) }
        }
    }

    private var lineCount: Int { text.split(separator: "\n", omittingEmptySubsequences: false).count }

    private var toolBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                tool("Check", "checkmark.seal", id: "editor-check") {
                    issues = ProgramEdit.check(text); checked = true
                    issues.isEmpty ? Haptics.success() : Haptics.light()
                }
                tool("Renumber", "list.number", id: "editor-renumber") {
                    text = ProgramEdit.renumber(text)
                }
                tool("Number all", "number", id: "editor-number-all") {
                    text = ProgramEdit.renumber(text, everyBlock: true)
                }
                tool("Uppercase", "textformat.size.larger", id: "editor-upper") {
                    text = text.components(separatedBy: "\n").map { l in
                        l.contains("(") ? l : l.uppercased()
                    }.joined(separator: "\n")
                }
                tool(copied ? "Copied" : "Copy", copied ? "checkmark" : "doc.on.doc", id: "editor-copy") {
                    UIPasteboard.general.string = text; copied = true; Haptics.success()
                }
                tool("Share", "square.and.arrow.up", id: "editor-share") { sharing = true }
            }
            .padding(.horizontal, Theme.s3).padding(.vertical, 10)
        }
        .background(Theme.surface)
    }

    private func tool(_ title: LocalizedStringKey, _ icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12).frame(minHeight: 38)
                .background(Theme.field, in: Capsule())
                .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }

    private var issuesPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            if issues.isEmpty {
                Label("No problems found. Still dry-run it on the control.", systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("editor-ok")
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(issues) { i in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: "\(i.line)").font(.caption.monospacedDigit().weight(.bold)).foregroundStyle(Theme.warn)
                                    .frame(width: 30, alignment: .trailing)
                                Text(verbatim: message(i)).font(.caption).foregroundStyle(Theme.ink)
                            }
                        }
                    }
                }
                .frame(maxHeight: 120)
                .accessibilityIdentifier("editor-issues")
            }
        }
        .padding(.horizontal, Theme.s3).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
    }

    private func message(_ i: ProgramEdit.Issue) -> String {
        switch i.kind {
        case .nonASCII: return String(localized: "Characters the control may not read (Chinese text, ×, Ø…).", bundle: .l10n)
        case .parentheses: return String(localized: "Brackets ( ) do not match.", bundle: .l10n)
        case .lowercase: return String(localized: "Lowercase letters outside a comment.", bundle: .l10n)
        case .missingTarget: return String(localized: "Cycle points to a block number that does not exist:", bundle: .l10n) + " " + i.detail
        case .duplicateN: return String(localized: "Block number used twice:", bundle: .l10n) + " " + i.detail
        case .noEnd: return String(localized: "No M30 / M02 at the end.", bundle: .l10n)
        case .noDecimal: return String(localized: "No decimal point — some controls read this as µm:", bundle: .l10n) + " " + i.detail
        case .unknownLetter: return String(localized: "Unexpected character:", bundle: .l10n) + " " + i.detail
        }
    }
}
