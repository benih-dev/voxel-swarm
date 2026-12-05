import Foundation

/// Axis-aligned voxel obstacle on the arena floor.
struct Obstacle {
    let center: Vec2
    let halfExtent: Vec2
    let height: Float
}

enum ArenaLayout {
    /// Playable half-size (meters). Walls sit just outside this.
    static let halfSize: Float = 30

    static let obstacles: [Obstacle] = [
        Obstacle(center: Vec2(-9, -8), halfExtent: Vec2(1.5, 1.5), height: 2.0),
        Obstacle(center: Vec2(10, -11), halfExtent: Vec2(2.5, 1.0), height: 1.5),
        Obstacle(center: Vec2(-14, 12), halfExtent: Vec2(1.0, 3.0), height: 2.5),
        Obstacle(center: Vec2(13, 9), halfExtent: Vec2(1.5, 1.5), height: 3.0),
        Obstacle(center: Vec2(0, 19), halfExtent: Vec2(3.0, 1.0), height: 1.5),
        Obstacle(center: Vec2(-21, -18), halfExtent: Vec2(2.0, 2.0), height: 2.0),
        Obstacle(center: Vec2(21, -20), halfExtent: Vec2(1.0, 1.0), height: 3.5),
        Obstacle(center: Vec2(22, 20), halfExtent: Vec2(2.0, 1.0), height: 2.0),
        Obstacle(center: Vec2(-3, -22), halfExtent: Vec2(1.0, 2.0), height: 2.5),
    ]

    /// Pushes a circle out of obstacles and keeps it inside the arena.
    static func resolve(_ p: Vec2, radius: Float) -> Vec2 {
        var p = p
        for o in obstacles {
            let d = p - o.center
            let closest = Vec2(d.x.clamped(-o.halfExtent.x, o.halfExtent.x),
                               d.y.clamped(-o.halfExtent.y, o.halfExtent.y))
            let delta = d - closest
            let distSq = delta.lengthSquaredValue
            if distSq < radius * radius {
                if distSq > 1e-8 {
                    let dist = distSq.squareRoot()
                    p += delta / dist * (radius - dist)
                } else {
                    // Center is inside the box: exit along the shallowest axis.
                    let px = o.halfExtent.x - abs(d.x) + radius
                    let pz = o.halfExtent.y - abs(d.y) + radius
                    if px < pz { p.x += d.x >= 0 ? px : -px } else { p.y += d.y >= 0 ? pz : -pz }
                }
            }
        }
        let limit = halfSize - radius
        p.x = p.x.clamped(-limit, limit)
        p.y = p.y.clamped(-limit, limit)
        return p
    }

    static func isBlocked(_ p: Vec2, radius: Float) -> Bool {
        for o in obstacles {
            let d = p - o.center
            if abs(d.x) < o.halfExtent.x + radius, abs(d.y) < o.halfExtent.y + radius { return true }
        }
        return false
    }
}
