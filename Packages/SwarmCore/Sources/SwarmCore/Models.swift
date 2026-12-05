import Foundation

// MARK: - Weapons & passives

enum WeaponKind: String, CaseIterable, Codable, Hashable {
    case voxelBlaster
    case orbitalCubes
    case mortarBlock

    var displayName: String {
        switch self {
        case .voxelBlaster: return "Voxel Blaster"
        case .orbitalCubes: return "Orbital Cubes"
        case .mortarBlock: return "Mortar Block"
        }
    }

    var symbolName: String {
        switch self {
        case .voxelBlaster: return "scope"
        case .orbitalCubes: return "circle.dashed"
        case .mortarBlock: return "burst.fill"
        }
    }
}

enum PassiveKind: String, CaseIterable, Codable, Hashable {
    case speedBoots
    case magnetCore
    case fireRateChip

    var displayName: String {
        switch self {
        case .speedBoots: return "Speed Boots"
        case .magnetCore: return "Magnet Core"
        case .fireRateChip: return "Fire Rate Chip"
        }
    }

    var symbolName: String {
        switch self {
        case .speedBoots: return "hare.fill"
        case .magnetCore: return "dot.radiowaves.left.and.right"
        case .fireRateChip: return "cpu.fill"
        }
    }
}

enum Rarity: Int, Codable, Comparable {
    case common, rare, epic

    static func < (lhs: Rarity, rhs: Rarity) -> Bool { lhs.rawValue < rhs.rawValue }

    var displayName: String {
        switch self {
        case .common: return "Common"
        case .rare: return "Rare"
        case .epic: return "Epic"
        }
    }
}

enum UpgradeKind: Hashable {
    case weapon(WeaponKind)
    case passive(PassiveKind)
    case heal
}

struct UpgradeOption: Identifiable, Hashable {
    let kind: UpgradeKind
    /// Level owned before taking this card (0 = new).
    let currentLevel: Int
    let rarity: Rarity

    var id: String {
        switch kind {
        case .weapon(let w): return "w.\(w.rawValue).\(currentLevel)"
        case .passive(let p): return "p.\(p.rawValue).\(currentLevel)"
        case .heal: return "heal"
        }
    }

    var nextLevel: Int { currentLevel + 1 }
    var isNew: Bool { currentLevel == 0 && kind != .heal }

    var title: String {
        switch kind {
        case .weapon(let w): return w.displayName
        case .passive(let p): return p.displayName
        case .heal: return "Voxel Snack"
        }
    }

    var symbolName: String {
        switch kind {
        case .weapon(let w): return w.symbolName
        case .passive(let p): return p.symbolName
        case .heal: return "heart.fill"
        }
    }

    var detail: String { UpgradeCatalog.describe(self) }
}

// MARK: - Enemies

enum EnemyKind: Int, CaseIterable {
    case chaser, runner, tank, miniBoss, finalBoss

    var isBoss: Bool { self == .miniBoss || self == .finalBoss }

    struct Archetype {
        let hp: Float
        let speed: Float
        let damage: Float
        let xp: Int
        let radius: Float
    }

    var archetype: Archetype {
        switch self {
        case .chaser: return Archetype(hp: 18, speed: 2.3, damage: 6, xp: 1, radius: 0.45)
        case .runner: return Archetype(hp: 9, speed: 4.0, damage: 4, xp: 1, radius: 0.32)
        case .tank: return Archetype(hp: 90, speed: 1.4, damage: 12, xp: 5, radius: 0.8)
        case .miniBoss: return Archetype(hp: 650, speed: 1.9, damage: 20, xp: 40, radius: 1.3)
        case .finalBoss: return Archetype(hp: 2600, speed: 1.6, damage: 28, xp: 100, radius: 1.7)
        }
    }

    /// Maximum simultaneously active enemies of this kind (matches render pools).
    var cap: Int {
        switch self {
        case .chaser: return 110
        case .runner: return 70
        case .tank: return 30
        case .miniBoss, .finalBoss: return 1
        }
    }
}

// MARK: - Characters & meta

enum CharacterKind: String, CaseIterable, Codable, Hashable {
    case bit
    case dash
    case brick

    var displayName: String {
        switch self {
        case .bit: return "Bit"
        case .dash: return "Dash"
        case .brick: return "Brick"
        }
    }

    var tagline: String {
        switch self {
        case .bit: return "Balanced blaster rookie"
        case .dash: return "Fast, fragile, orbit cubes"
        case .brick: return "Slow tank with a mortar"
        }
    }

    var maxHP: Float {
        switch self {
        case .bit: return 100
        case .dash: return 80
        case .brick: return 150
        }
    }

    var moveSpeed: Float {
        switch self {
        case .bit: return 5.0
        case .dash: return 6.2
        case .brick: return 4.3
        }
    }

    var startingWeapon: WeaponKind {
        switch self {
        case .bit: return .voxelBlaster
        case .dash: return .orbitalCubes
        case .brick: return .mortarBlock
        }
    }

    /// Gold price to unlock; nil when free.
    var unlockCost: Int? {
        switch self {
        case .bit: return nil
        case .dash: return 1500
        case .brick: return 3000
        }
    }
}

enum MetaUpgradeKind: String, CaseIterable, Codable, Hashable {
    case vitality
    case power
    case magnet
    case greed

    var displayName: String {
        switch self {
        case .vitality: return "Vitality"
        case .power: return "Power"
        case .magnet: return "Magnetism"
        case .greed: return "Greed"
        }
    }

    var symbolName: String {
        switch self {
        case .vitality: return "heart.fill"
        case .power: return "bolt.fill"
        case .magnet: return "dot.radiowaves.left.and.right"
        case .greed: return "dollarsign.circle.fill"
        }
    }

    var perLevelText: String {
        switch self {
        case .vitality: return "+10 max HP"
        case .power: return "+8% damage"
        case .magnet: return "+15% pickup radius"
        case .greed: return "+10% gold"
        }
    }

    static let maxLevel = 5

    /// Gold cost to go from `level` to `level + 1`.
    static func cost(forLevel level: Int) -> Int? {
        let costs = [150, 350, 700, 1200, 2000]
        return level < costs.count ? costs[level] : nil
    }
}

/// Everything a run needs from the lobby.
struct RunConfig: Equatable {
    var character: CharacterKind = .bit
    var metaLevels: [MetaUpgradeKind: Int] = [:]
    var permanentDoubleGold = false
    var seed: UInt64 = 1

    func metaLevel(_ kind: MetaUpgradeKind) -> Int { metaLevels[kind] ?? 0 }

    var maxHP: Float { character.maxHP + Float(metaLevel(.vitality)) * 10 }
    var damageMultiplier: Float { 1 + Float(metaLevel(.power)) * 0.08 }
    var magnetMultiplier: Float { 1 + Float(metaLevel(.magnet)) * 0.15 }
    var goldMultiplier: Float {
        (1 + Float(metaLevel(.greed)) * 0.10) * (permanentDoubleGold ? 2 : 1)
    }
}

enum GoldReward {
    static func gold(kills: Int, elapsed: Float, victory: Bool, miniBossKilled: Bool, multiplier: Float) -> Int {
        var base = Float(kills) * 0.5 + elapsed / 6
        if miniBossKilled { base += 60 }
        if victory { base += 250 }
        return Int((base * multiplier).rounded())
    }
}
