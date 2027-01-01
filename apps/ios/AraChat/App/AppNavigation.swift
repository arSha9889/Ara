import SwiftUI
import UIKit

enum AppTab: Int, CaseIterable, Identifiable {
    case home
    case chats
    case calls
    case search
    case you

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .chats: return "Чаты"
        case .calls: return "Звонки"
        case .search: return "Поиск"
        case .you: return "Вы"
        }
    }

    var localizedTitle: LocalizedStringKey {
        switch self {
        case .home: return "Home"
        case .chats: return "Chats"
        case .calls: return "Calls"
        case .search: return "Search"
        case .you: return "You"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .calls: return "phone.fill"
        case .search: return "magnifyingglass"
        case .you: return "person.crop.circle.fill"
        }
    }
}

struct AppShell: View {
    @EnvironmentObject private var store: AppStore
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
        .tint(AppTheme(colorScheme: colorScheme, palette: store.palette).accent)
    }
}

extension View {
    @ViewBuilder
    func hidesChatTabBar() -> some View {
        if #available(iOS 16.0, *) {
            toolbar(.hidden, for: .tabBar)
        } else {
            background(LegacyChatTabBarVisibility().frame(width: 0, height: 0))
        }
    }
}

private struct LegacyChatTabBarVisibility: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        private weak var hiddenTabBar: UITabBar?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let tabBar = tabBarController?.tabBar else { return }
            hiddenTabBar = tabBar
            tabBar.isHidden = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            hiddenTabBar?.isHidden = false
            hiddenTabBar = nil
        }
    }
}

private struct CompactAppShell: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            TabRootView { HomeView() }
                .tabItem { Label(AppTab.home.localizedTitle, systemImage: AppTab.home.symbol) }
                .tag(AppTab.home)

            TabRootView { ChatsView() }
                .tabItem { Label(AppTab.chats.localizedTitle, systemImage: AppTab.chats.symbol) }
                .tag(AppTab.chats)

            TabRootView { CallsView() }
                .tabItem { Label(AppTab.calls.localizedTitle, systemImage: AppTab.calls.symbol) }
                .tag(AppTab.calls)

            TabRootView { SearchView() }
                .tabItem { Label(AppTab.search.localizedTitle, systemImage: AppTab.search.symbol) }
                .tag(AppTab.search)

            TabRootView { ProfileView() }
                .tabItem { Label(AppTab.you.localizedTitle, systemImage: AppTab.you.symbol) }
                .tag(AppTab.you)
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
    @State private var selectedChatID: String?
    @State private var foundMessage: RemoteChatMessage?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = AppTheme(colorScheme: colorScheme, palette: store.palette)
        HStack(spacing: 0) {
            IPadNavigationRail()
                .layoutPriority(1)
            Group {
                if store.selectedTab == .chats {
                    IPadChatWorkspace(selectedChatID: Binding(
                        get: { selectedChatID },
                        set: { selectedChatID = $0; foundMessage = nil }
                    ), foundMessage: foundMessage)
                } else {
                    NavigationView {
                        if store.selectedTab == .search {
                            SearchView(onOpen: { result in
                                selectedChatID = result.chat.id
                                foundMessage = result.message
                                store.selectedTab = .chats
                            })
                        } else {
                            TabDestination(tab: store.selectedTab)
                        }
                    }
                    .navigationViewStyle(StackNavigationViewStyle())
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.leading, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvas.ignoresSafeArea())
    }
}

private struct IPadNavigationRail: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = AppTheme(colorScheme: colorScheme, palette: store.palette)
        VStack(spacing: 10) {
            AraChatBrandMark(size: 42)
                .padding(.bottom, 8)

            ForEach(AppTab.allCases) { tab in
                Button {
                    store.selectedTab = tab
                } label: {
                    Image(systemName: tab.symbol)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(store.selectedTab == tab ? theme.accent : theme.textMuted)
                        .frame(width: 48, height: 48)
                        .background {
                            if store.selectedTab == tab {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(theme.accentSubtle)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.localizedTitle)
                .accessibilityAddTraits(store.selectedTab == tab ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .frame(width: 72)
        .frame(maxHeight: .infinity)
        .background(theme.surface)
    }
}

private struct IPadChatWorkspace: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selectedChatID: String?
    var foundMessage: RemoteChatMessage?

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }
    private var selectedChat: RemoteChat? {
        sessionManager.chats.first { $0.id == selectedChatID }
    }

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ChatsView(selection: $selectedChatID)
                    .frame(width: min(max(geometry.size.width * 0.34, 290), 370))
                    .background(theme.surface)

                Group {
                    if let selectedChat {
                        RemoteChatDetailView(chat: selectedChat, foundMessage: foundMessage)
                            .id(selectedChat.id)
                    } else {
                        IPadChatSelectionPlaceholder()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.canvas)
            }
            .background(theme.canvas)
        }
    }
}

private struct IPadChatSelectionPlaceholder: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 34, weight: .regular))
                .foregroundColor(theme.accent)
                .frame(width: 72, height: 72)
                .background(theme.accentSubtle, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .accessibilityHidden(true)
            Text("Select a chat")
                .font(.title2.weight(.semibold))
                .foregroundColor(theme.text)
            Text("Your messages will appear here")
                .font(.subheadline)
                .foregroundColor(theme.textMuted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct TabDestination: View {
    let tab: AppTab

    @ViewBuilder
    var body: some View {
        switch tab {
        case .home: HomeView()
        case .chats: IPadChatWorkspace(selectedChatID: .constant(nil))
        case .calls: CallsView()
        case .search: SearchView()
        case .you: ProfileView()
        }
    }
}
