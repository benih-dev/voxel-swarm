import RealityKit
import UIKit

/// Owns every RealityKit entity for a run. Entities are created once (pooled)
/// and each frame are toggled/moved to mirror `SwarmWorld`'s arrays.
@MainActor
final class SwarmRenderer {
    let root = Entity()
    private let library: VoxelLibrary
    private let camera = PerspectiveCamera()
    private let player: ModelEntity
    /// Light disc under the player so it stays easy to spot inside a crowded swarm.
    private let playerMarker: ModelEntity
    private var enemies: [ModelEntity] = []
    private var enemyKinds: [EnemyKind?] = []
    private var enemyFlashing: [Bool] = []
    private var projectiles: [ModelEntity] = []
    private var projectileKinds: [ProjectileKind?] = []
    private var bossBullets: [ModelEntity] = []
    private var gems: [ModelEntity] = []
    private var shards: [ModelEntity] = []
    private var shardColors: [Int] = []
    private var orbitals: [ModelEntity] = []
    private var blasts: [(entity: ModelEntity, age: Float, radius: Float)] = []
    private var blastCursor = 0

    private var cameraFocus: SIMD3<Float> = .zero
    private var shake: Float = 0
    private var time: Float = 0
    private let cameraOffset = SIMD3<Float>(0, 17, 11.5)

    init(character: CharacterKind) {
        library = VoxelLibrary(character: character)
        player = ModelEntity(mesh: library.playerMesh, materials: library.playerMaterials)

        root.addChild(ArenaBuilder.make())
        root.addChild(player)
        var markerMaterial = UnlitMaterial(color: .white)
        markerMaterial.blending = .transparent(opacity: 0.55)
        playerMarker = ModelEntity(
            mesh: .generatePlane(width: 1.5, depth: 1.5, cornerRadius: 0.75),
            materials: [markerMaterial]
        )
        root.addChild(playerMarker)

        let sun = DirectionalLight()
        sun.light.intensity = 4_500
        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 40, depthBias: 2)
        sun.look(at: .zero, from: [8, 20, 10], relativeTo: nil)
        root.addChild(sun)

        let fill = PointLight()
        fill.light.intensity = 40_000
        fill.light.attenuationRadius = 80
        fill.position = [-10, 25, -10]
        root.addChild(fill)

        camera.camera.fieldOfViewInDegrees = 50
        root.addChild(camera)

        func pool(_ count: Int, mesh: MeshResource, material: RealityKit.Material) -> [ModelEntity] {
            (0..<count).map { _ in
                let e = ModelEntity(mesh: mesh, materials: [material])
                e.isEnabled = false
                root.addChild(e)
                return e
            }
        }

        enemies = (0..<SwarmWorld.enemyCapacity).map { _ in
            let e = ModelEntity(mesh: library.enemyMeshes[.chaser]!, materials: library.enemyMaterials[.chaser]!)
            e.isEnabled = false
            root.addChild(e)
            return e
        }
        enemyKinds = Array(repeating: nil, count: SwarmWorld.enemyCapacity)
        enemyFlashing = Array(repeating: false, count: SwarmWorld.enemyCapacity)
        projectiles = pool(SwarmWorld.projectileCapacity, mesh: library.cube, material: library.blasterMaterial)
        projectileKinds = Array(repeating: nil, count: SwarmWorld.projectileCapacity)
        bossBullets = pool(SwarmWorld.bossBulletCapacity, mesh: library.cube, material: library.bossBulletMaterial)
        gems = pool(SwarmWorld.gemCapacity, mesh: library.cube, material: library.gemMaterial)
        shards = pool(SwarmWorld.shardCapacity, mesh: library.cube, material: library.shardMaterials[0])
        shardColors = Array(repeating: 0, count: SwarmWorld.shardCapacity)
        orbitals = pool(6, mesh: library.cube, material: library.orbitalMaterial)
        blasts = pool(10, mesh: MeshResource.generateBox(width: 2, height: 0.15, depth: 2, cornerRadius: 0.05), material: library.blastMaterial)
            .map { (entity: $0, age: Float(1), radius: Float(1)) }

        updateCamera(target: .zero, dt: 1, impulse: 0)
    }

    func addShake(_ amount: Float) { shake = min(1, shake + amount) }

    func sync(_ world: SwarmWorld, dt: Float, shakeImpulse: Float) {
        time += dt
        syncPlayer(world)
        syncEnemies(world)
        syncProjectiles(world)
        syncOrbitals(world)
        syncGems(world)
        syncShards(world)
        for p in world.events.explosions { spawnBlast(at: p, radius: 2.5) }
        updateBlasts(dt: dt)
        updateCamera(target: world.player.position.xz, dt: dt, impulse: shakeImpulse)
    }

    // MARK: Entities

    private func syncPlayer(_ world: SwarmWorld) {
        let p = world.player
        let hop = abs(sin(time * 14)) * 0.12 * p.moveAmount
        player.position = p.position.xz + [0, hop, 0]
        player.orientation = simd_quatf(angle: p.facing, axis: [0, 1, 0])
        playerMarker.position = p.position.xz + [0, 0.08, 0]
        playerMarker.isEnabled = !world.isDead
        // Blink while invulnerable.
        player.isEnabled = world.isDead ? false : (p.invulnerability <= 0 || Int(time * 20) % 2 == 0)
    }

    private func syncEnemies(_ world: SwarmWorld) {
        for i in world.enemies.indices {
            let e = world.enemies[i]
            let entity = enemies[i]
            guard e.isActive else {
                if entity.isEnabled { entity.isEnabled = false }
                continue
            }
            if !entity.isEnabled { entity.isEnabled = true }
            let flashing = e.hitFlash > 0
            if enemyKinds[i] != e.kind || enemyFlashing[i] != flashing {
                entity.model = ModelComponent(mesh: library.enemyMeshes[e.kind]!,
                                              materials: flashing ? library.flash : library.enemyMaterials[e.kind]!)
                enemyKinds[i] = e.kind
                enemyFlashing[i] = flashing
            }
            let wobble = sin(time * 10 + Float(i)) * 0.06
            entity.position = e.position.xz + [0, max(0, wobble), 0]
            entity.scale = SIMD3(repeating: e.radius * 2)
            if e.velocity.lengthSquaredValue > 0.01 {
                entity.orientation = simd_quatf(angle: atan2(e.velocity.x, e.velocity.y), axis: [0, 1, 0])
            }
        }
    }

    private func syncProjectiles(_ world: SwarmWorld) {
        for i in world.projectiles.indices {
            let p = world.projectiles[i]
            let entity = projectiles[i]
            guard p.isActive else {
                if entity.isEnabled { entity.isEnabled = false }
                continue
            }
            if !entity.isEnabled { entity.isEnabled = true }
            if projectileKinds[i] != p.kind {
                entity.model?.materials = [p.kind == .blaster ? library.blasterMaterial : library.mortarMaterial]
                entity.scale = p.kind == .blaster ? [0.22, 0.22, 0.5] : [0.6, 0.6, 0.6]
                projectileKinds[i] = p.kind
            }
            entity.position = p.position.xz + [0, p.height, 0]
            if p.kind == .blaster {
                entity.orientation = simd_quatf(angle: atan2(p.velocity.x, p.velocity.y), axis: [0, 1, 0])
            } else {
                entity.orientation = simd_quatf(angle: time * 6, axis: simd_normalize(SIMD3<Float>(1, 1, 0)))
            }
        }
        for i in world.bossBullets.indices {
            let b = world.bossBullets[i]
            let entity = bossBullets[i]
            if entity.isEnabled != b.isActive { entity.isEnabled = b.isActive }
            guard b.isActive else { continue }
            entity.position = b.position.xz + [0, 0.7, 0]
            entity.scale = SIMD3(repeating: b.radius * 1.6)
            entity.orientation = simd_quatf(angle: time * 5, axis: [0, 1, 0])
        }
    }

    private func syncOrbitals(_ world: SwarmWorld) {
        let count = world.orbitalCount
        for k in orbitals.indices {
            let on = k < count && !world.isDead
            if orbitals[k].isEnabled != on { orbitals[k].isEnabled = on }
            guard on else { continue }
            orbitals[k].position = world.orbitalPosition(k).xz + [0, 0.7, 0]
            orbitals[k].scale = SIMD3(repeating: 0.55)
            orbitals[k].orientation = simd_quatf(angle: time * 4 + Float(k), axis: simd_normalize(SIMD3<Float>(1, 1, 1)))
        }
    }

    private func syncGems(_ world: SwarmWorld) {
        for i in world.gems.indices {
            let g = world.gems[i]
            let entity = gems[i]
            if entity.isEnabled != g.isActive {
                entity.isEnabled = g.isActive
                if g.isActive {
                    entity.model?.materials = [g.value >= 5 ? library.bigGemMaterial : library.gemMaterial]
                    entity.scale = SIMD3(repeating: g.value >= 5 ? 0.42 : 0.28)
                }
            }
            guard g.isActive else { continue }
            entity.position = g.position.xz + [0, 0.45 + sin(time * 4 + Float(i)) * 0.1, 0]
            entity.orientation = simd_quatf(angle: time * 3, axis: [0, 1, 0]) * simd_quatf(angle: .pi / 4, axis: [1, 0, 1])
        }
    }

    private func syncShards(_ world: SwarmWorld) {
        for i in world.shards.indices {
            let s = world.shards[i]
            let entity = shards[i]
            if entity.isEnabled != s.isActive { entity.isEnabled = s.isActive }
            guard s.isActive else { continue }
            if shardColors[i] != s.colorIndex {
                entity.model?.materials = [library.shardMaterials[min(s.colorIndex, library.shardMaterials.count - 1)]]
                shardColors[i] = s.colorIndex
            }
            entity.position = s.position
            entity.scale = SIMD3(repeating: s.size * min(1, s.life * 3))
            entity.orientation = simd_quatf(angle: s.life * 9, axis: simd_normalize(SIMD3<Float>(1, 0.5, 0.2)))
        }
    }

    private func spawnBlast(at p: Vec2, radius: Float) {
        blastCursor = (blastCursor + 1) % blasts.count
        blasts[blastCursor].age = 0
        blasts[blastCursor].radius = radius
        blasts[blastCursor].entity.position = p.xz + [0, 0.1, 0]
        blasts[blastCursor].entity.isEnabled = true
    }

    private func updateBlasts(dt: Float) {
        let duration: Float = 0.35
        for i in blasts.indices where blasts[i].entity.isEnabled {
            blasts[i].age += dt
            let t = blasts[i].age / duration
            if t >= 1 {
                blasts[i].entity.isEnabled = false
                continue
            }
            let r = blasts[i].radius * (0.3 + 0.7 * t)
            blasts[i].entity.scale = [r, 1 + (1 - t) * 4, r]
        }
    }

    // MARK: Camera

    private func updateCamera(target: SIMD3<Float>, dt: Float, impulse: Float) {
        if impulse > 0 { addShake(impulse) }
        cameraFocus += (target - cameraFocus) * min(1, dt * 6)
        shake = max(0, shake - dt * 2.5)
        let s = shake * shake * 0.6
        let jitter = SIMD3<Float>(sin(time * 61) * s, cos(time * 53) * s * 0.5, sin(time * 47 + 1) * s)
        let eye = cameraFocus + cameraOffset + jitter
        camera.look(at: cameraFocus + [0, 0.8, 0] + jitter * 0.5, from: eye, relativeTo: nil)
    }
}
