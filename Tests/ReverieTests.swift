import XCTest
@testable import LiquidCore

final class ReverieTests: XCTestCase {
    func testSustainedEvolution() {
        var tank = Fluid()
        let count = tank.particles.count
        let aspect: Float = 852.0/393.0
        var minCenter: Float = aspect
        var maxCenter: Float = 0
        for i in 1...3600 {
            let t = Float(i)/60
            let field = ReverieField(time: t, aspect: aspect, gain: 1)
            let g = SIMD2<Float>(0.28 * sin(0.71*t), 0.43 * cos(0.51*t + 0.6*sin(0.27*t)))
            tank.step(dt: 1/60, aspect: aspect, gravity: g, touches: [],
                      viscosity: 0.4, tension: 0.6, strength: 0.6, field: field)
            if i % 60 == 0 {
                XCTAssertEqual(tank.particles.count, count)
                XCTAssertTrue(tank.particles.allSatisfy { (0...aspect).contains($0.y) && (0...1).contains($0.x) })
                let y = tank.particles.reduce(Float(0)) { $0 + $1.y } / Float(count)
                minCenter = min(minCenter, y)
                maxCenter = max(maxCenter, y)
            }
        }
        XCTAssertGreaterThan(maxCenter - minCenter, 0.25)
        XCTAssertGreaterThan(minCenter, 0.25)
        XCTAssertLessThan(maxCenter, aspect - 0.25)
    }
}
