import Foundation

/// Moves the player from the joystick vector and turns it toward its heading.
enum PlayerControlSystem {
    static func update(_ world: SwarmWorld, dt: Float, input: Vec2) {
        let stick = input.clampedLength(max: 1)
        let amount = stick.lengthValue
        if amount > 0.05 {
            let next = world.player.position + stick * world.moveSpeed * dt
            world.player.position = ArenaLayout.resolve(next, radius: world.player.radius)
            let targetFacing = atan2(stick.x, stick.y)
            world.player.facing = lerpAngle(world.player.facing, targetFacing, min(1, dt * 14))
        }
        world.player.moveAmount = lerpValue(world.player.moveAmount, amount > 0.05 ? 1 : 0, min(1, dt * 10))
        world.player.invulnerability = max(0, world.player.invulnerability - dt)
    }
}
