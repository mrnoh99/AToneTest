import Foundation
import Observation

/// 단계별 최고 점수와 설정. 기기 안(UserDefaults)에만 저장한다.
@MainActor
@Observable
final class ProgressStore {
    private(set) var best: [Int: Int]
    var unlockAll: Bool { didSet { defaults.set(unlockAll, forKey: "unlockAll") } }
    var instrument: Instrument {
        didSet {
            defaults.set(instrument.id, forKey: "instrument")
            TonePlayer.shared.instrument = instrument
        }
    }
    var key: MajorKey { didSet { defaults.set(key.id, forKey: "key") } }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.dictionary(forKey: "best") as? [String: Int] ?? [:]
        best = Dictionary(uniqueKeysWithValues: saved.compactMap { k, v in Int(k).map { ($0, v) } })
        unlockAll = defaults.bool(forKey: "unlockAll")
        let keyID = defaults.string(forKey: "key")
        key = MajorKey.all.first { $0.id == keyID } ?? .c
        instrument = Instrument(rawValue: defaults.string(forKey: "instrument") ?? "") ?? .piano
        TonePlayer.shared.instrument = instrument
    }

    func isPassed(_ level: Level) -> Bool { best[level.id, default: 0] >= Level.passScore }

    func isUnlocked(_ level: Level) -> Bool {
        guard !unlockAll, let previous = Level.all.first(where: { $0.id == level.id - 1 }) else { return true }
        return isPassed(previous)
    }

    func record(_ score: Int, for level: Level) {
        guard score > best[level.id, default: -1] else { return }
        best[level.id] = score
        save()
    }

    func reset() {
        best = [:]
        save()
    }

    private func save() {
        defaults.set(Dictionary(uniqueKeysWithValues: best.map { (String($0.key), $0.value) }), forKey: "best")
    }
}
