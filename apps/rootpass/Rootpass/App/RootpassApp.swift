import StoreKit
import SwiftUI

@main
struct RootpassApp: App {
    @State private var model: AppModel

    init() {
        if ProcessInfo.processInfo.arguments.contains("-UITourReset") { AppModel.resetAllData() }
        _model = State(initialValue: AppModel())
    }

    static var forcedScheme: ColorScheme? {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-UITourLight") { return .light }
        if args.contains("-UITourDark") { return .dark }
        return nil
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.locale, model.language.locale)
                .id(model.language.code)
                .tint(Theme.accent)
                .preferredColorScheme(RootpassApp.forcedScheme)
        }
    }
}

/// Shared nav-bar trailing items: gear → settings.
struct SettingsToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button { model.showSettings = true } label: {
                Image(systemName: "gearshape").font(.body.weight(.semibold))
            }
            .accessibilityLabel(Text("Settings"))
            .accessibilityIdentifier("open-settings")
        }
    }
}

enum AppTab: Int { case calculate, templates, data }

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = .calculate
    @State private var templateRequest: TemplateRequest?

    var body: some View {
        @Bindable var model = model
        TabView(selection: $tab) {
            CalcHomeView(onMakeTemplate: { req in templateRequest = req; tab = .templates })
                .tabItem { Label("Calculate", systemImage: "function") }
                .tag(AppTab.calculate)
            TemplatesView(request: $templateRequest)
                .tabItem { Label("Templates", systemImage: "printer") }
                .tag(AppTab.templates)
            PipeDataView()
                .tabItem { Label("Pipe data", systemImage: "circle.circle") }
                .tag(AppTab.data)
        }
        .sheet(isPresented: $model.showSettings) { SettingsView() }
        // Settings presents its own paywall; the root one only shows when Settings is closed.
        .sheet(item: Binding(get: { model.showSettings ? nil : model.paywall }, set: { model.paywall = $0 })) { reason in PaywallView(reason: reason) }
        .overlay(alignment: .bottom) {
            if model.showReviewCard {
                ReviewCard().padding(.horizontal, Theme.s3).padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Theme.medium, value: model.showReviewCard)
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-UITourTemplates") { tab = .templates }
            if args.contains("-UITourData") { tab = .data }
        }
    }
}

/// Two-step review prompt: ask how it's going first; only happy users see the system sheet.
struct ReviewCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL

    var body: some View {
        Plate {
            VStack(alignment: .leading, spacing: Theme.s2) {
                Text("Is Rootpass saving you time on the job?").font(.headline).foregroundStyle(Theme.ink)
                HStack(spacing: Theme.s2) {
                    SecondaryButton(title: "Not yet", systemImage: "bubble.left", id: "review-no") {
                        model.showReviewCard = false
                        openURL(AppInfo.feedbackURL())
                    }
                    SecondaryButton(title: "Yes", systemImage: "hand.thumbsup", id: "review-yes") {
                        model.showReviewCard = false
                        requestReview()
                    }
                }
                Button("Close") { model.showReviewCard = false }
                    .font(.footnote).foregroundStyle(Theme.sub)
                    .accessibilityIdentifier("review-close")
            }
        }
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
    }
}
