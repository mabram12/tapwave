import SwiftUI

@main
struct TapwaveApp: App {
    @StateObject private var progress = ProgressStore()
    @StateObject private var store = SkinStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(progress)
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .task { await store.load() }
        }
    }
}
