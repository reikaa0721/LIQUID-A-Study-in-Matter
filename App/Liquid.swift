import SwiftUI
import MetalKit
import CoreMotion

@main
struct LiquidApp: App {
    var body: some Scene { WindowGroup { Studio() } }
}

struct CanvasView: UIViewRepresentable {
    @Environment(\.scenePhase) private var phase
    let settings: Settings
    let onTouch: () -> Void

    func makeUIView(context: Context) -> Tank {
        Tank(frame: .zero, device: MTLCreateSystemDefaultDevice())
    }
    func updateUIView(_ view: Tank, context: Context) {
        view.settings = settings
        view.onTouch = onTouch
        view.activate(phase == .active)
    }
    static func dismantleUIView(_ uiView: Tank, coordinator: ()) {
        uiView.activate(false)
    }
}

final class Tank: MTKView, MTKViewDelegate {
    var settings: Settings?
    var onTouch: (() -> Void)?
    private var renderer: Renderer?
    private var fluid = Fluid()
    private var weights = SIMD4<Float>(1,0,0,0)
    private var day: Float = 0
    private var camera: EnvironmentCamera?
    private var usingCamera = false
    private let motion = CMMotionManager()
    #if !targetEnvironment(simulator)
    private let sound = Resonance()
    #endif
    private var last = 0.0
    private var time = 0.0
    private var resetID = 0
    private var active = false
    private var touches = [ObjectIdentifier: (Contact, Double)]()
    private var tap: Float = 0
    private var frameAverage = 1.0/60
    private var quality: CGFloat = 0.84
    private var evaluateAt = 0.0

    override init(frame frameRect: CGRect, device: MTLDevice?) {
        super.init(frame: frameRect, device: device)
        isMultipleTouchEnabled = true
        isPaused = true
        autoResizeDrawable = false
        delegate = self
        #if targetEnvironment(simulator)
        // Allow UIKit to submit its first frame before compiling pipelines
        // on software-rendered, headless CI hosts.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { [weak self] in
            self?.installRenderer()
        }
        #else
        installRenderer()
        sound.prepare()
        #endif
    }

    private func installRenderer() {
        renderer = Renderer(view: self)
        if renderer == nil {
            let label = UILabel()
            label.text = "Metal unavailable · 无法启动 Metal"
            label.textColor = .white
            label.textAlignment = .center
            label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            label.frame = bounds
            addSubview(label)
        }
    }

    required init(coder: NSCoder) { fatalError("Created programmatically") }

    func activate(_ value: Bool) {
        guard value != active else { return }
        active = value
        last = 0
        isPaused = !value
        if value {
            motion.deviceMotionUpdateInterval = 1/60
            if motion.isDeviceMotionAvailable { motion.startDeviceMotionUpdates() }
        } else {
            if usingCamera { camera?.request(false) {} }
            usingCamera = false
            motion.stopDeviceMotionUpdates()
            #if !targetEnvironment(simulator)
            sound.stop()
            #endif
            touches.removeAll()
        }
    }

    private func record(_ events: Set<UITouch>) {
        let w = Float(max(1, bounds.width))
        for t in events {
            let key = ObjectIdentifier(t)
            let point = t.location(in: self)
            let p = SIMD2(Float(point.x), Float(point.y)) / w
            var v = SIMD2<Float>.zero
            if let (prev, timestamp) = touches[key] {
                v = (p - prev.position) / max(0.004, Float(t.timestamp - timestamp))
                v = v / max(1, simd_length(v)/5)
            }
            touches[key] = (Contact(position: p, velocity: v), t.timestamp)
        }
    }

    override func touchesBegan(_ events: Set<UITouch>, with event: UIEvent?) {
        onTouch?()
        record(events)
        tap = 0.27
    }
    override func touchesMoved(_ events: Set<UITouch>, with event: UIEvent?) { record(events) }
    override func touchesEnded(_ events: Set<UITouch>, with event: UIEvent?) {
        for t in events { touches.removeValue(forKey: ObjectIdentifier(t)) }
    }
    override func touchesCancelled(_ events: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(events, with: event)
    }

    private func adapt(_ interval: Double) {
        frameAverage += (min(interval, 0.08) - frameAverage) * 0.05
        if time >= evaluateAt {
            let thermal = ProcessInfo.processInfo.thermalState
            let hot = thermal == .serious || thermal == .critical
            let saving = ProcessInfo.processInfo.isLowPowerModeEnabled
            let fast = (window?.screen.maximumFramesPerSecond ?? 60) >= 120
            let budget = 1 / Double(max(30, preferredFramesPerSecond))
            if frameAverage > budget * 1.22 || hot { quality = max(0.56, quality - 0.10) }
            else if frameAverage < budget * 1.05 { quality = min(1, quality + 0.04) }
            preferredFramesPerSecond = hot || saving ? 30 : (fast && quality >= 0.9 ? 120 : 60)
            evaluateAt = time + 2
        }
        #if targetEnvironment(simulator)
        preferredFramesPerSecond = 15
        let scale = 360 / bounds.width
        #else
        // Setting drawableSize can itself change the view content scale.
        let scale = max(1, traitCollection.displayScale) * quality
        #endif
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if drawableSize != size { drawableSize = size }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard active, let settings, bounds.width > 1, bounds.height > 1 else { return }
        let now = CACurrentMediaTime()
        let interval = last > 0 ? now - last : 1/60
        last = now
        adapt(interval)
        let dt = Float(min(1/30, interval))
        time += Double(dt)
        let t = Float(time)
        if resetID != settings.resetID {
            fluid = Fluid()
            resetID = settings.resetID
        }
        var goal = SIMD4<Float>.zero
        goal[settings.material] = 1
        let blend = 1 - exp(-dt * 5)
        weights += (goal - weights) * blend
        day += ((settings.daylight ? 1 : 0) - day) * blend
        let contacts = touches.values.map { c, stamp in
            Contact(position: c.position, velocity: c.velocity * exp(-max(0,Float(now - stamp)) * 32))
        }
        let aspect = Float(bounds.height / bounds.width)
        var g = SIMD2<Float>.zero
        var light = settings.light
        if settings.reverie {
            g = SIMD2(0.28 * sin(0.71*t), 0.43 * cos(0.51*t + 0.6*sin(0.27*t)))
            light *= 0.90 + 0.22 * sin(t * 0.39)
        } else if let m = motion.deviceMotion {
            g = SIMD2(Float(m.gravity.x), -Float(m.gravity.y)) * 1.35
            g -= SIMD2(Float(m.userAcceleration.x), -Float(m.userAcceleration.y)) * 4.6
            g *= min(1, t / 3)
        }
        let viscosity = simd_dot(weights, SIMD4(0.40, 0.78, 0.28, 0.57))
        let tension = simd_dot(weights, SIMD4(0.6, 0.94, 0.46, 0.72))
        g *= settings.gravity * simd_dot(weights, SIMD4(1, 1.35, 0.86, 0.62))
        let field = settings.reverie ? ReverieField(time: t, aspect: aspect, gain: settings.gravity) : nil
        let steps = dt > 1/60 ? 2 : 1
        var impact = tap
        tap = 0
        for _ in 0..<steps {
            impact = max(impact, fluid.step(dt: dt / Float(steps), aspect: aspect, gravity: g,
                touches: contacts, viscosity: viscosity * settings.viscosity,
                tension: tension * settings.tension, strength: 0.6 * settings.strength, field: field))
        }
        if settings.camera != usingCamera, let device {
            usingCamera = settings.camera
            if camera == nil { camera = EnvironmentCamera(device: device) }
            camera?.request(usingCamera) { [weak settings] in
                settings?.camera = false
                settings?.cameraFailure = true
            }
        }
        renderer?.draw(particles: fluid.particles, weights: weights, time: t,
                       light: light, daylight: day, touches: contacts,
                       camera: usingCamera ? camera?.frame() : nil)
        #if !targetEnvironment(simulator)
        sound.update(at: time, impact: impact, settings: settings)
        #endif
    }
}
