import RealityKit
import UIKit

/// Builds the static voxel arena (checkered floor, boundary walls, obstacles)
/// as a handful of merged meshes.
@MainActor
enum ArenaBuilder {
    static func make() -> Entity {
        let root = Entity()
        root.name = "Arena"

        let tile: Float = 2
        let half = ArenaLayout.halfSize + 4
        var floor = VoxelMeshBuilder()
        var x = -half
        var rng = SplitMix64(seed: 99)
        while x < half {
            var z = -half
            while z < half {
                let ix = Int((x + half) / tile), iz = Int((z + half) / tile)
                let inside = abs(x + tile / 2) <= ArenaLayout.halfSize && abs(z + tile / 2) <= ArenaLayout.halfSize
                let jitter = Float.random(in: 0...0.06, using: &rng)
                let material = inside ? (ix + iz) % 2 : 2
                floor.add([x + tile / 2, -0.25 + jitter, z + tile / 2], size: [tile, 0.5, tile], material: material)
                z += tile
            }
            x += tile
        }
        if let mesh = floor.makeMesh() {
            root.addChild(ModelEntity(mesh: mesh, materials: [
                VoxelLibrary.lit(UIColor(red: 0.36, green: 0.62, blue: 0.36, alpha: 1)),
                VoxelLibrary.lit(UIColor(red: 0.31, green: 0.56, blue: 0.32, alpha: 1)),
                VoxelLibrary.lit(UIColor(red: 0.22, green: 0.3, blue: 0.24, alpha: 1)),
            ]))
        }

        var solid = VoxelMeshBuilder()
        let wall = ArenaLayout.halfSize + 0.75
        var s = -wall
        while s <= wall {
            let h: Float = 1.2 + Float(Int(s * 7) & 1) * 0.4
            let m = Int(s) & 1
            solid.add([s, h / 2, -wall], size: [1.5, h, 1.5], material: m)
            solid.add([s, h / 2, wall], size: [1.5, h, 1.5], material: m)
            solid.add([-wall, h / 2, s], size: [1.5, h, 1.5], material: m)
            solid.add([wall, h / 2, s], size: [1.5, h, 1.5], material: m)
            s += 1.5
        }
        for o in ArenaLayout.obstacles {
            // Stack obstacles from 1m voxels for the chunky look.
            let nx = max(1, Int((o.halfExtent.x * 2).rounded()))
            let nz = max(1, Int((o.halfExtent.y * 2).rounded()))
            let sx = o.halfExtent.x * 2 / Float(nx), sz = o.halfExtent.y * 2 / Float(nz)
            for i in 0..<nx {
                for k in 0..<nz {
                    let cx = o.center.x - o.halfExtent.x + sx * (Float(i) + 0.5)
                    let cz = o.center.y - o.halfExtent.y + sz * (Float(k) + 0.5)
                    let h = o.height * (0.85 + 0.15 * Float((i + k) % 2))
                    solid.add([cx, h / 2, cz], size: [sx, h, sz], material: 2 + (i + k) % 2)
                }
            }
        }
        if let mesh = solid.makeMesh() {
            root.addChild(ModelEntity(mesh: mesh, materials: [
                VoxelLibrary.lit(UIColor(red: 0.5, green: 0.5, blue: 0.55, alpha: 1)),
                VoxelLibrary.lit(UIColor(red: 0.42, green: 0.42, blue: 0.48, alpha: 1)),
                VoxelLibrary.lit(UIColor(red: 0.55, green: 0.4, blue: 0.28, alpha: 1)),
                VoxelLibrary.lit(UIColor(red: 0.48, green: 0.34, blue: 0.24, alpha: 1)),
            ]))
        }
        return root
    }
}
