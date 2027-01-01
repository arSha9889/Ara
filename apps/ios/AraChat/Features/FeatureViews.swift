import SwiftUI
import AVFoundation
import AVKit
import ImageIO
import PhotosUI
import QuickLook
import UIKit
import UniformTypeIdentifiers

struct RootView: View {
    @AppStorage("arachat.onboarding.completed") private var hasCompletedOnboarding = false
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var sessionManager: SessionManager
    @EnvironmentObject private var callCoordinator: CallCoordinator
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        Group {
            if !hasCompletedOnboarding {
                OnboardingView {
                    withAnimation(.easeInOut(duration: 0.28)) {
                        hasCompletedOnboarding = true
                    }
                }
            } else {
                switch sessionManager.state {
                case .restoring:
                    SessionRestoringView()
                case .anonymous:
                    AuthenticationGate()
                case .authenticated:
                    AppShell()
                }
            }
        }
        .preferredColorScheme(store.appearance.colorScheme)
        .environment(\.locale, store.language.locale)
        .onAppear { callCoordinator.connect(to: sessionManager) }
        .overlay {
            if callCoordinator.callID != nil || callCoordinator.errorMessage != nil {
                ActiveCallOverlay(coordinator: callCoordinator)
            }
        }
        .environment(\.appPalette, store.palette)
        .tint(theme.accent)
        .task {
            await sessionManager.bootstrap()
        }
    }
}

private struct OnboardingView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let finish: () -> Void

    @EnvironmentObject private var store: AppStore
    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [theme.canvas, theme.canvasMuted, theme.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(theme.accent.opacity(0.16))
                .frame(width: 360, height: 360)
                .offset(x: 146, y: -286)
                .accessibilityHidden(true)

            Circle()
                .fill(theme.accent.opacity(0.08))
                .frame(width: 240, height: 240)
                .offset(x: -158, y: 294)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text("ARACHAT")
                    .font(.caption.weight(.bold))
                    .tracking(1.5)
                    .foregroundColor(theme.textMuted)
                    .padding(.top, 20)

                Spacer()

                ZStack {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(theme.accentSubtle)
                        .frame(width: 136, height: 136)
                        .rotationEffect(.degrees(-10))
                    AraChatBrandMark(size: 112)
                        .accessibilityHidden(true)
                }
                .padding(.bottom, 32)

                Text("Closer to the people who matter.")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundColor(theme.text)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Private conversations and groups in one calm space.")
                    .font(.title3)
                    .foregroundColor(theme.textMuted)
                    .padding(.top, 14)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                VStack(spacing: 14) {
                    Button(action: finish) {
                        Text("Continue")
                            .frame(maxWidth: .infinity, minHeight: 54)
                    }
                    .buttonStyle(FilledActionButtonStyle())
                    .accessibilityHint("Открывает вход в AraChat")

                    Text("Sign in to sync chats and messages.")
                        .font(.footnote)
                        .foregroundColor(theme.textFaint)
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, 18)
            }
            .padding(.horizontal, 24)
        }
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }
}

private struct SessionRestoringView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(theme.accent)
            Text("Restore session")
                .font(.subheadline)
                .foregroundColor(theme.textMuted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
    }
}

private struct AuthenticationGate: View {
    var body: some View {
        NavigationView {
            AuthenticationWelcomeView()
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}

private struct AuthenticationWelcomeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()

            AraChatBrandMark(size: 80)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                Text("Welcome to AraChat")
                    .font(.largeTitle.weight(.bold))
                    .foregroundColor(theme.text)
                Text("Создайте аккаунт, чтобы начать общаться, или войдите в существующий.")
                    .font(.body)
                    .foregroundColor(theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            VStack(spacing: 12) {
                NavigationLink(destination: RegistrationView()) {
                    Text("Create account")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(FilledActionButtonStyle())

                NavigationLink(destination: LoginView()) {
                    Text("Sign in")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(OutlinedActionButtonStyle())
            }

            Text("Для регистрации понадобится доступ к указанному e-mail.")
                .font(.footnote)
                .foregroundColor(theme.textFaint)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(20)
        .background(theme.canvas.ignoresSafeArea())
        .navigationBarHidden(true)
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Your space")
                        .font(.largeTitle.weight(.bold))
                        .foregroundColor(theme.text)
                    Text("Conversations and people that matter.")
                        .font(.subheadline)
                        .foregroundColor(theme.textMuted)
                }
                .padding(.top, 12)

                Button {
                    store.selectedTab = .chats
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.title2)
                            .foregroundColor(theme.onAccent)
                            .frame(width: 48, height: 48)
                            .background(Circle().fill(theme.accent))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Go to chats")
                                .font(.headline)
                                .foregroundColor(theme.text)
                            Text("Private chats and groups")
                                .font(.subheadline)
                                .foregroundColor(theme.textMuted)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .foregroundColor(theme.accent)
                    }
                    .padding(16)
                    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(theme.borderSubtle, lineWidth: 1))
                .accessibilityHint("Открывает список чатов")

                HStack {
                    Text("Недавние")
                        .font(.title3.weight(.bold))
                        .foregroundColor(theme.text)
                    Spacer()
                    Button("Все чаты") { store.selectedTab = .chats }
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(theme.accent)
                        .frame(minHeight: 44)
                }

                if sessionManager.chats.isEmpty {
                    Text(sessionManager.isLoadingChats ? "Загружаем чаты…" : "Здесь появятся ваши недавние разговоры.")
                        .font(.subheadline)
                        .foregroundColor(theme.textMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                        .background(theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(sessionManager.chats.prefix(4))) { chat in
                            NavigationLink(destination: RemoteChatDetailView(chat: chat)) {
                                RemoteChatRow(chat: chat, currentUserID: sessionManager.currentSession?.user.id ?? "")
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .contentShape(Rectangle())
                            }
                            if chat.id != sessionManager.chats.prefix(4).last?.id {
                                Divider().padding(.leading, 82)
                            }
                        }
                    }
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(theme.borderSubtle, lineWidth: 1))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("Home")
        .navigationBarTitleDisplayMode(.large)
    }
}

struct CallsView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @EnvironmentObject private var callCoordinator: CallCoordinator
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        Group {
            if sessionManager.isLoadingCallHistory && sessionManager.callHistory.isEmpty {
                ProgressView("Загружаем звонки…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = sessionManager.callHistoryErrorMessage, sessionManager.callHistory.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "phone.down").font(.largeTitle).foregroundColor(theme.textMuted)
                    Text("История звонков недоступна").font(.headline).foregroundColor(theme.text)
                    Text(error).font(.subheadline).foregroundColor(theme.textMuted).multilineTextAlignment(.center)
                    Button("Повторить") { Task { await sessionManager.loadCallHistory() } }
                        .frame(minHeight: 44)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if sessionManager.callHistory.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 38, weight: .medium))
                        .foregroundColor(theme.accent)
                        .accessibilityHidden(true)
                    Text("Звонки")
                        .font(.title2.weight(.bold))
                        .foregroundColor(theme.text)
                    Text("История звонков пока пуста.")
                        .font(.subheadline)
                        .foregroundColor(theme.textMuted)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(sessionManager.callHistory) { call in
                    HStack(spacing: 12) {
                        ProfileAvatarView(
                            avatarType: call.peer.avatarType,
                            avatarReference: call.peer.avatarReference,
                            name: call.peer.displayName,
                            size: 46
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            Text(call.peer.displayName)
                                .font(.body.weight(.semibold))
                                .foregroundColor(theme.text)
                            Text(call.historyDescription(language: store.language))
                                .font(.subheadline)
                                .foregroundColor(theme.textMuted)
                        }
                        Spacer(minLength: 8)
                        Text(call.startedAt.callDateLabel)
                            .font(.caption)
                            .foregroundColor(theme.textFaint)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 5)
                    .listRowBackground(theme.surface)
                }
                .listStyle(PlainListStyle())
                .refreshable { await sessionManager.loadCallHistory() }
            }
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("Calls")
        .task { await sessionManager.loadCallHistory() }
        .onChange(of: callCoordinator.callID) { value in
            if value == nil { Task { await sessionManager.loadCallHistory() } }
        }
    }
}

private extension CallHistoryItem {
    func historyDescription(language: AppLanguage) -> String {
        let direction = AppLocalization.string(self.direction == "outgoing" ? "Исходящий" : "Входящий", language: language)
        let type = AppLocalization.string(callType == "video" ? "Видеозвонок" : "Аудиозвонок", language: language)
        let result: String
        switch outcome {
        case "completed": result = durationSeconds.map { " · \($0 / 60):\(String(format: "%02d", $0 % 60))" } ?? ""
        case "cancelled": result = " · " + AppLocalization.string("Отменён", language: language)
        case "rejected": result = " · " + AppLocalization.string("Пропущен или отклонён", language: language)
        case "busy": result = " · " + AppLocalization.string("Занято", language: language)
        default: result = " · " + AppLocalization.string("Не состоялся", language: language)
        }
        return "\(direction) · \(type)\(result)"
    }
}

private extension String {
    var callDateLabel: String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = parser.date(from: self) ?? ISO8601DateFormatter().date(from: self)
        guard let date else { return "" }
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct ChatSearchDestination {
    let chat: RemoteChat
    var message: RemoteChatMessage?
}

struct SearchView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    var peopleOnly = false
    var onOpen: ((ChatSearchDestination) -> Void)?
    @State private var query = ""
    @State private var people: [RemoteSearchPerson] = []
    @State private var messages: [RemoteChatMessage] = []
    @State private var completedQuery: String?
    @State private var searchErrors: [String] = []
    @State private var openError: String?
    @State private var isOpening = false
    @State private var destination: ChatSearchDestination?
    @State private var retry = 0
    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }
    private var normalizedQuery: String {
        String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
    }

    private var results: [RemoteChat] {
        guard !normalizedQuery.isEmpty else { return [] }
        let userID = sessionManager.currentSession?.user.id ?? ""
        return sessionManager.chats.filter {
            $0.displayTitle.localizedCaseInsensitiveContains(normalizedQuery) ||
            $0.previewText(currentUserID: userID).localizedCaseInsensitiveContains(normalizedQuery)
        }
    }

    var body: some View {
        List {
            if normalizedQuery.isEmpty {
                Section {
                    Label(peopleOnly ? "Введите имя, имя пользователя или AraChat ID." : "Найдите человека, чат или сообщение.", systemImage: "magnifyingglass")
                        .font(.subheadline)
                        .foregroundColor(theme.textMuted)
                        .padding(.vertical, 8)
                }
            } else {
                if isOpening { ProgressView("Открываем чат…") }
                if let openError { Text(openError).foregroundColor(theme.textMuted) }

                if !peopleOnly && !results.isEmpty {
                    Section("Чаты") {
                        ForEach(results) { chat in
                            RemoteChatListItem(chat: chat, onSelect: { open(.init(chat: chat)) })
                        }
                    }
                }
                if completedQuery != normalizedQuery {
                    ProgressView("Ищем…")
                } else {
                    if !people.isEmpty {
                        Section("Люди") {
                            ForEach(people) { person in
                                Button { resolve(userID: person.id) } label: {
                                    HStack(spacing: 12) {
                                        AvatarView(symbol: "person.fill", name: person.name, size: 40)
                                            .accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(person.name).foregroundColor(theme.text)
                                            Text(person.handle).font(.caption).foregroundColor(theme.textMuted)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .frame(minHeight: 48)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !messages.isEmpty {
                        Section("Сообщения") {
                            ForEach(messages) { message in
                                Button { resolve(message: message) } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(sessionManager.chats.first { $0.id == message.chatID }?.displayTitle ?? message.author?.displayName ?? "Сообщение")
                                            .font(.caption.weight(.semibold)).foregroundColor(theme.textMuted)
                                        Text(message.displayText).lineLimit(2).foregroundColor(theme.text)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !searchErrors.isEmpty {
                        Section {
                            ForEach(searchErrors, id: \.self) { Text($0).foregroundColor(theme.textMuted) }
                            Button("Повторить поиск") { retry += 1 }
                                .frame(minHeight: 44)
                        }
                    } else if people.isEmpty && messages.isEmpty && (peopleOnly || results.isEmpty) {
                        RemoteChatEmptyRow(isSearching: true)
                    }
                }
            }
        }
        .disabled(isOpening)
        .listStyle(PlainListStyle())
        .background(theme.canvas)
        .navigationTitle(peopleOnly ? "Новый чат" : "Поиск")
        .searchable(text: $query, prompt: peopleOnly ? "Имя или @username" : "Люди, чаты, сообщения")
        .toolbar {
            ToolbarItemGroup(placement: .cancellationAction) {
                Button("Закрыть") { dismiss() }
                    .opacity(peopleOnly ? 1 : 0)
                    .disabled(!peopleOnly)
            }
        }
        .background {
            NavigationLink(isActive: Binding(get: { destination != nil }, set: { if !$0 { destination = nil } })) {
                if let destination {
                    RemoteChatDetailView(chat: destination.chat, foundMessage: destination.message)
                }
            } label: { EmptyView() }
        }
        .task(id: "\(retry):\(normalizedQuery)") { await search(normalizedQuery) }
    }

    private func search(_ value: String) async {
        completedQuery = nil
        searchErrors = []
        openError = nil
        guard !value.isEmpty else { return }
        var foundPeople: [RemoteSearchPerson] = []
        var foundMessages: [RemoteChatMessage] = []
        var errors: [String] = []
        do {
            try await Task.sleep(nanoseconds: 300_000_000)
            let handle = value.hasPrefix("@") ? String(value.dropFirst()) : value
            if !handle.isEmpty { foundPeople = try await sessionManager.searchPeople(handle) }
        } catch is CancellationError { return }
        catch { errors.append("Не удалось найти людей. \(sessionManager.userMessage(for: error))") }
        if !peopleOnly && !Task.isCancelled {
            do { foundMessages = try await sessionManager.searchMessages(value) }
            catch is CancellationError { return }
            catch {
                errors.append((error as? APIError)?.statusCode == 404
                              ? "Поиск по истории пока недоступен на сервере."
                              : "Не удалось найти сообщения. \(sessionManager.userMessage(for: error))")
            }
        }
        guard !Task.isCancelled, value == normalizedQuery else { return }
        people = foundPeople
        messages = foundMessages
        searchErrors = errors
        completedQuery = value
    }

    private func resolve(userID: UUID? = nil, message: RemoteChatMessage? = nil) {
        guard !isOpening else { return }
        isOpening = true
        openError = nil
        Task {
            defer { isOpening = false }
            do {
                let chat = try await sessionManager.openSearchChat(userID: userID, chatID: message?.chatID)
                open(.init(chat: chat, message: message))
            } catch is CancellationError { }
            catch { openError = sessionManager.userMessage(for: error) }
        }
    }

    private func open(_ result: ChatSearchDestination) {
        if let onOpen { onOpen(result) } else { destination = result }
    }
}

private enum ChatFilter: String, CaseIterable, Identifiable {
    case all = "Все"
    case unread = "Непрочитанные"
    case personal = "Личные"
    case groups = "Группы"
    case channels = "Каналы"

    var id: String { rawValue }
    var title: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

struct ChatsView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    private let selection: Binding<String?>?
    @State private var query = ""
    @State private var filter: ChatFilter = .all
    @State private var showsNewChat = false
    @State private var newChat: RemoteChat?
    @State private var channelLoadError: String?

    init(selection: Binding<String?>? = nil) {
        self.selection = selection
    }

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    private var visibleRemoteChats: [RemoteChat] {
        let currentUserID = sessionManager.currentSession?.user.id ?? ""

        let sourceChats = filter == .channels ? sessionManager.publicChannels : sessionManager.chats
        return sourceChats.filter { chat in
            let filterMatches: Bool
            switch filter {
            case .all:
                filterMatches = true
            case .unread:
                filterMatches = chat.unreadCount > 0
            case .personal:
                filterMatches = chat.type == "direct" || chat.type == "saved"
            case .groups:
                filterMatches = chat.type == "group"
            case .channels:
                filterMatches = chat.type == "branch"
            }

            let searchMatches = query.isEmpty ||
                chat.displayTitle.localizedCaseInsensitiveContains(query) ||
                chat.previewText(currentUserID: currentUserID).localizedCaseInsensitiveContains(query)
            return filterMatches && searchMatches
        }
    }

    @ViewBuilder
    private var remoteChatSections: some View {
        if sessionManager.currentSession?.user.legalDocumentsCurrent == false {
            Section {
                LegalDocumentsNoticeRow()
            }
            .listRowBackground(theme.canvas)
        } else if filter == .channels && sessionManager.isLoadingPublicChannels && visibleRemoteChats.isEmpty {
            Section {
                ProgressView("Загружаем каналы…").frame(maxWidth: .infinity, minHeight: 56)
            }
            .listRowBackground(theme.canvas)
        } else if filter != .channels && sessionManager.isLoadingChats && sessionManager.chats.isEmpty {
            Section {
                RemoteChatLoadingRow()
            }
            .listRowBackground(theme.canvas)
        } else if filter != .channels, let errorMessage = sessionManager.chatsErrorMessage, sessionManager.chats.isEmpty {
            Section {
                RemoteChatErrorRow(message: errorMessage) {
                    Task { await sessionManager.loadChats() }
                }
            }
            .listRowBackground(theme.canvas)
        } else {
            if visibleRemoteChats.isEmpty && !(filter == .channels && sessionManager.isLoadingPublicChannels) {
                Section {
                    RemoteChatEmptyRow(isSearching: !query.isEmpty || filter != .all)
                }
                .listRowBackground(theme.canvas)
            } else {
                Section("Сообщения") {
                    ForEach(visibleRemoteChats) { chat in
                        if let selection {
                            RemoteChatListItem(
                                chat: chat,
                                isSelected: selection.wrappedValue == chat.id,
                                onSelect: { selection.wrappedValue = chat.id }
                            )
                            .listRowBackground(theme.surface)
                            .listRowSeparator(.hidden)
                        } else {
                            RemoteChatListItem(chat: chat)
                                .listRowBackground(theme.surface)
                                .listRowSeparator(.hidden)
                        }
                    }
                }
            }

            if let errorMessage = sessionManager.chatsErrorMessage {
                Section {
                    RemoteChatErrorRow(message: errorMessage) {
                        Task { await sessionManager.loadChats() }
                    }
                }
                .listRowBackground(theme.canvas)
            }
            if filter == .channels && channelLoadError != nil {
                Section {
                    Text(channelLoadError ?? "")
                        .font(.footnote)
                        .foregroundColor(theme.textMuted)
                    Button("Повторить") {
                        Task {
                            channelLoadError = nil
                            do { try await sessionManager.loadPublicChannels() }
                            catch { channelLoadError = sessionManager.userMessage(for: error) }
                        }
                    }.frame(minHeight: 44)
                }
                .listRowBackground(theme.canvas)
            }
        }
    }

    var body: some View {
        List {
            if selection != nil {
                Section {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Чаты").font(.title2.weight(.bold)).foregroundColor(theme.text)
                            Text("Личные разговоры и группы").font(.caption).foregroundColor(theme.textMuted)
                        }
                        Spacer(minLength: 0)
                        newChatButton
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                    .listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 14))
                    .listRowBackground(theme.surface)
                }
            }

            Section {
                ChatFolderPicker(selection: $filter, filters: ChatFilter.allCases)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(theme.canvas)
            }

            remoteChatSections
        }
        .listStyle(PlainListStyle())
        .background(theme.canvas)
        .navigationTitle(selection == nil ? "Чаты" : "")
        .searchable(text: $query, prompt: "Поиск в AraChat")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 4) {
                    if selection == nil { newChatButton }

                    Button {
                        Task { await sessionManager.loadChats() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .disabled(sessionManager.isLoadingChats)
                    .accessibilityLabel("Обновить чаты")
                }
            }
        }
        .refreshable {
            await sessionManager.loadChats()
        }
        .task(id: sessionManager.currentSession?.accessToken) {
            await sessionManager.loadChats()
        }
        .task(id: filter) {
            guard filter == .channels else { return }
            do { try await sessionManager.loadPublicChannels() }
            catch is CancellationError { }
            catch { channelLoadError = sessionManager.userMessage(for: error) }
        }
        .sheet(isPresented: $showsNewChat, onDismiss: openNewChat) {
            NavigationView {
                SearchView(peopleOnly: true, onOpen: { result in
                    newChat = result.chat
                    showsNewChat = false
                })
            }
            .navigationViewStyle(.stack)
        }
        .background {
            if selection == nil {
                NavigationLink(isActive: Binding(get: { newChat != nil && !showsNewChat }, set: { if !$0 && !showsNewChat { newChat = nil } })) {
                    if let newChat { RemoteChatDetailView(chat: newChat) }
                } label: { EmptyView() }
            }
        }
    }

    private var newChatButton: some View {
        Button { showsNewChat = true } label: {
            Image(systemName: "square.and.pencil").frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Новый чат")
    }

    private func openNewChat() {
        guard let newChat else { return }
        filter = .all
        query = ""
        if let selection {
            selection.wrappedValue = newChat.id
            self.newChat = nil
        }
    }
}

private struct ChatFolderPicker: View {
    @Binding var selection: ChatFilter
    let filters: [ChatFilter]

    private var folders: some View {
        HStack(spacing: 8) {
            ForEach(filters) { filter in
                ChatFolderChip(filter: filter, selection: $selection)
            }
        }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 8) {
                    folders
                }
            } else {
                folders
            }
        }
        .accessibilityLabel("Папки чатов")
    }
}

private struct ChatFolderChip: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let filter: ChatFilter
    @Binding var selection: ChatFilter

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }
    private var isSelected: Bool { selection == filter }

    var body: some View {
        Button {
            selection = filter
        } label: {
            if isSelected {
                Text(filter.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(theme.onAccent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule().fill(theme.accent))
            } else {
                Text(filter.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(theme.textMuted)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .liquidGlass(cornerRadius: 18)
            }
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct RemoteChatListItem: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    let chat: RemoteChat
    var isSelected = false
    var onSelect: (() -> Void)?
    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        Group {
            if let onSelect {
                Button(action: onSelect) {
                    RemoteChatRow(
                        chat: chat,
                        currentUserID: sessionManager.currentSession?.user.id ?? ""
                    )
                    .padding(.horizontal, 8)
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(theme.accentSubtle.opacity(0.65))
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            } else {
                NavigationLink(destination: RemoteChatDetailView(chat: chat)) {
                    RemoteChatRow(
                        chat: chat,
                        currentUserID: sessionManager.currentSession?.user.id ?? ""
                    )
                }
            }
        }
    }
}

private struct RemoteChatRow: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    let chat: RemoteChat
    let currentUserID: String

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(
                symbol: chat.symbol,
                name: chat.displayTitle,
                size: 56,
                isOnline: chat.isOnline
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Text(chat.displayTitle)
                        .font(.headline)
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                    if chat.isOfficialAccount {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundColor(theme.accent)
                            .accessibilityLabel("Официальный аккаунт")
                    }
                    if !chat.notificationsEnabled {
                        Image(systemName: "bell.slash.fill")
                            .font(.caption)
                            .foregroundColor(theme.textFaint)
                            .accessibilityLabel("Уведомления выключены")
                    }
                    Spacer(minLength: 8)
                    if !chat.updatedTimeLabel().isEmpty {
                        Text(chat.updatedTimeLabel())
                            .font(.caption)
                            .foregroundColor(chat.unreadCount > 0 ? theme.accent : theme.textFaint)
                    }
                }

                HStack(spacing: 6) {
                    Text(chat.previewText(currentUserID: currentUserID))
                        .font(.subheadline)
                        .foregroundColor(theme.textMuted)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if chat.unreadCount > 0 {
                        Text("\(chat.unreadCount)")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(theme.onAccent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.accent))
                            .accessibilityLabel("\(chat.unreadCount) непрочитанных")
                    }
                }
                if chat.type == "direct", let peer = chat.peer {
                    Text(peer.presenceLabel(language: store.language))
                        .font(.caption2)
                        .foregroundColor(chat.isOnline ? theme.accent : theme.textFaint)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(chat.displayTitle). \(chat.previewText(currentUserID: currentUserID)). \(chat.unreadCount) непрочитанных")
        .accessibilityHint("Открывает синхронизированный чат")
    }
}

private struct ChatPhotoPicker: UIViewControllerRepresentable {
    let didPick: (Result<ChatAttachmentFile, Error>) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(didPick: didPick) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.filter = .any(of: [.images, .videos])
        configuration.selectionLimit = 1
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let didPick: (Result<ChatAttachmentFile, Error>) -> Void
        init(didPick: @escaping (Result<ChatAttachmentFile, Error>) -> Void) { self.didPick = didPick }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            guard let provider = results.first?.itemProvider else {
                picker.dismiss(animated: true)
                DispatchQueue.main.async { self.didPick(.failure(CancellationError())) }
                return
            }
            picker.dismiss(animated: true)
            let isVideo = provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier)
            let type = isVideo ? UTType.movie : UTType.image
            provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { [didPick] url, error in
                if let error { DispatchQueue.main.async { didPick(.failure(error)) }; return }
                guard let url else { DispatchQueue.main.async { didPick(.failure(ChatAttachmentError.readFailed)) }; return }
                do {
                    let ext = url.pathExtension.isEmpty ? (isVideo ? "mov" : "jpg") : url.pathExtension
                    let temporary = try ChatTemporaryFile(name: "media.\(ext)")
                    try FileManager.default.copyItem(at: url, to: temporary.url)
                    let mime = ChatAttachmentFile.mimeByExtension[ext.lowercased()] ?? (isVideo ? "video/quicktime" : "image/jpeg")
                    let file = ChatAttachmentFile(temporaryFile: temporary, mimeType: mime,
                                                  size: try ChatAttachmentFile.checkedSize(of: temporary.url),
                                                  kind: isVideo ? .video : .photo, duration: nil)
                    DispatchQueue.main.async { didPick(.success(file)) }
                } catch { DispatchQueue.main.async { didPick(.failure(error)) } }
            }
        }
    }
}

@MainActor
private final class ChatVoiceRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var elapsed = 0
    private var recorder: AVAudioRecorder?
    private var temporaryFile: ChatTemporaryFile?
    private var timer: Timer?

    func toggle(completion: @escaping (Result<ChatAttachmentFile, Error>) -> Void) {
        if isRecording { stop(completion: completion); return }
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] allowed in
            Task { @MainActor in
                guard let self else { return }
                guard allowed else { completion(.failure(ChatVoiceRecorderError.permissionDenied)); return }
                do {
                    let audio = AVAudioSession.sharedInstance()
                    try audio.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
                    try audio.setActive(true)
                    let file = try ChatTemporaryFile(name: "voice.m4a")
                    let recorder = try AVAudioRecorder(url: file.url, settings: [
                        AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 44_100,
                        AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96_000
                    ])
                    recorder.record()
                    self.temporaryFile = file
                    self.recorder = recorder
                    self.elapsed = 0
                    self.isRecording = true
                    self.timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                        Task { @MainActor in
                            guard let self, self.isRecording else { return }
                            self.elapsed += 1
                            if self.elapsed >= 300 { self.stop(completion: completion) }
                        }
                    }
                } catch { completion(.failure(error)) }
            }
        }
    }

    private func stop(completion: @escaping (Result<ChatAttachmentFile, Error>) -> Void) {
        guard let recorder, let temporaryFile else { return }
        recorder.stop()
        self.recorder = nil
        self.temporaryFile = nil
        timer?.invalidate()
        timer = nil
        isRecording = false
        do { completion(.success(try .voice(temporaryFile, duration: elapsed))) }
        catch { completion(.failure(error)) }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func cancel() {
        recorder?.stop()
        recorder = nil
        temporaryFile = nil
        timer?.invalidate()
        timer = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

private enum ChatVoiceRecorderError: LocalizedError {
    case permissionDenied
    var errorDescription: String? { "Разрешите доступ к микрофону в настройках iPhone или iPad." }
}

struct RemoteChatDetailView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var callCoordinator: CallCoordinator
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var didDismissFoundMessage = false
    @State private var olderMessagesAnchorID: String?
    @State private var replyMessage: RemoteChatMessage?
    @State private var editingMessage: RemoteChatMessage?
    @State private var editDraft = ""
    @State private var messageToDelete: RemoteChatMessage?
    @State private var attachmentDraft: ChatAttachmentDraft?
    @State private var showsPhotoPicker = false
    @State private var showsFilePicker = false
    @State private var showsStickerPicker = false
    @State private var showsChatInfo = false
    @State private var isSendingAttachment = false
    @StateObject private var voiceRecorder = ChatVoiceRecorder()
    let chat: RemoteChat
    var foundMessage: RemoteChatMessage?

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }
    private var currentChat: RemoteChat {
        sessionManager.chats.first { $0.id == chat.id } ?? chat
    }
    private var messages: [RemoteChatMessage] { sessionManager.messages(for: chat.id) }
    private var currentUserID: String { sessionManager.currentSession?.user.id ?? "" }
    private var isLoading: Bool { sessionManager.isLoadingMessages(for: chat.id) }
    private var isLoadingOlder: Bool { sessionManager.isLoadingOlderMessages(for: chat.id) }
    private var canLoadOlder: Bool { sessionManager.canLoadOlderMessages(for: chat.id) }
    private var isSending: Bool { sessionManager.isSendingMessage(to: chat.id) }
    private var usesDesktopLayout: Bool { horizontalSizeClass == .regular }
    private var draft: Binding<String> {
        Binding(get: { sessionManager.draft(for: chat.id) }, set: { sessionManager.setDraft($0, for: chat.id) })
    }
    private var activityLabel: String? {
        sessionManager.activity(for: chat.id)?.label(language: store.language)
    }

    var body: some View {
        VStack(spacing: 0) {
            if usesDesktopLayout {
                iPadChatHeader
            }
            if let activityLabel {
                HStack(spacing: 7) {
                    ProgressView().controlSize(.mini).tint(theme.accent)
                    Text(activityLabel).font(.caption).foregroundColor(theme.accent)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(theme.accentSubtle)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(activityLabel)
            }
            if let foundMessage, !didDismissFoundMessage {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Найденное сообщение").font(.caption.weight(.semibold)).foregroundColor(theme.accent)
                        Text((messages.first { $0.id == foundMessage.id } ?? foundMessage).displayText)
                            .font(.subheadline).foregroundColor(theme.text).textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button { didDismissFoundMessage = true } label: {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Скрыть найденное сообщение")
                }
                .padding(.leading, 16)
                .background(theme.surfaceRaised)
            }
            messageContent

            if let sendError = sessionManager.sendError(for: chat.id) {
                RemoteSendErrorBanner(message: sendError) {
                    sessionManager.clearSendError(for: chat.id)
                }
            }

            if let replyMessage {
                HStack(spacing: 8) {
                    Image(systemName: "arrowshape.turn.up.left.fill")
                        .foregroundColor(theme.accent)
                    Text("Ответ на: \(replyMessage.displayText)")
                        .lineLimit(1)
                        .font(.footnote)
                        .foregroundColor(theme.textMuted)
                    Spacer()
                    Button {
                        self.replyMessage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .frame(width: 36, height: 36)
                    }
                    .accessibilityLabel("Отменить ответ")
                }
                .padding(.horizontal, 16)
                .background(theme.surfaceRaised)
            }

            if let attachmentDraft { attachmentConfirmation(attachmentDraft) }

            RemoteMessageComposer(text: draft, isSending: isSending, attachmentBusy: isSendingAttachment,
                                  isRecording: voiceRecorder.isRecording, recordingSeconds: voiceRecorder.elapsed,
                                  attachPhotos: { showsPhotoPicker = true }, attachFiles: { showsFilePicker = true },
                                  stickers: { showsStickerPicker = true }, recordVoice: recordVoice) {
                let submittedDraft = draft.wrappedValue
                Task {
                    let didSend = await sessionManager.sendPlainTextMessage(
                        submittedDraft,
                        to: chat.id,
                        replyingTo: replyMessage?.id
                    )
                    if didSend {
                        if draft.wrappedValue == submittedDraft { draft.wrappedValue = "" }
                        replyMessage = nil
                    }
                }
            }
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .hidesChatTabBar()
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if !usesDesktopLayout {
                    if currentChat.type == "direct" {
                        Button {
                            callCoordinator.start(chat: currentChat)
                        } label: {
                            Image(systemName: "phone.fill")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .disabled(callCoordinator.callID != nil)
                        .accessibilityLabel("Позвонить")
                    }
                    Button {
                        Task { await sessionManager.loadMessages(chatID: chat.id) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .disabled(isLoading)
                    .accessibilityLabel("Обновить сообщения")
                }
            }
            if !usesDesktopLayout {
                ToolbarItem(placement: .principal) {
                    Button {
                        showsChatInfo = true
                    } label: {
                        VStack(spacing: 1) {
                            Text(currentChat.displayTitle)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Text(chatPresenceLabel)
                                .font(.caption2)
                                .foregroundColor(currentChat.isOnline ? theme.accent : theme.textMuted)
                                .lineLimit(1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(currentChat.displayTitle). \(chatPresenceLabel)")
                    .accessibilityHint("Открывает профиль собеседника или информацию о чате")
                }
            }
        }
        .sheet(isPresented: $showsPhotoPicker) {
            ChatPhotoPicker { result in
                showsPhotoPicker = false
                switch result {
                case .success(let file): attachmentDraft = ChatAttachmentDraft(content: .file(file))
                case .failure(let error as CancellationError): _ = error
                case .failure(let error): sessionManager.setAttachmentError(error.localizedDescription, for: chat.id)
                }
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showsFilePicker,
                      allowedContentTypes: [.pdf, .plainText, .audio, .movie, .image],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task {
                    do { attachmentDraft = ChatAttachmentDraft(content: .file(try await ChatAttachmentFile.importDocument(url))) }
                    catch { sessionManager.setAttachmentError(error.localizedDescription, for: chat.id) }
                }
            case .failure(let error): sessionManager.setAttachmentError(error.localizedDescription, for: chat.id)
            }
        }
        .sheet(isPresented: $showsStickerPicker) {
            NavigationView {
                StickerPickerView { sticker in
                    attachmentDraft = ChatAttachmentDraft(content: .sticker(sticker))
                    showsStickerPicker = false
                }
            }
            .navigationViewStyle(.stack)
        }
        .sheet(isPresented: $showsChatInfo) {
            NavigationView {
                ChatInfoView(chat: currentChat)
            }
            .navigationViewStyle(.stack)
        }
        .task(id: chat.id) {
            sessionManager.setActiveChat(chat.id)
            if chat.type == "direct" {
                sessionManager.sendRealtimeActivity("presence.active", chatID: chat.id)
            }
            await sessionManager.loadMessages(chatID: chat.id)
        }
        .onDisappear {
            sessionManager.sendRealtimeActivity("typing.stopped", chatID: chat.id)
            if voiceRecorder.isRecording {
                sessionManager.sendRealtimeActivity("voice.recording.stopped", chatID: chat.id)
            }
            sessionManager.setActiveChat(nil)
            voiceRecorder.cancel()
        }
        .onChange(of: voiceRecorder.isRecording) { isRecording in
            sessionManager.sendRealtimeActivity(
                isRecording ? "voice.recording" : "voice.recording.stopped",
                chatID: chat.id
            )
        }
        .onChange(of: draft.wrappedValue) { value in
            sessionManager.sendRealtimeActivity(
                value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "typing.stopped" : "typing.started",
                chatID: chat.id
            )
        }
        .alert("Изменить сообщение", isPresented: Binding(
            get: { editingMessage != nil },
            set: { if !$0 { editingMessage = nil } }
        )) {
            TextField("Сообщение", text: $editDraft)
            Button("Сохранить") {
                guard let message = editingMessage else { return }
                Task {
                    if await sessionManager.editTextMessage(editDraft, messageID: message.id, in: chat.id) {
                        editingMessage = nil
                    }
                }
            }
            Button("Отмена", role: .cancel) { editingMessage = nil }
        } message: {
            Text("Изменить можно только свой текст.")
        }
        .confirmationDialog("Удалить сообщение?", isPresented: Binding(
            get: { messageToDelete != nil },
            set: { if !$0 { messageToDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Удалить у всех", role: .destructive) {
                guard let message = messageToDelete else { return }
                Task { _ = await sessionManager.deleteMessage(message.id, in: chat.id) }
                messageToDelete = nil
            }
            Button("Отмена", role: .cancel) { messageToDelete = nil }
        }
    }

    private func recordVoice() {
        voiceRecorder.toggle { result in
            switch result {
            case .success(let file): attachmentDraft = ChatAttachmentDraft(content: .file(file))
            case .failure(let error): sessionManager.setAttachmentError(error.localizedDescription, for: chat.id)
            }
        }
    }

    @ViewBuilder
    private func attachmentConfirmation(_ draft: ChatAttachmentDraft) -> some View {
        HStack(spacing: 10) {
            switch draft.content {
            case .file(let file):
                Image(systemName: file.kind.symbol).foregroundColor(theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.name).lineLimit(1).foregroundColor(theme.text)
                    Text(ByteCountFormatter.string(fromByteCount: Int64(file.size), countStyle: .file))
                        .font(.caption).foregroundColor(theme.textMuted)
                }
            case .sticker(let sticker):
                Image(sticker.assetName).resizable().scaledToFit().frame(width: 38, height: 38)
                Text(sticker.name).lineLimit(1).foregroundColor(theme.text)
            }
            Spacer(minLength: 4)
            Button { attachmentDraft = nil } label: { Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44) }
                .disabled(isSendingAttachment).accessibilityLabel("Убрать вложение")
            Button {
                guard !isSendingAttachment else { return }
                if case let .file(file) = draft.content {
                    sessionManager.sendRealtimeActivity(
                        file.kind == .voice ? "voice.uploading" : "file.uploading",
                        chatID: chat.id,
                        mediaType: file.kind.rawValue
                    )
                }
                isSendingAttachment = true
                Task {
                    let (sent, retained) = await sessionManager.sendAttachment(draft, to: chat.id, replyingTo: replyMessage?.id)
                    isSendingAttachment = false
                    attachmentDraft = sent ? nil : retained
                    if sent { replyMessage = nil }
                }
            } label: {
                if isSendingAttachment { ProgressView().frame(width: 44, height: 44) }
                else { Image(systemName: "arrow.up.circle.fill").font(.title).foregroundColor(theme.accent).frame(width: 44, height: 44) }
            }
            .disabled(isSendingAttachment)
            .accessibilityLabel(isSendingAttachment ? "Отправляем вложение" : "Отправить вложение")
        }
        .padding(.horizontal, 12)
        .background(theme.surfaceRaised)
    }

    private var iPadChatHeader: some View {
        HStack(spacing: 14) {
            Button {
                showsChatInfo = true
            } label: {
                HStack(spacing: 14) {
                    AvatarView(symbol: currentChat.symbol, name: currentChat.displayTitle, size: 46, isOnline: currentChat.isOnline)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(currentChat.displayTitle)
                            .font(.headline)
                            .foregroundColor(theme.text)
                            .lineLimit(1)
                        Text(chatPresenceLabel)
                            .font(.caption)
                            .foregroundColor(currentChat.isOnline ? theme.accent : theme.textMuted)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Открывает профиль собеседника или информацию о чате")
            Spacer(minLength: 10)
            if currentChat.type == "direct" {
                Button {
                    callCoordinator.start(chat: currentChat)
                } label: {
                    Image(systemName: "phone.fill")
                        .frame(width: 44, height: 44)
                        .foregroundColor(theme.accent)
                }
                .disabled(callCoordinator.callID != nil)
                .accessibilityLabel("Позвонить")
            }
            Button {
                Task { await sessionManager.loadMessages(chatID: chat.id) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 44, height: 44)
                    .foregroundColor(theme.textMuted)
            }
            .disabled(isLoading)
            .accessibilityLabel("Обновить сообщения")
        }
        .padding(.horizontal, 22)
        .frame(minHeight: 72)
        .background(theme.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(theme.borderSubtle).frame(height: 1) }
    }

    private var chatPresenceLabel: String {
        guard currentChat.type == "direct", let peer = currentChat.peer else {
            return AppLocalization.string(currentChat.type == "group" ? "Group" : "Private messages", language: store.language)
        }
        return peer.presenceLabel(language: store.language)
    }

    @ViewBuilder
    private var messageContent: some View {
        if isLoading && messages.isEmpty {
            RemoteChatLoadingRow()
        } else if let errorMessage = sessionManager.messageError(for: chat.id), messages.isEmpty {
            RemoteMessageLoadErrorView(message: errorMessage) {
                Task { await sessionManager.loadMessages(chatID: chat.id) }
            }
        } else if messages.isEmpty {
            RemoteMessageEmptyView(name: chat.displayTitle)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if canLoadOlder {
                            RemoteOlderMessagesControl(isLoading: isLoadingOlder) {
                                olderMessagesAnchorID = messages.first?.id
                                Task { await sessionManager.loadOlderMessages(chatID: chat.id) }
                            }
                        }

                        ForEach(messages) { message in
                            RemoteMessageBubble(
                                message: message,
                                isOutgoing: message.senderID == currentUserID,
                                showsSender: chat.type == "group",
                                reply: { replyMessage = message },
                                edit: {
                                    editDraft = message.payload
                                    editingMessage = message
                                },
                                delete: { messageToDelete = message },
                                togglePin: { Task { _ = await sessionManager.togglePin(message.id, in: chat.id) } },
                                react: { emoji in
                                    Task { _ = await sessionManager.toggleReaction(emoji, on: message.id, in: chat.id) }
                                }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }
                .refreshable {
                    await sessionManager.loadMessages(chatID: chat.id)
                }
                .onChange(of: messages.first?.id) { _ in
                    guard let olderMessagesAnchorID else { return }
                    proxy.scrollTo(olderMessagesAnchorID, anchor: .top)
                    self.olderMessagesAnchorID = nil
                }
                .onChange(of: messages.last?.id) { lastID in
                    guard let lastID else { return }
                    let target = foundMessage.flatMap { hit in messages.contains { $0.id == hit.id } ? hit.id : nil }
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(target ?? lastID, anchor: target == nil ? .bottom : .center)
                    }
                }
                .onAppear {
                    if let foundMessage, messages.contains(where: { $0.id == foundMessage.id }) {
                        proxy.scrollTo(foundMessage.id, anchor: .center)
                    }
                }
                .overlay(alignment: .top) {
                    if let errorMessage = sessionManager.messageError(for: chat.id) {
                        RemoteMessageInlineError(message: errorMessage) {
                            Task { await sessionManager.loadMessages(chatID: chat.id) }
                        }
                        .padding(.top, 8)
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }
}

private struct RemoteOlderMessagesControl: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let isLoading: Bool
    let action: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                } else {
                    Image(systemName: "arrow.up")
                }
                Text(isLoading ? "Загружаем сообщения…" : "Загрузить предыдущие сообщения")
                    .font(.footnote.weight(.semibold))
            }
            .foregroundColor(theme.accent)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Capsule().fill(theme.surfaceRaised))
            .overlay(Capsule().stroke(theme.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "Загружаем предыдущие сообщения" : "Загрузить предыдущие сообщения")
    }
}

private struct RemoteMessageBubble: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let message: RemoteChatMessage
    let isOutgoing: Bool
    let showsSender: Bool
    let reply: () -> Void
    let edit: () -> Void
    let delete: () -> Void
    let togglePin: () -> Void
    let react: (String) -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    private var deliverySymbol: String? {
        guard isOutgoing else { return nil }
        switch message.deliveryStatus {
        case "read": return "checkmark.circle.fill"
        case "delivered", "sent": return "checkmark"
        default: return "clock"
        }
    }

    var body: some View {
        HStack {
            if isOutgoing { Spacer(minLength: 48) }

            VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 5) {
                if showsSender, !isOutgoing, let author = message.author?.displayName.trimmedRemoteName {
                    HStack(spacing: 4) {
                        Text(author)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(theme.accent)
                        if message.author?.isOfficial == true {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.caption)
                                .foregroundColor(theme.accent)
                                .accessibilityLabel("Официальный аккаунт")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let reply = message.replyTo {
                    HStack(spacing: 7) {
                        Rectangle()
                            .fill(isOutgoing ? theme.onAccent.opacity(0.58) : theme.accent)
                            .frame(width: 3)
                        Text(reply.displayText)
                            .font(.caption)
                            .lineLimit(2)
                            .foregroundColor(isOutgoing ? theme.onAccent.opacity(0.78) : theme.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if message.deletedAt == nil,
                   ["sticker", "photo", "video", "voice", "file", "video_note"].contains(message.type),
                   message.type == "sticker" || message.mediaURL != nil {
                    ChatRemoteAttachmentView(message: message)
                }

                if !["sticker", "photo", "video", "video_note", "voice", "file"].contains(message.type) {
                    Text(message.displayText)
                        .font(message.deletedAt == nil ? .body : .body.italic())
                        .foregroundColor(message.deletedAt == nil ? (isOutgoing ? theme.onAccent : theme.text) : theme.textMuted)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 4) {
                    if message.editedAt != nil {
                        Text("изменено")
                    }
                    if !message.timeLabel.isEmpty {
                        Text(message.timeLabel)
                    }
                    if let deliverySymbol {
                        Image(systemName: deliverySymbol)
                            .accessibilityHidden(true)
                    }
                }
                .font(.caption2)
                .foregroundColor(isOutgoing ? theme.onAccent.opacity(0.72) : theme.textFaint)

                if !message.reactions.isEmpty {
                    Text(message.reactions.map { "\($0.emoji) \($0.count)" }.joined(separator: "  "))
                        .font(.caption)
                        .foregroundColor(isOutgoing ? theme.onAccent.opacity(0.86) : theme.textMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(isOutgoing ? theme.onAccent.opacity(0.16) : theme.accentSubtle))
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .frame(maxWidth: 340, alignment: isOutgoing ? .trailing : .leading)
            .background(isOutgoing ? theme.accent : theme.surfaceRaised)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isOutgoing ? theme.accent : theme.borderSubtle, lineWidth: 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(isOutgoing ? "Вы" : message.author?.displayName ?? "Собеседник"). \(message.displayText). \(message.timeLabel)")
            .contextMenu {
                if message.deletedAt == nil {
                    Button("Ответить", systemImage: "arrowshape.turn.up.left", action: reply)
                    if isOutgoing && (message.type == "text" || message.type == "emoji") {
                        Button("Изменить", systemImage: "pencil", action: edit)
                        Button("Удалить", systemImage: "trash", role: .destructive, action: delete)
                    }
                    Button(message.isPinned ? "Открепить" : "Закрепить", systemImage: "pin", action: togglePin)
                    Divider()
                    ForEach(["❤️", "👍", "😂", "😮", "🙏"], id: \.self) { emoji in
                        Button(emoji) { react(emoji) }
                    }
                }
            }

            if !isOutgoing { Spacer(minLength: 48) }
        }
    }
}

private struct ChatRemoteAttachmentView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let message: RemoteChatMessage
    @State private var image: UIImage?
    @State private var audioPlayer: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var isLoading = false
    @State private var error: String?
    @State private var presentedFile: ChatTemporaryFile?
    @State private var downloadedPhoto: ChatTemporaryFile?
    @State private var isPresentedVideo = false

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        Group {
            if message.type == "sticker" {
                Image(message.payload).resizable().scaledToFit().frame(maxWidth: 220, maxHeight: 180)
                    .accessibilityLabel(AraSticker.catalog.first { $0.id == message.payload }?.name ?? "Стикер")
            } else if message.type == "photo", let image {
                Button {
                    presentedFile = downloadedPhoto
                    isPresentedVideo = false
                } label: { imageView(image) }
                .buttonStyle(.plain)
                .accessibilityLabel("Открыть фото \(message.mediaName ?? "из чата")")
            } else if message.type == "voice" {
                Button(action: playVoice) {
                    HStack(spacing: 10) {
                        Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        Text(isPlaying ? "Воспроизведение…" : "Голосовое сообщение")
                        if let seconds = message.durationSeconds { Text("\(Int(seconds)) сек.").font(.caption) }
                    }
                    .frame(minHeight: 44)
                    .foregroundColor(message.type == "voice" ? theme.accent : theme.text)
                }
                .disabled(isLoading)
                .accessibilityLabel(isPlaying ? "Остановить голосовое сообщение" : "Воспроизвести голосовое сообщение")
            } else if message.type == "video" || message.type == "video_note" {
                Button(action: downloadVideo) {
                    Label(isLoading ? "Загружаем видео…" : (message.mediaName ?? "Видео"), systemImage: isLoading ? "hourglass" : "play.rectangle.fill")
                        .frame(minHeight: 44)
                }
                .disabled(isLoading)
            } else {
                Button(action: downloadFile) {
                    Label(isLoading ? "Загружаем…" : (message.mediaName ?? "Скачать файл"), systemImage: "doc.downloading")
                        .lineLimit(1).frame(minHeight: 44)
                }
                .disabled(isLoading)
            }
        }
        .foregroundColor(theme.text)
        .task(id: message.id) { if message.type == "photo" { await loadImage() } }
        .sheet(item: $presentedFile) { file in
            ChatAttachmentPreview(file: file, isVideo: isPresentedVideo)
        }
        .alert("Вложение недоступно", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("Повторить") { error = nil; if message.type == "photo" { Task { await loadImage() } } else { downloadAndOpen() } }
            Button("Закрыть", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func imageView(_ value: UIImage) -> some View {
        Image(uiImage: value).resizable().scaledToFit().frame(maxWidth: 260, maxHeight: 220)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func loadImage() async {
        guard image == nil, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let data = try await sessionManager.downloadAttachment(message)
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 1400,
                    kCGImageSourceShouldCacheImmediately: true
                  ] as CFDictionary) else { throw ChatAttachmentError.unavailable }
            image = UIImage(cgImage: thumbnail)
            let file = try ChatTemporaryFile(name: message.mediaName ?? "photo.jpg")
            try data.write(to: file.url, options: .atomic)
            downloadedPhoto = file
        }
        catch { self.error = error.localizedDescription }
    }

    private func playVoice() {
        if isPlaying { audioPlayer?.stop(); isPlaying = false; return }
        guard !isLoading else { return }
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                let data = try await sessionManager.downloadAttachment(message)
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
                let player = try AVAudioPlayer(data: data)
                audioPlayer = player
                player.play()
                isPlaying = true
                try? await Task.sleep(nanoseconds: UInt64(max(1, player.duration) * 1_000_000_000))
                isPlaying = false
            } catch { self.error = error.localizedDescription }
        }
    }

    private func downloadVideo() { downloadAndOpen() }
    private func downloadFile() { downloadAndOpen() }

    private func downloadAndOpen() {
        guard !isLoading else { return }
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                let data = try await sessionManager.downloadAttachment(message)
                let file = try ChatTemporaryFile(name: message.mediaName ?? "attachment")
                try data.write(to: file.url, options: .atomic)
                await MainActor.run {
                    isPresentedVideo = message.type == "video" || message.type == "video_note"
                    presentedFile = file
                }
            } catch { self.error = error.localizedDescription }
        }
    }
}

private struct ChatAttachmentPreview: View {
    @Environment(\.dismiss) private var dismiss
    let file: ChatTemporaryFile
    let isVideo: Bool

    var body: some View {
        NavigationView {
            Group {
                if isVideo {
                    VideoPlayer(player: AVPlayer(url: file.url))
                } else {
                    QuickLookFilePreview(file: file)
                }
            }
            .navigationTitle(isVideo ? "Видео" : file.url.lastPathComponent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .navigationViewStyle(.stack)
    }
}

private struct QuickLookFilePreview: UIViewControllerRepresentable {
    let file: ChatTemporaryFile

    func makeCoordinator() -> Coordinator { Coordinator(file: file) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let file: ChatTemporaryFile
        init(file: ChatTemporaryFile) { self.file = file }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { file.url as NSURL }
    }
}

private struct StickerPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let select: (AraSticker) -> Void
    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 10)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(AraSticker.catalog) { sticker in
                    Button { select(sticker) } label: {
                        VStack(spacing: 6) {
                            Image(sticker.assetName).resizable().scaledToFit().frame(height: 92)
                            Text(sticker.name).font(.caption).lineLimit(2).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, minHeight: 132)
                        .padding(6)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Стикер: \(sticker.name)")
                }
            }
            .padding(16)
        }
        .navigationTitle("Стикеры Ara")
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
    }
}

private struct RemoteMessageComposer: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    @Binding var text: String
    let isSending: Bool
    let attachmentBusy: Bool
    let isRecording: Bool
    let recordingSeconds: Int
    let attachPhotos: () -> Void
    let attachFiles: () -> Void
    let stickers: () -> Void
    let recordVoice: () -> Void
    let send: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }
    private var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button("Фото или видео", systemImage: "photo.on.rectangle", action: attachPhotos)
                Button("Файл", systemImage: "paperclip", action: attachFiles)
                Button("Стикер", systemImage: "face.smiling", action: stickers)
            } label: {
                Image(systemName: "plus.circle.fill").font(.title2).foregroundColor(theme.accent)
                    .frame(width: 44, height: 44)
            }
            .disabled(isSending || attachmentBusy || isRecording)
            .accessibilityLabel("Добавить вложение")

            TextField("Сообщение", text: $text, onCommit: {
                if hasText && !isSending {
                    send()
                }
            })
            .font(.body)
            .foregroundColor(theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .disabled(isRecording)
            .liquidGlass(cornerRadius: 22)
            .accessibilityLabel("Сообщение")
            .onChange(of: text) { _ in
                if text.count > 4_000 {
                    text = String(text.prefix(4_000))
                }
            }

            if hasText && !isRecording {
                Button(action: send) {
                    Group {
                        if isSending { ProgressView().tint(theme.onAccent) }
                        else { Image(systemName: "arrow.up").font(.body.weight(.bold)) }
                    }
                    .foregroundColor(theme.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(theme.accent))
                }
                .disabled(isSending || attachmentBusy || isRecording)
                .accessibilityLabel(isSending ? "Отправляем сообщение" : "Отправить сообщение")
            } else {
                Button(action: recordVoice) {
                    VStack(spacing: 1) {
                        Image(systemName: isRecording ? "stop.circle.fill" : "mic.fill")
                        if isRecording { Text("\(recordingSeconds)с").font(.system(size: 9, weight: .semibold)) }
                    }
                    .foregroundColor(isRecording ? theme.danger : theme.accent)
                    .frame(width: 44, height: 44)
                }
                .disabled(isSending || attachmentBusy)
                .accessibilityLabel(isRecording ? "Остановить запись голосового сообщения" : "Записать голосовое сообщение")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .liquidGlass(cornerRadius: 0, elevated: true)
        .overlay(alignment: .top) {
            Divider().background(theme.divider)
        }
    }
}

private struct RemoteMessageLoadErrorView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let message: String
    let retry: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundColor(theme.danger)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .foregroundColor(theme.text)
                .multilineTextAlignment(.center)
            Button("Повторить", action: retry)
                .buttonStyle(OutlinedActionButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
        .accessibilityElement(children: .combine)
    }
}

private struct RemoteMessageEmptyView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let name: String

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.title2)
                .foregroundColor(theme.accent)
                .accessibilityHidden(true)
            Text("Начните разговор с \(name)")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.text)
            Text("Новое сообщение будет отправлено в AraChat.")
                .font(.footnote)
                .foregroundColor(theme.textMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
        .accessibilityElement(children: .combine)
    }
}

private struct RemoteMessageInlineError: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let message: String
    let retry: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(theme.danger)
                .accessibilityHidden(true)
            Text(message)
                .font(.footnote)
                .foregroundColor(theme.text)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("Повторить", action: retry)
                .font(.footnote.weight(.semibold))
                .foregroundColor(theme.accent)
                .frame(minHeight: 36)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .liquidGlass(cornerRadius: 14, elevated: true)
        .accessibilityElement(children: .combine)
    }
}

private struct RemoteSendErrorBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let message: String
    let dismiss: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundColor(theme.danger)
                .accessibilityHidden(true)
            Text(message)
                .font(.footnote)
                .foregroundColor(theme.text)
            Spacer(minLength: 8)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Закрыть сообщение об ошибке")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(theme.surfaceRaised)
        .overlay(alignment: .top) {
            Divider().background(theme.divider)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RemoteChatLoadingRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(theme.accent)
            Text("Загружаем чаты…")
                .font(.subheadline)
                .foregroundColor(theme.textMuted)
        }
        .frame(maxWidth: .infinity, minHeight: 84)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Загружаем чаты")
    }
}

private struct RemoteChatErrorRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let message: String
    let retry: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundColor(theme.danger)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .foregroundColor(theme.text)
                .multilineTextAlignment(.center)
            Button("Повторить", action: retry)
                .buttonStyle(OutlinedActionButtonStyle())
                .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .accessibilityElement(children: .combine)
    }
}

private struct RemoteChatEmptyRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let isSearching: Bool

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: isSearching ? "magnifyingglass" : "bubble.left.and.bubble.right")
                .font(.title3)
                .foregroundColor(theme.textMuted)
                .accessibilityHidden(true)
            Text(isSearching ? "Ничего не найдено" : "Чатов пока нет")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.text)
            Text(isSearching ? "Попробуйте другое имя или фразу" : "Новые диалоги появятся здесь после синхронизации.")
                .font(.footnote)
                .foregroundColor(theme.textMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
    }
}

private struct LegalDocumentsNoticeRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        Label {
            Text("Примите актуальные документы, чтобы синхронизировать чаты с аккаунтом.")
                .font(.subheadline)
                .foregroundColor(theme.textMuted)
        } icon: {
            Image(systemName: "doc.text.fill")
                .foregroundColor(theme.accent)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

private extension String {
    var trimmedRemoteName: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

struct ProfileView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    @EnvironmentObject private var sessionManager: SessionManager

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        List {
            switch sessionManager.state {
            case .restoring:
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Восстанавливаем сессию")
                            .foregroundColor(theme.textMuted)
                    }
                    .frame(minHeight: 44)
                }

            case .anonymous:
                Section {
                    NavigationLink(destination: LoginView()) {
                        Label("Войти в AraChat", systemImage: "person.crop.circle.badge.plus")
                            .foregroundColor(theme.accent)
                            .frame(minHeight: 44)
                    }
                }

            case let .authenticated(session):
                Section {
                    NavigationLink(destination: AccountProfileView()) {
                        HStack(spacing: 14) {
                            ProfileAvatarView(
                                avatarType: session.user.profile?.avatarType,
                                avatarReference: session.user.profile?.avatarReference,
                                name: session.user.displayName,
                                size: 60
                            )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.user.displayName)
                                    .font(.headline)
                                    .foregroundColor(theme.text)
                                Text(session.user.username.map { "@\($0)" } ?? session.user.nexusID)
                                    .font(.subheadline)
                                    .foregroundColor(theme.textMuted)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Аккаунт") {
                    NavigationLink(destination: SettingsView()) {
                        Label("Настройки", systemImage: "gearshape")
                            .foregroundColor(theme.text)
                            .frame(minHeight: 44)
                    }

                    Button(role: .destructive) {
                        Task { await sessionManager.signOut() }
                    } label: {
                        HStack {
                            if sessionManager.isSigningOut {
                                ProgressView()
                                    .tint(theme.danger)
                            }
                            Label("Выйти", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        .frame(minHeight: 44)
                    }
                    .disabled(sessionManager.isSigningOut)
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationTitle("You")
        .task(id: sessionManager.currentSession?.user.id) {
            await sessionManager.refreshCurrentUser()
        }
    }
}

private struct AccountProfileView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    @State private var isEditingProfile = false

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        Group {
            if let user = sessionManager.currentSession?.user {
                ScrollView {
                    VStack(spacing: 18) {
                        ProfileAvatarView(
                            avatarType: user.profile?.avatarType,
                            avatarReference: user.profile?.avatarReference,
                            name: user.displayName,
                            size: 100
                        )

                        VStack(spacing: 5) {
                            HStack(spacing: 6) {
                                Text(user.displayName)
                                    .font(.title2.weight(.bold))
                                    .foregroundColor(theme.text)
                                if user.isOfficial {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundColor(theme.accent)
                                        .accessibilityLabel("Официальный аккаунт")
                                }
                            }
                            if let username = user.username {
                                Text("@\(username)")
                                    .foregroundColor(theme.textMuted)
                            }
                        }
                        .accessibilityElement(children: .combine)

                        AraCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("AraChat ID", systemImage: "number")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(theme.text)
                                Text(user.formattedNexusID)
                                    .font(.body.monospacedDigit())
                                    .foregroundColor(theme.textMuted)
                            }
                        }

                        if let email = user.profile?.email, !email.isEmpty {
                            AraCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("E-mail")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(theme.text)
                                    Text(email)
                                        .font(.body)
                                        .foregroundColor(theme.textMuted)
                                }
                            }
                        }

                        AraCard {
                            Label(
                                user.legalDocumentsCurrent ? "Актуальные документы приняты" : "Нужно принять актуальные документы",
                                systemImage: user.legalDocumentsCurrent ? "checkmark.shield.fill" : "doc.text.fill"
                            )
                            .foregroundColor(user.legalDocumentsCurrent ? theme.success : theme.warning)
                        }
                    }
                    .padding(20)
                }
                .background(theme.canvas.ignoresSafeArea())
            } else {
                EmptyStateView(
                    title: "Профиль недоступен",
                    message: "Войдите в аккаунт и попробуйте снова.",
                    symbol: "person.crop.circle.badge.exclamationmark"
                )
            }
        }
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 4) {
                    Button {
                        isEditingProfile = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Редактировать профиль")

                    Button {
                        Task { await sessionManager.refreshCurrentUser() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Обновить профиль")
                }
            }
        }
        .sheet(isPresented: $isEditingProfile) {
            NavigationView {
                EditProfileView()
            }
            .navigationViewStyle(StackNavigationViewStyle())
        }
    }
}

private struct EditProfileView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    @State private var displayName = ""
    @State private var phone = ""
    @State private var phonePublic = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var selectedAvatarType: String?
    @State private var selectedAvatarReference: String?
    @State private var selectedAvatarFile: ChatAttachmentFile?
    @State private var isShowingPhotoPicker = false

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }
    private var profile: AuthUserProfile? { sessionManager.currentSession?.user.profile }

    var body: some View {
        Form {
            Section("Аватар") {
                HStack {
                    Spacer()
                    ProfileAvatarView(
                        avatarType: selectedAvatarFile == nil ? selectedAvatarType : nil,
                        avatarReference: selectedAvatarFile == nil ? selectedAvatarReference : nil,
                        name: displayName.isEmpty ? (profile?.displayName ?? "?") : displayName,
                        size: 92
                    )
                    .overlay {
                        if selectedAvatarFile != nil {
                            Image(systemName: "photo.fill")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundColor(theme.accent)
                                .frame(width: 92, height: 92)
                                .background(theme.surface.opacity(0.78))
                                .clipShape(Circle())
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 4)

                Button {
                    isShowingPhotoPicker = true
                } label: {
                    Label("Выбрать фото", systemImage: "photo.on.rectangle")
                        .frame(minHeight: 44)
                }
                .disabled(isSaving)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Встроенные аватары")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(theme.textMuted)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 10)], spacing: 10) {
                        ForEach(Array(SessionManager.builtInAvatarReferences.enumerated()), id: \.element) { index, reference in
                            let isSelected = selectedAvatarFile == nil && selectedAvatarType == "built_in" && selectedAvatarReference == reference
                            Button {
                                selectedAvatarFile = nil
                                selectedAvatarType = "built_in"
                                selectedAvatarReference = reference
                            } label: {
                                Text(Self.builtInAvatarEmojis[index])
                                    .font(.system(size: 28))
                                    .frame(width: 48, height: 48)
                                    .background(isSelected ? theme.accent.opacity(0.18) : theme.avatar)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(isSelected ? theme.accent : theme.avatarBorder, lineWidth: isSelected ? 2 : 1))
                            }
                            .buttonStyle(.plain)
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityLabel("Встроенный аватар \(index + 1)")
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                            .disabled(isSaving)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Публичный профиль") {
                TextField("Отображаемое имя", text: $displayName)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .frame(minHeight: 44)

                HStack {
                    Text("Имя пользователя")
                    Spacer()
                    Text(profile?.username.map { "@\($0)" } ?? "—")
                        .foregroundColor(theme.textMuted)
                }
                .frame(minHeight: 44)
            }

            Section("Телефон") {
                TextField("Номер телефона", text: $phone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .frame(minHeight: 44)

                Toggle("Показывать телефон в профиле", isOn: $phonePublic)
                    .disabled(phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .frame(minHeight: 44)
            }

            if let email = profile?.email, !email.isEmpty {
                Section("E-mail") {
                    HStack {
                        Text(email)
                        Spacer()
                        if profile?.emailVerified == true {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundColor(theme.success)
                                .accessibilityLabel("Подтверждён")
                        } else {
                            Text("Не подтверждён")
                                .font(.caption)
                                .foregroundColor(theme.warning)
                        }
                    }
                    .frame(minHeight: 44)
                    Text("Изменение e-mail требует отдельного подтверждения.")
                        .font(.footnote)
                        .foregroundColor(theme.textMuted)
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundColor(theme.danger)
                }
            }

            Section {
                Button {
                    save()
                } label: {
                    HStack {
                        Spacer()
                        if isSaving { ProgressView().tint(theme.onAccent) }
                        Text(isSaving ? "Сохраняем…" : "Сохранить изменения")
                        Spacer()
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(FilledActionButtonStyle())
                .disabled(isSaving || displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .navigationTitle("Редактировать профиль")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Отмена") { dismiss() }
                    .disabled(isSaving)
            }
        }
        .onAppear {
            displayName = profile?.displayName ?? ""
            phone = profile?.optionalPhone ?? ""
            phonePublic = profile?.phonePublic ?? false
            selectedAvatarType = profile?.avatarType
            selectedAvatarReference = profile?.avatarReference
        }
        .sheet(isPresented: $isShowingPhotoPicker) {
            AvatarPhotoPicker { result in
                switch result {
                case let .success(file):
                    selectedAvatarFile = file
                    selectedAvatarType = nil
                    selectedAvatarReference = nil
                    errorMessage = nil
                case is CancellationError:
                    break
                case let .failure(error):
                    errorMessage = sessionManager.userMessage(for: error)
                }
            }
        }
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        errorMessage = nil
        Task {
            defer { isSaving = false }
            do {
                try await sessionManager.updateProfile(
                    displayName: displayName,
                    optionalPhone: phone,
                    phonePublic: phonePublic,
                    avatarType: selectedAvatarType,
                    avatarReference: selectedAvatarReference,
                    avatarFile: selectedAvatarFile
                )
                dismiss()
            } catch {
                errorMessage = sessionManager.userMessage(for: error)
            }
        }
    }

    private static let builtInAvatarEmojis = [
        "🦊", "🐼", "🐯", "🦁", "🐨", "🐸", "🐵", "🐧", "🦉", "🐺",
        "🐰", "🦄", "🐙", "🐢", "🦋", "🐝", "🦕", "🐬", "🦭", "🐿️",
    ]
}

private struct AvatarPhotoPicker: UIViewControllerRepresentable {
    let didPick: (Result<ChatAttachmentFile, Error>) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(didPick: didPick) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.filter = .images
        configuration.selectionLimit = 1
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let didPick: (Result<ChatAttachmentFile, Error>) -> Void

        init(didPick: @escaping (Result<ChatAttachmentFile, Error>) -> Void) {
            self.didPick = didPick
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            guard let provider = results.first?.itemProvider else {
                picker.dismiss(animated: true)
                DispatchQueue.main.async { self.didPick(.failure(CancellationError())) }
                return
            }
            picker.dismiss(animated: true)

            provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { [didPick] url, error in
                if let error {
                    DispatchQueue.main.async { didPick(.failure(error)) }
                    return
                }
                guard let url else {
                    DispatchQueue.main.async { didPick(.failure(ChatAttachmentError.readFailed)) }
                    return
                }

                do {
                    let ext = url.pathExtension.isEmpty ? "jpg" : url.pathExtension.lowercased()
                    guard let mime = ChatAttachmentFile.mimeByExtension[ext], mime.hasPrefix("image/") else {
                        throw ChatAttachmentError.unsupportedType
                    }
                    let temporary = try ChatTemporaryFile(name: "avatar.\(ext)")
                    try FileManager.default.copyItem(at: url, to: temporary.url)
                    let file = ChatAttachmentFile(
                        temporaryFile: temporary,
                        mimeType: mime,
                        size: try ChatAttachmentFile.checkedSize(of: temporary.url),
                        kind: .photo,
                        duration: nil
                    )
                    DispatchQueue.main.async { didPick(.success(file)) }
                } catch {
                    DispatchQueue.main.async { didPick(.failure(error)) }
                }
            }
        }
    }
}

private struct ActiveCallOverlay: View {
    @ObservedObject var coordinator: CallCoordinator
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        ZStack {
            theme.canvas.opacity(0.96).ignoresSafeArea()
            VStack(spacing: 20) {
                if let error = coordinator.errorMessage, coordinator.callID == nil {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 42, weight: .medium))
                        .foregroundColor(theme.danger)
                    Text(error)
                        .font(.headline)
                        .foregroundColor(theme.text)
                        .multilineTextAlignment(.center)
                    Button("Закрыть") { coordinator.dismissError() }
                        .buttonStyle(FilledActionButtonStyle())
                        .frame(minHeight: 48)
                } else {
                    ProfileAvatarView(avatarType: nil, avatarReference: nil, name: coordinator.peerName, size: 116)
                    Text(coordinator.peerName)
                        .font(.title2.weight(.semibold))
                        .foregroundColor(theme.text)
                    Text(status)
                        .font(.subheadline)
                        .foregroundColor(theme.textMuted)

                    HStack(spacing: 28) {
                        if coordinator.isIncoming {
                            callButton("phone.down.fill", title: "Отклонить", color: theme.danger) {
                                coordinator.reject()
                            }
                            callButton("phone.fill", title: "Принять", color: theme.success) {
                                coordinator.accept()
                            }
                        } else if coordinator.isActive {
                            callButton(coordinator.isMuted ? "mic.slash.fill" : "mic.fill", title: coordinator.isMuted ? "Включить микрофон" : "Выключить микрофон", color: theme.accent) {
                                coordinator.toggleMute()
                            }
                            callButton("phone.down.fill", title: "Завершить", color: theme.danger) {
                                coordinator.end()
                            }
                        } else {
                            callButton("phone.down.fill", title: "Отменить звонок", color: theme.danger) {
                                coordinator.end()
                            }
                        }
                    }
                    .padding(.top, 16)
                }
            }
            .padding(28)
            .frame(maxWidth: 460)
        }
        .accessibilityElement(children: .contain)
    }

    private var status: String {
        let key: String
        if coordinator.isActive { key = coordinator.isMuted ? "Идёт звонок · микрофон выключен" : "Идёт звонок" }
        else if coordinator.isIncoming { key = "Входящий аудиозвонок" }
        else { key = coordinator.isConnecting ? "Подключаемся…" : "Исходящий аудиозвонок…" }
        return AppLocalization.string(key, language: store.language)
    }

    private func callButton(_ symbol: String, title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 64, height: 64)
                    .background(color, in: Circle())
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundColor(theme.text)
                    .multilineTextAlignment(.center)
            }
            .frame(minWidth: 72, minHeight: 88)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private extension AuthUser {
    var formattedNexusID: String {
        let identifier = nexusID.filter { $0.isNumber }
        guard !identifier.isEmpty else { return nexusID }

        return stride(from: 0, to: identifier.count, by: 4)
            .map { offset in
                let start = identifier.index(identifier.startIndex, offsetBy: offset)
                let end = identifier.index(
                    identifier.startIndex,
                    offsetBy: min(offset + 4, identifier.count)
                )
                return String(identifier[start..<end])
            }
            .joined(separator: " ")
    }
}

private struct LoginView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    @EnvironmentObject private var sessionManager: SessionManager
    @State private var identifier = ""
    @State private var password = ""

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }
    private var canSubmit: Bool {
        !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Войдите в свой аккаунт")
                        .font(.title2.weight(.bold))
                        .foregroundColor(theme.text)
                    Text("Используйте e-mail или AraChat ID и пароль.")
                        .foregroundColor(theme.textMuted)
                }

                AraCard {
                    VStack(spacing: 0) {
                        TextField("E-mail или AraChat ID", text: $identifier)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.emailAddress)
                            .textContentType(.username)
                            .padding(.vertical, 12)

                        Divider()

                        SecureField("Пароль", text: $password)
                            .textContentType(.password)
                            .padding(.vertical, 12)
                    }
                }

                if let errorMessage = sessionManager.errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundColor(theme.danger)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button {
                    Task {
                        await sessionManager.signIn(identifier: identifier, password: password)
                    }
                } label: {
                    HStack(spacing: 10) {
                        if sessionManager.isAuthenticating {
                            ProgressView()
                                .tint(theme.onAccent)
                        }
                        Text(sessionManager.isAuthenticating ? "Входим…" : "Войти")
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(FilledActionButtonStyle())
                .disabled(!canSubmit || sessionManager.isAuthenticating)
                .opacity(canSubmit || sessionManager.isAuthenticating ? 1 : 0.55)

                NavigationLink(destination: RegistrationView()) {
                    Text("Создать аккаунт")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(OutlinedActionButtonStyle())

                Text("Токены доступа хранятся только в защищённом хранилище iOS.")
                    .font(.footnote)
                    .foregroundColor(theme.textFaint)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("Вход")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: identifier) { _ in
            sessionManager.clearError()
        }
        .onChange(of: password) { _ in
            sessionManager.clearError()
        }
    }
}

private enum RegistrationStep {
    case email
    case verification
    case profile
}

private enum RegistrationCountry: String, CaseIterable, Identifiable {
    case russia = "RU"
    case kazakhstan = "KZ"
    case kyrgyzstan = "KG"
    case ukraine = "UA"
    case belarus = "BY"
    case uzbekistan = "UZ"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .russia: return "Россия"
        case .kazakhstan: return "Казахстан"
        case .kyrgyzstan: return "Кыргызстан"
        case .ukraine: return "Украина"
        case .belarus: return "Беларусь"
        case .uzbekistan: return "Узбекистан"
        }
    }
}

private struct RegistrationView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    @EnvironmentObject private var sessionManager: SessionManager
    @State private var step: RegistrationStep = .email
    @State private var email = ""
    @State private var emailVerificationID: UUID?
    @State private var verificationCode = ""
    @State private var displayName = ""
    @State private var username = ""
    @State private var password = ""
    @State private var passwordConfirmation = ""
    @State private var pin = ""
    @State private var country: RegistrationCountry = .russia
    @State private var acceptedTerms = false
    @State private var acceptedPrivacyPolicy = false

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }
    private var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canRequestVerification: Bool { trimmedEmail.contains("@") && trimmedEmail.contains(".") }
    private var canConfirmVerification: Bool {
        verificationCode.count == 6 && verificationCode.allSatisfy(\.isNumber)
    }
    private var canCompleteRegistration: Bool {
        isValidDisplayName &&
            isValidUsername &&
            isValidPassword &&
            password == passwordConfirmation &&
            (pin.isEmpty || (pin.count >= 4 && pin.count <= 8 && pin.allSatisfy(\.isNumber))) &&
            acceptedTerms &&
            acceptedPrivacyPolicy
    }
    private var isValidDisplayName: Bool {
        let value = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...30).contains(value.count) else { return false }

        var expectsLetter = true
        for character in value {
            if character == " " || character == "-" || character == "'" || character == "’" {
                guard !expectsLetter else { return false }
                expectsLetter = true
            } else if character.isLetter {
                expectsLetter = false
            } else {
                return false
            }
        }
        return !expectsLetter
    }
    private var isValidUsername: Bool {
        (3...32).contains(username.count) && username.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }
    private var isValidPassword: Bool {
        (5...30).contains(password.count) && password.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                progress
                registrationContent

                if let errorMessage = sessionManager.registrationErrorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                        .font(.footnote)
                        .foregroundColor(theme.danger)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                }
            }
            .padding(20)
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("Регистрация")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: email) { _ in
            sessionManager.clearRegistrationError()
        }
        .onChange(of: verificationCode) { value in
            verificationCode = String(value.filter(\.isNumber).prefix(6))
            sessionManager.clearRegistrationError()
        }
        .onChange(of: displayName) { _ in
            sessionManager.clearRegistrationError()
        }
        .onChange(of: username) { value in
            username = String(value.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(32))
            sessionManager.clearRegistrationError()
        }
        .onChange(of: password) { _ in
            sessionManager.clearRegistrationError()
        }
        .onChange(of: passwordConfirmation) { _ in
            sessionManager.clearRegistrationError()
        }
        .onChange(of: pin) { value in
            pin = String(value.filter(\.isNumber).prefix(8))
            sessionManager.clearRegistrationError()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundColor(theme.text)
            Text(subtitle)
                .foregroundColor(theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var title: String {
        switch step {
        case .email: return "Создайте аккаунт"
        case .verification: return "Подтвердите e-mail"
        case .profile: return "Данные аккаунта"
        }
    }

    private var subtitle: String {
        switch step {
        case .email:
            return "Мы отправим шестизначный код на вашу почту."
        case .verification:
            return "Введите код из письма, отправленного на \(trimmedEmail)."
        case .profile:
            return "Эти данные будут использоваться для вашего профиля AraChat."
        }
    }

    private var progress: some View {
        HStack(spacing: 8) {
            RegistrationProgressItem(title: "E-mail", isActive: step == .email, isComplete: step != .email)
            RegistrationProgressItem(title: "Код", isActive: step == .verification, isComplete: step == .profile)
            RegistrationProgressItem(title: "Профиль", isActive: step == .profile, isComplete: false)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Этап регистрации: \(title)")
    }

    @ViewBuilder
    private var registrationContent: some View {
        switch step {
        case .email:
            emailStep
        case .verification:
            verificationStep
        case .profile:
            profileStep
        }
    }

    private var emailStep: some View {
        VStack(spacing: 16) {
            AraCard {
                TextField("E-mail", text: $email)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .padding(.vertical, 8)
                    .accessibilityLabel("E-mail")
            }

            Button {
                Task {
                    guard let verification = await sessionManager.startRegistrationEmailVerification(email: trimmedEmail) else {
                        return
                    }
                    emailVerificationID = verification.verificationID
                    verificationCode = ""
                    withAnimation(.easeInOut(duration: 0.2)) {
                        step = .verification
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    if sessionManager.isRegistering {
                        ProgressView().tint(theme.onAccent)
                    }
                    Text(sessionManager.isRegistering ? "Отправляем…" : "Получить код")
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(FilledActionButtonStyle())
            .disabled(!canRequestVerification || sessionManager.isRegistering)
            .opacity(canRequestVerification || sessionManager.isRegistering ? 1 : 0.55)

            Text("Используйте личный e-mail, к которому у вас есть доступ.")
                .font(.footnote)
                .foregroundColor(theme.textFaint)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var verificationStep: some View {
        VStack(spacing: 16) {
            AraCard {
                TextField("Шестизначный код", text: $verificationCode)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .font(.title3.monospacedDigit())
                    .padding(.vertical, 8)
                    .accessibilityLabel("Шестизначный код из e-mail")
            }

            Button {
                guard let emailVerificationID else { return }
                Task {
                    let isConfirmed = await sessionManager.confirmRegistrationEmailVerification(
                        verificationID: emailVerificationID,
                        code: verificationCode
                    )
                    if isConfirmed {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            step = .profile
                        }
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    if sessionManager.isRegistering {
                        ProgressView().tint(theme.onAccent)
                    }
                    Text(sessionManager.isRegistering ? "Проверяем…" : "Подтвердить e-mail")
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(FilledActionButtonStyle())
            .disabled(!canConfirmVerification || sessionManager.isRegistering || emailVerificationID == nil)
            .opacity(canConfirmVerification || sessionManager.isRegistering ? 1 : 0.55)

            Button("Отправить код ещё раз") {
                Task {
                    guard let verification = await sessionManager.startRegistrationEmailVerification(email: trimmedEmail) else {
                        return
                    }
                    emailVerificationID = verification.verificationID
                    verificationCode = ""
                }
            }
            .buttonStyle(OutlinedActionButtonStyle())
            .frame(maxWidth: .infinity, minHeight: 44)
            .disabled(sessionManager.isRegistering)
        }
    }

    private var profileStep: some View {
        VStack(spacing: 16) {
            AraCard {
                VStack(spacing: 0) {
                    TextField("Отображаемое имя", text: $displayName)
                        .textContentType(.name)
                        .padding(.vertical, 12)
                        .accessibilityLabel("Отображаемое имя")

                    Divider()

                    TextField("Username", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.username)
                        .padding(.vertical, 12)
                        .accessibilityLabel("Username")

                    Text("От 3 до 32 латинских букв или цифр.")
                        .font(.footnote)
                        .foregroundColor(theme.textFaint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)
                }
            }

            AraCard {
                VStack(spacing: 0) {
                    SecureField("Пароль", text: $password)
                        .textContentType(.newPassword)
                        .padding(.vertical, 12)
                        .accessibilityLabel("Пароль")

                    Divider()

                    SecureField("Повторите пароль", text: $passwordConfirmation)
                        .textContentType(.newPassword)
                        .padding(.vertical, 12)
                        .accessibilityLabel("Повторите пароль")

                    Text("От 5 до 30 латинских букв или цифр.")
                        .font(.footnote)
                        .foregroundColor(theme.textFaint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)

                    Divider()

                    SecureField("PIN-код для этого устройства (необязательно)", text: $pin)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .padding(.vertical, 12)
                        .accessibilityLabel("PIN-код для этого устройства, необязательно")
                }
            }

            AraCard {
                Picker("Страна регистрации", selection: $country) {
                    ForEach(RegistrationCountry.allCases) { country in
                        Text(country.title).tag(country)
                    }
                }
                .pickerStyle(MenuPickerStyle())
                .foregroundColor(theme.text)
                .accessibilityLabel("Страна регистрации")
            }

            AraCard {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Принимаю Пользовательское соглашение AraChat", isOn: $acceptedTerms)
                        .tint(theme.accent)
                    Toggle("Принимаю Политику конфиденциальности и обработку данных", isOn: $acceptedPrivacyPolicy)
                        .tint(theme.accent)
                }
                .font(.subheadline)
                .foregroundColor(theme.text)
            }

            if !passwordConfirmation.isEmpty && password != passwordConfirmation {
                Label("Пароли не совпадают.", systemImage: "exclamationmark.circle.fill")
                    .font(.footnote)
                    .foregroundColor(theme.danger)
                    .accessibilityElement(children: .combine)
            }

            Button {
                guard let emailVerificationID else { return }
                Task {
                    _ = await sessionManager.completeRegistration(
                        emailVerificationID: emailVerificationID,
                        displayName: displayName,
                        username: username,
                        password: password,
                        pin: pin,
                        registrationCountry: country.rawValue
                    )
                }
            } label: {
                HStack(spacing: 10) {
                    if sessionManager.isRegistering {
                        ProgressView().tint(theme.onAccent)
                    }
                    Text(sessionManager.isRegistering ? "Создаём аккаунт…" : "Создать аккаунт")
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(FilledActionButtonStyle())
            .disabled(!canCompleteRegistration || sessionManager.isRegistering || emailVerificationID == nil)
            .opacity(canCompleteRegistration || sessionManager.isRegistering ? 1 : 0.55)

            Text("Сейчас доступны страны, которые поддерживает сервер AraChat. Расширение списка будет добавлено отдельным обновлением.")
                .font(.footnote)
                .foregroundColor(theme.textFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct RegistrationProgressItem: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let title: String
    let isActive: Bool
    let isComplete: Bool

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isComplete ? "checkmark.circle.fill" : "circle.fill")
                .font(.caption)
                .foregroundColor(isActive || isComplete ? theme.accent : theme.textFaint)
                .accessibilityHidden(true)
            Text(title)
                .font(.caption.weight(isActive ? .semibold : .regular))
                .foregroundColor(isActive || isComplete ? theme.text : theme.textFaint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        List {
            Section {
                NavigationLink(destination: AppearanceSettingsView()) {
                    SettingsNavigationRow(title: "Appearance", symbol: "paintpalette.fill", tint: theme.accent)
                }
                NavigationLink(destination: LanguageSettingsView()) {
                    SettingsNavigationRow(title: "Language", symbol: "globe", tint: theme.accent)
                }
                NavigationLink(destination: PaletteSettingsView()) {
                    SettingsNavigationRow(title: "Color palette", symbol: "paintbrush.fill", tint: theme.accent)
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationTitle("Settings")
        .environment(\.locale, store.language.locale)
    }
}

private struct PaletteSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        Form {
            Section {
                ForEach(AppPalette.allCases) { palette in
                    Button {
                        store.selectPalette(palette)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: palette.symbol)
                                .foregroundColor(palette == store.palette ? theme.accent : theme.textMuted)
                                .frame(width: 28)
                                .accessibilityHidden(true)
                            Text(palette.title)
                            Spacer()
                            if store.palette == palette {
                                Image(systemName: "checkmark").font(.body.weight(.bold)).foregroundColor(theme.accent)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .foregroundColor(theme.text)
                    .accessibilityAddTraits(store.palette == palette ? .isSelected : [])
                }
            } header: {
                Text("Color palette")
            } footer: {
                Text("This choice is saved on this device.")
            }
        }
        .navigationTitle("Color palette")
        .environment(\.locale, store.language.locale)
    }
}

private struct LanguageSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        Form {
            Section {
                ForEach(AppLanguage.allCases) { language in
                    Button {
                        store.selectLanguage(language)
                    } label: {
                        HStack(spacing: 12) {
                            Text(language.flag).frame(width: 28)
                            Text(language.title)
                            Spacer()
                            if store.language == language {
                                Image(systemName: "checkmark").font(.body.weight(.bold)).foregroundColor(theme.accent)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .foregroundColor(theme.text)
                    .accessibilityAddTraits(store.language == language ? .isSelected : [])
                }
            } header: {
                Text("Application language")
            } footer: {
                Text("This choice is saved on this device.")
            }
        }
        .navigationTitle("Language")
        .environment(\.locale, store.language.locale)
    }
}

private struct SettingsNavigationRow: View {
    let title: LocalizedStringKey
    let symbol: String
    let tint: Color

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
                .foregroundColor(tint)
        }
        .frame(minHeight: 44)
    }
}

private struct AppearanceSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: store.palette) }

    var body: some View {
        Form {
            Section {
                ForEach(AppAppearance.allCases) { appearance in
                    Button {
                        store.selectAppearance(appearance)
                    } label: {
                        AppearanceChoiceRow(
                            appearance: appearance,
                            isSelected: appearance == store.appearance,
                            tint: theme.accent
                        )
                    }
                    .foregroundColor(theme.text)
                    .accessibilityAddTraits(appearance == store.appearance ? .isSelected : [])
                }
            } header: {
                Text("Theme")
            } footer: {
                Text("This choice is saved on this device.")
            }
        }
        .navigationTitle("Appearance")
        .environment(\.locale, store.language.locale)
    }
}

private struct AppearanceChoiceRow: View {
    let appearance: AppAppearance
    let isSelected: Bool
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: appearance.symbol)
                .foregroundColor(tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(appearance.title)
            Spacer()
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.body.weight(.bold))
                    .foregroundColor(tint)
                    .accessibilityLabel("Выбрано")
            }
        }
        .frame(minHeight: 44)
    }
}
