import RealityKit
import UIKit

/// Merges many axis-aligned cubes into a single mesh (one part per material),
/// so a voxel model or the whole static arena is one draw-friendly entity.
struct VoxelMeshBuilder {
    struct Voxel {
        var center: SIMD3<Float>
        var size: SIMD3<Float>
        var material: Int
    }

    private(set) var voxels: [Voxel] = []

    mutating func add(_ center: SIMD3<Float>, size: SIMD3<Float>, material: Int) {
        voxels.append(Voxel(center: center, size: size, material: material))
    }

    mutating func add(_ center: SIMD3<Float>, cube edge: Float, material: Int) {
        add(center, size: SIMD3(repeating: edge), material: material)
    }

    func makeMesh() -> MeshResource? {
        let materialIDs = Set(voxels.map(\.material)).sorted()
        var descriptors: [MeshDescriptor] = []
        for id in materialIDs {
            var positions: [SIMD3<Float>] = []
            var normals: [SIMD3<Float>] = []
            var indices: [UInt32] = []
            for v in voxels where v.material == id {
                Self.appendCube(v, positions: &positions, normals: &normals, indices: &indices)
            }
            var d = MeshDescriptor(name: "voxels-\(id)")
            d.positions = MeshBuffers.Positions(positions)
            d.normals = MeshBuffers.Normals(normals)
            d.primitives = .triangles(indices)
            d.materials = .allFaces(UInt32(id))
            descriptors.append(d)
        }
        return try? MeshResource.generate(from: descriptors)
    }

    private static let faces: [(normal: SIMD3<Float>, u: SIMD3<Float>, v: SIMD3<Float>)] = [
        ([1, 0, 0], [0, 0, -1], [0, 1, 0]),
        ([-1, 0, 0], [0, 0, 1], [0, 1, 0]),
        ([0, 1, 0], [1, 0, 0], [0, 0, -1]),
        ([0, -1, 0], [1, 0, 0], [0, 0, 1]),
        ([0, 0, 1], [1, 0, 0], [0, 1, 0]),
        ([0, 0, -1], [-1, 0, 0], [0, 1, 0]),
    ]

    private static func appendCube(_ v: Voxel, positions: inout [SIMD3<Float>],
                                   normals: inout [SIMD3<Float>], indices: inout [UInt32]) {
        let h = v.size / 2
        for f in faces {
            let base = UInt32(positions.count)
            let c = v.center + f.normal * h
            let u = f.u * h
            let w = f.v * h
            positions += [c - u - w, c + u - w, c + u + w, c - u + w]
            normals += [f.normal, f.normal, f.normal, f.normal]
            indices += [base, base + 1, base + 2, base, base + 2, base + 3]
        }
    }
}

/// Shared materials and meshes, built once per run and reused by every pooled entity.
@MainActor
final class VoxelLibrary {
    static func lit(_ color: UIColor, roughness: Float = 0.8) -> SimpleMaterial {
        SimpleMaterial(color: color, roughness: .float(roughness), isMetallic: false)
    }

    static func glow(_ color: UIColor) -> UnlitMaterial {
        UnlitMaterial(color: color)
    }

    let cube = MeshResource.generateBox(size: 1)
    let flash: [RealityKit.Material]
    let enemyMeshes: [EnemyKind: MeshResource]
    let enemyMaterials: [EnemyKind: [RealityKit.Material]]
    let playerMesh: MeshResource
    let playerMaterials: [RealityKit.Material]
    let blasterMaterial = VoxelLibrary.glow(UIColor(red: 1, green: 0.95, blue: 0.4, alpha: 1))
    let mortarMaterial = VoxelLibrary.lit(UIColor(red: 0.55, green: 0.35, blue: 0.2, alpha: 1))
    let orbitalMaterial = VoxelLibrary.glow(UIColor(red: 0.3, green: 0.9, blue: 1, alpha: 1))
    let bossBulletMaterial = VoxelLibrary.glow(UIColor(red: 1, green: 0.2, blue: 0.35, alpha: 1))
    let gemMaterial = VoxelLibrary.glow(UIColor(red: 0.35, green: 1, blue: 0.55, alpha: 1))
    let bigGemMaterial = VoxelLibrary.glow(UIColor(red: 0.75, green: 0.45, blue: 1, alpha: 1))
    let shardMaterials: [RealityKit.Material]
    let blastMaterial: RealityKit.Material

    static func enemyColor(_ kind: EnemyKind) -> UIColor {
        switch kind {
        case .chaser: return UIColor(red: 0.85, green: 0.25, blue: 0.3, alpha: 1)
        case .runner: return UIColor(red: 1, green: 0.6, blue: 0.15, alpha: 1)
        case .tank: return UIColor(red: 0.45, green: 0.35, blue: 0.75, alpha: 1)
        case .miniBoss: return UIColor(red: 0.6, green: 0.1, blue: 0.2, alpha: 1)
        case .finalBoss: return UIColor(red: 0.2, green: 0.2, blue: 0.25, alpha: 1)
        }
    }

    nonisolated static func characterColor(_ c: CharacterKind) -> UIColor {
        switch c {
        case .bit: return UIColor(red: 0.25, green: 0.6, blue: 1, alpha: 1)
        case .dash: return UIColor(red: 0.2, green: 0.85, blue: 0.6, alpha: 1)
        case .brick: return UIColor(red: 0.95, green: 0.55, blue: 0.2, alpha: 1)
        }
    }

    init(character: CharacterKind) {
        flash = [VoxelLibrary.glow(.white), VoxelLibrary.glow(.white), VoxelLibrary.glow(.white)]
        let eye = VoxelLibrary.glow(UIColor(white: 0.05, alpha: 1))
        let eyeGlow = VoxelLibrary.glow(UIColor(red: 1, green: 0.9, blue: 0.2, alpha: 1))

        var meshes: [EnemyKind: MeshResource] = [:]
        var mats: [EnemyKind: [RealityKit.Material]] = [:]
        for kind in EnemyKind.allCases {
            var b = VoxelMeshBuilder()
            // Unit-sized model (radius 0.5); entity scale maps it to the sim radius.
            switch kind {
            case .runner:
                b.add([0, 0.42, 0], size: [0.8, 0.55, 0.9], material: 0)
                b.add([-0.22, 0.1, 0.15], cube: 0.22, material: 1)
                b.add([0.22, 0.1, -0.15], cube: 0.22, material: 1)
                b.add([0, 0.8, -0.3], size: [0.15, 0.3, 0.15], material: 1)
            case .tank:
                b.add([0, 0.5, 0], size: [1, 0.85, 1], material: 0)
                b.add([0, 1.0, 0], size: [0.7, 0.2, 0.7], material: 1)
                b.add([-0.45, 0.5, 0], size: [0.2, 0.6, 0.6], material: 1)
                b.add([0.45, 0.5, 0], size: [0.2, 0.6, 0.6], material: 1)
            case .miniBoss, .finalBoss:
                b.add([0, 0.55, 0], size: [1, 1, 1], material: 0)
                b.add([0, 1.2, 0], size: [0.6, 0.35, 0.6], material: 1)
                b.add([-0.35, 1.45, 0], size: [0.15, 0.35, 0.15], material: 1)
                b.add([0.35, 1.45, 0], size: [0.15, 0.35, 0.15], material: 1)
                b.add([-0.6, 0.6, 0], size: [0.25, 0.5, 0.35], material: 1)
                b.add([0.6, 0.6, 0], size: [0.25, 0.5, 0.35], material: 1)
            case .chaser:
                b.add([0, 0.45, 0], size: [0.9, 0.9, 0.9], material: 0)
                b.add([-0.25, 0.04, 0], cube: 0.2, material: 1)
                b.add([0.25, 0.04, 0], cube: 0.2, material: 1)
            }
            let eyeY: Float = kind == .runner ? 0.5 : (kind.isBoss ? 0.8 : 0.6)
            let eyeZ: Float = kind == .runner ? 0.46 : 0.51
            b.add([-0.2, eyeY, eyeZ], size: [0.16, 0.16, 0.04], material: 2)
            b.add([0.2, eyeY, eyeZ], size: [0.16, 0.16, 0.04], material: 2)
            meshes[kind] = b.makeMesh() ?? MeshResource.generateBox(size: 1)
            let base = VoxelLibrary.enemyColor(kind)
            mats[kind] = [VoxelLibrary.lit(base), VoxelLibrary.lit(base.darker(0.35)), kind.isBoss ? eyeGlow : eye]
        }
        enemyMeshes = meshes
        enemyMaterials = mats

        var p = VoxelMeshBuilder()
        p.add([0, 0.55, 0], size: [0.7, 0.6, 0.5], material: 0)      // body
        p.add([0, 1.05, 0], size: [0.6, 0.45, 0.55], material: 0)    // head
        p.add([-0.2, 0.12, 0], size: [0.22, 0.25, 0.25], material: 1) // legs
        p.add([0.2, 0.12, 0], size: [0.22, 0.25, 0.25], material: 1)
        p.add([-0.42, 0.55, 0], size: [0.15, 0.45, 0.2], material: 1) // arms
        p.add([0.42, 0.55, 0], size: [0.15, 0.45, 0.2], material: 1)
        p.add([0, 1.08, 0.29], size: [0.45, 0.16, 0.03], material: 2) // visor
        p.add([0.42, 0.45, 0.25], size: [0.12, 0.12, 0.4], material: 1) // gun
        playerMesh = p.makeMesh() ?? MeshResource.generateBox(size: 1)
        let pc = VoxelLibrary.characterColor(character)
        playerMaterials = [VoxelLibrary.lit(pc), VoxelLibrary.lit(pc.darker(0.4)),
                           VoxelLibrary.glow(UIColor(red: 0.6, green: 1, blue: 1, alpha: 1))]

        shardMaterials = EnemyKind.allCases.map { VoxelLibrary.lit(VoxelLibrary.enemyColor($0)) }
            + [VoxelLibrary.lit(UIColor(white: 0.9, alpha: 1))]
        var blast = UnlitMaterial(color: UIColor(red: 1, green: 0.65, blue: 0.2, alpha: 1))
        blast.blending = .transparent(opacity: 0.45)
        blastMaterial = blast
    }
}

extension UIColor {
    func darker(_ amount: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r * (1 - amount), green: g * (1 - amount), blue: b * (1 - amount), alpha: a)
    }
}
