import Foundation

/// Small cubes that burst out of dying enemies with gravity, then disappear.
enum VoxelShatterSystem {
    static let lifetime: Float = 0.5
    static let gravity: Float = -22

    static func burst(_ world: SwarmWorld, at p: Vec2, kind: EnemyKind?, count explicitCount: Int? = nil) {
        let count = explicitCount ?? (kind?.isBoss == true ? 20 : Int.random(in: 4...6, using: &world.rng))
        let colorIndex = kind?.rawValue ?? 5
        var spawned = 0
        for i in world.shards.indices where !world.shards[i].isActive {
            let angle = Float.random(in: 0..<(2 * .pi), using: &world.rng)
            let speed = Float.random(in: 2.5...6, using: &world.rng)
            world.shards[i] = ShardState(
                isActive: true,
                position: Vec3(p.x, 0.6, p.y),
                velocity: Vec3(cos(angle) * speed, Float.random(in: 4...8, using: &world.rng), sin(angle) * speed),
                life: lifetime * Float.random(in: 0.8...1.2, using: &world.rng),
                colorIndex: colorIndex,
                size: kind?.isBoss == true ? 0.35 : Float.random(in: 0.14...0.24, using: &world.rng)
            )
            spawned += 1
            if spawned >= count { break }
        }
    }

    static func update(_ world: SwarmWorld, dt: Float) {
        for i in world.shards.indices where world.shards[i].isActive {
            var s = world.shards[i]
            s.life -= dt
            if s.life <= 0 {
                s.isActive = false
            } else {
                s.velocity.y += gravity * dt
                s.position += s.velocity * dt
                if s.position.y < s.size / 2 {
                    s.position.y = s.size / 2
                    s.velocity.y *= -0.35
                    s.velocity.x *= 0.7
                    s.velocity.z *= 0.7
                }
            }
            world.shards[i] = s
        }
    }
}
