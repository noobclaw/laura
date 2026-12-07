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
                Section("Measurements") {
                    Picker("Round to", selection: $model.denominator) {
                        Text(verbatim: "1/8\"").tag(8)
                        Text(verbatim: "1/16\"").tag(16)
                        Text(verbatim: "1/32\"").tag(32)
                        Text(verbatim: "1/64\"").tag(64)
                    }
                    .accessibilityIdentifier("settings-round")
                    Picker("Default root gap", selection: $model.rootGap) {
                        Text("None").tag(0.0)
                        Text(verbatim: "1/16\"").tag(0.0625)
                        Text(verbatim: "3/32\"").tag(0.09375)
                        Text(verbatim: "1/8\"").tag(0.125)
                        Text(verbatim: "5/32\"").tag(0.15625)
                        Text(verbatim: "3/16\"").tag(0.1875)
                    }
                    .accessibilityIdentifier("settings-gap")
                    Toggle("Show millimetres too", isOn: $model.showMetric)
                        .accessibilityIdentifier("settings-metric")
                }
                Section {
                    Button {
                        if let url = AppInfo.writeReviewURL { openURL(url) } else { requestReview() }
                    } label: { Label("Rate Rootpass", systemImage: "star") }
                        .accessibilityIdentifier("settings-rate")
                    ShareLink(item: String(localized: "Rootpass — pipe offsets and 1:1 wrap-around templates for fitters and welders. Search “Rootpass” on the App Store.", bundle: .l10n)) {
                        Label("Tell a fitter about Rootpass", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("settings-share")
                    Link(destination: AppInfo.feedbackURL()) { Label("Send feedback", systemImage: "envelope") }
                } footer: {
                    Text("Rootpass collects no data and works fully offline.")
                }
                Section("About the data") {
                    Text("Pipe outside diameters and wall thicknesses are nominal carbon-steel values from ASME B36.10M. Elbow take-outs use the standard long-radius (1.5 × NPS) and short-radius (1 × NPS) centerline radii. Results are a layout aid — always measure and verify before cutting.")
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
            Label("Rootpass Pro is unlocked", systemImage: "checkmark.seal.fill")
                .font(.headline).foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
        } else {
            Button { model.paywall = .settings } label: {
                HStack(spacing: Theme.s3) {
                    ProBadge().frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Rootpass Pro").font(.headline).foregroundStyle(Theme.ink)
                        Text("Every pipe size, PDF templates — one payment").font(.caption).foregroundStyle(Theme.sub)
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

/// Small mark used on the Pro card and paywall: pipe end with a glowing root bead.
struct ProBadge: View {
    var body: some View {
        Canvas { ctx, size in
            let d = min(size.width, size.height)
            let r = CGRect(x: (size.width - d) / 2 + 3, y: (size.height - d) / 2 + 3, width: d - 6, height: d - 6)
            ctx.stroke(Path(ellipseIn: r), with: .color(Theme.soapstone.opacity(0.5)), lineWidth: d * 0.12)
            var arc = Path()
            arc.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: r.width / 2, startAngle: .degrees(130), endAngle: .degrees(410), clockwise: false)
            ctx.stroke(arc, with: .color(Theme.accent), style: StrokeStyle(lineWidth: d * 0.12, lineCap: .round))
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
                VStack(alignment: .leading, spacing: Theme.s4) {
                    ProBadge().frame(width: 96, height: 96).frame(maxWidth: .infinity)
                    Text(reason.headline)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityIdentifier("paywall-title")
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        feature("printer", "1:1 templates for every pipe size, 1/8\" to 48\"")
                        feature("doc.richtext", "Save templates as PDFs to print anywhere")
                        feature("circle.circle", "Full pipe data and elbow take-outs to 48\"")
                        feature("wifi.slash", "Works offline — no account, nothing to renew")
                    }
                    Text("One payment, yours for good. Not a subscription. Shared with your family.")
                        .font(.subheadline).foregroundStyle(Theme.sub)
                    if pro.isPro {
                        Label("Rootpass Pro is unlocked", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(Theme.accent)
                    } else {
                        Button { Task { await pro.purchase(); if pro.isPro { dismiss() } } } label: {
                            HStack {
                                if pro.isPurchasing { ProgressView().tint(Theme.onAccent) }
                                if let price = pro.displayPrice {
                                    Text("Unlock Pro · \(price)")
                                } else if pro.loadFailed {
                                    Text("Unlock Pro")
                                } else {
                                    Text("Unlock Pro"); ProgressView().tint(Theme.onAccent)
                                }
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .foregroundStyle(Theme.onAccent)
                            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                        .disabled(pro.isPurchasing)
                        .accessibilityIdentifier("paywall-buy")
                        if pro.loadFailed {
                            HStack {
                                Text("The App Store isn’t reachable right now. Check your connection and try again.")
                                    .font(.caption).foregroundStyle(Theme.warn)
                                Button("Retry") { Task { await pro.load() } }.font(.caption.weight(.semibold))
                            }
                        }
                        Button { Task { await pro.restore() } } label: {
                            HStack { Text("Restore Purchases"); if pro.isRestoring { ProgressView() } }
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .foregroundStyle(Theme.accent)
                                .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: Theme.rCard, style: .continuous))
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
        HStack(spacing: Theme.s3) {
            Image(systemName: icon).font(.title3).foregroundStyle(Theme.accent).frame(width: 30)
            Text(text).foregroundStyle(Theme.ink)
        }
    }
}

/// In-app browser for the privacy page, so the user stays in Rootpass.
struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let vc = SFSafariViewController(url: url)
        vc.preferredControlTintColor = UIColor(Theme.accent)
        return vc
    }
    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}
