import SwiftUI

/// 소리(악기) 고르기.
struct InstrumentMenu: View {
    let selection: Instrument
    let select: (Instrument) -> Void

    var body: some View {
        Menu {
            Picker("소리", selection: Binding(get: { selection }, set: { select($0) })) {
                ForEach(Instrument.allCases) { instrument in
                    Label {
                        Text(instrument.title)
                        if let note = instrument.note { Text(note) }
                    } icon: {
                        Image(systemName: instrument.icon)
                    }
                    .tag(instrument)
                }
            }
        } label: {
            Image(systemName: selection.icon)
        }
        .accessibilityLabel("소리: \(selection.title)")
    }
}
