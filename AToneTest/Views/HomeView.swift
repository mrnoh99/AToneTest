import SwiftUI

struct HomeView: View {
    @Environment(ProgressStore.self) private var store
    @State private var path: [Level] = []
    @State private var confirmReset = false

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("AToneTest")
                            .font(.system(size: 42, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.title)
                        Text("듣고 맞히는 귀 훈련 · 소리: \(store.instrument.title) · \(passedCount)/\(Level.all.count)단계 통과")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(Level.Section.allCases) { section in
                        sectionView(section)
                    }
                    credit
                }
                .padding(20)
                .frame(maxWidth: 1000)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    InstrumentMenu(selection: store.instrument) { instrument in
                        store.instrument = instrument
                        Task { await TonePlayer.shared.play([48, 60, 64, 67]) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Toggle("모든 단계 열기", isOn: $store.unlockAll)
                        Button("기록 지우기", systemImage: "trash", role: .destructive) { confirmReset = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("설정")
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .confirmationDialog("모든 단계의 최고 점수를 지울까요?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("기록 지우기", role: .destructive) { store.reset() }
            }
            .navigationDestination(for: Level.self) { level in
                LevelView(level: level, store: store) { path = [$0] }
                    .id(level.id)
            }
        }
        #if DEBUG
        .onAppear {
            let id = UserDefaults.standard.integer(forKey: "demoLevel")
            if path.isEmpty, let level = Level.all.first(where: { $0.id == id }) { path = [level] }
        }
        #endif
    }

    /// CC BY 3.0 이 요구하는 출처 표시
    private var credit: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("피아노: Salamander Grand Piano, Alexander Holm (음높이와 길이를 고쳐 사용)")
            Text("바이올린 · 클라리넷 · 오르간 · 하프: VSCO 2 CE, VCSL, Versilian Studios (CC0)")
            HStack(spacing: 16) {
                Link("피아노 원본", destination: URL(string: "https://archive.org/details/SalamanderGrandPianoV3")!)
                Link("CC BY 3.0", destination: URL(string: "https://creativecommons.org/licenses/by/3.0/")!)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private var passedCount: Int { Level.all.filter(store.isPassed).count }

    private func sectionView(_ section: Level.Section) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(section.rawValue).font(.title2.bold())
                Text(section.summary).font(.subheadline).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12)], spacing: 12) {
                ForEach(Level.all.filter { $0.section == section }) { level in
                    card(level)
                }
            }
        }
    }

    private func card(_ level: Level) -> some View {
        let unlocked = store.isUnlocked(level)
        let passed = store.isPassed(level)
        let color = Theme.color(for: level.section)
        return Button { path = [level] } label: {
            HStack(spacing: 14) {
                Text("\(level.id)")
                    .font(.title3.bold())
                    .foregroundStyle(passed ? .black : color)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(passed ? color : color.opacity(0.16)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(level.title).font(.headline)
                    Text(level.summary).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if !unlocked {
                    Image(systemName: "lock.fill").foregroundStyle(.secondary)
                } else if let best = store.best[level.id] {
                    Text("\(best)/\(Level.questionCount)")
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(passed ? color : .secondary)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 76)
            .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
            .opacity(unlocked ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityHint(unlocked ? "" : "앞 단계를 통과하면 열립니다")
    }
}
