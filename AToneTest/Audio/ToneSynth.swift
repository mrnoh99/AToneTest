import Foundation

/// 음원 파일 없이 피아노와 비슷한 소리를 계산으로 만든다 (감쇠하는 배음의 합).
enum ToneSynth {
    static let sampleRate = 44_100.0
    static let duration = 2.6

    static func frequency(midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }

    static func render(midi notes: [Int]) -> [Float] {
        let count = Int(sampleRate * duration)
        var mix = [Double](repeating: 0, count: count)
        mix.withUnsafeMutableBufferPointer { out in
            for note in notes {
                let base = frequency(midi: note)
                for partial in 1...12 {
                    let n = Double(partial)
                    // 피아노 줄의 뻣뻣함 때문에 배음이 아주 조금 높아지는 것을 흉내 낸다
                    let f = base * n * (1 + 0.00015 * (n * n - 1))
                    if f > 9_000 { break }
                    let amplitude = pow(n, -1.6)
                    let decay = (0.9 + 0.55 * n) * pow(base / 262, 0.4)
                    // y[k] = 2r·cos(w)·y[k-1] − r²·y[k-2] → 감쇠하는 사인파
                    let w = 2 * Double.pi * f / sampleRate
                    let r = exp(-decay / sampleRate)
                    let a = 2 * r * cos(w), b = r * r
                    var y1 = 0.0
                    var y2 = -amplitude * sin(w) / r
                    for i in 0..<count {
                        out[i] += y1
                        let y = a * y1 - b * y2
                        y2 = y1
                        y1 = y
                    }
                }
            }
        }

        let attack = Int(sampleRate * 0.004), release = Int(sampleRate * 0.12)
        for i in 0..<attack { mix[i] *= Double(i) / Double(attack) }
        for i in 0..<release { mix[count - 1 - i] *= Double(i) / Double(release) }
        let peak = mix.reduce(0) { max($0, abs($1)) }
        // 단일음이 화음보다 지나치게 크게 들리지 않도록 조금 낮춘다
        let level = notes.count == 1 ? 0.6 : 0.75
        return mix.map { Float($0 / max(peak, 1e-9) * level) }
    }
}

/// 화면이 멈추지 않도록 뒤에서 계산하고 결과를 기억한다.
actor ToneRenderer {
    private var cache: [[Int]: [Float]] = [:]

    func samples(for midi: [Int]) -> [Float] {
        if let hit = cache[midi] { return hit }
        if cache.count > 80 { cache.removeAll() }
        let made = ToneSynth.render(midi: midi)
        cache[midi] = made
        return made
    }
}
