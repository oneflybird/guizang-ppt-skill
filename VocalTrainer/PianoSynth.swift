import AVFoundation
import Foundation

final class PianoSynth: ObservableObject {
    @Published var errorMessage: String?

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let sampleRate = 44_100.0

    init() {
        engine.attach(player)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func play(frequency: Double, duration: Double = 1.0) {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)

            if !engine.isRunning {
                engine.prepare()
                try engine.start()
            }

            let buffer = makePianoBuffer(frequency: frequency, duration: duration)
            player.stop()
            player.scheduleBuffer(buffer, at: nil, options: [])
            player.play()

            DispatchQueue.main.async {
                self.errorMessage = nil
            }
        } catch {
            DispatchQueue.main.async {
                self.errorMessage = "钢琴音播放失败：\(error.localizedDescription)"
            }
        }
    }

    private func makePianoBuffer(frequency: Double, duration: Double) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount

        let harmonics: [(Double, Double)] = [
            (1.0, 0.78),
            (2.0, 0.35),
            (3.0, 0.18),
            (4.0, 0.10),
            (5.0, 0.06)
        ]

        let channel = buffer.floatChannelData!.pointee
        for frame in 0..<Int(frameCount) {
            let time = Double(frame) / sampleRate
            let attack = min(1.0, time / 0.018)
            let decay = exp(-3.2 * time)
            var value = 0.0

            for harmonic in harmonics {
                value += sin(2.0 * .pi * frequency * harmonic.0 * time) * harmonic.1
            }

            channel[frame] = Float(value * attack * decay * 0.35)
        }

        return buffer
    }
}
