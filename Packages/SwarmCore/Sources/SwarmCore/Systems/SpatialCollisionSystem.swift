import Foundation

/// Circle-vs-circle collision on the XZ plane via the spatial hash grid.
/// Avoids RealityKit physics entirely for the hundreds of enemies & bullets.
enum SpatialCollisionSystem {
    static let maxEnemyRadius: Float = 1.8

    static func update(_ world: SwarmWorld, dt: Float) {
        projectilesVersusEnemies(world)
        orbitalsVersusEnemies(world)
        enemiesVersusPlayer(world)
        bossBulletsVersusPlayer(world)
    }

    static func projectilesVersusEnemies(_ world: SwarmWorld) {
        for pi in world.projectiles.indices {
            let p = world.projectiles[pi]
            guard p.isActive, p.kind == .blaster else { continue }
            var hitIndex: Int?
            var hitDist = Float.greatestFiniteMagnitude
            world.enemyGrid.forEachCandidate(near: p.position, radius: p.radius + maxEnemyRadius) { ei in
                guard ei != p.lastHitEnemy else { return }
                let e = world.enemies[ei]
                guard e.isActive else { return }
                let r = p.radius + e.radius
                let d = p.position.distanceSquared(to: e.position)
                if d < r * r, d < hitDist {
                    hitDist = d
                    hitIndex = ei
                }
            }
            guard let ei = hitIndex else { continue }
            world.damageEnemy(ei, amount: p.damage)
            if p.pierceRemaining > 0 {
                world.projectiles[pi].pierceRemaining -= 1
                world.projectiles[pi].lastHitEnemy = ei
            } else {
                world.projectiles[pi].isActive = false
            }
        }
    }

    static func orbitalsVersusEnemies(_ world: SwarmWorld) {
        guard let level = world.weapons[.orbitalCubes] else { return }
        let stats = UpgradeCatalog.orbital(level: level)
        let cubeRadius: Float = 0.5
        for k in 0..<stats.count {
            let c = world.orbitalPosition(k)
            var hits: [Int] = []
            world.enemyGrid.forEachCandidate(near: c, radius: cubeRadius + maxEnemyRadius) { ei in
                let e = world.enemies[ei]
                guard e.isActive, e.orbitHitCooldown <= 0 else { return }
                let r = cubeRadius + e.radius
                if c.distanceSquared(to: e.position) < r * r { hits.append(ei) }
            }
            for ei in hits {
                world.enemies[ei].orbitHitCooldown = stats.hitInterval
                // Small knockback away from the player.
                let push = (world.enemies[ei].position - world.player.position).normalizedOrZero * 0.35
                world.enemies[ei].position += push
                world.damageEnemy(ei, amount: stats.damage)
            }
        }
    }

    static func enemiesVersusPlayer(_ world: SwarmWorld) {
        guard world.player.invulnerability <= 0 else { return }
        let pp = world.player.position
        var damage: Float = 0
        world.enemyGrid.forEachCandidate(near: pp, radius: world.player.radius + maxEnemyRadius) { ei in
            let e = world.enemies[ei]
            guard e.isActive else { return }
            let r = world.player.radius + e.radius
            if pp.distanceSquared(to: e.position) < (r + 0.05) * (r + 0.05) { damage = max(damage, e.damage) }
        }
        if damage > 0 { world.damagePlayer(damage) }
    }

    static func bossBulletsVersusPlayer(_ world: SwarmWorld) {
        let pp = world.player.position
        for i in world.bossBullets.indices where world.bossBullets[i].isActive {
            let b = world.bossBullets[i]
            let r = b.radius + world.player.radius
            if pp.distanceSquared(to: b.position) < r * r {
                world.bossBullets[i].isActive = false
                world.damagePlayer(b.damage)
            }
        }
    }
}
