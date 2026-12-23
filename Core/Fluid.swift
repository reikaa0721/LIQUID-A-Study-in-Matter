import Foundation

/// World space uses the visible width as one unit. Y points down.
struct Contact {
    let position: SIMD2<Float>
    let velocity: SIMD2<Float>
}

private typealias V2 = SIMD2<Float>

@inline(__always) private func dot(_ a: V2, _ b: V2) -> Float {
    a.x * b.x + a.y * b.y
}

@inline(__always) private func bounded(_ v: V2, _ limit: Float) -> V2 {
    let d = dot(v, v)
    if !d.isFinite { return .zero }
    return d > limit * limit ? v * (limit / d.squareRoot()) : v
}

@inline(__always) private func unit(_ x: Float) -> Float {
    x.isFinite ? min(1, max(0, x)) : 0.5
}

/// A 2D weakly compressible particle fluid. Short-range repulsion and a
/// longer-range attractive shell produce surface tension at free boundaries.
/// Pressure, cohesion and viscosity use the same undirected neighbor list.
struct Fluid {
    private struct Pair {
        let i, j: Int
        let axis: V2
        let weight: Float
    }

    private static let h: Float = 0.071
    private static let tick: Float = 1 / 120
    private static let columns = 17
    private var heads = [Int](repeating: -1, count: columns * 74)
    private var next = [Int]()
    private var pairs = [Pair]()
    private var pressure = [Float]()
    private var p = [V2]()
    private var v = [V2]()
    private var delta = [V2]()
    private var previousAspect: Float = 2
    private var remainder: Float = 0
    /// Center, compact rendering support radius and local speed.
    private(set) var particles = [SIMD4<Float>]()

    init() {
        // Start with disjoint disks on a triangular lattice. The small relative
        // velocities launch a merger even if the phone rests on a level desk.
        seed(0.46, 0.46, 0.255, V2(0.018, -0.045))
        seed(0.76, 0.30, 0.13, V2(-0.14, 0.118))
        seed(0.32, 0.657, 0.105, V2(0.13, -0.16))
        seed(0.77, 0.61, 0.073, V2(-0.12, -0.055))
        seed(0.185, 0.28, 0.053, V2(0.043, 0.125))
        seed(0.20, 0.35, 0.034, V2(0.015, 0.11))
        seed(0.62, 0.74, 0.038, V2(0.07, -0.12))
        seed(0.85, 0.55, 0.019, V2(-0.043, -0.043))
        pressure = Array(repeating: 0, count: p.count)
        delta = Array(repeating: .zero, count: p.count)
        next = Array(repeating: -1, count: p.count)
        pairs.reserveCapacity(14 * p.count)
        particles = Array(repeating: .zero, count: p.count)
        publish()
    }

    private mutating func seed(_ x: Float, _ y: Float, _ radius: Float, _ drift: V2) {
        let count = Int(radius / 0.025) + 1
        for row in -count...count {
            for col in -count...count {
                let offset = V2(Float(col) + Float(row & 1) * 0.5, Float(row) * 0.8660254) * 0.029
                if dot(offset, offset) < radius * radius {
                    p.append(V2(x, 2 * y) + offset)
                    v.append(drift + V2(-offset.y, offset.x) * 0.46)
                }
            }
        }
    }

    private mutating func publish() {
        for i in p.indices {
            particles[i] = SIMD4(p[i].x, p[i].y, 0.079, dot(v[i], v[i]).squareRoot())
        }
    }

    /// Fixed substeps keep force constants invariant on 60 and 120 Hz displays.
    /// A stalled frame discards excess wall time instead of integrating one huge step.
    @discardableResult
    mutating func step(dt: Float, aspect: Float, gravity: SIMD2<Float>, touches: [Contact],
                       viscosity: Float, tension: Float, strength: Float,
                       field: ReverieField? = nil) -> Float {
        let height = aspect.isFinite ? min(5, max(0.5, aspect)) : previousAspect
        if previousAspect != height {
            for i in p.indices {
                p[i].y = max(0.018, min(height - 0.018, p[i].y * height / previousAspect))
            }
            previousAspect = height
        }
        guard dt.isFinite, dt > 0 else { publish(); return 0 }
        remainder += min(dt, 1 / 30)
        var impact: Float = 0
        while remainder >= Self.tick {
            remainder -= Self.tick
            let energy = advance(height, bounded(gravity, 12), touches, unit(viscosity), unit(tension), unit(strength), field)
            impact = max(impact, energy)
        }
        publish()
        return unit((impact - 0.34) * 0.55)
    }

    private mutating func neighbors() {
        // One-cell halo eliminates boundary checks in the 3x3 stencil.
        for k in heads.indices { heads[k] = -1 }
        pairs.removeAll(keepingCapacity: true)
        for i in p.indices {
            let point = p[i]
            let cell = Int(point.x / Self.h) + 1 + Self.columns * (Int(point.y / Self.h) + 1)
            var density: Float = 0
            for row in -1...1 {
                for col in -1...1 {
                    var j = heads[cell + Self.columns * row + col]
                    while j >= 0 {
                        let offset = p[j] - point
                        let r2 = dot(offset, offset)
                        if r2 < Self.h * Self.h {
                            let distance = r2.squareRoot()
                            let axis = distance > 1e-7 ? offset / distance : V2(1, 0)
                            let q = 1 - distance / Self.h
                            density += q * q
                            pressure[j] += q * q
                            pairs.append(Pair(i: i, j: j, axis: axis, weight: q))
                        }
                        j = next[j]
                    }
                }
            }
            pressure[i] = density
            next[i] = heads[cell]
            heads[cell] = i
            delta[i] = .zero
        }
        // Rest density of the triangular packing at spacing 0.029. Limit
        // negative pressure to avoid collapsing small detached droplets.
        for i in p.indices { pressure[i] = max(-0.08, pressure[i] - 2.814) * 9 }
    }

    private mutating func advance(_ height: Float, _ gravity: V2, _ touches: [Contact],
                                  _ viscosity: Float, _ tension: Float, _ strength: Float,
                                  _ field: ReverieField?) -> Float {
        neighbors()
        let dt = Self.tick
        let cohesion = 8 + 64 * tension
        let mix = 0.006 + viscosity * viscosity * 0.146
        var impact: Float = 0
        for pair in pairs {
            let i = pair.i, j = pair.j, q = pair.weight
            let relative = v[j] - v[i]
            let approach = max(0, -dot(relative, pair.axis))
            // The zero crossing balances the virial of three shells at rest.
            let force = pressure[i] + pressure[j] + cohesion * (q - 0.386) + 165 * max(q - 0.61, 0)
            let normal = q * (force * dt + 0.119 * approach)
            let impulse = pair.axis * normal - relative * (mix * q * q)
            delta[i] -= impulse
            delta[j] += impulse
            impact = max(impact, approach * q)
        }
        for i in p.indices {
            var speed = v[i] + delta[i] + gravity * dt
            if let field { speed += field.acceleration(at: p[i], velocity: v[i]) * dt }
            for finger in touches.prefix(8) {
                let offset = finger.position - p[i]
                let d2 = dot(offset, offset)
                guard d2 < 0.39 * 0.39 else { continue }
                let weight = 1 - d2.squareRoot() / 0.39
                let target = bounded(finger.velocity, 3.5)
                let drag = (target - speed) * 24
                let pull = offset * (148 + 175 * weight)
                speed += (pull + drag) * (dt * strength * weight * weight)
            }
            speed = bounded(speed, 3.35) * (0.9994 - viscosity * 0.0025)
            var point = p[i] + speed * dt
            let upper = V2(1, height) - 0.018
            for axis in 0..<2 {
                if point[axis] < 0.018 || point[axis] > upper[axis] {
                    point[axis] = max(0.018, min(upper[axis], point[axis]))
                    if abs(point[axis] - p[i][axis]) > 0.0002 {
                        impact = max(impact, abs(v[i][axis]))
                    }
                    speed[axis] *= abs(point[axis] - p[i][axis]) > 0.0002 ? -(0.46 - 0.29 * viscosity) : 0
                    speed[1 - axis] *= 0.978
                }
            }
            p[i] = point
            v[i] = speed
        }
        return impact
    }
}
