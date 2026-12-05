import XCTest
@testable import SwarmCore

final class SpatialHashGridTests: XCTestCase {
    func testCandidatesMatchBruteForce() {
        var rng = SplitMix64(seed: 7)
        let points = (0..<150).map { _ in Vec2(Float.random(in: -30...30, using: &rng), Float.random(in: -30...30, using: &rng)) }
        var grid = SpatialHashGrid(halfExtent: 32, cellSize: 2, capacity: points.count)
        grid.rebuild(itemCount: points.count) { points[$0] }

        for _ in 0..<50 {
            let q = Vec2(Float.random(in: -30...30, using: &rng), Float.random(in: -30...30, using: &rng))
            let r: Float = 3
            var found = Set<Int>()
            grid.forEachCandidate(near: q, radius: r) { i in
                if points[i].distanceSquared(to: q) < r * r { found.insert(i) }
            }
            let expected = Set(points.indices.filter { points[$0].distanceSquared(to: q) < r * r })
            XCTAssertEqual(found, expected)
        }
    }

    func testInactiveItemsAreSkipped() {
        var grid = SpatialHashGrid(halfExtent: 10, capacity: 4)
        grid.rebuild(itemCount: 4) { $0 % 2 == 0 ? Vec2(0, 0) : nil }
        var seen: [Int] = []
        grid.forEachCandidate(near: .zero, radius: 1) { seen.append($0) }
        XCTAssertEqual(seen.sorted(), [0, 2])
    }

    func testCollisionBudget() {
        // 150 enemies x 50 bullets should be far below a frame budget.
        var rng = SplitMix64(seed: 3)
        let enemies = (0..<150).map { _ in Vec2(Float.random(in: -15...15, using: &rng), Float.random(in: -15...15, using: &rng)) }
        let bullets = (0..<50).map { _ in Vec2(Float.random(in: -15...15, using: &rng), Float.random(in: -15...15, using: &rng)) }
        var grid = SpatialHashGrid(halfExtent: 32, cellSize: 2, capacity: 150)
        let start = Date()
        var hits = 0
        for _ in 0..<100 {
            grid.rebuild(itemCount: enemies.count) { enemies[$0] }
            for b in bullets {
                grid.forEachCandidate(near: b, radius: 1.0) { i in
                    if enemies[i].distanceSquared(to: b) < 0.7 * 0.7 { hits += 1 }
                }
            }
        }
        let perFrameMs = Date().timeIntervalSince(start) * 1000 / 100
        XCTAssertGreaterThan(hits, 0)
        XCTAssertLessThan(perFrameMs, 5, "collision pass took \(perFrameMs) ms")
    }
}

final class UpgradeTests: XCTestCase {
    func testThreeDistinctChoices() {
        var rng = SplitMix64(seed: 11)
        for _ in 0..<200 {
            let cards = UpgradeGenerator.choices(weapons: [.voxelBlaster: 2], passives: [:], rng: &rng)
            XCTAssertEqual(cards.count, 3)
            XCTAssertEqual(Set(cards.map(\.id)).count, 3)
        }
    }

    func testMaxedLoadoutFallsBackToHeal() {
        var rng = SplitMix64(seed: 1)
        let weapons = Dictionary(uniqueKeysWithValues: WeaponKind.allCases.map { ($0, UpgradeCatalog.maxWeaponLevel) })
        let passives = Dictionary(uniqueKeysWithValues: PassiveKind.allCases.map { ($0, UpgradeCatalog.maxPassiveLevel - 1) })
        let cards = UpgradeGenerator.choices(weapons: weapons, passives: passives, rng: &rng)
        XCTAssertEqual(cards.count, 3)
        XCTAssertFalse(cards.contains { if case .weapon = $0.kind { return true } else { return false } })

        let full = Dictionary(uniqueKeysWithValues: PassiveKind.allCases.map { ($0, UpgradeCatalog.maxPassiveLevel) })
        let fallback = UpgradeGenerator.choices(weapons: weapons, passives: full, rng: &rng)
        XCTAssertEqual(fallback.map(\.kind), [.heal])
    }

    func testBadgesAndRarity() {
        let new = UpgradeOption(kind: .weapon(.mortarBlock), currentLevel: 0, rarity: .common)
        XCTAssertTrue(new.isNew)
        XCTAssertEqual(UpgradeCatalog.rarity(forNextLevel: 5), .epic)
        XCTAssertEqual(UpgradeCatalog.rarity(forNextLevel: 3), .rare)
    }
}

final class SwarmWorldTests: XCTestCase {
    /// Runs a headless bot that kites the swarm and auto-picks the first card.
    @discardableResult
    func simulate(_ world: SwarmWorld, seconds: Float, input: ((SwarmWorld) -> Vec2)? = nil) -> (levelUps: Int, hits: Int) {
        let dt: Float = 1 / 60
        var levelUps = 0
        var hits = 0
        let end = world.elapsed + seconds
        while world.elapsed < end, !world.isDead, !world.isVictory {
            world.step(dt: dt, input: input?(world) ?? SwarmTestBot.kite(world))
            if world.events.playerHit { hits += 1 }
            while world.pendingLevelUps > 0 {
                levelUps += 1
                world.apply(world.makeUpgradeChoices()[0])
            }
        }
        return (levelUps, hits)
    }

    func testCoreLoopKillsAndLevelsUp() {
        let world = SwarmWorld(config: RunConfig(seed: 42))
        let result = simulate(world, seconds: 60)
        XCTAssertGreaterThan(world.kills, 10)
        XCTAssertGreaterThan(result.levelUps, 1)
        XCTAssertGreaterThan(world.level, 2)
        XCTAssertEqual(world.activeEnemyCounts.reduce(0, +), world.enemies.filter(\.isActive).count)
    }

    func testEveryCharacterCanFight() {
        for character in CharacterKind.allCases {
            let world = SwarmWorld(config: RunConfig(character: character, seed: 5))
            simulate(world, seconds: 40)
            XCTAssertGreaterThan(world.kills, 0, "\(character) never killed anything")
        }
    }

    func testMiniBossSpawnsAtTwoThirty() {
        let world = SwarmWorld(config: RunConfig(seed: 9))
        world.player.maxHP = 1_000_000
        world.player.hp = 1_000_000
        simulate(world, seconds: SwarmWorld.miniBossTime + 1)
        XCTAssertTrue(world.miniBossSpawned)
    }

    func testKillingFinalBossIsVictory() {
        let world = SwarmWorld(config: RunConfig(seed: 2))
        world.elapsed = SwarmWorld.finalBossTime
        world.miniBossSpawned = true
        world.step(dt: 1 / 60, input: .zero)
        XCTAssertTrue(world.finalBossSpawned)
        let boss = try! XCTUnwrap(world.activeBossIndex)
        XCTAssertNotNil(world.bossHealthFraction)
        world.damageEnemy(boss, amount: 1_000_000)
        XCTAssertTrue(world.isVictory)
        XCTAssertTrue(world.events.victory)
        XCTAssertGreaterThan(world.goldEarned, 250)
    }

    func testBossSpawnsIntoFullPoolAndKeepsTracking() {
        let world = SwarmWorld(config: RunConfig(seed: 5))
        world.elapsed = SwarmWorld.miniBossTime
        world.step(dt: 1 / 60, input: .zero)
        let brute = try! XCTUnwrap(world.activeBossIndex)
        var filler = world.enemies[brute]
        filler.kind = .chaser
        filler.position = Vec2(25, 25)
        for i in world.enemies.indices where !world.enemies[i].isActive {
            world.enemies[i] = filler
            world.activeEnemyCounts[EnemyKind.chaser.rawValue] += 1
        }
        XCTAssertFalse(world.enemies.contains { !$0.isActive })
        world.elapsed = SwarmWorld.finalBossTime
        world.step(dt: 1 / 60, input: .zero)
        XCTAssertTrue(world.finalBossSpawned)
        let titan = try! XCTUnwrap(world.activeBossIndex)
        XCTAssertEqual(world.enemies[titan].kind, .finalBoss)
        world.killEnemy(brute)
        XCTAssertEqual(world.activeBossIndex, titan)
        XCTAssertNotNil(world.bossHealthFraction)
    }

    func testDeathAndRevive() {
        let world = SwarmWorld(config: RunConfig(seed: 4))
        world.damagePlayer(10_000)
        XCTAssertTrue(world.isDead)
        XCTAssertTrue(world.events.playerDied)
        // Put an enemy next to the player; the revive shockwave must clear it.
        let slot = WaveSpawnerSystem.spawn(world, kind: .chaser)!
        world.enemies[slot].position = world.player.position + Vec2(1, 0)
        world.revive()
        XCTAssertFalse(world.isDead)
        XCTAssertEqual(world.player.hp, world.player.maxHP * 0.6, accuracy: 0.01)
        XCTAssertFalse(world.enemies[slot].isActive)
    }

    func testPlayerStaysInsideArenaAndOutOfObstacles() {
        let world = SwarmWorld(config: RunConfig(seed: 8))
        world.player.maxHP = 1_000_000
        world.player.hp = 1_000_000
        simulate(world, seconds: 30) { _ in Vec2(1, 0.3) }
        XCTAssertLessThanOrEqual(abs(world.player.position.x), ArenaLayout.halfSize)
        XCTAssertFalse(ArenaLayout.isBlocked(world.player.position, radius: world.player.radius * 0.9))
    }

    func testMetaUpgradesAndGold() {
        var config = RunConfig(character: .brick, seed: 1)
        config.metaLevels[.vitality] = 2
        config.permanentDoubleGold = true
        XCTAssertEqual(config.maxHP, 170)
        XCTAssertEqual(config.goldMultiplier, 2, accuracy: 0.001)
        XCTAssertEqual(MetaUpgradeKind.cost(forLevel: 0), 150)
        XCTAssertNil(MetaUpgradeKind.cost(forLevel: MetaUpgradeKind.maxLevel))
        XCTAssertEqual(GoldReward.gold(kills: 100, elapsed: 60, victory: false, miniBossKilled: false, multiplier: 1), 60)
    }
}

/// Simple kiting AI used to play headless runs.
enum SwarmTestBot {
    static func kite(_ w: SwarmWorld) -> Vec2 {
        let p = w.player.position
        var away = Vec2.zero
        for e in w.enemies where e.isActive {
            let d = p - e.position
            let dsq = max(d.lengthSquaredValue, 0.01)
            if dsq < 64 { away += d / dsq }
        }
        for b in w.bossBullets where b.isActive {
            let d = p - b.position
            let dsq = max(d.lengthSquaredValue, 0.01)
            if dsq < 16 { away += d / dsq * 2 }
        }
        var toGem = Vec2.zero
        var best = Float(36)
        for g in w.gems where g.isActive {
            let dsq = g.position.distanceSquared(to: p)
            if dsq < best { best = dsq; toGem = (g.position - p).normalizedOrZero * 0.25 }
        }
        let toCenter = -p * 0.02
        var dir = away + toGem + toCenter
        if dir.lengthSquaredValue < 1e-4 { return .zero }
        dir = dir.normalizedOrZero
        // Steer around obstacles by rotating until free.
        for k in 0..<8 {
            let a = Float(k) * 0.5 * (k % 2 == 0 ? 1 : -1)
            let r = Vec2(dir.x * cos(a) - dir.y * sin(a), dir.x * sin(a) + dir.y * cos(a))
            if !ArenaLayout.isBlocked(p + r * 1.2, radius: w.player.radius) { return r }
        }
        return dir
    }
}
