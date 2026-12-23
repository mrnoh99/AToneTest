import Foundation

/// 레코드판 위의 보기 하나.
struct Choice: Identifiable, Hashable {
    let id: Int
    let title: String
    let subtitle: String
    let detail: String
}

/// 소리의 한 조각: 동시에 울리는 음들과, 다음 조각까지의 시간(초).
struct SoundStep: Hashable {
    let midi: [Int]
    let seconds: Double
}

/// 테스트 단계.
struct Level: Identifiable, Hashable {
    enum Kind: Hashable {
        /// 으뜸음에서의 반음 수들, 옥타브 이동 범위
        case notes([Int], octaves: ClosedRange<Int>)
        case intervals([Interval])
        case qualities([ChordQuality])
        /// 장조 음계 위의 3화음 (0 = I)
        case diatonic([Int])
    }

    enum Section: String, CaseIterable, Identifiable {
        case notes = "단일음"
        case intervals = "음정"
        case chords = "화음"
        var id: String { rawValue }
        var summary: String {
            switch self {
            case .notes: "한 음을 듣고 계이름 맞히기"
            case .intervals: "두 음 사이의 거리 맞히기"
            case .chords: "함께 울리는 소리의 종류 맞히기"
            }
        }
    }

    let id: Int
    let section: Section
    let title: String
    let summary: String
    let kind: Kind

    static let questionCount = 10
    static let passScore = 8

    static let all: [Level] = [
        Level(id: 1, section: .notes, title: "도 · 미 · 솔", summary: "으뜸화음의 세 음", kind: .notes([0, 4, 7], octaves: 0...0)),
        Level(id: 2, section: .notes, title: "도 레 미 파 솔", summary: "이웃한 다섯 음", kind: .notes([0, 2, 4, 5, 7], octaves: 0...0)),
        Level(id: 3, section: .notes, title: "도에서 시까지", summary: "장음계 일곱 음", kind: .notes(MajorKey.steps, octaves: 0...0)),
        Level(id: 4, section: .notes, title: "세 옥타브", summary: "높낮이가 바뀌는 일곱 음", kind: .notes(MajorKey.steps, octaves: -1...1)),
        Level(id: 5, section: .notes, title: "반음까지 12음", summary: "♯ 음을 포함한 모든 음", kind: .notes(Array(0..<12), octaves: 0...0)),
        Level(id: 6, section: .intervals, title: "기본 음정", summary: "장3도, 완전5도, 옥타브", kind: .intervals([.M3, .P5, .P8])),
        Level(id: 7, section: .intervals, title: "온음계 음정", summary: "장음정과 완전음정 7가지", kind: .intervals([.M2, .M3, .P4, .P5, .M6, .M7, .P8])),
        Level(id: 8, section: .intervals, title: "모든 음정", summary: "단2도부터 옥타브까지 12가지", kind: .intervals(Interval.allCases)),
        Level(id: 9, section: .chords, title: "장화음과 단화음", summary: "밝은 소리와 어두운 소리", kind: .qualities([.major, .minor])),
        Level(id: 10, section: .chords, title: "네 가지 3화음", summary: "장, 단, 감, 증", kind: .qualities([.major, .minor, .diminished, .augmented])),
        Level(id: 11, section: .chords, title: "조성 안의 화음", summary: "I ii iii IV V vi", kind: .diatonic(Array(0..<6))),
        Level(id: 12, section: .chords, title: "7화음", summary: "장7, 속7, 단7, 반감7, 감7", kind: .qualities([.major7, .dominant7, .minor7, .halfDiminished7, .diminished7])),
    ]

    var next: Level? { Level.all.first { $0.id == id + 1 } }

    /// 조성의 영향을 받는 단계인지 (기준 화음을 먼저 들려준다).
    var isTonal: Bool {
        switch kind {
        case .notes, .diatonic: true
        case .intervals, .qualities: false
        }
    }

    var prompt: String {
        switch kind {
        case .notes: "어떤 음일까요?"
        case .intervals: "어떤 음정일까요?"
        case .qualities, .diatonic: "어떤 화음일까요?"
        }
    }

    func choices(in key: MajorKey) -> [Choice] {
        switch kind {
        case .notes(let semitones, _):
            let solfege = ["도", "레", "미", "파", "솔", "라", "시"]
            return semitones.enumerated().map { index, semitone in
                if let degree = MajorKey.steps.firstIndex(of: semitone) {
                    let name = key.scaleNote(degree).name
                    return Choice(id: index, title: solfege[degree], subtitle: name, detail: name)
                }
                let degree = MajorKey.steps.firstIndex(of: semitone - 1)!
                let name = key.scaleNote(degree).raised.name
                return Choice(id: index, title: solfege[degree] + "♯", subtitle: name, detail: name)
            }
        case .intervals(let intervals):
            return intervals.enumerated().map {
                Choice(id: $0, title: $1.title, subtitle: $1.symbol, detail: "반음 \($1.rawValue)개")
            }
        case .qualities(let qualities):
            return qualities.enumerated().map {
                Choice(id: $0, title: $1.title, subtitle: $1.symbol, detail: $1.detail)
            }
        case .diatonic(let degrees):
            return degrees.enumerated().map { index, degree in
                let chord = key.triad(degree)
                return Choice(id: index, title: chord.name, subtitle: chord.roman,
                              detail: chord.notes.map(\.name).joined(separator: " · "))
            }
        }
    }

    /// 문제마다 바뀌는 값: 단일음은 옥타브 이동, 음정·화음은 시작음(MIDI).
    /// 같은 값으로 다른 보기를 들려주면 공정하게 비교할 수 있다.
    var variants: ClosedRange<Int> {
        switch kind {
        case .notes(_, let octaves): octaves
        case .intervals: 53...65
        case .qualities: 52...63
        case .diatonic: 0...0
        }
    }

    func sound(choice: Int, variant: Int, key: MajorKey) -> [SoundStep] {
        switch kind {
        case .notes(let semitones, _):
            return [SoundStep(midi: [key.tonicMidi + semitones[choice] + 12 * variant], seconds: 1.4)]
        case .intervals(let intervals):
            let top = variant + intervals[choice].rawValue
            return [SoundStep(midi: [variant], seconds: 0.7),
                    SoundStep(midi: [top], seconds: 0.8),
                    SoundStep(midi: [variant, top], seconds: 1.5)]
        case .qualities(let qualities):
            return [SoundStep(midi: qualities[choice].offsets.map { variant + $0 }, seconds: 1.8)]
        case .diatonic(let degrees):
            return [SoundStep(midi: key.triad(degrees[choice]).midi, seconds: 1.8)]
        }
    }
}
