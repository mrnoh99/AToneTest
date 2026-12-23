import AVFoundation

@MainActor
final class TonePlayer {
    static let shared = TonePlayer()

    var instrument = Instrument.piano
    private var loading: Task<Void, Never>?

    private let engine = AVAudioEngine()
    private let nodes = [AVAudioPlayerNode(), AVAudioPlayerNode()]
    private let reverb = AVAudioUnitReverb()
    private let renderer = ToneRenderer()
    private let format = AVAudioFormat(standardFormatWithSampleRate: SoundBank.sampleRate, channels: 1)!
    private var active = 0
    private var fades: [Task<Void, Never>?] = [nil, nil]

    private init() {
        let mixer = AVAudioMixerNode()
        engine.attach(mixer)
        engine.attach(reverb)
        for node in nodes {
            engine.attach(node)
            engine.connect(node, to: mixer, format: format)
        }
        reverb.loadFactoryPreset(.mediumHall)
        reverb.wetDryMix = 16
        engine.connect(mixer, to: reverb, format: nil)
        engine.connect(reverb, to: engine.mainMixerNode, format: nil)
    }

    func preload(_ chords: [[Int]]) {
        let renderer = renderer, instrument = instrument
        loading?.cancel()
        loading = Task.detached(priority: .utility) {
            for chord in chords where !Task.isCancelled {
                _ = await renderer.samples(for: chord, instrument: instrument)
            }
        }
    }

    /// 소리를 낸다. 계산하는 동안 취소되면 아무 소리도 내지 않는다.
    func play(_ midi: [Int]) async {
        let samples = await renderer.samples(for: midi, instrument: instrument)
        guard !Task.isCancelled, startEngine(),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return }
        samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: samples.count) }
        buffer.frameLength = AVAudioFrameCount(samples.count)

        fadeOut(active)
        active = 1 - active
        fades[active]?.cancel()
        let node = nodes[active]
        node.stop()
        node.volume = 1
        node.scheduleBuffer(buffer, completionHandler: nil)
        node.play()
    }

    func stop() { for index in nodes.indices { fadeOut(index) } }

    /// 툭 끊기는 소리가 나지 않게 짧게 줄이고 멈춘다.
    private func fadeOut(_ index: Int) {
        let node = nodes[index]
        fades[index]?.cancel()
        guard node.isPlaying else { return }
        fades[index] = Task {
            for step in stride(from: 7, through: 0, by: -1) {
                node.volume = Float(step) / 8
                try? await Task.sleep(for: .milliseconds(12))
                if Task.isCancelled { return }
            }
            node.stop()
        }
    }

    private func startEngine() -> Bool {
        if engine.isRunning { return true }
        // .playback: 무음 스위치가 켜져 있어도 소리가 난다
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
        return engine.isRunning
    }
}
