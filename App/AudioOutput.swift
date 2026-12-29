import AVFoundation

/// Plays a GBCore's sound.
final class AudioOutput {
    private let engine = AVAudioEngine()

    init(core: GBCore) {
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48000, channels: 2, interleaved: false)!
        let capacity = 8192
        let scratch = Scratch(capacity * 2)
        let source = AVAudioSourceNode(format: format) { [weak core] _, _, count, list in
            let out = UnsafeMutableAudioBufferListPointer(list)
            let wanted = min(Int(count), capacity)
            let got = core.map { Int($0.readAudio(scratch.p, frames: Int32(wanted))) } ?? 0
            for ch in 0..<min(2, out.count) {
                guard let p = out[ch].mData?.assumingMemoryBound(to: Float.self) else { continue }
                for i in 0..<Int(count) { p[i] = i < got ? Float(scratch.p[i * 2 + ch]) / 32768 : 0 }
            }
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
    }

    func start() {
        // Ambient respects the silent switch and mixes with the player's own music.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning { try? engine.start() }
    }
    func stop() { engine.stop() }

    private final class Scratch {
        let p: UnsafeMutablePointer<Int16>
        init(_ n: Int) { p = .allocate(capacity: n); p.initialize(repeating: 0, count: n) }
        deinit { p.deallocate() }
    }
}
