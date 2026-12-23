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
        /// 예/아니오: 말한 이름과 들린 음이 같은가
        case nameCheck([ScalePitch])
        /// 예/아니오: 들린 음이 장음계에 있는가
        case membership
        /// 예/아니오: 장음계가 틀린 음 없이 올라갔는가
        case scaleCheck
        /// 원래 음을 들려준 뒤 ♭ · 제자리 · ♯ 가운데 고르기
        case alteration
        /// 으뜸음에서의 반음 수들, 옥타브 이동 범위
        case notes([Int], octaves: ClosedRange<Int>)
        case intervals([Interval])
        case qualities([ChordQuality])
        /// 장조 음계 위의 3화음 (0 = I)
        case diatonic([Int])
    }

    enum Section: String, CaseIterable, Identifiable {
        case yesNo = "예 · 아니오"
        case notes = "단일음"
        case intervals = "음정"
        case chords = "화음"
        var id: String { rawValue }
        var summary: String {
            switch self {
            case .yesNo: "음이 맞는지 틀리는지부터 듣기"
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
        Level(id: 1, section: .yesNo, title: "도 · 미 · 솔이 맞나요?", summary: "이름과 소리가 같은지 고르기", kind: .nameCheck([0, 2, 4].map { ScalePitch(degree: $0) })),
        Level(id: 2, section: .yesNo, title: "일곱 음이 맞나요?", summary: "도에서 시까지 이름 확인하기", kind: .nameCheck(ScalePitch.naturals)),
        Level(id: 3, section: .yesNo, title: "음계에 있는 음인가요?", summary: "장음계의 음과 ♯ · ♭ 음 가려내기", kind: .membership),
        Level(id: 4, section: .yesNo, title: "♯ · ♭ 이름이 맞나요?", summary: "파♯, 시♭ 같은 이름 확인하기", kind: .nameCheck(ScalePitch.sharps + ScalePitch.flats)),
        Level(id: 5, section: .yesNo, title: "음계가 맞게 올라갔나요?", summary: "한 음이 ♯이나 ♭이 된 음계 찾기", kind: .scaleCheck),
        Level(id: 6, section: .notes, title: "도 · 미 · 솔", summary: "으뜸화음의 세 음", kind: .notes([0, 4, 7], octaves: 0...0)),
        Level(id: 7, section: .notes, title: "도 레 미 파 솔", summary: "이웃한 다섯 음", kind: .notes([0, 2, 4, 5, 7], octaves: 0...0)),
        Level(id: 8, section: .notes, title: "도에서 시까지", summary: "장음계 일곱 음", kind: .notes(MajorKey.steps, octaves: 0...0)),
        Level(id: 9, section: .notes, title: "세 옥타브", summary: "높낮이가 바뀌는 일곱 음", kind: .notes(MajorKey.steps, octaves: -1...1)),
        Level(id: 10, section: .notes, title: "♯일까 ♭일까", summary: "원래 음에서 올라갔는지 내려갔는지", kind: .alteration),
        Level(id: 11, section: .notes, title: "반음까지 12음", summary: "♯ 음을 포함한 모든 음", kind: .notes(Array(0..<12), octaves: 0...0)),
        Level(id: 12, section: .intervals, title: "기본 음정", summary: "장3도, 완전5도, 옥타브", kind: .intervals([.M3, .P5, .P8])),
        Level(id: 13, section: .intervals, title: "온음계 음정", summary: "장음정과 완전음정 7가지", kind: .intervals([.M2, .M3, .P4, .P5, .M6, .M7, .P8])),
        Level(id: 14, section: .intervals, title: "모든 음정", summary: "단2도부터 옥타브까지 12가지", kind: .intervals(Interval.allCases)),
        Level(id: 15, section: .chords, title: "장화음과 단화음", summary: "밝은 소리와 어두운 소리", kind: .qualities([.major, .minor])),
        Level(id: 16, section: .chords, title: "네 가지 3화음", summary: "장, 단, 감, 증", kind: .qualities([.major, .minor, .diminished, .augmented])),
        Level(id: 17, section: .chords, title: "조성 안의 화음", summary: "I ii iii IV V vi", kind: .diatonic(Array(0..<6))),
        Level(id: 18, section: .chords, title: "7화음", summary: "장7, 속7, 단7, 반감7, 감7", kind: .qualities([.major7, .dominant7, .minor7, .halfDiminished7, .diminished7])),
    ]

    var next: Level? { Level.all.first { $0.id == id + 1 } }

    /// 조성의 영향을 받는 단계인지 (기준 화음을 먼저 들려준다).
    var isTonal: Bool {
        switch kind {
        case .intervals, .qualities: false
        default: true
        }
    }

    var isYesNo: Bool { section == .yesNo }

    private static let chromatic = ScalePitch.sharps + ScalePitch.flats

    /// 예/아니오와 ♯♭ 문제의 재료. `variant` 하나로 맞는 음과 틀린 음이 모두 정해진다.
    private func material(_ variant: Int) -> (right: ScalePitch, wrong: ScalePitch) {
        switch kind {
        case .nameCheck(let names):
            let right = names[variant / Level.wrongCount(names)]
            return (right, Level.wrongs(for: right, among: names)[variant % Level.wrongCount(names)])
        case .membership:
            let count = Level.chromatic.count
            return (ScalePitch.naturals[variant / count], Level.chromatic[variant % count])
        case .scaleCheck:
            let wrong = Level.chromatic.filter { $0.degree > 0 }[variant]
            return (ScalePitch(degree: wrong.degree), wrong)
        default:
            let pitch = ScalePitch(degree: variant)
            return (pitch, pitch)
        }
    }

    /// 이름과 다른 소리로 쓸 음. ♯♭ 단계에서는 가까운 원래 음 두 개와 헷갈리게 한다.
    private static func wrongs(for pitch: ScalePitch, among names: [ScalePitch]) -> [ScalePitch] {
        if pitch.shift == 0 { return names.filter { $0 != pitch } }
        return ScalePitch.naturals.filter { abs($0.semitone - pitch.semitone) == 1 }
    }

    private static func wrongCount(_ names: [ScalePitch]) -> Int { names[0].shift == 0 ? names.count - 1 : 2 }

    /// 문제에서 말하는 이름 ("미가 맞나요?" 의 미).
    func claim(variant: Int) -> String? {
        guard case .nameCheck = kind else { return nil }
        return material(variant).right.title
    }

    func prompt(variant: Int) -> String {
        switch kind {
        case .nameCheck: "이 음이 ‘\(material(variant).right.title)’ 맞나요?"
        case .membership: "장음계에 있는 음인가요?"
        case .scaleCheck: "음계가 맞게 올라갔나요?"
        case .alteration: "두 번째 음은 ‘\(material(variant).right.title)’에서 어떻게 됐나요?"
        case .notes: "어떤 음일까요?"
        case .intervals: "어떤 음정일까요?"
        case .qualities, .diatonic: "어떤 화음일까요?"
        }
    }

    /// 답을 밝힐 때 가운데에 보여 줄 글자.
    func reveal(choice: Int, variant: Int, key: MajorKey) -> (title: String, detail: String) {
        let (right, wrong) = material(variant)
        switch kind {
        case .nameCheck, .membership:
            let pitch = choice == 0 ? right : wrong
            return (pitch.title, "\(pitch.noteName(in: key)) · \(choice == 0 ? "예" : "아니오")")
        case .scaleCheck:
            return choice == 0 ? ("예", "모두 제자리") : ("아니오", "\(right.title) → \(wrong.title)")
        case .alteration:
            let pitch = ScalePitch(degree: variant, shift: choice - 1)
            return (pitch.title, pitch.noteName(in: key))
        default:
            let item = choices(in: key)[choice]
            return (item.title, item.detail)
        }
    }

    func choices(in key: MajorKey) -> [Choice] {
        switch kind {
        case .nameCheck, .membership, .scaleCheck:
            return [Choice(id: 0, title: "예", subtitle: "맞아요", detail: ""),
                    Choice(id: 1, title: "아니오", subtitle: "달라요", detail: "")]
        case .alteration:
            return [Choice(id: 0, title: "♭", subtitle: "반음 내림", detail: ""),
                    Choice(id: 1, title: "제자리", subtitle: "그대로", detail: ""),
                    Choice(id: 2, title: "♯", subtitle: "반음 올림", detail: "")]
        case .notes(let semitones, _):
            return semitones.enumerated().map { index, semitone in
                if let pitch = ScalePitch.naturals.first(where: { $0.semitone == semitone }) {
                    let name = pitch.noteName(in: key)
                    return Choice(id: index, title: pitch.title, subtitle: name, detail: name)
                }
                // 검은건반 자리는 ♯ 이름과 ♭ 이름을 함께 보여 준다
                let sharp = ScalePitch.sharps.first { $0.semitone == semitone }!
                let flat = ScalePitch.flats.first { $0.semitone == semitone }!
                return Choice(id: index, title: sharp.title, subtitle: flat.title,
                              detail: "\(sharp.noteName(in: key)) = \(flat.noteName(in: key))")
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
        case .nameCheck(let names): 0...(names.count * Level.wrongCount(names) - 1)
        case .membership: 0...(7 * Level.chromatic.count - 1)
        case .scaleCheck: 0...(Level.chromatic.filter { $0.degree > 0 }.count - 1)
        case .alteration: 0...6
        case .notes(_, let octaves): octaves
        case .intervals: 53...65
        case .qualities: 52...63
        case .diatonic: 0...0
        }
    }

    func sound(choice: Int, variant: Int, key: MajorKey) -> [SoundStep] {
        func note(_ semitone: Int, _ seconds: Double) -> SoundStep {
            SoundStep(midi: [key.tonicMidi + semitone], seconds: seconds)
        }
        switch kind {
        case .nameCheck, .membership:
            let (right, wrong) = material(variant)
            return [note((choice == 0 ? right : wrong).semitone, 1.4)]
        case .scaleCheck:
            let wrong = material(variant).wrong
            var steps = MajorKey.steps
            if choice == 1 { steps[wrong.degree] = wrong.semitone }
            return steps.map { note($0, 0.4) } + [note(12, 1.2)]
        case .alteration:
            let pitch = ScalePitch(degree: variant, shift: choice - 1)
            return [note(MajorKey.steps[variant], 0.9), note(pitch.semitone, 1.4)]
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
