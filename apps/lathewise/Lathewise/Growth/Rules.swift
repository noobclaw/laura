import Foundation

/// Free tier (PLAN §10): every calculator, all templates and tangent points for short profiles are free; the
/// programming layer is Pro.
struct ProLimits: Equatable {
    static let freeElements = 4
    var isPro: Bool

    func canUse(elements n: Int) -> Bool { isPro || n <= ProLimits.freeElements }
    var canCompensate: Bool { isPro }
    var canMakePrograms: Bool { isPro }
    var canSeeTolerances: Bool { isPro }
    var canPreviewPasses: Bool { isPro }
}

/// When to show the two-step "Is Lathewise helping?" card (PLAN §11).
struct ReviewGate {
    static let minDaysInstalled: Double = 3
    static let minDaysBetween: Double = 30
    static let programsBeforeAsking = 3
    static let calculationsBeforeAsking = 10

    var installedAt: Date
    var lastAskedAt: Date?
    var programs: Int
    var calculations: Int

    struct Context { var now: Date; var paywallOpen: Bool }

    func shouldAsk(_ c: Context) -> Bool {
        if c.paywallOpen { return false }
        if c.now.timeIntervalSince(installedAt) < ReviewGate.minDaysInstalled * 86_400 { return false }
        if let last = lastAskedAt, c.now.timeIntervalSince(last) < ReviewGate.minDaysBetween * 86_400 { return false }
        return programs >= ReviewGate.programsBeforeAsking || calculations >= ReviewGate.calculationsBeforeAsking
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
                   programs: d.integer(forKey: "review.programs"),
                   calculations: d.integer(forKey: "review.calcs"))
    }
    func programMade() { d.set(d.integer(forKey: "review.programs") + 1, forKey: "review.programs") }
    func calculated() { d.set(d.integer(forKey: "review.calcs") + 1, forKey: "review.calcs") }
    func asked(now: Date = Date()) { d.set(now, forKey: "review.lastAskedAt") }
}

enum AppInfo {
    /// Filled in once App Store Connect assigns the ID; until then "Rate" uses the system prompt.
    static let appStoreID: String? = "6844311104"
    static let privacyURL = URL(string: "https://256btc.com/privacy/lathewise/")!
    static func privacyURL(language: String) -> URL {
        var c = URLComponents(url: privacyURL, resolvingAgainstBaseURL: false)!
        c.queryItems = [URLQueryItem(name: "lang", value: language)]
        return c.url!
    }
    static func feedbackURL() -> URL {
        var c = URLComponents(string: "https://256btc.com/support/")!
        c.queryItems = [URLQueryItem(name: "app", value: "lathewise"), URLQueryItem(name: "v", value: version)]
        return c.url!
    }
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0" }
    static var writeReviewURL: URL? {
        appStoreID.flatMap { URL(string: "https://apps.apple.com/app/id\($0)?action=write-review") }
    }
}
