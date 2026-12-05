import Foundation
import StoreKit

/// Rewarded ad placements from the PRD.
enum RewardedPlacement: String {
    case rerollUpgrades
    case revive
    case doubleGold
}

/// Seam for AdMob + UMP. Ad-gated buttons are only shown while `isAvailable` is true.
@MainActor
protocol RewardedAdService: AnyObject {
    var isAvailable: Bool { get }
    /// Shows a rewarded ad; returns true when the reward was earned.
    func showRewarded(for placement: RewardedPlacement) async -> Bool
}

/// Release builds ship without an ad SDK, so every ad placement is hidden.
@MainActor
final class UnavailableAdService: RewardedAdService {
    var isAvailable: Bool { false }
    func showRewarded(for placement: RewardedPlacement) async -> Bool { false }
}

#if DEBUG
/// Debug-only stand-in so the ad flows can be exercised without SDK keys.
@MainActor
final class SimulatedAdService: RewardedAdService {
    var isAvailable: Bool { true }

    func showRewarded(for placement: RewardedPlacement) async -> Bool {
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        return true
    }
}
#endif

/// IAP catalog. Product ids must match the in-app purchases in App Store Connect
/// and `VoxelSwarm.storekit`.
enum StoreProduct: String, CaseIterable, Identifiable {
    case starterPack = "voxelswarm.starterpack"
    case doubleGold = "voxelswarm.doublegold"
    case goldPackSmall = "voxelswarm.gold.small"
    case goldPackLarge = "voxelswarm.gold.large"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .starterPack: return "Starter Pack"
        case .doubleGold: return "Permanent 2x Gold"
        case .goldPackSmall: return "Pouch of Gold"
        case .goldPackLarge: return "Vault of Gold"
        }
    }

    var detail: String {
        switch self {
        case .starterPack: return "Unlock Dash + 3,000 gold. One-time purchase."
        case .doubleGold: return "Every run pays out double gold, forever."
        case .goldPackSmall: return "2,000 gold for characters and upgrades."
        case .goldPackLarge: return "12,000 gold. Best value."
        }
    }

    var symbolName: String {
        switch self {
        case .starterPack: return "gift.fill"
        case .doubleGold: return "dollarsign.arrow.circlepath"
        case .goldPackSmall: return "bag.fill"
        case .goldPackLarge: return "shippingbox.fill"
        }
    }

    var isNonConsumable: Bool { self == .starterPack || self == .doubleGold }
}

enum PurchaseOutcome {
    case purchased
    case pending
    case cancelled
    case failed
}

@MainActor
protocol PurchaseService: AnyObject {
    /// Localized prices of the products the App Store returned; empty while unavailable.
    var displayPrices: [StoreProduct: String] { get }
    /// Starts listening for transactions. Every verified purchase is passed to `grant` before it is
    /// finished, and every refunded non-consumable to `revoke`.
    func start(grant: @escaping (StoreProduct, _ transactionID: UInt64) -> Void, revoke: @escaping (StoreProduct) -> Void)
    func loadProducts() async
    /// A `.purchased` outcome has already been passed to `grant`.
    func purchase(_ product: StoreProduct) async -> PurchaseOutcome
    /// Non-consumables the user owns; `syncWithAppStore` forces a refresh (Restore Purchases).
    func ownedNonConsumables(syncWithAppStore: Bool) async -> [StoreProduct]
}

/// StoreKit 2 implementation.
@MainActor
final class StoreKitPurchaseService: PurchaseService {
    private(set) var displayPrices: [StoreProduct: String] = [:]
    private var grant: (StoreProduct, UInt64) -> Void = { _, _ in }
    private var revoke: (StoreProduct) -> Void = { _ in }
    private var products: [StoreProduct: Product] = [:]
    private var updatesTask: Task<Void, Never>?

    func start(grant: @escaping (StoreProduct, _ transactionID: UInt64) -> Void, revoke: @escaping (StoreProduct) -> Void) {
        self.grant = grant
        self.revoke = revoke
        guard updatesTask == nil else { return }
        // Unfinished transactions (Ask to Buy approvals, interrupted purchases) are redelivered
        // here until they are finished, so nothing is lost before this listener starts.
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else { continue }
                await self?.handle(transaction)
            }
        }
    }

    private func handle(_ transaction: Transaction) async {
        if let product = StoreProduct(rawValue: transaction.productID) {
            if transaction.revocationDate == nil {
                grant(product, transaction.id)
            } else {
                revoke(product)
            }
        }
        await transaction.finish()
    }

    func loadProducts() async {
        guard products.isEmpty else { return }
        guard let loaded = try? await Product.products(for: StoreProduct.allCases.map(\.rawValue)) else { return }
        for item in loaded {
            guard let product = StoreProduct(rawValue: item.id) else { continue }
            products[product] = item
            displayPrices[product] = item.displayPrice
        }
    }

    func purchase(_ product: StoreProduct) async -> PurchaseOutcome {
        guard let item = products[product] else { return .failed }
        do {
            switch try await item.purchase() {
            case .success(.verified(let transaction)):
                await handle(transaction)
                return .purchased
            case .success(.unverified):
                return .failed
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .failed
            }
        } catch {
            return .failed
        }
    }

    func ownedNonConsumables(syncWithAppStore: Bool) async -> [StoreProduct] {
        if syncWithAppStore { try? await AppStore.sync() }
        var owned: [StoreProduct] = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil,
                  let product = StoreProduct(rawValue: transaction.productID), product.isNonConsumable else { continue }
            owned.append(product)
        }
        return owned
    }
}
