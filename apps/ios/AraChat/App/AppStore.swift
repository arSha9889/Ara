import SwiftUI

final class AppStore: ObservableObject {
    @Published var selectedTab: AppTab = .chats
    @Published var appearance: AppAppearance

    init() {
        let savedAppearance = UserDefaults.standard.string(forKey: "arachat.appearance.mode")
        appearance = AppAppearance(rawValue: savedAppearance ?? "") ?? .dark
    }

    func selectAppearance(_ appearance: AppAppearance) {
        self.appearance = appearance
        UserDefaults.standard.set(appearance.rawValue, forKey: "arachat.appearance.mode")
    }
}
