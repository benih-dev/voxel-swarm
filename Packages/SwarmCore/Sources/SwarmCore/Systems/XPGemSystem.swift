import Foundation

/// Gems inside the magnet radius fly to the player and grant XP on pickup.
enum XPGemSystem {
    static let pickupRadius: Float = 0.7

    static func update(_ world: SwarmWorld, dt: Float) {
        let pp = world.player.position
        let magnet = world.magnetRadius
        let magnetSq = magnet * magnet
        for i in world.gems.indices where world.gems[i].isActive {
            var g = world.gems[i]
            let toPlayer = pp - g.position
            let distSq = toPlayer.lengthSquaredValue
            if !g.isMagnetized, distSq < magnetSq { g.isMagnetized = true }
            if g.isMagnetized {
                g.speed = min(g.speed + 40 * dt, 22)
                let dist = distSq.squareRoot()
                let step = min(dist, g.speed * dt)
                if dist > 1e-4 { g.position += toPlayer / dist * step }
            }
            if g.position.distanceSquared(to: pp) < pickupRadius * pickupRadius {
                g.isActive = false
                world.gems[i] = g
                world.addXP(g.value)
                continue
            }
            world.gems[i] = g
        }
    }
}
