import Foundation
import Observation
import StoreKit
import SwiftUI

/// App-wide state: language, Pro, user preferences, paywall and review prompts.
@MainActor
@Observable
final class AppModel {
    let language = AppLanguage()
    let store = ProStore()
    @ObservationIgnored let review = ReviewTracker()

    var paywall: ProReason?
    var showReviewCard = false
    var showSettings = false

    /// Fraction precision for displayed lengths (8, 16, 32 or 64).
    var denominator: Int { didSet { UserDefaults.standard.set(denominator, forKey: "rootpass.denominator") } }
    /// Default root gap added between pipe and fitting on every weld (inches).
    var rootGap: Double { didSet { UserDefaults.standard.set(rootGap, forKey: "rootpass.gap") } }
    /// Show millimetres next to every length.
    var showMetric: Bool { didSet { UserDefaults.standard.set(showMetric, forKey: "rootpass.metric") } }

    init() {
        let d = UserDefaults.standard
        denominator = d.object(forKey: "rootpass.denominator") as? Int ?? 16
        rootGap = d.object(forKey: "rootpass.gap") as? Double ?? 0.125
        showMetric = d.bool(forKey: "rootpass.metric")
    }

    var limits: ProLimits { ProLimits(isPro: store.isPro) }

    func format(_ inches: Double) -> String { Length.format(inches, denominator: denominator) }

    // MARK: Paywall

    func requirePro(_ reason: ProReason) -> Bool {
        if store.isPro { return true }
        paywall = reason
        return false
    }

    // MARK: Review (two-step, PLAN §11)

    func noteCalculation() {
        review.calculated()
        considerReview()
    }

    func noteTemplate() {
        review.templateMade()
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
        for k in d.dictionaryRepresentation().keys where k.hasPrefix("rootpass.") || k.hasPrefix("review.") {
            d.removeObject(forKey: k)
        }
    }
}
