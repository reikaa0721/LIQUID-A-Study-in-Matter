import Foundation

var fluid = Fluid()
for _ in 0...22 {
    fluid.step(dt: 1/60, aspect: 780/360, gravity: SIMD2(0.2, 0.6), touches: [],
               viscosity: 0.45, tension: 0.42, strength: 0.5)
}
for point in fluid.particles {
    print(point.x, point.y, point.z)
}
