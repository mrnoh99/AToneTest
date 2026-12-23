import SwiftUI

@main
struct AToneTestApp: App {
    @State private var store = ProgressStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(store)
                .preferredColorScheme(.dark)
                .fontDesign(.rounded)
        }
    }
}
