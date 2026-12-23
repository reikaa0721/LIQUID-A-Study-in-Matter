import AVFoundation
import CoreHaptics
import UIKit

/// Three overlapping voices with independent envelopes. No recorded samples.
final class Resonance {
    private let engine = AVAudioEngine()
    private let voices = (0..<5).map { _ in AVAudioPlayerNode() }
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var hapticEngine: CHHapticEngine?
    private var sessionActive = false
    private var nextImpact: Double = 0
    private var nextNote: Double = 0
    private var voice = 0
    private var note = 0
    private var playingBed = false
    private var samples: [AVAudioPCMBuffer] = []
    private var retriesAfter = 0.0

    init() {
        for v in voices {
            engine.attach(v)
            engine.connect(v, to: engine.mainMixerNode, format: format)
        }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            hapticEngine = try? CHHapticEngine()
            hapticEngine?.isAutoShutdownEnabled = true
        }
    }

    private func tone(_ frequency: Double, bed: Bool) -> AVAudioPCMBuffer? {
        let count: AVAudioFrameCount = bed ? 352800 : 22050
        guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
              let out = b.floatChannelData?[0] else { return nil }
        b.frameLength = count
        for i in 0..<Int(count) {
            let t = Double(i) / format.sampleRate
            let p = 2 * Double.pi * frequency * t
            if bed {
                let e = sin(.pi * t / 8)
                let wave = sin(p) + 0.53 * sin(p * 1.003) + 0.19 * sin(p * 2.001)
                out[i] = Float(0.064 * e * e * wave)
            } else {
                let phase = p * (1 - 0.29 * exp(-32*t))
                let wave = sin(phase) + 0.25 * sin(phase * 2.71) * exp(-15*t)
                out[i] = Float(0.22 * wave * min(t * 450, 1) * exp(-17*t))
            }
        }
        return b
    }

    private func startAudio() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default)
            try session.setActive(true)
            sessionActive = true
            try engine.start()
        } catch {
            stopAudio()
        }
    }

    // Generated off the render path before enabling playback.
    func prepare() {
        guard samples.isEmpty else { return }
        let frequencies = [574.0, 262, 854, 396, 110, 164.81, 220, 246.94, 329.63, 440]
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let buffers = frequencies.enumerated().compactMap { tone($0.element, bed: $0.offset >= 4) }
            DispatchQueue.main.async { self.samples = buffers }
        }
    }

    func update(at time: Double, impact: Float, settings: Settings) {
        if settings.sound && !engine.isRunning && time > retriesAfter {
            retriesAfter = time + 3
            startAudio()
        } else if !settings.sound && sessionActive {
            stopAudio()
        }
        let audible = engine.isRunning && settings.sound && samples.count == 10
        if audible && settings.reverie && time >= nextNote {
            let v = voices[2 + note % 3]
            v.scheduleBuffer(samples[Int.random(in: 4...9)])
            v.play()
            note += 1
            nextNote = time + .random(in: 2.8...3.9)
            playingBed = true
        } else if !settings.reverie && playingBed {
            voices.dropFirst(2).forEach { $0.stop() }
            playingBed = false
            nextNote = 0
        }
        guard impact > 0.085, time >= nextImpact else { return }
        nextImpact = time + 0.18
        if audible {
            let v = voices[voice]
            voice = 1 - voice
            v.volume = min(1, impact)
            v.scheduleBuffer(samples[settings.material], at: nil, options: .interrupts)
            v.play()
        }
        if settings.haptics, let hapticEngine {
            let event = CHHapticEvent(eventType: .hapticTransient, parameters: [
                .init(parameterID: .hapticIntensity, value: min(1, impact)),
                .init(parameterID: .hapticSharpness, value: settings.material == 1 ? 0.22 : 0.56)
            ], relativeTime: 0)
            do {
                try hapticEngine.start()
                let pattern = try CHHapticPattern(events: [event], parameters: [])
                try hapticEngine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
            } catch { /* Haptics may be unavailable during interruptions. */ }
        }
    }

    private func stopAudio() {
        voices.forEach { $0.stop() }
        engine.stop()
        if sessionActive { try? AVAudioSession.sharedInstance().setActive(false) }
        sessionActive = false
        playingBed = false
        nextNote = 0
    }

    func stop() {
        stopAudio()
        hapticEngine?.stop(completionHandler: nil)
        retriesAfter = 0
    }
}
