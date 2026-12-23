import Foundation
import Observation

/// 한 단계 화면의 진행 상태.
@MainActor
@Observable
final class Session {
    enum Mode: String, CaseIterable, Identifiable {
        case practice = "연습", listen = "듣기", test = "테스트"
        var id: String { rawValue }
    }

    enum Phase: Equatable {
        case idle
        case intro                  // 기준 화음을 들려주는 중
        case question
        case answered(picked: Int)
        case revealed               // 듣기 모드에서 답을 보여 주는 중
        case finished
    }

    enum Mark { case normal, dim, lit, wrong }

    let level: Level
    private(set) var key: MajorKey
    private(set) var choices: [Choice]
    private(set) var mode: Mode = .practice
    private(set) var phase: Phase = .idle
    /// 지금 이름을 보여 주는 보기
    private(set) var shown: Int?
    /// 기준 화음을 들려주는 중인지
    private(set) var isPlayingCadence = false
    private(set) var results: [Bool] = []
    /// 놓친 소리의 이름
    private(set) var missed: [String] = []
    /// 소리가 날 때마다 1씩 늘어난다 (물결 효과)
    private(set) var pulse = 0

    private var answer = 0
    private var variant = 0
    @ObservationIgnored private var job: Task<Void, Never>?
    @ObservationIgnored private let store: ProgressStore

    init(level: Level, store: ProgressStore) {
        self.level = level
        self.store = store
        key = store.key
        choices = level.choices(in: store.key)
        preload()
    }

    var score: Int { results.filter { $0 }.count }
    var isPassed: Bool { score >= Level.passScore }
    var isLastQuestion: Bool { results.count >= Level.questionCount }
    /// 지금 문제(또는 연습에서 들은 것)의 질문
    var prompt: String { level.prompt(variant: variant) }
    var claim: String? { level.claim(variant: variant) }
    /// 가운데에 보여 줄 답
    var reveal: (title: String, detail: String)? {
        shown.map { level.reveal(choice: $0, variant: variant, key: key) }
    }

    func mark(for id: Int) -> Mark {
        if case .answered(let picked) = phase {
            if id == answer || id == shown { return .lit }
            return id == picked ? .wrong : .dim
        }
        if let shown { return shown == id ? .lit : .dim }
        return .normal
    }

    // MARK: 설정

    func setMode(_ new: Mode) {
        guard new != mode else { return }
        reset()
        mode = new
    }

    func setKey(_ new: MajorKey) {
        guard new != key else { return }
        reset()
        key = new
        store.key = new
        choices = level.choices(in: new)
        preload()
    }

    /// 진행 상태는 그대로 두고 소리만 바꾼 뒤 바로 들려준다.
    func setInstrument(_ new: Instrument) {
        guard new != store.instrument else { return }
        store.instrument = new
        preload()
        switch phase {
        case .question, .answered: replay()
        case .idle, .finished: run { [self] in await TonePlayer.shared.play(key.triad(0).midi) }
        case .intro, .revealed: break
        }
    }

    /// 멈추고 처음 상태로.
    func reset() {
        job?.cancel()
        TonePlayer.shared.stop()
        phase = .idle
        shown = nil
        isPlayingCadence = false
        results = []
        missed = []
    }

    // MARK: 조작

    func start() {
        reset()
        phase = .intro
        run { [self] in
            if level.isTonal {
                try await cadence()
                try await pause(0.4)
            }
            if mode == .listen { try await listenLoop() } else { try await ask() }
        }
    }

    func tap(_ id: Int) {
        switch phase {
        case .idle, .finished:
            // 연습: 누른 것을 들려준다
            if phase == .idle { variant = level.variants.randomElement()! }
            preview(id)
        case .question where mode == .test:
            submit(id)
        case .answered:
            preview(id)
        default:
            break
        }
    }

    /// 문제를 다시 듣는다.
    func replay() {
        run { [self] in
            if phase != .question { shown = answer }
            try await sound(answer)
        }
    }

    func next() {
        guard case .answered = phase else { return }
        run { [self] in try await advance() }
    }

    func playReference() {
        let before = phase
        run { [self] in
            try await cadence()
            guard before != .idle, before != .finished else { return }
            try await pause(0.3)
            if before != .question { shown = answer }
            try await sound(answer)
        }
    }

    private func preview(_ id: Int) {
        run { [self] in
            shown = id
            try await sound(id)
            if phase == .idle || phase == .finished {
                try await pause(0.4)
                shown = nil
            }
        }
    }

    private func submit(_ id: Int) {
        let correct = id == answer
        results.append(correct)
        if !correct {
            let name = level.reveal(choice: answer, variant: variant, key: key)
            // 음계 문제는 "아니오" 보다 어떤 음이 바뀌었는지가 쓸모 있다
            let label = level.kind == .scaleCheck ? name.detail : name.title
            if !missed.contains(label) { missed.append(label) }
        }
        phase = .answered(picked: id)
        shown = answer
        run { [self] in
            if correct {
                try await pause(1.3)
                try await advance()
            } else {
                // 틀리면 정답을 다시 들려주고, 직접 비교해 볼 수 있게 기다린다
                try await pause(0.4)
                try await sound(answer)
            }
        }
    }

    private func advance() async throws {
        if isLastQuestion {
            store.record(score, for: level)
            shown = nil
            phase = .finished
        } else {
            try await ask()
        }
    }

    // MARK: 진행

    private func pickQuestion() {
        let previous = answer
        repeat { answer = choices.indices.randomElement()! } while choices.count > 2 && answer == previous
        variant = level.variants.randomElement()!
    }

    private func ask() async throws {
        pickQuestion()
        shown = nil
        phase = .question
        try await sound(answer)
    }

    private func listenLoop() async throws {
        while true {
            try await ask()
            try await pause(0.8)
            phase = .revealed
            shown = answer
            try await sound(answer)
            try await pause(0.5)
        }
    }

    private func cadence() async throws {
        isPlayingCadence = true
        shown = nil
        for chord in key.cadence {
            pulse += 1
            await TonePlayer.shared.play(chord)
            try await pause(0.75)
        }
        isPlayingCadence = false
    }

    private func sound(_ id: Int) async throws {
        for step in level.sound(choice: id, variant: variant, key: key) {
            await TonePlayer.shared.play(step.midi)
            try Task.checkCancellation()
            pulse += 1
            try await pause(step.seconds)
        }
    }

    private func pause(_ seconds: Double) async throws {
        try await Task.sleep(for: .seconds(seconds))
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        job?.cancel()
        isPlayingCadence = false
        job = Task { try? await work() }
    }

    private func preload() {
        var chords = level.isTonal ? key.cadence : []
        // 음정·화음은 시작음이 다양해서 그때그때 만든다
        if level.isTonal {
            for choice in choices {
                for variant in level.variants {
                    chords += level.sound(choice: choice.id, variant: variant, key: key).map(\.midi)
                }
            }
        }
        TonePlayer.shared.preload(Array(Set(chords)))
    }

    #if DEBUG
    /// CI 스크린샷용: 소리 없이 특정 상태를 만든다.
    func demo(_ name: String) {
        mode = .test
        answer = min(3, choices.count - 1)
        results = [true, true, false, true]
        switch name {
        case "question": phase = .question
        case "correct": phase = .answered(picked: answer); shown = answer; results.append(true)
        case "wrong": phase = .answered(picked: 0); shown = answer; results.append(false)
        case "finished":
            results = [true, true, false, true, true, true, true, false, true, true]
            missed = [level.reveal(choice: 1, variant: variant, key: key).title]
            phase = .finished
        default: mode = .practice; results = []
        }
    }
    #endif
}
