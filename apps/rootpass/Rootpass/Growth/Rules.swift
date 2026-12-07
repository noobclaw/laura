import Foundation

/// Free tier (PLAN §10). The signature feature — templates — is free to try on common sizes so a
/// reviewer or a new user sees what makes Rootpass different without paying.
struct ProLimits: Equatable {
    var isPro: Bool

    func canUse(size: PipeSize) -> Bool { isPro || PipeData.freeSizes.contains(size.nps) }
    func canPrintTemplate(branch: PipeSize, header: PipeSize?) -> Bool {
        isPro || (PipeData.freeTemplateSizes.contains(branch.nps) && (header.map { PipeData.freeSizes.contains($0.nps) } ?? true))
    }
    var canExportPDF: Bool { isPro }
}

/// When to show the two-step "Enjoying Rootpass?" card (PLAN §11).
struct ReviewGate {
    static let minDaysInstalled: Double = 3
    static let minDaysBetween: Double = 30
    static let templatesBeforeAsking = 3
    static let calculationsBeforeAsking = 25

    var installedAt: Date
    var lastAskedAt: Date?
    var templatesMade: Int
    var calculations: Int

    struct Context { var now: Date; var paywallOpen: Bool }

    func shouldAsk(_ c: Context) -> Bool {
        if c.paywallOpen { return false }
        if c.now.timeIntervalSince(installedAt) < ReviewGate.minDaysInstalled * 86_400 { return false }
        if let last = lastAskedAt, c.now.timeIntervalSince(last) < ReviewGate.minDaysBetween * 86_400 { return false }
        return templatesMade >= ReviewGate.templatesBeforeAsking || calculations >= ReviewGate.calculationsBeforeAsking
    }
}

final class ReviewTracker {
    private let d: UserDefaults
    init(defaults: UserDefaults = .standard) {
        d = defaults
        if d.object(forKey: "review.installedAt") == nil { d.set(Date(), forKey: "review.installedAt") }
    }
    var gate: ReviewGate {
        ReviewGate(installedAt: d.object(forKey: "review.installedAt") as? Date ?? Date(),
                   lastAskedAt: d.object(forKey: "review.lastAskedAt") as? Date,
                   templatesMade: d.integer(forKey: "review.templates"),
                   calculations: d.integer(forKey: "review.calcs"))
    }
    func templateMade() { d.set(d.integer(forKey: "review.templates") + 1, forKey: "review.templates") }
    func calculated() { d.set(d.integer(forKey: "review.calcs") + 1, forKey: "review.calcs") }
    func asked(now: Date = Date()) { d.set(now, forKey: "review.lastAskedAt") }
}

enum AppInfo {
    /// Filled in once App Store Connect assigns the ID; until then "Rate" uses the system prompt.
    static let appStoreID: String? = "6844064791"
    static let privacyURL = URL(string: "https://256btc.com/privacy/rootpass/")!
    static func privacyURL(language: String) -> URL {
        var c = URLComponents(url: privacyURL, resolvingAgainstBaseURL: false)!
        c.queryItems = [URLQueryItem(name: "lang", value: language)]
        return c.url!
    }
    static func feedbackURL() -> URL {
        var c = URLComponents(string: "https://256btc.com/support/")!
        c.queryItems = [URLQueryItem(name: "app", value: "rootpass"), URLQueryItem(name: "v", value: version)]
        return c.url!
    }
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0" }
    static var writeReviewURL: URL? {
        appStoreID.flatMap { URL(string: "https://apps.apple.com/app/id\($0)?action=write-review") }
    }
}
