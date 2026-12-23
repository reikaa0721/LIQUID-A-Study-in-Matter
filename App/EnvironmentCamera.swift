import AVFoundation
import Metal
import CoreVideo

/// Capture and convert only the newest frame. No audio input, file output or network.
final class EnvironmentCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let queue = DispatchQueue(label: "art.liminal.liquid.light")
    private let session = AVCaptureSession()
    private let lock = NSLock()
    private var image: CVMetalTexture?
    private var cache: CVMetalTextureCache?
    private var wanted = false
    private var configured = false

    init(device: MTLDevice) {
        super.init()
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
    }

    func frame() -> CVMetalTexture? {
        lock.lock()
        defer { lock.unlock() }
        return image
    }

    func request(_ enabled: Bool, failure: @escaping () -> Void) {
        queue.async { [self] in
            wanted = enabled
            if !enabled {
                if session.isRunning { session.stopRunning() }
                lock.lock()
                image = nil
                lock.unlock()
                if let cache { CVMetalTextureCacheFlush(cache, 0) }
                return
            }
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                AVCaptureDevice.requestAccess(for: .video) { [weak self] allowed in
                    self?.queue.async { [weak self] in
                        guard let self, self.wanted else { return }
                        self.start(failure)
                    }
                }
            } else { start(failure) }
        }
    }

    private func start(_ failure: @escaping () -> Void) {
        guard cache != nil, AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            DispatchQueue.main.async(execute: failure)
            return
        }
        if !configured {
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferMetalCompatibilityKey as String: true
            ]
            guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: camera),
                  session.canAddInput(input), session.canAddOutput(output) else {
                DispatchQueue.main.async(execute: failure)
                return
            }
            session.beginConfiguration()
            session.sessionPreset = .vga640x480
            session.addInput(input)
            session.addOutput(output)
            output.setSampleBufferDelegate(self, queue: queue)
            if let c = output.connection(with: .video), c.isVideoRotationAngleSupported(90) {
                c.videoRotationAngle = 90
            }
            session.commitConfiguration()
            configured = true
        }
        if !session.isRunning { session.startRunning() }
        if !session.isRunning { DispatchQueue.main.async(execute: failure) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard wanted, let cache, let pixel = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        var texture: CVMetalTexture?
        guard CVMetalTextureCacheCreateTextureFromImage(nil, cache, pixel, nil, .bgra8Unorm,
            CVPixelBufferGetWidth(pixel), CVPixelBufferGetHeight(pixel), 0, &texture) == kCVReturnSuccess else { return }
        lock.lock()
        image = texture
        lock.unlock()
    }
}
