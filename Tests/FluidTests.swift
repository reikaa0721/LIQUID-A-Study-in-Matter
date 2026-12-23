import XCTest
@testable import LiquidCore

final class FluidTests: XCTestCase {
    private func center(_ fluid: Fluid) -> SIMD2<Float> {
        fluid.particles.reduce(SIMD2<Float>.zero) { $0 + SIMD2($1.x, $1.y) } / Float(fluid.particles.count)
    }

    func testRefreshRateIndependence() {
        var sixty = Fluid(), proMotion = Fluid()
        for _ in 0..<30 {
            sixty.step(dt: 1/60, aspect: 2.16, gravity: SIMD2(0.1, 1), touches: [], viscosity: 0.3, tension: 0.55, strength: 1)
            for _ in 0..<2 {
                proMotion.step(dt: 1/120, aspect: 2.16, gravity: SIMD2(0.1, 1), touches: [], viscosity: 0.3, tension: 0.55, strength: 1)
            }
        }
        XCTAssertEqual(sixty.particles, proMotion.particles)
    }

    func testWallImpactThenRest() {
        var fluid = Fluid()
        var maximum: Float = 0
        var late: Float = 0
        for frame in 0..<420 {
            let event = fluid.step(dt: 1/60, aspect: 2, gravity: SIMD2(0, 4), touches: [], viscosity: 0.4, tension: 0.6, strength: 0.6)
            maximum = max(maximum, event)
            if frame >= 390 { late = max(late, event) }
        }
        XCTAssertGreaterThan(maximum, 0.7)
        XCTAssertGreaterThan(center(fluid).y, 1.7)
        XCTAssertLessThan(late, 0.1, "A resting pool must not trigger ongoing haptics")
    }

    func testMovingContactTransfersMomentum() {
        var control = Fluid(), dragged = Fluid()
        for i in 0..<14 {
            let finger = Contact(position: SIMD2(0.46 + Float(i) * 0.02, 0.92), velocity: SIMD2(1.2, 0))
            control.step(dt: 1/60, aspect: 2, gravity: .zero, touches: [], viscosity: 0.4, tension: 0.6, strength: 1)
            dragged.step(dt: 1/60, aspect: 2, gravity: .zero, touches: [finger], viscosity: 0.4, tension: 0.6, strength: 1)
        }
        XCTAssertGreaterThan(center(dragged).x - center(control).x, 0.05)
    }

    func testExtremeInputsAndResizePreserveMass() {
        var fluid = Fluid()
        let mass = fluid.particles.count
        let inputs: [Float] = [.nan, -.infinity, 0, 1/120, 1/60, 0.2, .greatestFiniteMagnitude]
        for aspect: Float in [2.16, 1.78, 0.5, 5, 2.18] {
            for frame in 0..<80 {
                let value = inputs[frame % inputs.count]
                let contacts = [
                    Contact(position: SIMD2(0.5, 0.25), velocity: SIMD2(value, 10)),
                    Contact(position: SIMD2(0.8, value), velocity: SIMD2(-10, 0))
                ]
                let event = fluid.step(dt: value, aspect: aspect, gravity: SIMD2(value, -12), touches: contacts,
                                       viscosity: value, tension: 1 - value, strength: 1)
                XCTAssertTrue((0...1).contains(event))
                XCTAssertEqual(mass, fluid.particles.count)
                XCTAssertTrue(fluid.particles.allSatisfy {
                    (0...1).contains($0.x) && (0...aspect).contains($0.y) && $0.z > 0 && (0...3.36).contains($0.w)
                })
            }
        }
    }
}
