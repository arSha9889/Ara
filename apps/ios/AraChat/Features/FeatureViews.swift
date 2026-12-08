import SwiftUI

struct RootView: View {
    @AppStorage("arachat.onboarding.completed") private var hasCompletedOnboarding = false
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var sessionManager: SessionManager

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
        .task {
            await sessionManager.bootstrap()
        }
    }
}

private struct OnboardingView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let finish: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 52, weight: .semibold))
                        .foregroundColor(theme.accent)
                        .accessibilityHidden(true)
                }
                .padding(.bottom, 32)

                Text("Ближе к важным людям.")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundColor(theme.text)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Личные разговоры и группы в одном спокойном пространстве.")
                    .font(.title3)
                    .foregroundColor(theme.textMuted)
                    .padding(.top, 14)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                VStack(spacing: 14) {
                    Button(action: finish) {
                        Text("Продолжить")
                            .frame(maxWidth: .infinity, minHeight: 54)
                    }
                    .buttonStyle(FilledActionButtonStyle())
                    .accessibilityHint("Открывает вход в AraChat")

                    Text("Войдите в аккаунт, чтобы синхронизировать чаты и сообщения.")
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
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(theme.accent)
            Text("Восстанавливаем сессию")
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
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()

            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundColor(theme.accent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                Text("Добро пожаловать в AraChat")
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
                    Text("Создать аккаунт")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(FilledActionButtonStyle())

                NavigationLink(destination: LoginView()) {
                    Text("Войти")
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

private enum ChatFilter: String, CaseIterable, Identifiable {
    case all = "Все"
    case unread = "Непрочитанные"
    case personal = "Личные"
    case groups = "Группы"

    var id: String { rawValue }
}

struct ChatsView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var query = ""
    @State private var filter: ChatFilter = .all

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

    private var visibleRemoteChats: [RemoteChat] {
        let currentUserID = sessionManager.currentSession?.user.id ?? ""

        return sessionManager.chats.filter { chat in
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
        } else if sessionManager.isLoadingChats && sessionManager.chats.isEmpty {
            Section {
                RemoteChatLoadingRow()
            }
            .listRowBackground(theme.canvas)
        } else if let errorMessage = sessionManager.chatsErrorMessage, sessionManager.chats.isEmpty {
            Section {
                RemoteChatErrorRow(message: errorMessage) {
                    Task { await sessionManager.loadChats() }
                }
            }
            .listRowBackground(theme.canvas)
        } else {
            if visibleRemoteChats.isEmpty {
                Section {
                    RemoteChatEmptyRow(isSearching: !query.isEmpty || filter != .all)
                }
                .listRowBackground(theme.canvas)
            } else {
                Section("Сообщения") {
                    ForEach(visibleRemoteChats) { chat in
                        RemoteChatListItem(chat: chat)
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
        }
    }

    var body: some View {
        List {
            Section {
                ChatFolderPicker(selection: $filter, filters: ChatFilter.allCases)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(theme.canvas)
            }

            remoteChatSections
        }
        .listStyle(PlainListStyle())
        .background(theme.canvas)
        .navigationTitle("Чаты")
        .searchable(text: $query, prompt: "Поиск в AraChat")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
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
        .refreshable {
            await sessionManager.loadChats()
        }
        .task(id: sessionManager.currentSession?.accessToken) {
            await sessionManager.loadChats()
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
    let filter: ChatFilter
    @Binding var selection: ChatFilter

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }
    private var isSelected: Bool { selection == filter }

    var body: some View {
        Button {
            selection = filter
        } label: {
            if isSelected {
                Text(filter.rawValue)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(theme.onAccent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule().fill(theme.accent))
            } else {
                Text(filter.rawValue)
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
    let chat: RemoteChat

    var body: some View {
        NavigationLink(destination: RemoteChatDetailView(chat: chat)) {
            RemoteChatRow(
                chat: chat,
                currentUserID: sessionManager.currentSession?.user.id ?? ""
            )
        }
    }
}

private struct RemoteChatRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let chat: RemoteChat
    let currentUserID: String

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(
                symbol: chat.symbol,
                name: chat.displayTitle,
                size: 54,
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
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(chat.displayTitle). \(chat.previewText(currentUserID: currentUserID)). \(chat.unreadCount) непрочитанных")
        .accessibilityHint("Открывает синхронизированный чат")
    }
}

private struct RemoteChatDetailView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var draft = ""
    @State private var olderMessagesAnchorID: String?
    let chat: RemoteChat

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }
    private var messages: [RemoteChatMessage] { sessionManager.messages(for: chat.id) }
    private var currentUserID: String { sessionManager.currentSession?.user.id ?? "" }
    private var isLoading: Bool { sessionManager.isLoadingMessages(for: chat.id) }
    private var isLoadingOlder: Bool { sessionManager.isLoadingOlderMessages(for: chat.id) }
    private var canLoadOlder: Bool { sessionManager.canLoadOlderMessages(for: chat.id) }
    private var isSending: Bool { sessionManager.isSendingMessage(to: chat.id) }

    var body: some View {
        VStack(spacing: 0) {
            messageContent

            if let sendError = sessionManager.sendError(for: chat.id) {
                RemoteSendErrorBanner(message: sendError) {
                    sessionManager.clearSendError(for: chat.id)
                }
            }

            RemoteMessageComposer(text: $draft, isSending: isSending) {
                Task {
                    let didSend = await sessionManager.sendPlainTextMessage(draft, to: chat.id)
                    if didSend {
                        draft = ""
                    }
                }
            }
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle(chat.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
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
        .task(id: chat.id) {
            await sessionManager.loadMessages(chatID: chat.id)
        }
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
                                showsSender: chat.type == "group"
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
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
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
    let isLoading: Bool
    let action: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    let message: RemoteChatMessage
    let isOutgoing: Bool
    let showsSender: Bool

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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

                Text(message.displayText)
                    .font(message.deletedAt == nil ? .body : .body.italic())
                    .foregroundColor(message.deletedAt == nil ? (isOutgoing ? theme.onAccent : theme.text) : theme.textMuted)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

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
            .background(isOutgoing ? theme.accent : theme.surfaceRaised)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isOutgoing ? theme.accent : theme.borderSubtle, lineWidth: 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(isOutgoing ? "Вы" : message.author?.displayName ?? "Собеседник"). \(message.displayText). \(message.timeLabel)")

            if !isOutgoing { Spacer(minLength: 48) }
        }
    }
}

private struct RemoteMessageComposer: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var text: String
    let isSending: Bool
    let send: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }
    private var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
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
            .liquidGlass(cornerRadius: 22)
            .accessibilityLabel("Сообщение")
            .onChange(of: text) { _ in
                if text.count > 4_000 {
                    text = String(text.prefix(4_000))
                }
            }

            Button(action: send) {
                Group {
                    if isSending {
                        ProgressView()
                            .tint(theme.onAccent)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.body.weight(.bold))
                    }
                }
                .foregroundColor(theme.onAccent)
                .frame(width: 44, height: 44)
                .background(Circle().fill(theme.accent))
            }
            .disabled(!hasText || isSending)
            .opacity(hasText && !isSending ? 1 : 0.55)
            .accessibilityLabel(isSending ? "Отправляем сообщение" : "Отправить сообщение")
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
    let message: String
    let retry: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    let name: String

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    let message: String
    let retry: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    let message: String
    let dismiss: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    let message: String
    let retry: () -> Void

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    let isSearching: Bool

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    @EnvironmentObject private var sessionManager: SessionManager

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
                            AvatarView(
                                symbol: session.user.isOfficial ? "checkmark.seal.fill" : "person.fill",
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
        .navigationTitle("Профиль")
        .task(id: sessionManager.currentSession?.user.id) {
            await sessionManager.refreshCurrentUser()
        }
    }
}

private struct AccountProfileView: View {
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

    var body: some View {
        Group {
            if let user = sessionManager.currentSession?.user {
                ScrollView {
                    VStack(spacing: 18) {
                        AvatarView(
                            symbol: user.isOfficial ? "checkmark.seal.fill" : "person.fill",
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
    @EnvironmentObject private var sessionManager: SessionManager
    @State private var identifier = ""
    @State private var password = ""

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }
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

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }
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
    let title: String
    let isActive: Bool
    let isComplete: Bool

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
    @Environment(\.colorScheme) private var colorScheme

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

    var body: some View {
        List {
            Section {
                NavigationLink(destination: AppearanceSettingsView()) {
                    SettingsNavigationRow(title: "Оформление", symbol: "paintpalette.fill", tint: theme.accent)
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationTitle("Настройки")
    }
}

private struct SettingsNavigationRow: View {
    let title: String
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

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }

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
                Text("Тема")
            } footer: {
                Text("Выбор сохраняется на этом устройстве.")
            }
        }
        .navigationTitle("Оформление")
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
