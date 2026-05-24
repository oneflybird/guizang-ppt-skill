import AVFoundation
import Foundation

final class PitchTracker: ObservableObject {
    @Published var detectedFrequency: Double?
    @Published var amplitude: Float = 0
    @Published var centsOffset: Double?
    @Published var direction: PitchDirection = .silent
    @Published var isListening = false
    @Published var errorMessage: String?

    var targetFrequency: Double? {
        didSet {
            updateFeedback()
        }
    }

    private let engine = AVAudioEngine()
    private let analysisQueue = DispatchQueue(label: "vocaltrainer.pitch.analysis")
    private let silenceThreshold: Float = 0.012

    func start() {
        if isListening {
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
                self?.analysisQueue.async {
                    self?.process(buffer: buffer)
                }
            }

            engine.prepare()
            try engine.start()

            DispatchQueue.main.async {
                self.isListening = true
                self.errorMessage = nil
            }
        } catch {
            DispatchQueue.main.async {
                self.isListening = false
                self.errorMessage = "麦克风启动失败：\(error.localizedDescription)"
            }
        }
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()

        DispatchQueue.main.async {
            self.isListening = false
            self.detectedFrequency = nil
            self.centsOffset = nil
            self.direction = .silent
        }
    }

    private func process(buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?.pointee else {
            return
        }

        let frameCount = Int(buffer.frameLength)
        guard frameCount > 512 else {
            return
        }

        let samples = Array(UnsafeBufferPointer(start: channel, count: frameCount))
        let rms = rootMeanSquare(samples)
        guard rms > silenceThreshold else {
            DispatchQueue.main.async {
                self.amplitude = rms
                self.detectedFrequency = nil
                self.centsOffset = nil
                self.direction = .silent
            }
            return
        }

        let sampleRate = buffer.format.sampleRate
        guard let frequency = detectPitch(samples: samples, sampleRate: sampleRate) else {
            return
        }

        DispatchQueue.main.async {
            self.amplitude = rms
            self.detectedFrequency = frequency
            self.updateFeedback()
        }
    }

    private func updateFeedback() {
        guard let detectedFrequency, let targetFrequency else {
            centsOffset = nil
            direction = .silent
            return
        }

        let cents = NoteMath.cents(from: detectedFrequency, to: targetFrequency)
        centsOffset = cents
        direction = NoteMath.direction(for: cents)
    }

    private func rootMeanSquare(_ samples: [Float]) -> Float {
        var sum: Float = 0
        for sample in samples {
            sum += sample * sample
        }
        return sqrt(sum / Float(samples.count))
    }

    private func detectPitch(samples: [Float], sampleRate: Double) -> Double? {
        let count = samples.count
        let mean = samples.reduce(0, +) / Float(count)
        let centered = samples.map { $0 - mean }

        let minFrequency = 70.0
        let maxFrequency = 1000.0
        let minLag = max(1, Int(sampleRate / maxFrequency))
        let maxLag = min(count / 2, Int(sampleRate / minFrequency))

        var bestLag = minLag
        var bestCorrelation: Float = 0
        var previousCorrelation: Float = 0
        var foundPeak = false

        for lag in minLag...maxLag {
            var correlation: Float = 0
            var energyA: Float = 0
            var energyB: Float = 0

            for index in 0..<(count - lag) {
                let a = centered[index]
                let b = centered[index + lag]
                correlation += a * b
                energyA += a * a
                energyB += b * b
            }

            let denominator = sqrt(energyA * energyB)
            guard denominator > 0 else {
                continue
            }

            let normalized = correlation / denominator
            if normalized > bestCorrelation && normalized > previousCorrelation {
                bestCorrelation = normalized
                bestLag = lag
                foundPeak = true
            }
            previousCorrelation = normalized
        }

        guard foundPeak, bestCorrelation > 0.35 else {
            return nil
        }

        return sampleRate / Double(bestLag)
    }
}
