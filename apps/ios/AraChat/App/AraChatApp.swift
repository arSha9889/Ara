import SwiftUI

@main
struct AraChatApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var sessionManager = SessionManager()
    @StateObject private var callCoordinator = CallCoordinator()

    init() {
        LiquidGlassTabBar.apply()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(sessionManager)
                .environmentObject(callCoordinator)
                .environment(\.locale, store.language.locale)
        }
    }
}
