import SwiftUI
import StoreKit

@MainActor
final class Store: ObservableObject {
    private let sku="com.laura.quiltcut.pro_unlock"
    @Published private(set) var pro=UserDefaults.standard.bool(forKey:"owned")
    @Published var price="$14.99"
    @Published var status=""
    @Published var busy=false
    private var product:Product?
    private var listener:Task<Void,Never>?
    init() {
        listener=Task { [weak self] in
            for await update in StoreKit.Transaction.updates {
                guard let self, case .verified(let tx)=update, tx.productID==self.sku else { continue }
                await self.refresh()
                self.status=self.pro ? "done" : ""
                await tx.finish()
            }
        }
    }
    deinit { listener?.cancel() }
    func refresh() async {
        var active=false
        for await entry in StoreKit.Transaction.currentEntitlements {
            if case .verified(let tx)=entry, tx.productID==sku, tx.revocationDate==nil { active=true }
        }
        pro=active
        UserDefaults.standard.set(active,forKey:"owned")
    }
    func load() async {
        await refresh()
        product=try? await Product.products(for: ["com.laura.quiltcut.pro_unlock"]).first
        if let product { price=product.displayPrice }
    }
    func purchasePro() async {
        guard !busy else { return }
        busy=true; status=""
        defer { busy=false }
        if product==nil { await load() }
        guard let product else { status="error"; return }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let tx) = verification, tx.productID == sku, tx.revocationDate == nil else {
                    status="error"; return
                }
                pro=true
                UserDefaults.standard.set(true,forKey:"owned")
                await tx.finish()
                status="done"
            case .pending: status="pending"
            case .userCancelled: break
            default: status="error"
            }
        } catch { status="error" }
    }
    func restore() async {
        guard !busy else { return }
        busy=true; status=""
        defer { busy=false }
        do {
            try await AppStore.sync()
            await refresh()
            status=pro ? "done" : "none"
        } catch { status="error" }
    }
}
