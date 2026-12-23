import MetalKit
import simd
@preconcurrency import CoreVideo

/// One additive thickness pass, then a single optical pass. All dimensions
/// inside the shader are in viewport widths (including vertical distance).
@MainActor
final class Renderer {
    private weak var view: MTKView?
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let accumulate: MTLRenderPipelineState
    private let shade: MTLRenderPipelineState
    private var field: MTLTexture?
    private var waves = Array(repeating: SIMD4<Float>(0, 0, -10, 0), count: 6)
    private var nextWave = 0
    private var lastPulse: Float = -1

    init?(view: MTKView) {
        guard let gpu = view.device ?? MTLCreateSystemDefaultDevice(),
              let stream = gpu.makeCommandQueue(),
              let library = gpu.makeDefaultLibrary() else { return nil }
        self.view = view
        device = gpu
        queue = stream
        view.device = gpu
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.framebufferOnly = true
        let sum = MTLRenderPipelineDescriptor()
        sum.vertexFunction = library.makeFunction(name: "particleVertex")
        sum.fragmentFunction = library.makeFunction(name: "densityFragment")
        let attachment = sum.colorAttachments[0]!
        attachment.pixelFormat = .rgba16Float
        attachment.isBlendingEnabled = true
        attachment.sourceRGBBlendFactor = .one
        attachment.destinationRGBBlendFactor = .one
        attachment.sourceAlphaBlendFactor = .one
        attachment.destinationAlphaBlendFactor = .one
        let surface = MTLRenderPipelineDescriptor()
        surface.vertexFunction = library.makeFunction(name: "canvasVertex")
        surface.fragmentFunction = library.makeFunction(name: "opticsFragment")
        surface.colorAttachments[0].pixelFormat = view.colorPixelFormat
        do {
            accumulate = try gpu.makeRenderPipelineState(descriptor: sum)
            shade = try gpu.makeRenderPipelineState(descriptor: surface)
        } catch {
            print("Metal pipeline creation failed: \(error)")
            return nil
        }
    }

    func draw(particles: [SIMD4<Float>], weights: SIMD4<Float>, time: Float,
              light: Float, daylight: Float, touches: [Contact], camera: CVMetalTexture?) {
        guard let view, !particles.isEmpty, view.drawableSize.width >= 1,
              view.drawableSize.height >= 1, let drawable = view.currentDrawable,
              let output = view.currentRenderPassDescriptor else { return }
        let width = drawable.texture.width
        let aspect = Float(drawable.texture.height) / Float(width)
        let fw = min(480, max(128, width / 2))
        let fh = max(1, Int((Float(fw) * aspect).rounded()))
        if field?.width != fw || field?.height != fh {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float,
                                                            width: fw, height: fh, mipmapped: false)
            d.usage = [.renderTarget, .shaderRead]
            d.storageMode = .private
            field = device.makeTexture(descriptor: d)
        }
        guard let field, let commands = queue.makeCommandBuffer(),
              let buffer = particles.withUnsafeBytes({ bytes in
                  device.makeBuffer(bytes: bytes.baseAddress!, length: bytes.count,
                                    options: .storageModeShared)
              }) else { return }

        if let contact = touches.first, time - lastPulse > 0.115 {
            waves[nextWave] = SIMD4(contact.position.x, contact.position.y, time,
                                    min(1, 0.38 + simd_length(contact.velocity) * 0.3))
            nextWave = (nextWave + 1) % waves.count
            lastPulse = time
        } else if touches.isEmpty {
            lastPulse = -1
        }
        var frame = SIMD4<Float>(aspect, time, light, daylight)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = field
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        pass.colorAttachments[0].storeAction = .store
        guard let deposit = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        deposit.setRenderPipelineState(accumulate)
        deposit.setVertexBuffer(buffer, offset: 0, index: 0)
        deposit.setVertexBytes(&frame, length: 16, index: 1)
        deposit.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4,
                               instanceCount: particles.count)
        deposit.endEncoding()
        guard let lens = commands.makeRenderCommandEncoder(descriptor: output) else { return }
        lens.setRenderPipelineState(shade)
        lens.setFragmentTexture(field, index: 0)
        let photo = camera.flatMap { CVMetalTextureGetTexture($0) }
        lens.setFragmentTexture(photo ?? field, index: 1)
        var cameraAspect = photo.map { Float($0.height) / Float($0.width) } ?? 0
        lens.setFragmentBytes(&cameraAspect, length: 4, index: 3)
        if let camera { commands.addCompletedHandler { _ in _ = camera } }
        var blend = weights
        lens.setFragmentBytes(&frame, length: 16, index: 0)
        lens.setFragmentBytes(&blend, length: 16, index: 1)
        waves.withUnsafeBytes { bytes in
            lens.setFragmentBytes(bytes.baseAddress!, length: bytes.count, index: 2)
        }
        lens.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        lens.endEncoding()
        commands.present(drawable)
        commands.commit()
    }
}
