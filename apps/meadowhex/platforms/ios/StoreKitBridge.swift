import Foundation
import StoreKit

@MainActor
final class StoreKitBridge {
    typealias Send = @MainActor ([String: Any]) -> Void
    private let send: Send
    private let ids = ["starter_pack","full_unlock","biome_sakura","hint_pack_s","wild_pack","hint_pack_m","hint_pack_l"].map { "com.laura.meadowhex." + $0 }
    private var items = [String: Product]()
    private var pending = [String: Transaction]()
    private var updates: Task<Void, Never>?

    init(send: @escaping Send) { self.send = send }

    func connect() {
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates { self?.deliver(result) }
            }
        }
        Task {
            for await result in Transaction.unfinished { deliver(result) }
            await owned()
        }
    }

    func handle(_ command: String, _ id: String) async {
        do {
            switch command {
            case "products":
                let list = try await Product.products(for: ids)
                items = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
                send(["type":"products", "items":items.mapValues { $0.displayPrice }])
            case "buy":
                guard let item = items[id] else { send(["type":"error"]); return }
                if case .success(let result) = try await item.purchase() { deliver(result) }
            case "restore":
                try await AppStore.sync()
                await owned()
            case "finish":
                // Finish only after JavaScript persists its transaction receipt.
                if let transaction = pending.removeValue(forKey:id) { await transaction.finish() }
            default: break
            }
        } catch {
            if command == "products" { send(["type":"products", "items":[String:String]()]) }
            else { send(["type":"error"]) }
        }
    }

    private func owned() async {
        for await result in Transaction.currentEntitlements { deliver(result) }
    }

    private func deliver(_ result: VerificationResult<Transaction>) {
        guard case .verified(let tx) = result, ids.contains(tx.productID), tx.revocationDate == nil else { return }
        let id = String(tx.id)
        pending[id] = tx
        send(["type":"grant","sku":tx.productID,"transaction":id])
    }
    deinit { updates?.cancel() }
}
