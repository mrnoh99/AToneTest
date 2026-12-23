import SwiftUI

struct LevelView: View {
    @State private var session: Session
    @Environment(\.scenePhase) private var scenePhase
    let store: ProgressStore
    let openNext: (Level) -> Void

    init(level: Level, store: ProgressStore, openNext: @escaping (Level) -> Void) {
        _session = State(initialValue: Session(level: level, store: store))
        self.store = store
        self.openNext = openNext
    }

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            let layout = wide ? AnyLayout(HStackLayout(spacing: 32)) : AnyLayout(VStackLayout(spacing: 20))
            layout {
                RecordView(session: session)
                    .frame(maxWidth: wide ? .infinity : 640, maxHeight: .infinity)
                panel
                    .frame(maxWidth: wide ? 360 : 520)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("\(session.level.id)단계 · \(session.level.title)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                InstrumentMenu(selection: store.instrument) { session.setInstrument($0) }
            }
            if session.level.isTonal {
                ToolbarItem(placement: .topBarTrailing) { keyMenu }
            }
        }
        .sensoryFeedback(trigger: session.results.count) { _, count in
            guard count > 0, let last = session.results.last else { return nil }
            return last ? .success : .error
        }
        .onDisappear { session.reset() }
        .onChange(of: scenePhase) { _, phase in
            // 듣기 모드는 끝없이 이어지므로 앱을 벗어나면 멈춘다
            if phase == .background, session.mode == .listen { session.reset() }
        }
        #if DEBUG
        .onAppear {
            if let demo = UserDefaults.standard.string(forKey: "demoPhase") { session.demo(demo) }
        }
        #endif
    }

    private var keyMenu: some View {
        Menu {
            Picker("조성", selection: Binding(get: { session.key }, set: { session.setKey($0) })) {
                ForEach(MajorKey.all) { Text($0.name).tag($0) }
            }
        } label: {
            Text(session.key.name)
        }
        .accessibilityLabel("조성 \(session.key.name)")
    }

    // MARK: 아래(옆) 조작부

    private var panel: some View {
        VStack(spacing: 16) {
            Picker("방식", selection: Binding(get: { session.mode }, set: { session.setMode($0) })) {
                ForEach(Session.Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if session.mode == .test { progressDots }

            VStack(spacing: 6) {
                Text(headline).font(.title2.bold())
                Text(caption).font(.subheadline).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 78)

            controls
        }
    }

    private var progressDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<Level.questionCount, id: \.self) { index in
                Capsule()
                    .fill(index < session.results.count
                          ? (session.results[index] ? Theme.color(0, of: 6) : Theme.wrong)
                          : Color.white.opacity(0.15))
                    .frame(height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(session.results.count)문제 중 \(session.score)개 정답")
    }

    private var headline: String {
        if session.isPlayingCadence { return "기준 화음을 들어 보세요" }
        switch session.phase {
        case .idle:
            switch session.mode {
            case .practice: return session.shown == nil ? "눌러서 소리를 익히세요" : session.prompt
            case .listen: return "듣고 소리 내어 말해 보세요"
            case .test: return "\(Level.questionCount)문제 중 \(Level.passScore)개면 통과"
            }
        case .intro: return "준비하세요"
        case .question: return session.prompt
        case .answered(let picked):
            return session.results.last == true ? "정답!" : "‘\(session.choices[picked].title)’ 아니에요"
        case .revealed: return session.shown.map { session.level.isYesNo ? session.choices[$0].title : session.reveal!.title } ?? ""
        case .finished:
            if session.isPassed { return session.level.next == nil ? "모든 단계를 마쳤어요!" : "통과! 다음 단계로 가 볼까요?" }
            return "\(Level.passScore)개부터 통과예요"
        }
    }

    private var caption: String {
        if session.isPlayingCadence { return "\(session.key.tonic.name) 음이 중심입니다" }
        switch session.phase {
        case .idle:
            switch session.mode {
            case .practice: return session.level.isYesNo ? "예를 누르면 맞는 소리, 아니오를 누르면 다른 소리" : session.level.summary
            case .listen: return "소리가 난 뒤 잠시 후에 답이 나옵니다"
            case .test: return session.level.isTonal ? "기준 화음을 먼저 들려줍니다" : "문제마다 시작음이 바뀝니다"
            }
        case .question:
            return session.mode == .test ? "\(session.results.count + 1)번째 문제 · 레코드판에서 고르세요" : "답을 떠올려 보세요"
        case .answered:
            return session.results.last == true ? " " : "다른 보기를 눌러 소리를 비교해 보세요"
        case .finished:
            return session.missed.isEmpty ? "모두 맞혔어요" : "놓친 소리: " + session.missed.joined(separator: ", ")
        case .intro, .revealed: return " "
        }
    }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 12) {
            if session.level.isTonal && session.phase != .intro && !(session.mode == .listen && session.phase != .idle) {
                Button { session.playReference() } label: {
                    Label("기준 화음", systemImage: "tuningfork").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            primary
        }
        .controlSize(.large)
        .fontWeight(.semibold)
        .frame(minHeight: 52)
    }

    @ViewBuilder
    private var primary: some View {
        switch (session.mode, session.phase) {
        case (.practice, _):
            wideButton("테스트로", "checkmark.circle") { session.setMode(.test) }
        case (_, .idle):
            wideButton("시작", "play.fill") { session.start() }
        case (.listen, _), (_, .intro):
            wideButton("멈춤", "stop.fill") { session.reset() }
        case (_, .question):
            wideButton("다시 듣기", "arrow.counterclockwise") { session.replay() }
        case (_, .answered):
            wideButton(session.isLastQuestion ? "결과 보기" : "다음", "arrow.right") { session.next() }
        case (_, .finished):
            if session.isPassed, let next = session.level.next {
                wideButton("\(next.id)단계로", "arrow.right") { openNext(next) }
            } else {
                wideButton("다시 도전", "arrow.counterclockwise") { session.start() }
            }
        default:
            EmptyView()
        }
    }

    private func wideButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
    }
}
