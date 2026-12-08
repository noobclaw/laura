import SafariServices
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @State private var showPrivacy = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section {
                    NavigationLink { LanguagePicker() } label: {
                        HStack {
                            Label("Language", systemImage: "globe")
                            Spacer()
                            Text(verbatim: model.language.override.map(AppLanguage.nativeName) ?? String(localized: "System", bundle: .l10n))
                                .foregroundStyle(Theme.sub)
                        }
                    }
                    .accessibilityIdentifier("settings-language")
                    // Privacy sits on the first screen of Settings, right under Language, and opens in the app.
                    Button { showPrivacy = true } label: {
                        HStack {
                            Label("Privacy policy", systemImage: "hand.raised")
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.sub)
                        }
                        .contentShape(Rectangle())
                    }
                    .foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("settings-privacy")
                }
                Section { proCard }
                Section("Programs") {
                    Picker("Control", selection: $model.dialect) {
                        ForEach(Dialect.allCases) { d in Text(verbatim: d.displayName).tag(d) }
                    }
                    .accessibilityIdentifier("settings-dialect")
                    Picker("Decimal places", selection: $model.decimals) {
                        Text(verbatim: "2").tag(2)
                        Text(verbatim: "3").tag(3)
                        Text(verbatim: "4").tag(4)
                    }
                    .accessibilityIdentifier("settings-decimals")
                    Picker("Default nose R", selection: $model.defaultNose) {
                        ForEach([0.2, 0.4, 0.8, 1.2, 1.6], id: \.self) { r in Text(verbatim: "R\(NC.plain(r))").tag(r) }
                    }
                    .accessibilityIdentifier("settings-nose")
                }
                Section {
                    Button {
                        if let url = AppInfo.writeReviewURL { openURL(url) } else { requestReview() }
                    } label: { Label("Rate Lathewise", systemImage: "star") }
                        .accessibilityIdentifier("settings-rate")
                    ShareLink(item: String(localized: "Lathewise — tangent points, nose radius compensation and G71 programs for CNC lathe turners. Search “Lathewise” on the App Store.", bundle: .l10n)) {
                        Label("Tell a turner about Lathewise", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("settings-share")
                    Link(destination: AppInfo.feedbackURL()) { Label("Send feedback", systemImage: "envelope") }
                } footer: {
                    Text("Lathewise collects no data and works fully offline.")
                }
                Section("About the data") {
                    Text("Geometry is calculated exactly from the numbers you enter. Metric thread limits (6g/6h/6H/6G) are ISO 965-2 / GB/T 197 values; other threads show basic sizes from their standards. Programs follow the FANUC-style cycles shared by GSK, SYNTEC and KND controls. Always check a program on your control before cutting.")
                        .font(.footnote).foregroundStyle(Theme.sub)
                    LabeledContent("Version") { Text(verbatim: AppInfo.version).monospacedDigit() }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(Text("Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("settings-done") } }
            .sheet(isPresented: $showPrivacy) {
                SafariView(url: AppInfo.privacyURL(language: AppLanguage.currentCode)).ignoresSafeArea()
            }
            .sheet(item: $model.paywall) { reason in PaywallView(reason: reason) }
        }
    }

    @ViewBuilder private var proCard: some View {
        if model.store.isPro {
            Label("Lathewise Pro is unlocked", systemImage: "checkmark.seal.fill")
                .font(.headline).foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
        } else {
            Button { model.paywall = .settings } label: {
                HStack(spacing: Theme.s3) {
                    BrandMark().frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lathewise Pro").font(.headline).foregroundStyle(Theme.ink)
                        Text("Programs, nose compensation, thread limits — one payment").font(.caption).foregroundStyle(Theme.sub)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Theme.sub)
                }
            }
            .accessibilityIdentifier("settings-pro")
        }
    }
}

struct LanguagePicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Button { model.language.select(nil) } label: {
                row(String(localized: "Follow system", bundle: .l10n), selected: model.language.override == nil)
            }
            ForEach(AppLanguage.supported, id: \.self) { code in
                Button { model.language.select(code) } label: { row(AppLanguage.nativeName(code), selected: model.language.override == code) }
                    .accessibilityIdentifier("lang-\(code)")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(Text("Language"))
    }

    private func row(_ name: String, selected: Bool) -> some View {
        HStack {
            Text(verbatim: name).foregroundStyle(Theme.ink)
            Spacer()
            if selected { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

/// Small mark used on the Pro card and paywall: a turned part with a teal tangent point.
struct BrandMark: View {
    var body: some View {
        GeometryReader { g in
            let d = min(g.size.width, g.size.height)
            Image("BrandIcon").resizable().scaledToFit()
                .frame(width: d, height: d)
                .clipShape(RoundedRectangle(cornerRadius: d * 0.225, style: .continuous))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityHidden(true)
    }
}

struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let reason: ProReason
    @State private var showPrivacy = false

    var body: some View {
        let pro = model.store
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 10) {
                        Image("BrandIcon").resizable().scaledToFit().frame(width: 76, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                            .accessibilityHidden(true)
                        Text("Lathewise Pro").font(.system(size: 30, weight: .bold)).foregroundStyle(Theme.ink)
                        Text(reason.headline).font(.system(size: 14)).foregroundStyle(Theme.sub)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("paywall-title")
                    }
                    .frame(maxWidth: .infinity)
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("One payment, unlocked for good").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                            Text("Everything · no subscription").font(.system(size: 13)).foregroundStyle(Theme.sub)
                        }
                        Spacer()
                        if let price = pro.displayPrice {
                            Text(verbatim: price).font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                                .minimumScaleFactor(0.6).lineLimit(1)
                        }
                    }
                    .padding(18)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                    VStack(alignment: .leading, spacing: 14) {
                        feature("chevron.left.forwardslash.chevron.right", "G71/G72/G73/G70, G92/G76, G75/G74 and macro programs")
                        feature("scope", "Nose radius compensation for the whole profile")
                        feature("point.topleft.down.to.point.bottomright.curvepath", "Profiles of any length, with every roughing pass drawn")
                        feature("ruler", "Thread tolerance limits and infeed passes")
                        feature("wifi.slash", "Works offline — no account, no membership, nothing to renew")
                    }
                    if pro.isPro {
                        Label("Lathewise Pro is unlocked", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(Theme.accentInk)
                    } else {
                        Button { Task { await pro.purchase(); if pro.isPro { dismiss() } } } label: {
                            HStack(spacing: 8) {
                                if pro.isPurchasing { ProgressView().tint(Theme.onAccent) }
                                if let price = pro.displayPrice {
                                    Text("Unlock Pro · \(price)")
                                } else if pro.loadFailed {
                                    Text("Unlock Pro")
                                } else {
                                    ProgressView().tint(Theme.onAccent); Text("Connecting to the App Store")
                                }
                            }
                            .font(.system(size: 19, weight: .bold))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(Theme.onAccent)
                            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                        .disabled(pro.isPurchasing)
                        .accessibilityIdentifier("paywall-buy")
                        Text("One payment, yours for good. Not a subscription. Shared with your family.")
                            .font(.caption).foregroundStyle(Theme.sub).frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                        if pro.loadFailed {
                            HStack(alignment: .firstTextBaseline) {
                                Image(systemName: "info.circle").foregroundStyle(Theme.sub)
                                Text("The App Store isn’t reachable right now. Check your connection and try again.")
                                    .font(.caption).foregroundStyle(Theme.ink)
                                Spacer(minLength: 4)
                                Button("Retry") { Task { await pro.load() } }.font(.caption.weight(.semibold))
                            }
                            .padding(12)
                            .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                        }
                        Button { Task { await pro.restore() } } label: {
                            HStack { Text("Restore Purchases"); if pro.isRestoring { ProgressView() } }
                                .font(.system(size: 16, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .foregroundStyle(Theme.ink)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: Theme.rField, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("paywall-restore")
                    }
                    if let m = pro.message {
                        Text(verbatim: m).font(.footnote).foregroundStyle(Theme.sub)
                    }
                    Button { showPrivacy = true } label: {
                        Text("Privacy policy").font(.footnote).underline()
                    }
                    .foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("paywall-privacy")
                }
                .padding(Theme.s3)
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.accessibilityIdentifier("paywall-close") } }
            .sheet(isPresented: $showPrivacy) {
                SafariView(url: AppInfo.privacyURL(language: AppLanguage.currentCode)).ignoresSafeArea()
            }
        }
        .accessibilityIdentifier("paywall")
        .onDisappear { pro.message = nil }
    }

    private func feature(_ icon: String, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 19)).foregroundStyle(Theme.accentInk).frame(width: 28)
            Text(text).font(.system(size: 15)).foregroundStyle(Theme.ink)
        }
    }
}

/// In-app browser for the privacy page, so the user stays in the app.
struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let vc = SFSafariViewController(url: url)
        vc.preferredControlTintColor = UIColor(Theme.accent)
        return vc
    }
    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}
