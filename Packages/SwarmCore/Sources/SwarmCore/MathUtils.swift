import Foundation

typealias Vec2 = SIMD2<Float>
typealias Vec3 = SIMD3<Float>

extension SIMD2 where Scalar == Float {
    var lengthSquaredValue: Float { x * x + y * y }
    var lengthValue: Float { lengthSquaredValue.squareRoot() }

    var normalizedOrZero: SIMD2<Float> {
        let l = lengthValue
        return l > 1e-5 ? self / l : .zero
    }

    func clampedLength(max maxLength: Float) -> SIMD2<Float> {
        let l = lengthValue
        return l > maxLength ? self * (maxLength / l) : self
    }

    func distanceSquared(to other: SIMD2<Float>) -> Float { (self - other).lengthSquaredValue }

    var xz: SIMD3<Float> { SIMD3(x, 0, y) }
}

extension Float {
    func clamped(_ lo: Float, _ hi: Float) -> Float { Swift.min(Swift.max(self, lo), hi) }
}

func lerpValue(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

/// Shortest-path angle interpolation in radians.
func lerpAngle(_ a: Float, _ b: Float, _ t: Float) -> Float {
    var delta = (b - a).truncatingRemainder(dividingBy: 2 * .pi)
    if delta > .pi { delta -= 2 * .pi }
    if delta < -.pi { delta += 2 * .pi }
    return a + delta * t
}

/// Deterministic, fast RNG so simulations are reproducible in tests.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
