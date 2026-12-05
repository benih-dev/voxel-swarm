import Foundation

// MARK: - Pooled entity state (struct-of-records, pre-allocated)

struct PlayerState {
    var position: Vec2 = .zero
    var facing: Float = 0
    var hp: Float = 100
    var maxHP: Float = 100
    var baseSpeed: Float = 5
    var invulnerability: Float = 0
    var moveAmount: Float = 0
    let radius: Float = 0.45
}

struct EnemyState {
    var isActive = false
    var kind: EnemyKind = .chaser
    var position: Vec2 = .zero
    var velocity: Vec2 = .zero
    var hp: Float = 0
    var maxHP: Float = 0
    var speed: Float = 0
    var damage: Float = 0
    var xp = 1
    var radius: Float = 0.5
    var hitFlash: Float = 0
    var orbitHitCooldown: Float = 0
    var attackTimer: Float = 0
    var attackPattern = 0
}

enum ProjectileKind: Int {
    case blaster, mortarShell
}

struct ProjectileState {
    var isActive = false
    var kind: ProjectileKind = .blaster
    var position: Vec2 = .zero
    var velocity: Vec2 = .zero
    var damage: Float = 0
    var lifetime: Float = 0
    var radius: Float = 0.2
    var pierceRemaining = 0
    var lastHitEnemy = -1
    // Mortar arc
    var origin: Vec2 = .zero
    var target: Vec2 = .zero
    var age: Float = 0
    var flightTime: Float = 1
    var blastRadius: Float = 0

    /// Height above the floor for rendering (mortar arcs).
    var height: Float {
        guard kind == .mortarShell else { return 0.6 }
        let t = (age / flightTime).clamped(0, 1)
        return 0.6 + 4 * 3.5 * t * (1 - t)
    }
}

struct BossBulletState {
    var isActive = false
    var position: Vec2 = .zero
    var velocity: Vec2 = .zero
    var lifetime: Float = 0
    var damage: Float = 10
    let radius: Float = 0.3
}

struct GemState {
    var isActive = false
    var position: Vec2 = .zero
    var value = 1
    var isMagnetized = false
    var speed: Float = 0
}

struct ShardState {
    var isActive = false
    var position: Vec3 = .zero
    var velocity: Vec3 = .zero
    var life: Float = 0
    var colorIndex = 0
    var size: Float = 0.18
}

/// Low-frequency events produced by one simulation step, consumed by the
/// presentation layer (HUD, audio, haptics, camera shake).
struct WorldEvents {
    var hpChanged = false
    var xpChanged = false
    var levelsGained = 0
    var kills = 0
    var shotsFired = 0
    var playerHit = false
    var explosions: [Vec2] = []
    var bossSpawned: EnemyKind?
    var bossDefeated: EnemyKind?
    var playerDied = false
    var victory = false

    mutating func reset() {
        hpChanged = false
        xpChanged = false
        levelsGained = 0
        kills = 0
        shotsFired = 0
        playerHit = false
        explosions.removeAll(keepingCapacity: true)
        bossSpawned = nil
        bossDefeated = nil
        playerDied = false
        victory = false
    }
}

// MARK: - World

/// The whole run simulation. Pure Swift, no rendering: RealityKit entities are
/// synced from this state once per frame.
final class SwarmWorld {
    static let enemyCapacity = 150
    static let projectileCapacity = 100
    static let bossBulletCapacity = 48
    static let gemCapacity = 150
    static let shardCapacity = 120
    static let miniBossTime: Float = 150
    static let finalBossTime: Float = 300

    let config: RunConfig
    var rng: SplitMix64

    var player = PlayerState()
    var enemies = [EnemyState](repeating: EnemyState(), count: SwarmWorld.enemyCapacity)
    var projectiles = [ProjectileState](repeating: ProjectileState(), count: SwarmWorld.projectileCapacity)
    var bossBullets = [BossBulletState](repeating: BossBulletState(), count: SwarmWorld.bossBulletCapacity)
    var gems = [GemState](repeating: GemState(), count: SwarmWorld.gemCapacity)
    var shards = [ShardState](repeating: ShardState(), count: SwarmWorld.shardCapacity)
    var enemyGrid = SpatialHashGrid(halfExtent: ArenaLayout.halfSize + 2, cellSize: 2.0,
                                    capacity: SwarmWorld.enemyCapacity)

    var weapons: [WeaponKind: Int] = [:]
    var passives: [PassiveKind: Int] = [:]
    var weaponCooldowns: [WeaponKind: Float] = [:]
    var orbitalAngle: Float = 0

    var elapsed: Float = 0
    var kills = 0
    var level = 1
    var xp = 0
    var xpToNext = SwarmWorld.xpRequired(forLevel: 1)
    var pendingLevelUps = 0

    var spawnAccumulator: Float = 0
    var nextBurstTime: Float = 40
    var miniBossSpawned = false
    var finalBossSpawned = false
    var miniBossKilled = false
    var isDead = false
    var isVictory = false
    var activeEnemyCounts = [Int](repeating: 0, count: EnemyKind.allCases.count)
    var activeBossIndex: Int?

    var events = WorldEvents()

    init(config: RunConfig) {
        self.config = config
        self.rng = SplitMix64(seed: config.seed)
        player.maxHP = config.maxHP
        player.hp = config.maxHP
        player.baseSpeed = config.character.moveSpeed
        weapons[config.character.startingWeapon] = 1
        events.explosions.reserveCapacity(16)
    }

    static func xpRequired(forLevel level: Int) -> Int { 3 + level * 3 }

    // MARK: Derived stats

    var moveSpeed: Float {
        player.baseSpeed * UpgradeCatalog.moveSpeedMultiplier(speedBoots: passives[.speedBoots] ?? 0)
    }

    var magnetRadius: Float {
        UpgradeCatalog.magnetRadius(magnetCore: passives[.magnetCore] ?? 0) * config.magnetMultiplier
    }

    var fireRateMultiplier: Float {
        UpgradeCatalog.fireRateMultiplier(fireRateChip: passives[.fireRateChip] ?? 0)
    }

    var orbitalCount: Int {
        guard let l = weapons[.orbitalCubes] else { return 0 }
        return UpgradeCatalog.orbital(level: l).count
    }

    func orbitalPosition(_ i: Int) -> Vec2 {
        guard let l = weapons[.orbitalCubes] else { return player.position }
        let stats = UpgradeCatalog.orbital(level: l)
        let a = orbitalAngle + Float(i) * (2 * .pi / Float(stats.count))
        return player.position + Vec2(cos(a), sin(a)) * stats.radius
    }

    var bossHealthFraction: Float? {
        guard let i = activeBossIndex, enemies[i].isActive else { return nil }
        return enemies[i].hp / enemies[i].maxHP
    }

    var goldEarned: Int {
        GoldReward.gold(kills: kills, elapsed: elapsed, victory: isVictory,
                        miniBossKilled: miniBossKilled, multiplier: config.goldMultiplier)
    }

    // MARK: Step

    /// Advances the simulation. `input` is the joystick vector (x right, y toward camera).
    func step(dt rawDT: Float, input: Vec2) {
        events.reset()
        guard !isDead, !isVictory, pendingLevelUps == 0 else { return }
        let dt = min(rawDT, 1 / 20)
        elapsed += dt

        PlayerControlSystem.update(self, dt: dt, input: input)
        WaveSpawnerSystem.update(self, dt: dt)
        SwarmAISystem.update(self, dt: dt)
        rebuildEnemyGrid()
        AutoCombatSystem.update(self, dt: dt)
        SpatialCollisionSystem.update(self, dt: dt)
        XPGemSystem.update(self, dt: dt)
        VoxelShatterSystem.update(self, dt: dt)
    }

    func rebuildEnemyGrid() {
        let snapshot = enemies
        enemyGrid.rebuild(itemCount: snapshot.count) { i in
            snapshot[i].isActive ? snapshot[i].position : nil
        }
    }

    // MARK: Mutations used by systems and the presentation layer

    func addXP(_ amount: Int) {
        xp += amount
        events.xpChanged = true
        while xp >= xpToNext {
            xp -= xpToNext
            level += 1
            xpToNext = SwarmWorld.xpRequired(forLevel: level)
            pendingLevelUps += 1
            events.levelsGained += 1
        }
    }

    var xpProgress: Double { Double(xp) / Double(max(xpToNext, 1)) }

    func makeUpgradeChoices() -> [UpgradeOption] {
        UpgradeGenerator.choices(weapons: weapons, passives: passives, rng: &rng)
    }

    /// Applies a chosen card and consumes one pending level-up.
    func apply(_ option: UpgradeOption) {
        switch option.kind {
        case .weapon(let w):
            weapons[w] = min((weapons[w] ?? 0) + 1, UpgradeCatalog.maxWeaponLevel)
        case .passive(let p):
            passives[p] = min((passives[p] ?? 0) + 1, UpgradeCatalog.maxPassiveLevel)
        case .heal:
            player.hp = min(player.maxHP, player.hp + UpgradeCatalog.healAmount)
            events.hpChanged = true
        }
        pendingLevelUps = max(0, pendingLevelUps - 1)
    }

    func damagePlayer(_ amount: Float) {
        guard player.invulnerability <= 0, !isDead else { return }
        player.hp = max(0, player.hp - amount)
        player.invulnerability = 0.8
        events.hpChanged = true
        events.playerHit = true
        if player.hp <= 0 {
            isDead = true
            events.playerDied = true
        }
    }

    /// Rewarded-ad revive: heal and blast nearby enemies with a shockwave.
    func revive(shockwaveRadius: Float = 9) {
        guard isDead else { return }
        isDead = false
        player.hp = player.maxHP * 0.6
        player.invulnerability = 2.5
        events.hpChanged = true
        events.explosions.append(player.position)
        let r2 = shockwaveRadius * shockwaveRadius
        for i in enemies.indices where enemies[i].isActive {
            guard enemies[i].position.distanceSquared(to: player.position) < r2 else { continue }
            if enemies[i].kind.isBoss {
                damageEnemy(i, amount: 300)
            } else {
                killEnemy(i)
            }
        }
        for i in bossBullets.indices { bossBullets[i].isActive = false }
    }

    @discardableResult
    func damageEnemy(_ i: Int, amount: Float) -> Bool {
        guard enemies[i].isActive else { return false }
        enemies[i].hp -= amount * config.damageMultiplier
        enemies[i].hitFlash = 0.12
        if enemies[i].hp <= 0 {
            killEnemy(i)
            return true
        }
        return false
    }

    func killEnemy(_ i: Int) {
        guard enemies[i].isActive else { return }
        let e = enemies[i]
        enemies[i].isActive = false
        activeEnemyCounts[e.kind.rawValue] -= 1
        kills += 1
        events.kills += 1
        spawnGem(at: e.position, value: e.xp)
        VoxelShatterSystem.burst(self, at: e.position, kind: e.kind)
        if e.kind.isBoss {
            if activeBossIndex == i { activeBossIndex = nil }
            events.bossDefeated = e.kind
            events.explosions.append(e.position)
            if e.kind == .miniBoss { miniBossKilled = true }
            if e.kind == .finalBoss {
                isVictory = true
                events.victory = true
            }
        }
    }

    /// Frees a pool slot held by a non-boss enemy (no kill credit), so a boss can always spawn.
    func despawnRegularEnemy() -> Int? {
        guard let i = enemies.indices.max(by: { a, b in
            let ea = enemies[a], eb = enemies[b]
            if ea.kind.isBoss != eb.kind.isBoss { return ea.kind.isBoss }
            return ea.position.distanceSquared(to: player.position) < eb.position.distanceSquared(to: player.position)
        }), enemies[i].isActive, !enemies[i].kind.isBoss else { return nil }
        enemies[i].isActive = false
        activeEnemyCounts[enemies[i].kind.rawValue] -= 1
        return i
    }

    func spawnGem(at p: Vec2, value: Int) {
        if let slot = gems.firstIndex(where: { !$0.isActive }) {
            gems[slot] = GemState(isActive: true, position: p, value: value, isMagnetized: false, speed: 0)
        } else {
            addXP(value)
        }
    }
}
