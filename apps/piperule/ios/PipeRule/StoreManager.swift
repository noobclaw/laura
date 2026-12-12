import SwiftUI
import StoreKit

enum EntitlementEvidence {
    case verified, revoked, synchronizedEmpty, unavailable
    func resolve(cached: Bool) -> Bool {
        switch self {
        case .verified: return true
        case .revoked, .synchronizedEmpty: return false
        case .unavailable: return cached
        }
    }
}

@MainActor @Observable
final class StoreManager {
    nonisolated static let productID = "com.laura.piperule.pro_unlock"
    private(set) var pro = UserDefaults.standard.bool(forKey: StoreManager.productID)
    private var product: Product?
    var price: String { product?.displayPrice ?? "$14.99" }
    var status = ""
    var busy = false
    private var listening: Task<Void,Never>?

    func start() async {
        if listening == nil {
            listening = Task { [weak self] in
                for await update in StoreKit.Transaction.updates {
                    guard case .verified(let tx) = update, tx.productID == Self.productID else { continue }
                    self?.apply(tx.revocationDate == nil ? .verified : .revoked)
                    await tx.finish()
                }
            }
        }
        await refresh(manual:false)
        product = try? await Product.products(for:[Self.productID]).first
    }
    private func apply(_ evidence: EntitlementEvidence) {
        pro = evidence.resolve(cached:pro)
        UserDefaults.standard.set(pro, forKey:Self.productID)
    }
    private func refresh(manual: Bool) async {
        for await entry in StoreKit.Transaction.currentEntitlements {
            if case .unverified(let tx,_) = entry, tx.productID == Self.productID {
                apply(.unavailable)
                if manual { status = "failed" }
                return
            }
            if case .verified(let tx) = entry, tx.productID == Self.productID {
                apply(tx.revocationDate == nil ? .verified : .revoked)
                if manual { status = pro ? "active" : "none_found" }
                return
            }
        }
        // Keep the last verified state on an empty offline scan. Reconcile after sync.
        if manual { apply(.synchronizedEmpty); status = "none_found" }
        else if case .verified(let latest)? = await StoreKit.Transaction.latest(for:Self.productID),
                latest.revocationDate != nil { apply(.revoked) }
        else { apply(.unavailable) }
    }
    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do { try await AppStore.sync(); await refresh(manual:true) }
        catch { status = "failed" }
    }
    func buy() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if product == nil { product = try await Product.products(for:[Self.productID]).first }
            guard let product, product.type == .nonConsumable else { status = "failed"; return }
            switch try await product.purchase() {
            case .success(.verified(let tx)) where tx.productID == Self.productID:
                apply(tx.revocationDate == nil ? .verified : .revoked)
                await tx.finish()
            case .pending: status = "pending"
            case .userCancelled: break
            default: status = "failed"
            }
        } catch { status = "failed" }
    }
}
