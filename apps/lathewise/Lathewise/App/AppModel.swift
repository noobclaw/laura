import Foundation
import Observation
import SwiftUI

/// Everything the profile screen edits; saved on every change so nothing is lost when the app is closed.
struct ProfileJob: Codable, Equatable {
    var profile: Profile
    var isInternal: Bool
    var cut: CutSettings
    var template: ProfileTemplate?

    static func from(_ t: ProfileTemplate, base: CutSettings = CutSettings()) -> ProfileJob {
        var cut = base
        cut.stockX = t.stock
        if t == .innerArcGroove { cut.noseRadius = 1.5 }
        return ProfileJob(profile: t.profile, isInternal: t.isInternal, cut: cut, template: t)
    }
}

struct ThreadJob: Codable, Equatable {
    var family: ThreadFamily = .metric
    var sizeName: String = "M20"
    var customD = 20.0
    var customP = 2.5
    var tolerance: ToleranceClass = .g6
    var cut = ThreadCut()
}

struct SavedJob: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case profile, thread, program }
    var id = UUID()
    var name: String
    var date: Date
    var kind: Kind
    var profile: ProfileJob?
    var thread: ThreadJob?
    var program: SavedProgram?
}

/// Small Codable value stored as JSON under one UserDefaults key.
enum Persist {
    static func load<T: Decodable>(_ key: String, default value: T) -> T {
        guard let data = UserDefaults.standard.data(forKey: key), let v = try? JSONDecoder().decode(T.self, from: data) else { return value }
        return v
    }
    static func save<T: Encodable>(_ key: String, _ value: T) {
        if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: key) }
    }
}

@MainActor
@Observable
final class AppModel {
    let language = AppLanguage()
    let store = ProStore()
    @ObservationIgnored let review = ReviewTracker()

    var paywall: ProReason?
    var showReviewCard = false
    var showSettings = false

    var profileJob: ProfileJob { didSet { Persist.save("lathewise.profileJob", profileJob) } }
    var threadJob: ThreadJob { didSet { Persist.save("lathewise.threadJob", threadJob) } }
    var taper: TaperInput { didSet { Persist.save("lathewise.taper", taper) } }
    var groove: GrooveInput { didSet { Persist.save("lathewise.groove", groove) } }
    var curve: CurveInput { didSet { Persist.save("lathewise.curve", curve) } }
    var worm: WormInput { didSet { Persist.save("lathewise.worm", worm) } }
    var dovetail: DovetailInput { didSet { Persist.save("lathewise.dovetail", dovetail) } }
    var knurl: KnurlInput { didSet { Persist.save("lathewise.knurl", knurl) } }
    var oilGroove: OilGrooveInput { didSet { Persist.save("lathewise.oil", oilGroove) } }
    var drill: DrillInput { didSet { Persist.save("lathewise.drill", drill) } }
    var fits: FitInput { didSet { Persist.save("lathewise.fits", fits) } }
    var jobs: [SavedJob] { didSet { Persist.save("lathewise.jobs", jobs) } }

    /// Control family for generated programs.
    var dialect: Dialect { didSet { UserDefaults.standard.set(dialect.rawValue, forKey: "lathewise.dialect") } }
    /// Default nose radius for new jobs.
    var defaultNose: Double { didSet { UserDefaults.standard.set(defaultNose, forKey: "lathewise.nose") } }
    /// Decimal places shown in result tables (programs always use 3).
    var decimals: Int { didSet { UserDefaults.standard.set(decimals, forKey: "lathewise.decimals") } }

    init() {
        let d = UserDefaults.standard
        dialect = Dialect(rawValue: d.string(forKey: "lathewise.dialect") ?? "") ?? .fanuc
        defaultNose = d.object(forKey: "lathewise.nose") as? Double ?? 0.4
        decimals = d.object(forKey: "lathewise.decimals") as? Int ?? 3
        profileJob = Persist.load("lathewise.profileJob", default: ProfileJob.from(.stepFillet))
        threadJob = Persist.load("lathewise.threadJob", default: ThreadJob())
        taper = Persist.load("lathewise.taper", default: TaperInput())
        groove = Persist.load("lathewise.groove", default: GrooveInput())
        curve = Persist.load("lathewise.curve", default: CurveInput())
        worm = Persist.load("lathewise.worm", default: WormInput())
        dovetail = Persist.load("lathewise.dovetail", default: DovetailInput())
        knurl = Persist.load("lathewise.knurl", default: KnurlInput())
        oilGroove = Persist.load("lathewise.oil", default: OilGrooveInput())
        drill = Persist.load("lathewise.drill", default: DrillInput())
        fits = Persist.load("lathewise.fits", default: FitInput())
        jobs = Persist.load("lathewise.jobs", default: [])
    }

    var limits: ProLimits { ProLimits(isPro: store.isPro) }

    func num(_ v: Double) -> String { String(format: "%.\(decimals)f", v) }

    // MARK: Paywall

    func requirePro(_ reason: ProReason) -> Bool {
        if store.isPro { return true }
        paywall = reason
        return false
    }

    // MARK: Jobs

    func saveProfileJob(named name: String) {
        jobs.insert(SavedJob(name: name, date: Date(), kind: .profile, profile: profileJob), at: 0)
    }

    func saveThreadJob(named name: String) {
        jobs.insert(SavedJob(name: name, date: Date(), kind: .thread, thread: threadJob), at: 0)
    }

    /// Saves a program; with `id` of an existing program job, updates it in place.
    @discardableResult
    func saveProgram(named name: String, text: String, id: UUID? = nil) -> UUID {
        if let id, let i = jobs.firstIndex(where: { $0.id == id }) {
            jobs[i].name = name; jobs[i].date = Date(); jobs[i].program = SavedProgram(text: text)
            return id
        }
        let job = SavedJob(name: name, date: Date(), kind: .program, program: SavedProgram(text: text))
        jobs.insert(job, at: 0)
        return job.id
    }

    // MARK: Review (two-step, PLAN §11)

    func noteCalculation() {
        review.calculated()
        considerReview()
    }

    func noteProgram() {
        review.programMade()
        considerReview()
    }

    private func considerReview() {
        if ProcessInfo.processInfo.arguments.contains("-UITour") { return }
        if review.gate.shouldAsk(.init(now: Date(), paywallOpen: paywall != nil)) {
            review.asked()
            showReviewCard = true
        }
    }

    /// UI tests start from a clean slate.
    static func resetAllData() {
        let d = UserDefaults.standard
        for k in d.dictionaryRepresentation().keys where k.hasPrefix("lathewise.") || k.hasPrefix("review.") {
            d.removeObject(forKey: k)
        }
    }
}
