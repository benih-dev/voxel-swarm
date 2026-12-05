import Foundation

/// Runs weapon cooldowns, finds targets and activates pooled projectiles.
enum AutoCombatSystem {
    static func update(_ world: SwarmWorld, dt: Float) {
        let rate = world.fireRateMultiplier

        if let level = world.weapons[.voxelBlaster] {
            let stats = UpgradeCatalog.blaster(level: level)
            if tick(world, .voxelBlaster, dt: dt, cooldown: stats.cooldown / rate),
               let target = nearestEnemy(world, within: stats.range) {
                fireBlaster(world, stats: stats, at: world.enemies[target].position)
            }
        }

        if let level = world.weapons[.mortarBlock] {
            let stats = UpgradeCatalog.mortar(level: level)
            if tick(world, .mortarBlock, dt: dt, cooldown: stats.cooldown / rate),
               let target = densestTarget(world, within: stats.range) {
                fireMortar(world, stats: stats, at: world.enemies[target].position)
            }
        }

        if let level = world.weapons[.orbitalCubes] {
            world.orbitalAngle += UpgradeCatalog.orbital(level: level).angularSpeed * rate * dt
        }

        updateProjectiles(world, dt: dt)
    }

    /// Returns true when the weapon is ready (and resets its cooldown).
    static func tick(_ world: SwarmWorld, _ weapon: WeaponKind, dt: Float, cooldown: Float) -> Bool {
        let remaining = (world.weaponCooldowns[weapon] ?? 0) - dt
        if remaining <= 0 {
            world.weaponCooldowns[weapon] = cooldown
            return true
        }
        world.weaponCooldowns[weapon] = remaining
        return false
    }

    static func nearestEnemy(_ world: SwarmWorld, within range: Float) -> Int? {
        let p = world.player.position
        var best: Int?
        var bestDist = range * range
        world.enemyGrid.forEachCandidate(near: p, radius: range) { i in
            let d = world.enemies[i].position.distanceSquared(to: p)
            if d < bestDist {
                bestDist = d
                best = i
            }
        }
        return best
    }

    /// Prefers the boss, otherwise a random nearby enemy so blasts spread out.
    static func densestTarget(_ world: SwarmWorld, within range: Float) -> Int? {
        let p = world.player.position
        if let boss = world.activeBossIndex, world.enemies[boss].position.distanceSquared(to: p) < range * range {
            return boss
        }
        var candidates: [Int] = []
        world.enemyGrid.forEachCandidate(near: p, radius: range) { i in
            if world.enemies[i].position.distanceSquared(to: p) < range * range { candidates.append(i) }
        }
        guard !candidates.isEmpty else { return nil }
        return candidates[Int.random(in: 0..<candidates.count, using: &world.rng)]
    }

    static func fireBlaster(_ world: SwarmWorld, stats: BlasterStats, at target: Vec2) {
        let origin = world.player.position
        let baseDir = (target - origin).normalizedOrZero
        guard baseDir != .zero else { return }
        let baseAngle = atan2(baseDir.y, baseDir.x)
        for k in 0..<stats.projectileCount {
            guard let slot = world.projectiles.firstIndex(where: { !$0.isActive }) else { return }
            let a = baseAngle + (Float(k) - Float(stats.projectileCount - 1) / 2) * 0.16
            let dir = Vec2(cos(a), sin(a))
            var p = ProjectileState()
            p.isActive = true
            p.kind = .blaster
            p.position = origin + dir * 0.5
            p.velocity = dir * stats.speed
            p.damage = stats.damage
            p.lifetime = stats.range / stats.speed + 0.15
            p.radius = 0.25
            p.pierceRemaining = stats.pierce
            world.projectiles[slot] = p
        }
        world.events.shotsFired += 1
    }

    static func fireMortar(_ world: SwarmWorld, stats: MortarStats, at target: Vec2) {
        guard let slot = world.projectiles.firstIndex(where: { !$0.isActive }) else { return }
        var p = ProjectileState()
        p.isActive = true
        p.kind = .mortarShell
        p.origin = world.player.position
        p.position = p.origin
        p.target = target
        p.damage = stats.damage
        p.flightTime = stats.flightTime
        p.blastRadius = stats.blastRadius
        p.lifetime = stats.flightTime + 0.1
        world.projectiles[slot] = p
        world.events.shotsFired += 1
    }

    static func updateProjectiles(_ world: SwarmWorld, dt: Float) {
        for i in world.projectiles.indices where world.projectiles[i].isActive {
            var p = world.projectiles[i]
            switch p.kind {
            case .blaster:
                p.position += p.velocity * dt
                p.lifetime -= dt
                if p.lifetime <= 0 { p.isActive = false }
            case .mortarShell:
                p.age += dt
                let t = (p.age / p.flightTime).clamped(0, 1)
                p.position = p.origin + (p.target - p.origin) * t
                if p.age >= p.flightTime {
                    p.isActive = false
                    world.projectiles[i] = p
                    explode(world, at: p.target, radius: p.blastRadius, damage: p.damage)
                    continue
                }
            }
            world.projectiles[i] = p
        }
    }

    static func explode(_ world: SwarmWorld, at center: Vec2, radius: Float, damage: Float) {
        world.events.explosions.append(center)
        var hits: [Int] = []
        world.enemyGrid.forEachCandidate(near: center, radius: radius + 1.8) { i in
            let e = world.enemies[i]
            guard e.isActive else { return }
            let r = radius + e.radius
            if e.position.distanceSquared(to: center) < r * r { hits.append(i) }
        }
        for i in hits { world.damageEnemy(i, amount: damage) }
        VoxelShatterSystem.burst(world, at: center, kind: nil, count: 6)
    }
}
