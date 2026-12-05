import Foundation

/// Activates pooled enemies on a ring just outside the camera view.
enum WaveSpawnerSystem {
    static let ringRadius: Float = 17

    static func spawnRate(at t: Float, finalBossActive: Bool) -> Float {
        let rate = min(0.9 + t / 24, 14)
        return finalBossActive ? rate * 0.5 : rate
    }

    static func update(_ world: SwarmWorld, dt: Float) {
        let t = world.elapsed

        if !world.miniBossSpawned, t >= SwarmWorld.miniBossTime {
            world.miniBossSpawned = spawn(world, kind: .miniBoss) != nil
        }
        if !world.finalBossSpawned, t >= SwarmWorld.finalBossTime {
            world.finalBossSpawned = spawn(world, kind: .finalBoss) != nil
        }

        world.spawnAccumulator += dt * spawnRate(at: t, finalBossActive: world.finalBossSpawned)
        while world.spawnAccumulator >= 1 {
            world.spawnAccumulator -= 1
            spawn(world, kind: pickKind(world))
        }

        if t >= world.nextBurstTime {
            world.nextBurstTime += 35
            let count = 12 + Int(t / 20)
            for i in 0..<count {
                let angle = Float(i) / Float(count) * 2 * .pi
                spawn(world, kind: t > 120 ? .chaser : .runner, angle: angle)
            }
        }
    }

    static func pickKind(_ world: SwarmWorld) -> EnemyKind {
        let t = world.elapsed
        var weights: [(EnemyKind, Float)] = [(.chaser, 1.0)]
        if t > 30 { weights.append((.runner, min(0.8, (t - 30) / 60))) }
        if t > 80 { weights.append((.tank, min(0.35, (t - 80) / 200))) }
        let total = weights.reduce(0) { $0 + $1.1 }
        var roll = Float.random(in: 0..<total, using: &world.rng)
        for (kind, w) in weights {
            if roll < w { return kind }
            roll -= w
        }
        return .chaser
    }

    @discardableResult
    static func spawn(_ world: SwarmWorld, kind: EnemyKind, angle fixedAngle: Float? = nil) -> Int? {
        guard world.activeEnemyCounts[kind.rawValue] < kind.cap else { return nil }
        guard let slot = world.enemies.firstIndex(where: { !$0.isActive })
            ?? (kind.isBoss ? world.despawnRegularEnemy() : nil) else { return nil }

        let a = kind.archetype
        var position = Vec2.zero
        var found = false
        for attempt in 0..<6 {
            let angle = (attempt == 0 ? fixedAngle : nil) ?? Float.random(in: 0..<(2 * .pi), using: &world.rng)
            let r = ringRadius + Float.random(in: 0...3, using: &world.rng)
            let raw = world.player.position + Vec2(cos(angle), sin(angle)) * r
            let limit = ArenaLayout.halfSize - a.radius
            let candidate = Vec2(raw.x.clamped(-limit, limit), raw.y.clamped(-limit, limit))
            if candidate.distanceSquared(to: world.player.position) > 81,
               !ArenaLayout.isBlocked(candidate, radius: a.radius) {
                position = candidate
                found = true
                break
            }
        }
        guard found || kind.isBoss else { return nil }
        if !found { position = ArenaLayout.resolve(world.player.position + Vec2(0, -ringRadius), radius: a.radius) }

        let hpScale: Float = kind.isBoss ? 1 : 1 + world.elapsed / 90
        world.enemies[slot] = EnemyState(
            isActive: true, kind: kind, position: position, velocity: .zero,
            hp: a.hp * hpScale, maxHP: a.hp * hpScale, speed: a.speed * Float.random(in: 0.9...1.1, using: &world.rng),
            damage: a.damage, xp: a.xp, radius: a.radius, hitFlash: 0, orbitHitCooldown: 0,
            attackTimer: 2.5, attackPattern: 0
        )
        world.activeEnemyCounts[kind.rawValue] += 1
        if kind.isBoss {
            world.activeBossIndex = slot
            world.events.bossSpawned = kind
        }
        return slot
    }
}
