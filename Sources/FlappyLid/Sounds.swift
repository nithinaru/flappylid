import AVFoundation

// all made from scratch at launch, no samples
final class Sounds {
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0, ok = false
    private static let sr = 44100.0
    private let fmt = AVAudioFormat(standardFormatWithSampleRate: Sounds.sr, channels: 1)!
    private lazy var flap = buffer(Sounds.flapWave)
    private lazy var point = buffer(Sounds.pointWave)
    private lazy var crash = buffer(Sounds.crashWave)

    func start() {
        for _ in 0..<4 {
            let p = AVAudioPlayerNode()
            engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: fmt); players.append(p)
        }
        _ = (flap, point, crash)
        do { try engine.start(); players.forEach { $0.play() }; ok = true } catch { print("no sound: \(error)") }
    }

    func play(_ e: World.Event) {
        guard ok, engine.isRunning else { return }
        let b = switch e { case .flap: flap; case .point: point; case .crash: crash }
        players[next].scheduleBuffer(b, at: nil, options: .interrupts)
        next = (next + 1) % players.count
    }

    private func buffer(_ w: [Float]) -> AVAudioPCMBuffer {
        let b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(w.count))!
        b.frameLength = b.frameCapacity
        for (i, v) in w.enumerated() { b.floatChannelData![0][i] = v }
        return b
    }

    private static func make(_ secs: Double, _ f: (Double) -> Double) -> [Float] {
        (0..<Int(secs * sr)).map { i in
            let t = Double(i) / sr
            return Float(f(t) * min(1, t / 0.003) * min(1, (secs - t) / 0.01))   // no clicks at the ends
        }
    }
    // soft papery whoosh with a little upward chirp
    static let flapWave: [Float] = {
        var lp = 0.0, ph = 0.0
        return make(0.16) { t in
            lp += (Double.random(in: -1...1) - lp) * 0.16
            ph += (260 + 2200 * t) / sr
            return (lp * 1.1 + sin(ph * 2 * .pi) * 0.22) * exp(-t * 22)
        }
    }()
    // two woody plinks, a fifth apart
    static let pointWave: [Float] = make(0.36) { t in
        func plink(_ f: Double, _ at: Double) -> Double {
            let q = t - at
            return q < 0 ? 0 : (sin(q * f * 2 * .pi) + 0.35 * sin(q * f * 4 * .pi) * exp(-q * 30)) * exp(-q * 14)
        }
        return (plink(784, 0) + plink(1175, 0.08)) * 0.26
    }
    // thump, then the lid clacking shut
    static let crashWave: [Float] = {
        var lp = 0.0, ph = 0.0
        return make(0.4) { t in
            lp += (Double.random(in: -1...1) - lp) * 0.35
            ph += (60 + 140 * exp(-t * 18)) / sr
            return sin(ph * 2 * .pi) * 0.6 * exp(-t * 9) + lp * 0.7 * exp(-t * 28) + (t > 0.09 ? lp * 0.5 * exp(-(t - 0.09) * 60) : 0)
        }
    }()
}
