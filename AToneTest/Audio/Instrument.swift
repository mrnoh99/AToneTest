import AVFoundation

/// 고를 수 있는 소리. 녹음은 `Audio/Samples/<id>-<MIDI>.flac` 에 있다.
enum Instrument: String, CaseIterable, Identifiable {
    case piano, violin, clarinet, organ, harp, tone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .piano: "피아노"
        case .violin: "바이올린"
        case .clarinet: "클라리넷"
        case .organ: "파이프 오르간"
        case .harp: "하프"
        case .tone: "기계음"
        }
    }

    /// 악기 하나로 모자라는 낮은 음역을 무엇으로 채웠는지
    var note: String? {
        switch self {
        case .violin: "G3 아래는 첼로"
        case .clarinet: "D3 아래는 바순"
        default: nil
        }
    }

    var icon: String {
        switch self {
        case .piano, .organ: "pianokeys"
        case .tone: "waveform"
        default: "music.note"
        }
    }
}

/// 한 악기의 소리를 만든다. 음은 모두 평균율(A4 = 440Hz)이다.
struct SoundBank {
    static let sampleRate = 44_100.0
    static let duration = 2.6
    /// 앱이 쓰는 음역 (G2…F6)
    static let range = 43...89

    static func frequency(midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }

    let instrument: Instrument
    private(set) var samples: [Int: [Float]] = [:]

    init(_ instrument: Instrument) {
        self.instrument = instrument
        guard instrument != .tone else { return }
        for midi in 36...96 {
            guard let url = Bundle.main.url(forResource: "\(instrument.id)-\(midi)", withExtension: "flac"),
                  let file = try? AVAudioFile(forReading: url),
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
                  (try? file.read(into: buffer)) != nil,
                  let channel = buffer.floatChannelData?[0] else { continue }
            samples[midi] = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        }
    }

    func nearestRecorded(_ midi: Int) -> Int? {
        samples.keys.min { (abs($0 - midi), $0) < (abs($1 - midi), $1) }
    }

    func render(midi notes: [Int]) -> [Float] {
        let count = Int(SoundBank.sampleRate * SoundBank.duration)
        var mix = [Float](repeating: 0, count: count)
        // 음이 여럿이어도 비슷한 크기로 들리게 한다
        let gain = Float(1.6 / Double(max(notes.count, 1)).squareRoot())
        for note in notes {
            if instrument == .tone {
                addTone(SoundBank.frequency(midi: note), gain: gain * 0.13, to: &mix)
            } else if let source = nearestRecorded(note), let sample = samples[source] {
                add(sample, step: pow(2, Double(note - source) / 12), gain: gain, to: &mix)
            }
        }
        let release = Int(SoundBank.sampleRate * 0.25)
        for i in 0..<release { mix[count - 1 - i] *= Float(i) / Float(release) }
        let peak = mix.reduce(0) { max($0, abs($1)) }
        guard peak > 0.9 else { return mix }
        return mix.map { $0 * 0.9 / peak }
    }

    /// 녹음을 `step` 간격으로 읽어 음높이를 옮긴다 (3차 보간).
    private func add(_ sample: [Float], step: Double, gain: Float, to mix: inout [Float]) {
        sample.withUnsafeBufferPointer { s in
            mix.withUnsafeMutableBufferPointer { out in
                for i in 0..<out.count {
                    let position = Double(i) * step
                    let k = Int(position)
                    guard k + 2 < s.count else { break }
                    let t = Float(position - Double(k))
                    let a = k > 0 ? s[k - 1] : 0, b = s[k], c = s[k + 1], d = s[k + 2]
                    let c1 = 0.5 * (c - a)
                    let c2 = a - 2.5 * b + 2 * c - 0.5 * d
                    let c3 = 0.5 * (d - a) + 1.5 * (b - c)
                    out[i] += gain * (((c3 * t + c2) * t + c1) * t + b)
                }
            }
        }
    }

    /// 배음이 조금 섞인 전자음 (감쇠하지 않는다).
    private func addTone(_ frequency: Double, gain: Float, to mix: inout [Float]) {
        let attack = Int(SoundBank.sampleRate * 0.01)
        mix.withUnsafeMutableBufferPointer { out in
            for (partial, level) in [(1.0, 1.0), (2.0, 0.25), (3.0, 0.16), (4.0, 0.06), (5.0, 0.04)] {
                let w = 2 * Double.pi * frequency * partial / SoundBank.sampleRate
                let turn = 2 * cos(w)
                // y[k] = 2cos(w)·y[k-1] − y[k-2] → 일정한 사인파
                var y1 = 0.0, y2 = -sin(w) * level
                for i in 0..<out.count {
                    out[i] += gain * Float(y1) * (i < attack ? Float(i) / Float(attack) : 1)
                    (y1, y2) = (turn * y1 - y2, y1)
                }
            }
        }
    }
}

/// 화면이 멈추지 않도록 뒤에서 만들고 결과를 기억한다. 한 번에 한 악기만 메모리에 둔다.
actor ToneRenderer {
    private var bank: SoundBank?
    private var cache: [[Int]: [Float]] = [:]

    func samples(for midi: [Int], instrument: Instrument) -> [Float] {
        if bank?.instrument != instrument {
            bank = SoundBank(instrument)
            cache.removeAll()
        }
        if let hit = cache[midi] { return hit }
        if cache.count > 80 { cache.removeAll() }
        let made = bank!.render(midi: midi)
        cache[midi] = made
        return made
    }
}
