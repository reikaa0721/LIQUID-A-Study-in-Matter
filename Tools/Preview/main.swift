import Foundation

let aspect = Float(CommandLine.arguments[1])!
var fluid = Fluid()
for _ in 0...22 {
    fluid.step(dt: 1/60, aspect: aspect, gravity: SIMD2(0.2, 0.6), touches: [],
               viscosity: 0.45, tension: 0.42, strength: 0.5)
}
for point in fluid.particles {
    print(point.x, point.y, point.z)
}
