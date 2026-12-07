import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case chats
    case profile
    case settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .chats: return "Чаты"
        case .profile: return "Профиль"
        case .settings: return "Настройки"
        }
    }

    var symbol: String {
        switch self {
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .profile: return "person.crop.circle.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct AppShell: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                RegularAppShell()
            } else {
                CompactAppShell()
            }
        }
        .tint(AppTheme(colorScheme: colorScheme).accent)
    }
}

private struct CompactAppShell: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            TabRootView { ChatsView() }
                .tabItem { Label(AppTab.chats.title, systemImage: AppTab.chats.symbol) }
                .tag(AppTab.chats)

            TabRootView { ProfileView() }
                .tabItem { Label(AppTab.profile.title, systemImage: AppTab.profile.symbol) }
                .tag(AppTab.profile)

            TabRootView { SettingsView() }
                .tabItem { Label(AppTab.settings.title, systemImage: AppTab.settings.symbol) }
                .tag(AppTab.settings)
        }
    }
}

private struct TabRootView<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        NavigationView {
            content
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}

private struct RegularAppShell: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationView {
            SidebarView()
            TabDestination(tab: store.selectedTab)
        }
        .navigationViewStyle(DoubleColumnNavigationViewStyle())
    }
}

private struct SidebarView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = AppTheme(colorScheme: colorScheme)
        List {
            Section("AraChat") {
                ForEach(AppTab.allCases) { tab in
                    Button {
                        store.selectedTab = tab
                    } label: {
                        Label(tab.title, systemImage: tab.symbol)
                            .foregroundColor(store.selectedTab == tab ? theme.accent : theme.text)
                    }
                    .accessibilityLabel(tab.title)
                    .accessibilityAddTraits(store.selectedTab == tab ? .isSelected : [])
                }
            }
        }
        .listStyle(SidebarListStyle())
        .navigationTitle("AraChat")
    }
}

private struct TabDestination: View {
    let tab: AppTab

    @ViewBuilder
    var body: some View {
        switch tab {
        case .chats: ChatsView()
        case .profile: ProfileView()
        case .settings: SettingsView()
        }
    }
}
