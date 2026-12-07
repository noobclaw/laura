import StoreKit
import SwiftUI

@main
struct LathewiseApp: App {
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
                .preferredColorScheme(LathewiseApp.forcedScheme)
        }
    }
}

/// Shared nav-bar trailing item: gear → settings.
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

enum AppTab: Int { case profile, thread, tools, jobs }

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = .profile

    var body: some View {
        @Bindable var model = model
        TabView(selection: $tab) {
            ProfileView()
                .tabItem { Label("Profile", systemImage: "point.topleft.down.to.point.bottomright.curvepath") }
                .tag(AppTab.profile)
            ThreadView()
                .tabItem { Label("Threads", systemImage: "line.3.horizontal.decrease") }
                .tag(AppTab.thread)
            ToolsView()
                .tabItem { Label("Tools", systemImage: "square.grid.2x2") }
                .tag(AppTab.tools)
            JobsView(openProfile: { tab = .profile }, openThread: { tab = .thread })
                .tabItem { Label("Jobs", systemImage: "tray.full") }
                .tag(AppTab.jobs)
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
            if args.contains("-UITourThread") { tab = .thread }
            if args.contains("-UITourTools") { tab = .tools }
            if args.contains("-UITourJobs") { tab = .jobs }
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
                Text("Is Lathewise saving you time at the machine?").font(.headline).foregroundStyle(Theme.ink)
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
