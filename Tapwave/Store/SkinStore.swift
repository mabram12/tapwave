import Foundation
import StoreKit

/// StoreKit 2 skin shop. Sideloaded builds can't buy, so SIDELOAD_BUILD adds a hidden tester unlock.
@MainActor
final class SkinStore: ObservableObject {
    @Published private(set) var products: [Product] = []
    @Published private(set) var purchased: Set<String> = []
    @Published var message: String?
    @Published var testerUnlock: Bool {
        didSet { UserDefaults.standard.set(testerUnlock, forKey: "tw.testerUnlock") }
    }

    private var updatesTask: Task<Void, Never>?

    init() {
        #if SIDELOAD_BUILD
        testerUnlock = UserDefaults.standard.bool(forKey: "tw.testerUnlock")
        #else
        testerUnlock = false
        #endif
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let tx) = update {
                    await tx.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }

    deinit { updatesTask?.cancel() }

    nonisolated static var isSideloadBuild: Bool {
        #if SIDELOAD_BUILD
        return true
        #else
        return false
        #endif
    }

    func load() async {
        do {
            let list = try await Product.products(for: StoreIDs.all)
            products = list.sorted { $0.price < $1.price }
        } catch {
            products = []
        }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var owned: Set<String> = []
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let tx) = entitlement, tx.revocationDate == nil {
                owned.insert(tx.productID)
            }
        }
        purchased = owned
    }

    func product(for id: String) -> Product? { products.first { $0.id == id } }

    func owns(productID: String) -> Bool {
        testerUnlock || purchased.contains(productID) || purchased.contains(StoreIDs.bundle)
    }

    func buy(_ id: String) async {
        guard let product = product(for: id) else {
            message = "The store isn't available right now."
            return
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let tx) = verification {
                    purchased.insert(tx.productID)
                    await tx.finish()
                    message = "Unlocked \(product.displayName)!"
                } else {
                    message = "Purchase couldn't be verified."
                }
            case .pending:
                message = "Purchase is pending approval."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "Purchase failed: \(error.localizedDescription)"
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            message = purchased.isEmpty ? "No purchases to restore." : "Purchases restored."
        } catch {
            message = "Restore failed: \(error.localizedDescription)"
        }
    }

    func isUnlocked(_ skin: Skin, stars: Int) -> Bool {
        if testerUnlock { return true }
        switch skin.unlock {
        case .free: return true
        case .stars(let needed): return stars >= needed
        case .purchase(let id): return owns(productID: id)
        }
    }
}
