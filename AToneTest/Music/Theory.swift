import Foundation

/// 음이름. `letter` 는 C=0 … B=6, `accidental` 은 ♯=+1, ♭=-1.
struct Note: Hashable {
    let letter: Int
    let accidental: Int

    static let naturals = [0, 2, 4, 5, 7, 9, 11]
    private static let letters = ["C", "D", "E", "F", "G", "A", "B"]

    var pitchClass: Int { (Note.naturals[letter] + accidental + 12) % 12 }

    var name: String {
        let mark: String
        switch accidental {
        case 2: mark = "x"
        case 1: mark = "♯"
        case -1: mark = "♭"
        case -2: mark = "♭♭"
        default: mark = ""
        }
        return Note.letters[letter] + mark
    }

    func shifted(_ amount: Int) -> Note { Note(letter: letter, accidental: accidental + amount) }
}

/// 장조.
struct MajorKey: Hashable, Identifiable {
    let tonic: Note
    var id: String { tonic.name }
    var name: String { "\(tonic.name) 장조" }

    static let steps = [0, 2, 4, 5, 7, 9, 11]

    static let all: [MajorKey] = [
        (0, 0), (1, -1), (1, 0), (2, -1), (2, 0), (3, 0),
        (3, 1), (4, 0), (5, -1), (5, 0), (6, -1), (6, 0),
    ].map { MajorKey(tonic: Note(letter: $0.0, accidental: $0.1)) }

    static let c = all[0]

    /// 음계의 `degree` 번째 음(0부터). 글자를 하나씩 올리고 임시표로 맞춘다.
    func scaleNote(_ degree: Int) -> Note {
        let letter = (tonic.letter + degree) % 7
        let target = (tonic.pitchClass + MajorKey.steps[degree % 7]) % 12
        let accidental = (target - Note.naturals[letter] + 18) % 12 - 6
        return Note(letter: letter, accidental: accidental)
    }

    /// 기준이 되는 으뜸음의 MIDI 번호 (G3…F♯4).
    var tonicMidi: Int { tonic.pitchClass <= 6 ? 60 + tonic.pitchClass : 48 + tonic.pitchClass }

    func triad(_ degree: Int) -> DiatonicChord { DiatonicChord(key: self, degree: degree) }

    /// 조성을 귀에 익히는 마침꼴 I–IV–V–I.
    var cadence: [[Int]] { [0, 3, 4, 0].map { triad($0).midi } }
}

/// 장음계의 한 음을 ♯(+1)이나 ♭(-1)로 옮긴 음. 이동도 계이름으로 부른다.
struct ScalePitch: Hashable {
    let degree: Int
    var shift = 0

    private static let solfege = ["도", "레", "미", "파", "솔", "라", "시"]

    static let naturals = (0..<7).map { ScalePitch(degree: $0) }
    /// 장음계에 없는 다섯 음을 ♯ 이름과 ♭ 이름으로
    static let sharps = [0, 1, 3, 4, 5].map { ScalePitch(degree: $0, shift: 1) }
    static let flats = [1, 2, 4, 5, 6].map { ScalePitch(degree: $0, shift: -1) }

    /// 으뜸음에서의 반음 수
    var semitone: Int { MajorKey.steps[degree] + shift }
    var title: String { ScalePitch.solfege[degree] + (shift > 0 ? "♯" : shift < 0 ? "♭" : "") }
    func noteName(in key: MajorKey) -> String { key.scaleNote(degree).shifted(shift).name }
}

/// 장조의 3화음 (I ii iii IV V vi).
struct DiatonicChord: Hashable {
    let key: MajorKey
    let degree: Int

    static let romans = ["I", "ii", "iii", "IV", "V", "vi"]

    var notes: [Note] { [0, 2, 4].map { key.scaleNote(degree + $0) } }
    var isMinor: Bool { [1, 2, 5].contains(degree) }
    var name: String { notes[0].name + (isMinor ? "m" : "") }
    var roman: String { DiatonicChord.romans[degree] }

    /// 낮은 근음 하나 + 한 옥타브 안에 모은 3화음.
    var midi: [Int] {
        let bass = 43 + (notes[0].pitchClass + 5) % 12
        return [bass] + notes.map { 60 + $0.pitchClass }.sorted()
    }
}

enum Interval: Int, CaseIterable {
    case m2 = 1, M2, m3, M3, P4, TT, P5, m6, M6, m7, M7, P8

    var title: String {
        ["단2", "장2", "단3", "장3", "완전4", "증4", "완전5", "단6", "장6", "단7", "장7", "옥타브"][rawValue - 1]
    }
    var symbol: String {
        ["m2", "M2", "m3", "M3", "P4", "TT", "P5", "m6", "M6", "m7", "M7", "P8"][rawValue - 1]
    }
}

enum ChordQuality: CaseIterable {
    case major, minor, diminished, augmented
    case major7, dominant7, minor7, halfDiminished7, diminished7

    var offsets: [Int] {
        switch self {
        case .major: [0, 4, 7]
        case .minor: [0, 3, 7]
        case .diminished: [0, 3, 6]
        case .augmented: [0, 4, 8]
        case .major7: [0, 4, 7, 11]
        case .dominant7: [0, 4, 7, 10]
        case .minor7: [0, 3, 7, 10]
        case .halfDiminished7: [0, 3, 6, 10]
        case .diminished7: [0, 3, 6, 9]
        }
    }
    var title: String {
        switch self {
        case .major: "장"
        case .minor: "단"
        case .diminished: "감"
        case .augmented: "증"
        case .major7: "장7"
        case .dominant7: "속7"
        case .minor7: "단7"
        case .halfDiminished7: "반감7"
        case .diminished7: "감7"
        }
    }
    var symbol: String {
        switch self {
        case .major: "maj"
        case .minor: "min"
        case .diminished: "dim"
        case .augmented: "aug"
        case .major7: "maj7"
        case .dominant7: "7"
        case .minor7: "m7"
        case .halfDiminished7: "m7♭5"
        case .diminished7: "dim7"
        }
    }
    /// 가운데 라벨에 보여 줄 구성 (근음부터의 음정).
    var detail: String {
        offsets.map { $0 == 0 ? "근음" : Interval(rawValue: $0)!.symbol }.joined(separator: " · ")
    }
}
