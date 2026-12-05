import Foundation

/// Everything that persists between runs.
struct PlayerProfile: Codable, Equatable {
    var gold = 0
    var unlockedCharacters: Set<CharacterKind> = [.bit]
    var selectedCharacter: CharacterKind = .bit
    var metaLevels: [MetaUpgradeKind: Int] = [:]
    var hasPermanentDoubleGold = false
    var hasStarterPack = false
    var bestTime: Double = 0
    var bestKills = 0
    var runsPlayed = 0
    /// StoreKit transactions already credited, saved with the gold they granted so a redelivered
    /// transaction is neither lost nor credited twice.
    var grantedTransactions: Set<UInt64> = []
}

extension PlayerProfile {
    /// Fields missing from older saves keep their defaults.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PlayerProfile()
        gold = try c.decodeIfPresent(Int.self, forKey: .gold) ?? d.gold
        unlockedCharacters = try c.decodeIfPresent(Set<CharacterKind>.self, forKey: .unlockedCharacters) ?? d.unlockedCharacters
        selectedCharacter = try c.decodeIfPresent(CharacterKind.self, forKey: .selectedCharacter) ?? d.selectedCharacter
        metaLevels = try c.decodeIfPresent([MetaUpgradeKind: Int].self, forKey: .metaLevels) ?? d.metaLevels
        hasPermanentDoubleGold = try c.decodeIfPresent(Bool.self, forKey: .hasPermanentDoubleGold) ?? d.hasPermanentDoubleGold
        hasStarterPack = try c.decodeIfPresent(Bool.self, forKey: .hasStarterPack) ?? d.hasStarterPack
        bestTime = try c.decodeIfPresent(Double.self, forKey: .bestTime) ?? d.bestTime
        bestKills = try c.decodeIfPresent(Int.self, forKey: .bestKills) ?? d.bestKills
        runsPlayed = try c.decodeIfPresent(Int.self, forKey: .runsPlayed) ?? d.runsPlayed
        grantedTransactions = try c.decodeIfPresent(Set<UInt64>.self, forKey: .grantedTransactions) ?? d.grantedTransactions
    }
}

/// Local persistence (UserDefaults JSON). Swap for CloudKit/Firebase later.
@MainActor
final class ProfileStore: ObservableObject {
    @Published private(set) var profile: PlayerProfile

    private let defaults: UserDefaults
    private static let key = "voxelSwarm.profile.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(PlayerProfile.self, from: data) {
            profile = saved
        } else {
            profile = PlayerProfile()
        }
    }

    func runConfig() -> RunConfig {
        RunConfig(
            character: profile.selectedCharacter,
            metaLevels: profile.metaLevels,
            permanentDoubleGold: profile.hasPermanentDoubleGold,
            seed: UInt64.random(in: 1...UInt64.max)
        )
    }

    func isUnlocked(_ character: CharacterKind) -> Bool {
        profile.unlockedCharacters.contains(character)
    }

    func select(_ character: CharacterKind) {
        guard isUnlocked(character) else { return }
        mutate { $0.selectedCharacter = character }
    }

    @discardableResult
    func unlockWithGold(_ character: CharacterKind) -> Bool {
        guard let cost = character.unlockCost, !isUnlocked(character), profile.gold >= cost else { return false }
        mutate {
            $0.gold -= cost
            $0.unlockedCharacters.insert(character)
            $0.selectedCharacter = character
        }
        return true
    }

    func metaLevel(_ kind: MetaUpgradeKind) -> Int { profile.metaLevels[kind] ?? 0 }

    @discardableResult
    func buyMeta(_ kind: MetaUpgradeKind) -> Bool {
        guard let cost = MetaUpgradeKind.cost(forLevel: metaLevel(kind)), profile.gold >= cost else { return false }
        mutate {
            $0.gold -= cost
            $0.metaLevels[kind, default: 0] += 1
        }
        return true
    }

    func recordRun(gold: Int, elapsed: Double, kills: Int) {
        mutate {
            $0.gold += gold
            $0.runsPlayed += 1
            $0.bestTime = max($0.bestTime, elapsed)
            $0.bestKills = max($0.bestKills, kills)
        }
    }

    /// `transactionID` makes a consumable grant idempotent when StoreKit redelivers a transaction
    /// that was credited but not finished.
    func grant(_ product: StoreProduct, transactionID: UInt64? = nil) {
        if let transactionID, profile.grantedTransactions.contains(transactionID) { return }
        mutate {
            if let transactionID { $0.grantedTransactions.insert(transactionID) }
            switch product {
            case .starterPack:
                guard !$0.hasStarterPack else { return }
                $0.hasStarterPack = true
                $0.gold += 3_000
                $0.unlockedCharacters.insert(.dash)
            case .doubleGold:
                $0.hasPermanentDoubleGold = true
            case .goldPackSmall:
                $0.gold += 2_000
            case .goldPackLarge:
                $0.gold += 12_000
            }
        }
    }

    func reset() { mutate { $0 = PlayerProfile() } }

    /// Applies a refund. Gold and characters from a refunded pack may already be spent, so only the
    /// ongoing 2x gold bonus is removed.
    func revoke(_ product: StoreProduct) {
        guard product == .doubleGold else { return }
        mutate { $0.hasPermanentDoubleGold = false }
    }

    private func mutate(_ change: (inout PlayerProfile) -> Void) {
        change(&profile)
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
