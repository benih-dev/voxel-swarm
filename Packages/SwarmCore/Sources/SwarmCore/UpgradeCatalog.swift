import Foundation

struct BlasterStats {
    let cooldown: Float
    let damage: Float
    let projectileCount: Int
    let pierce: Int
    let speed: Float
    let range: Float
}

struct OrbitalStats {
    let count: Int
    let radius: Float
    let angularSpeed: Float
    let damage: Float
    let hitInterval: Float
}

struct MortarStats {
    let cooldown: Float
    let damage: Float
    let blastRadius: Float
    let flightTime: Float
    let range: Float
}

enum UpgradeCatalog {
    static let maxWeaponLevel = 5
    static let maxPassiveLevel = 5
    static let healAmount: Float = 30

    static func blaster(level: Int) -> BlasterStats {
        let l = Float(max(level, 1) - 1)
        return BlasterStats(
            cooldown: 0.55 - l * 0.04,
            damage: 10 + l * 5,
            projectileCount: level >= 5 ? 3 : (level >= 3 ? 2 : 1),
            pierce: level >= 4 ? 1 : 0,
            speed: 19,
            range: 14
        )
    }

    static func orbital(level: Int) -> OrbitalStats {
        let l = Float(max(level, 1) - 1)
        return OrbitalStats(
            count: min(level + 1, 6),
            radius: 1.8 + l * 0.12,
            angularSpeed: 3.6 + l * 0.25,
            damage: 10 + l * 4,
            hitInterval: 0.4
        )
    }

    static func mortar(level: Int) -> MortarStats {
        let l = Float(max(level, 1) - 1)
        return MortarStats(
            cooldown: 2.2 - l * 0.2,
            damage: 26 + l * 12,
            blastRadius: 2.4 + l * 0.35,
            flightTime: 0.75,
            range: 12
        )
    }

    static func moveSpeedMultiplier(speedBoots level: Int) -> Float { 1 + Float(level) * 0.10 }
    static func magnetRadius(magnetCore level: Int) -> Float { 3.0 * (1 + Float(level) * 0.35) }
    static func fireRateMultiplier(fireRateChip level: Int) -> Float { 1 + Float(level) * 0.12 }

    static func rarity(forNextLevel level: Int) -> Rarity {
        switch level {
        case ...2: return .common
        case 3...4: return .rare
        default: return .epic
        }
    }

    static func describe(_ option: UpgradeOption) -> String {
        let n = option.nextLevel
        switch option.kind {
        case .weapon(.voxelBlaster):
            if n == 1 { return "Fires fast voxel bolts at the nearest enemy." }
            let s = blaster(level: n)
            var parts = ["Damage \(Int(s.damage))"]
            if n == 3 || n == 5 { parts.append("+1 bolt") }
            if n == 4 { parts.append("bolts pierce") }
            return parts.joined(separator: ", ") + "."
        case .weapon(.orbitalCubes):
            if n == 1 { return "Cubes orbit you and smash anything they touch." }
            let s = orbital(level: n)
            return "\(s.count) cubes, damage \(Int(s.damage)), faster spin."
        case .weapon(.mortarBlock):
            if n == 1 { return "Lobs a block that explodes in a voxel blast." }
            let s = mortar(level: n)
            return "Damage \(Int(s.damage)), bigger blast, faster reload."
        case .passive(.speedBoots):
            return "+10% move speed."
        case .passive(.magnetCore):
            return "+35% XP pickup radius."
        case .passive(.fireRateChip):
            return "+12% fire rate for all weapons."
        case .heal:
            return "Restore \(Int(healAmount)) HP."
        }
    }
}

/// Picks level-up cards, weighting upgrades of owned weapons higher.
struct UpgradeGenerator {
    static func choices(
        weapons: [WeaponKind: Int],
        passives: [PassiveKind: Int],
        count: Int = 3,
        rng: inout SplitMix64
    ) -> [UpgradeOption] {
        var pool: [(UpgradeOption, Float)] = []
        for w in WeaponKind.allCases {
            let level = weapons[w] ?? 0
            guard level < UpgradeCatalog.maxWeaponLevel else { continue }
            let option = UpgradeOption(kind: .weapon(w), currentLevel: level,
                                       rarity: UpgradeCatalog.rarity(forNextLevel: level + 1))
            pool.append((option, level > 0 ? 3.0 : 2.0))
        }
        for p in PassiveKind.allCases {
            let level = passives[p] ?? 0
            guard level < UpgradeCatalog.maxPassiveLevel else { continue }
            let option = UpgradeOption(kind: .passive(p), currentLevel: level,
                                       rarity: UpgradeCatalog.rarity(forNextLevel: level + 1))
            pool.append((option, 1.6))
        }

        var result: [UpgradeOption] = []
        while result.count < count, !pool.isEmpty {
            let total = pool.reduce(0) { $0 + $1.1 }
            var roll = Float.random(in: 0..<total, using: &rng)
            var picked = pool.count - 1
            for (i, entry) in pool.enumerated() {
                if roll < entry.1 { picked = i; break }
                roll -= entry.1
            }
            result.append(pool.remove(at: picked).0)
        }
        if result.count < count {
            result.append(UpgradeOption(kind: .heal, currentLevel: 0, rarity: .common))
        }
        return result
    }
}
