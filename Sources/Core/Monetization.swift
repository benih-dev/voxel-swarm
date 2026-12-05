import Foundation

/// Rewarded ad placements from the PRD.
enum RewardedPlacement: String {
    case rerollUpgrades
    case revive
    case doubleGold
}

/// Seam for AdMob + UMP. The MVP ships a simulated ad so the full loop is testable
/// without SDK keys; replace `SimulatedAdService` with an AdMob-backed implementation.
@MainActor
protocol RewardedAdService: AnyObject {
    var isReady: Bool { get }
    /// Shows a rewarded ad; returns true when the reward was earned.
    func showRewarded(for placement: RewardedPlacement) async -> Bool
}

@MainActor
final class SimulatedAdService: RewardedAdService {
    var isReady: Bool { true }

    func showRewarded(for placement: RewardedPlacement) async -> Bool {
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        return true
    }
}

/// IAP catalog from the PRD (RevenueCat / StoreKit 2 product ids).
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
        case .starterPack: return "Unlock Dash + 500 gems. One-time offer."
        case .doubleGold: return "Every run pays out double gold, forever."
        case .goldPackSmall: return "2,000 gold for meta upgrades."
        case .goldPackLarge: return "12,000 gold. Best value."
        }
    }

    var displayPrice: String {
        switch self {
        case .starterPack: return "$1.99"
        case .doubleGold: return "$4.99"
        case .goldPackSmall: return "$0.99"
        case .goldPackLarge: return "$4.99"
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

/// Seam for RevenueCat / StoreKit 2. The MVP simulates purchases locally.
@MainActor
protocol PurchaseService: AnyObject {
    func purchase(_ product: StoreProduct) async -> Bool
}

@MainActor
final class SimulatedPurchaseService: PurchaseService {
    func purchase(_ product: StoreProduct) async -> Bool {
        try? await Task.sleep(nanoseconds: 600_000_000)
        return true
    }
}
