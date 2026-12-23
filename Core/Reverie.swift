import Foundation

/// Two moving potential wells stretch a pool into lobes. The boundary
/// between them rotates with their separation, independent of screen size.
struct ReverieField {
    let center: SIMD2<Float>
    let axis: SIMD2<Float>
    let distance: Float
    let swirl: Float
    let gain: Float

    init(time: Float, aspect: Float, gain: Float) {
        let angle = time * 0.31 + sin(time * 0.72) * 0.8
        axis = SIMD2(cos(angle), sin(angle))
        center = SIMD2(0.5 + 0.09 * sin(time * 0.68),
                       aspect * (0.5 + 0.095 * cos(time * 0.56)))
        let pulse = 0.5 + 0.5 * sin(time * 0.83)
        distance = (0.04 + pulse * (0.28 + 0.19 * abs(axis.y)))
        swirl = sin(time * 0.64)
        self.gain = gain
    }

    func acceleration(at p: SIMD2<Float>, velocity: SIMD2<Float>) -> SIMD2<Float> {
        let r = p - center
        let projection = r.x * axis.x + r.y * axis.y
        let side = projection / (projection * projection + 0.005).squareRoot()
        let curl = SIMD2(-r.y, r.x) * (swirl * 0.92)
        return ((axis * (side * distance) - r) * 3.2 + curl - velocity * 0.54) * gain
    }
}
