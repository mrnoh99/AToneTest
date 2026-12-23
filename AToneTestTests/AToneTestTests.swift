import XCTest
@testable import AToneTest

final class TheoryTests: XCTestCase {
    private func key(_ id: String) -> MajorKey { MajorKey.all.first { $0.id == id }! }

    func testScaleSpelling() {
        XCTAssertEqual((0..<7).map { key("D").scaleNote($0).name }, ["D", "E", "F♯", "G", "A", "B", "C♯"])
        XCTAssertEqual((0..<7).map { key("D♭").scaleNote($0).name }, ["D♭", "E♭", "F", "G♭", "A♭", "B♭", "C"])
        XCTAssertEqual((0..<7).map { key("F♯").scaleNote($0).name }, ["F♯", "G♯", "A♯", "B", "C♯", "D♯", "E♯"])
    }

    func testDMajorChordsMatchReferenceVideo() {
        let chords = (0..<6).map { key("D").triad($0) }
        XCTAssertEqual(chords.map(\.name), ["D", "Em", "F♯m", "G", "A", "Bm"])
        XCTAssertEqual(chords[4].notes.map(\.name), ["A", "C♯", "E"])
    }

    func testEveryDiatonicChordSoundsItsNames() {
        for key in MajorKey.all {
            for degree in 0..<6 {
                let chord = key.triad(degree)
                XCTAssertEqual(Set(chord.midi.map { $0 % 12 }), Set(chord.notes.map(\.pitchClass)))
                XCTAssertEqual(chord.midi[0] % 12, chord.notes[0].pitchClass)
                XCTAssertEqual((chord.notes[1].pitchClass - chord.notes[0].pitchClass + 12) % 12, chord.isMinor ? 3 : 4)
            }
        }
    }

    func testNoteLevelsSoundTheirNames() {
        for level in Level.all {
            guard case .notes = level.kind else { continue }
            for key in MajorKey.all {
                for choice in level.choices(in: key) {
                    for variant in level.variants {
                        let midi = level.sound(choice: choice.id, variant: variant, key: key)[0].midi[0]
                        for name in choice.detail.components(separatedBy: " = ") {
                            XCTAssertEqual(ToneNames.pitchClass(name), midi % 12, "\(key.id) \(choice.title)")
                        }
                    }
                }
            }
        }
    }

    /// 예/아니오와 ♯♭ 문제: 화면에 밝히는 음이름이 실제로 나는 소리와 같고, 예와 아니오의 소리는 다르다.
    func testYesNoAndAlterationQuestions() {
        for level in Level.all {
            for key in MajorKey.all {
                for variant in level.variants {
                    let choices = level.choices(in: key)
                    let last = choices.map { level.sound(choice: $0.id, variant: variant, key: key) }
                    switch level.kind {
                    case .nameCheck, .membership, .alteration:
                        for choice in choices {
                            let reveal = level.reveal(choice: choice.id, variant: variant, key: key)
                            let name = reveal.detail.components(separatedBy: " ")[0]
                            XCTAssertEqual(ToneNames.pitchClass(name), last[choice.id].last!.midi[0] % 12, "\(level.id) \(key.id) \(reveal)")
                        }
                        if let claim = level.claim(variant: variant) {
                            XCTAssertEqual(claim, level.reveal(choice: 0, variant: variant, key: key).title)
                        }
                    case .scaleCheck:
                        XCTAssertEqual(last[0].map { $0.midi[0] - key.tonicMidi }, [0, 2, 4, 5, 7, 9, 11, 12])
                        XCTAssertEqual(zip(last[0], last[1]).filter { $0 != $1 }.count, 1)
                    default: continue
                    }
                    XCTAssertEqual(Set(last).count, choices.count)
                }
            }
        }
        // 장음계에 있는 음과 없는 음이 섞이지 않는다
        let membership = Level.all.first { $0.kind == .membership }!
        for variant in membership.variants {
            let sounds = (0...1).map { membership.sound(choice: $0, variant: variant, key: .c)[0].midi[0] % 12 }
            XCTAssertTrue(MajorKey.steps.contains(sounds[0]))
            XCTAssertFalse(MajorKey.steps.contains(sounds[1]))
        }
    }

    func testLevelsAreWellFormed() {
        XCTAssertEqual(Level.all.map(\.id), Array(1...18))
        for level in Level.all {
            let choices = level.choices(in: .c)
            XCTAssertEqual(choices.map(\.id), Array(choices.indices))
            XCTAssertEqual(Set(choices.map(\.title)).count, choices.count)
            let sounds = choices.map { level.sound(choice: $0.id, variant: level.variants.lowerBound, key: .c) }
            XCTAssertEqual(Set(sounds).count, choices.count)
        }
    }
}

private enum ToneNames {
    static func pitchClass(_ name: String) -> Int {
        let base = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11][String(name.first!)]!
        let shift = name.dropFirst().reduce(0) { $0 + ($1 == "♯" ? 1 : $1 == "x" ? 2 : -1) }
        return (base + shift + 12) % 12
    }
}

final class SoundTests: XCTestCase {
    /// 특정 주파수 성분의 세기 (Goertzel).
    private func power(_ samples: ArraySlice<Float>, _ f: Double) -> Double {
        let c = 2 * cos(2 * Double.pi * f / SoundBank.sampleRate)
        var a = 0.0, b = 0.0
        for x in samples { (a, b) = (Double(x) + c * a - b, a) }
        return a * a + b * b - c * a * b
    }

    func testRecordingsCoverTheRange() {
        for instrument in Instrument.allCases where instrument != .tone {
            let bank = SoundBank(instrument)
            for midi in SoundBank.range {
                let source = bank.nearestRecorded(midi)
                XCTAssertNotNil(source, "\(instrument.id) 샘플 없음")
                XCTAssertLessThanOrEqual(abs((source ?? 0) - midi), 3, "\(instrument.id) \(midi)")
            }
        }
    }

    func testEverySoundInTheAppIsWithinRange() {
        for level in Level.all {
            for key in MajorKey.all {
                for choice in level.choices(in: key) {
                    for variant in level.variants {
                        for step in level.sound(choice: choice.id, variant: variant, key: key) {
                            XCTAssertTrue(step.midi.allSatisfy(SoundBank.range.contains), "\(level.id) \(step.midi)")
                        }
                    }
                }
                XCTAssertTrue(key.cadence.joined().allSatisfy(SoundBank.range.contains))
            }
        }
    }

    /// 모든 악기의 모든 음에서, 배음까지 합친 세기가 반음 위·아래보다 제 음높이에서 가장 크다.
    func testEveryInstrumentPlaysTheRightPitch() {
        for instrument in Instrument.allCases {
            let bank = SoundBank(instrument)
            for midi in SoundBank.range {
                let samples = bank.render(midi: [midi])[8_000..<30_000]
                func strength(_ shift: Double) -> Double {
                    let f = SoundBank.frequency(midi: midi) * pow(2, shift / 12)
                    return (1...3).reduce(0) { $0 + power(samples, f * Double($1)) }
                }
                let here = strength(0)
                XCTAssertGreaterThan(here, 3 * strength(1), "\(instrument.id) \(midi)")
                XCTAssertGreaterThan(here, 3 * strength(-1), "\(instrument.id) \(midi)")
            }
        }
    }

    func testLevelAndEdges() {
        for instrument in Instrument.allCases {
            let bank = SoundBank(instrument)
            for chord in [[43], [60], [89], [50, 62, 66, 69], [60, 64, 67, 71]] {
                let samples = bank.render(midi: chord)
                let peak = samples.map(abs).max()!
                XCTAssertGreaterThan(peak, 0.12, "\(instrument.id) \(chord)")
                XCTAssertLessThanOrEqual(peak, 0.9001)
                XCTAssertEqual(samples.first!, 0, accuracy: 0.001)
                XCTAssertEqual(samples.last!, 0)
            }
        }
    }
}

@MainActor
final class ProgressTests: XCTestCase {
    func testBestScoreAndSoundPersist() {
        let name = "AToneTestTests"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let store = ProgressStore(defaults: defaults)
        let first = Level.all[0], second = Level.all[1]
        XCTAssertFalse(store.isPassed(first))
        store.record(7, for: first)
        XCTAssertFalse(store.isPassed(first))
        store.record(8, for: first)
        store.record(3, for: first)
        XCTAssertEqual(store.best[first.id], 8)
        XCTAssertTrue(ProgressStore(defaults: defaults).isPassed(first))
        XCTAssertFalse(ProgressStore(defaults: defaults).isPassed(second))
        XCTAssertEqual(store.instrument, .piano)
        store.instrument = .violin
        XCTAssertEqual(ProgressStore(defaults: defaults).instrument, .violin)
        defaults.removePersistentDomain(forName: name)
    }
}
