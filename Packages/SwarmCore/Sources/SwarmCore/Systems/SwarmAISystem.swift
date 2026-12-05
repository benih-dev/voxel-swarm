import Foundation

/// Steers enemies toward the player with light separation so the swarm
/// doesn't collapse into one cube. Bosses also fire slow projectile rings.
enum SwarmAISystem {
    static let separationRadius: Float = 1.1
    static let separationStrength: Float = 2.2

    static func update(_ world: SwarmWorld, dt: Float) {
        let playerPos = world.player.position
        let grid = world.enemyGrid

        for i in world.enemies.indices where world.enemies[i].isActive {
            var e = world.enemies[i]
            let toPlayer = (playerPos - e.position).normalizedOrZero

            var separation = Vec2.zero
            let reach = separationRadius + e.radius
            grid.forEachCandidate(near: e.position, radius: reach) { j in
                guard j != i else { return }
                let other = world.enemies[j]
                guard other.isActive else { return }
                let d = e.position - other.position
                let minDist = e.radius + other.radius + 0.1
                let distSq = d.lengthSquaredValue
                if distSq < minDist * minDist, distSq > 1e-6 {
                    let dist = distSq.squareRoot()
                    separation += d / dist * (1 - dist / minDist)
                }
            }

            let desired = toPlayer * e.speed + separation * separationStrength * (e.kind.isBoss ? 0.2 : 1)
            e.velocity = desired
            var next = e.position + desired * dt
            // Hold enemies at contact range instead of stacking on top of the player.
            let contact = world.player.radius + e.radius
            let offset = next - playerPos
            let offsetSq = offset.lengthSquaredValue
            if offsetSq < contact * contact {
                next = playerPos + (offsetSq > 1e-6 ? offset / offsetSq.squareRoot() : -toPlayer) * contact
            }
            e.position = ArenaLayout.resolve(next, radius: e.radius)
            e.hitFlash = max(0, e.hitFlash - dt)
            e.orbitHitCooldown = max(0, e.orbitHitCooldown - dt)

            if e.kind.isBoss {
                e.attackTimer -= dt
                if e.attackTimer <= 0 {
                    fireBossPattern(world, from: e.position, toward: playerPos, pattern: e.attackPattern, final: e.kind == .finalBoss)
                    e.attackPattern += 1
                    e.attackTimer = e.kind == .finalBoss ? 1.6 : 2.2
                }
            }
            world.enemies[i] = e
        }

        for i in world.bossBullets.indices where world.bossBullets[i].isActive {
            world.bossBullets[i].position += world.bossBullets[i].velocity * dt
            world.bossBullets[i].lifetime -= dt
            if world.bossBullets[i].lifetime <= 0 { world.bossBullets[i].isActive = false }
        }
    }

    static func fireBossPattern(_ world: SwarmWorld, from origin: Vec2, toward target: Vec2, pattern: Int, final: Bool) {
        let speed: Float = 4.5
        var directions: [Vec2] = []
        if pattern % 2 == 0 {
            let count = final ? 14 : 10
            let offset = Float(pattern) * 0.3
            for k in 0..<count {
                let a = offset + Float(k) / Float(count) * 2 * .pi
                directions.append(Vec2(cos(a), sin(a)))
            }
        } else {
            let base = atan2((target - origin).y, (target - origin).x)
            let spread = final ? 5 : 3
            for k in 0..<spread {
                let a = base + (Float(k) - Float(spread - 1) / 2) * 0.22
                directions.append(Vec2(cos(a), sin(a)))
            }
        }
        for dir in directions {
            guard let slot = world.bossBullets.firstIndex(where: { !$0.isActive }) else { return }
            world.bossBullets[slot] = BossBulletState(isActive: true, position: origin, velocity: dir * speed,
                                                     lifetime: 6, damage: final ? 14 : 10)
        }
    }
}
