import Combine
import Foundation

enum SessionState: Equatable {
    case restoring
    case anonymous
    case authenticated(AuthSession)
}

@MainActor
final class SessionManager: ObservableObject {
    @Published private(set) var state: SessionState = .restoring
    @Published private(set) var isAuthenticating = false
    @Published private(set) var isRegistering = false
    @Published private(set) var isSigningOut = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var registrationErrorMessage: String?
    @Published private(set) var chats: [RemoteChat] = []
    @Published private(set) var publicChannels: [RemoteChat] = []
    @Published private(set) var isLoadingPublicChannels = false
    @Published private(set) var isLoadingChats = false
    @Published private(set) var chatsErrorMessage: String?
    @Published private(set) var messagesByChatID: [String: [RemoteChatMessage]] = [:]
    @Published private(set) var loadingMessageChatIDs: Set<String> = []
    @Published private(set) var loadingOlderMessageChatIDs: Set<String> = []
    @Published private(set) var canLoadOlderMessagesByChatID: [String: Bool] = [:]
    @Published private(set) var messageErrorsByChatID: [String: String] = [:]
    @Published private(set) var sendingMessageChatIDs: Set<String> = []
    @Published private(set) var sendErrorsByChatID: [String: String] = [:]
    @Published private var draftsByChatID: [String: String] = [:]
    @Published private(set) var realtimeConnected = false
    @Published private(set) var activitiesByChatID: [String: ChatActivity] = [:]
    @Published private(set) var callHistory: [CallHistoryItem] = []
    @Published private(set) var isLoadingCallHistory = false
    @Published private(set) var callHistoryErrorMessage: String?

    private let client: APIClient
    private let store: AuthSessionStoring
    private let messagesPageSize = 100
    private var didBootstrap = false
    private var isBootstrapping = false
    private var realtimeTask: Task<Void, Never>?
    private var realtimeSocket: URLSessionWebSocketTask?
    private var realtimeSessionID: String?
    private var realtimeSubscribedChatIDs: Set<String> = []
    private var activeChatID: String?
    private var activityExpiryTasks: [String: Task<Void, Never>] = [:]

    init(client: APIClient = .live, store: AuthSessionStoring = KeychainSessionStore()) {
        self.client = client
        self.store = store
    }

    var isAuthenticated: Bool {
        currentSession != nil
    }

    var currentSession: AuthSession? {
        guard case let .authenticated(session) = state else {
            return nil
        }
        return session
    }

    func bootstrap() async {
        guard !didBootstrap, !isBootstrapping else { return }
        didBootstrap = true
        isBootstrapping = true
        defer { isBootstrapping = false }

        let storedSession: AuthSession
        do {
            guard let session = try store.loadSession() else {
                resetChats()
                state = .anonymous
                return
            }
            storedSession = session
        } catch {
            resetChats()
            state = .anonymous
            return
        }

        do {
            let refreshedSession = try await client.refresh(refreshToken: storedSession.refreshToken)
            let didSave = try store.saveSessionIfCurrent(storedSession, next: refreshedSession)

            if didSave {
                state = .authenticated(refreshedSession)
            } else {
                synchronizeStateWithStoredSession()
            }
        } catch {
            if isAuthorizationFailure(error) {
                clearStoredSessionIfCurrent(storedSession)
            } else {
                state = .authenticated(storedSession)
            }
        }
    }

    func signIn(identifier: String, password: String) async {
        let trimmedIdentifier = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isAuthenticating else { return }
        guard !trimmedIdentifier.isEmpty, !password.isEmpty else {
            errorMessage = "Введите логин и пароль."
            return
        }

        isAuthenticating = true
        errorMessage = nil
        defer { isAuthenticating = false }

        do {
            let deviceID = try store.deviceID()
            let session = try await client.login(
                identifier: trimmedIdentifier,
                password: password,
                deviceID: deviceID
            )
            try store.saveSession(session)
            resetChats()
            state = .authenticated(session)
        } catch {
            errorMessage = userMessage(for: error)
        }
    }

    func startRegistrationEmailVerification(
        email: String,
        language: String = "ru"
    ) async -> EmailVerificationStartResponse? {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isRegistering else { return nil }
        guard !trimmedEmail.isEmpty else {
            registrationErrorMessage = "Введите e-mail для получения кода."
            return nil
        }

        isRegistering = true
        registrationErrorMessage = nil
        defer { isRegistering = false }

        do {
            let deviceID = try store.deviceID()
            return try await client.startRegistrationEmailVerification(
                email: trimmedEmail,
                deviceID: deviceID,
                language: language
            )
        } catch {
            registrationErrorMessage = userMessage(for: error)
            return nil
        }
    }

    func confirmRegistrationEmailVerification(verificationID: UUID, code: String) async -> Bool {
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isRegistering else { return false }
        guard trimmedCode.count == 6, trimmedCode.allSatisfy(\.isNumber) else {
            registrationErrorMessage = "Введите шестизначный код из письма."
            return false
        }

        isRegistering = true
        registrationErrorMessage = nil
        defer { isRegistering = false }

        do {
            _ = try await client.confirmRegistrationEmailVerification(
                verificationID: verificationID,
                code: trimmedCode
            )
            return true
        } catch {
            registrationErrorMessage = userMessage(for: error)
            return false
        }
    }

    func completeRegistration(
        emailVerificationID: UUID,
        displayName: String,
        username: String,
        password: String,
        pin: String?,
        registrationCountry: String,
        language: String = "ru"
    ) async -> Bool {
        guard !isRegistering else { return false }

        let normalizedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPIN = pin?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty

        guard isValidRegistrationDisplayName(normalizedDisplayName) else {
            registrationErrorMessage = "Имя должно содержать от 2 до 30 букв; допустимы одиночные пробелы, дефисы и апострофы."
            return false
        }
        guard isValidRegistrationUsername(normalizedUsername) else {
            registrationErrorMessage = "Username должен состоять из 3–32 латинских букв или цифр."
            return false
        }
        guard isValidRegistrationPassword(password) else {
            registrationErrorMessage = "Пароль должен содержать 5–30 латинских букв или цифр."
            return false
        }
        guard normalizedPIN == nil || isValidRegistrationPIN(normalizedPIN!) else {
            registrationErrorMessage = "PIN должен содержать от 4 до 8 цифр."
            return false
        }
        guard ["RU", "KZ", "KG", "UA", "BY", "UZ"].contains(registrationCountry) else {
            registrationErrorMessage = "Выберите поддерживаемую страну регистрации."
            return false
        }

        isRegistering = true
        registrationErrorMessage = nil
        defer { isRegistering = false }

        do {
            let deviceID = try store.deviceID()
            let session = try await client.completeRegistration(
                RegistrationCompletionRequest(
                    emailVerificationID: emailVerificationID,
                    username: normalizedUsername,
                    password: password,
                    pin: normalizedPIN,
                    deviceID: deviceID,
                    language: language,
                    registrationCountry: registrationCountry,
                    designTheme: "halo",
                    displayName: normalizedDisplayName,
                    avatarType: "built_in",
                    avatarReference: "animal-01",
                    acceptedTerms: true,
                    acceptedPrivacyPolicy: true
                )
            )
            try store.saveSession(session)
            resetChats()
            state = .authenticated(session)
            return true
        } catch {
            registrationErrorMessage = userMessage(for: error)
            return false
        }
    }

    func signOut() async {
        guard !isSigningOut else { return }
        guard let session = currentSession ?? (try? store.loadSession()) ?? nil else {
            resetChats()
            state = .anonymous
            return
        }

        isSigningOut = true
        defer { isSigningOut = false }

        try? await client.logout(refreshToken: session.refreshToken)
        clearStoredSessionIfCurrent(session)
    }

    func refreshCurrentUser() async {
        guard let session = currentSession else { return }
        errorMessage = nil

        do {
            let user = try await authorizedRequest(for: session) { accessToken in
                try await self.client.currentUser(accessToken: accessToken)
            }
            guard let activeSession = currentSession, activeSession.user.id == session.user.id else {
                return
            }

            saveUpdatedSession(AuthSession(
                accessToken: activeSession.accessToken,
                refreshToken: activeSession.refreshToken,
                user: user
            ), ifCurrent: activeSession)
        } catch is CancellationError {
            return
        } catch {
            guard currentSession?.user.id == session.user.id else { return }
            errorMessage = userMessage(for: error)
        }
    }

    func updateProfile(
        displayName: String,
        optionalPhone: String?,
        phonePublic: Bool,
        avatarType: String? = nil,
        avatarReference: String? = nil,
        avatarFile: ChatAttachmentFile? = nil
    ) async throws {
        guard let session = currentSession else { throw CancellationError() }
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...30).contains(name.count) else {
            throw APIError(statusCode: nil, detail: "Имя должно содержать от 2 до 30 символов.")
        }
        let phone = optionalPhone?.trimmingCharacters(in: .whitespacesAndNewlines)
        var resolvedAvatarType = avatarType
        var resolvedAvatarReference = avatarReference

        if let avatarFile {
            let upload = try await authorizedRequest(for: session) { accessToken in
                try await self.client.uploadAvatar(avatarFile, accessToken: accessToken)
            }
            resolvedAvatarType = "uploaded"
            resolvedAvatarReference = upload.mediaURL
        }

        if resolvedAvatarType == "built_in",
           let resolvedAvatarReference,
           !Self.builtInAvatarReferences.contains(resolvedAvatarReference) {
            throw APIError(statusCode: nil, detail: "Выбран неподдерживаемый встроенный аватар.")
        }

        let updatedUser = try await authorizedRequest(for: session) { accessToken in
            try await self.client.updateProfile(
                ProfileUpdateRequest(
                    displayName: name,
                    optionalPhone: phone ?? "",
                    phonePublic: phonePublic,
                    avatarType: resolvedAvatarType,
                    avatarReference: resolvedAvatarReference
                ),
                accessToken: accessToken
            )
        }
        guard let activeSession = currentSession, activeSession.user.id == session.user.id else { return }
        saveUpdatedSession(
            AuthSession(accessToken: activeSession.accessToken, refreshToken: activeSession.refreshToken, user: updatedUser),
            ifCurrent: activeSession
        )
    }

    func loadCallHistory() async {
        guard let session = currentSession, !isLoadingCallHistory else { return }
        isLoadingCallHistory = true
        callHistoryErrorMessage = nil
        defer { isLoadingCallHistory = false }

        do {
            let history = try await authorizedRequest(for: session) { token in
                try await self.client.callHistory(accessToken: token)
            }
            guard currentSession?.user.id == session.user.id else { return }
            callHistory = history
        } catch is CancellationError {
            return
        } catch {
            guard currentSession?.user.id == session.user.id else { return }
            callHistoryErrorMessage = userMessage(for: error)
        }
    }

    func callIceConfiguration() async throws -> CallIceConfiguration {
        guard let session = currentSession else { throw CancellationError() }
        return try await authorizedRequest(for: session) { token in
            try await self.client.callIceConfiguration(accessToken: token)
        }
    }

    func sendCallSignal(_ payload: [String: Any]) -> Bool {
        guard realtimeConnected, let socket = realtimeSocket else { return false }
        Task {
            do {
                try await sendRealtimeEvent(payload, through: socket)
            } catch {
                await MainActor.run { self.realtimeConnected = false }
            }
        }
        return true
    }

    static let builtInAvatarReferences = (1...20).map { String(format: "animal-%02d", $0) }

    func loadChats() async {
        guard let session = currentSession else {
            resetChats()
            return
        }
        guard session.user.legalDocumentsCurrent else {
            chats = []
            chatsErrorMessage = nil
            return
        }
        guard !isLoadingChats else { return }

        isLoadingChats = true
        chatsErrorMessage = nil
        defer { isLoadingChats = false }

        do {
            let response = try await authorizedRequest(for: session) { accessToken in
                try await self.client.chats(accessToken: accessToken)
            }
            guard currentSession?.user.id == session.user.id else { return }

            let supportedChats = response.filter { $0.isMainListSupported && ($0.type != "branch" || $0.isSubscribed) }
            chats = supportedChats
            let activeSession = currentSession ?? session
            startRealtimeIfNeeded(for: activeSession)
            await subscribeRealtimeIfNeeded(to: supportedChats.map(\.id), session: activeSession)
        } catch is CancellationError {
            return
        } catch {
            guard currentSession?.user.id == session.user.id else { return }
            chatsErrorMessage = userMessage(for: error)
        }
    }

    func loadPublicChannels() async throws {
        guard let session = currentSession else { throw CancellationError() }
        guard !isLoadingPublicChannels else { return }
        isLoadingPublicChannels = true
        defer { isLoadingPublicChannels = false }
        let channels = try await authorizedRequest(for: session) { token in
            try await self.client.publicChannels(accessToken: token)
        }
        guard currentSession?.user.id == session.user.id else { throw CancellationError() }
        publicChannels = channels.filter { $0.type == "branch" }
    }

    func members(for chat: RemoteChat) async throws -> [RemoteChatMember] {
        guard let session = currentSession, let chatID = UUID(uuidString: chat.id) else { throw CancellationError() }
        let members = try await authorizedRequest(for: session) { token in
            try await self.client.chatMembers(chatID: chatID, isChannel: chat.type == "branch", accessToken: token)
        }
        guard currentSession?.user.id == session.user.id else { throw CancellationError() }
        return members
    }

    func setChannelNotifications(_ enabled: Bool, for chatID: String) async throws {
        guard let session = currentSession, let id = UUID(uuidString: chatID) else { throw CancellationError() }
        let updated = try await authorizedRequest(for: session) { token in
            try await self.client.updateChannelNotifications(chatID: id, enabled: enabled, accessToken: token)
        }
        guard currentSession?.user.id == session.user.id else { throw CancellationError() }
        upsertChat(updated)
    }

    func setChannelSubscription(_ subscribed: Bool, for chatID: String) async throws {
        guard let session = currentSession, let id = UUID(uuidString: chatID) else { throw CancellationError() }
        let updated = try await authorizedRequest(for: session) { token in
            try await self.client.setChannelSubscription(chatID: id, subscribed: subscribed, accessToken: token)
        }
        guard currentSession?.user.id == session.user.id else { throw CancellationError() }
        upsertChat(updated)
        if subscribed {
            await subscribeRealtimeIfNeeded(to: [updated.id], session: session)
        }
    }

    func messages(for chatID: String) -> [RemoteChatMessage] {
        messagesByChatID[chatID] ?? []
    }

    func setActiveChat(_ chatID: String?) {
        activeChatID = chatID
    }

    func sendRealtimeActivity(_ event: String, chatID: String, mediaType: String? = nil) {
        guard let socket = realtimeSocket, realtimeConnected else { return }
        var payload = ["event": event, "chat_id": chatID]
        if let mediaType { payload["media_type"] = mediaType }
        Task { [weak self] in
            try? await self?.sendRealtimeEvent(payload, through: socket)
        }
    }

    func activity(for chatID: String) -> ChatActivity? {
        activitiesByChatID[chatID]
    }

    func isLoadingMessages(for chatID: String) -> Bool {
        loadingMessageChatIDs.contains(chatID)
    }

    func isLoadingOlderMessages(for chatID: String) -> Bool {
        loadingOlderMessageChatIDs.contains(chatID)
    }

    func canLoadOlderMessages(for chatID: String) -> Bool {
        canLoadOlderMessagesByChatID[chatID] ?? false
    }

    func messageError(for chatID: String) -> String? {
        messageErrorsByChatID[chatID]
    }

    func isSendingMessage(to chatID: String) -> Bool {
        sendingMessageChatIDs.contains(chatID)
    }

    func sendError(for chatID: String) -> String? {
        sendErrorsByChatID[chatID]
    }

    func draft(for chatID: String) -> String { draftsByChatID[chatID] ?? "" }

    func setDraft(_ draft: String, for chatID: String) {
        draftsByChatID[chatID] = draft.isEmpty ? nil : draft
    }

    func searchPeople(_ query: String) async throws -> [RemoteSearchPerson] {
        guard let session = currentSession else { throw CancellationError() }
        let users = try await authorizedRequest(for: session) {
            try await self.client.searchPeople(query: query, accessToken: $0)
        }
        guard currentSession?.user.id == session.user.id else { throw CancellationError() }
        return users.filter { $0.id != UUID(uuidString: session.user.id) }
    }

    func searchMessages(_ query: String) async throws -> [RemoteChatMessage] {
        guard let session = currentSession else { throw CancellationError() }
        let messages = try await authorizedRequest(for: session) {
            try await self.client.searchMessages(query: query, accessToken: $0)
        }
        guard currentSession?.user.id == session.user.id else { throw CancellationError() }
        return messages
    }

    func openSearchChat(userID: UUID? = nil, chatID: String? = nil) async throws -> RemoteChat {
        guard let session = currentSession else { throw CancellationError() }
        if let chatID, let existing = chats.first(where: { $0.id == chatID }) { return existing }
        let chat = try await authorizedRequest(for: session) { token in
            if let userID { return try await self.client.directChat(userID: userID, accessToken: token) }
            guard let chatID, let id = UUID(uuidString: chatID) else { throw CancellationError() }
            return try await self.client.chat(chatID: id, accessToken: token)
        }
        guard currentSession?.user.id == session.user.id else { throw CancellationError() }
        if let index = chats.firstIndex(where: { $0.id == chat.id }) {
            chats[index] = chat
        } else {
            chats.insert(chat, at: 0)
        }
        return chat
    }

    func loadMessages(chatID: String) async {
        guard let session = currentSession else { return }
        guard session.user.legalDocumentsCurrent else {
            messageErrorsByChatID[chatID] = "Для загрузки сообщений необходимо принять актуальные документы."
            return
        }
        guard !loadingMessageChatIDs.contains(chatID), !loadingOlderMessageChatIDs.contains(chatID) else { return }

        loadingMessageChatIDs.insert(chatID)
        messageErrorsByChatID[chatID] = nil
        defer { loadingMessageChatIDs.remove(chatID) }

        do {
            let response = try await authorizedRequest(for: session) { accessToken in
                try await self.client.messages(chatID: chatID, accessToken: accessToken)
            }
            guard currentSession?.user.id == session.user.id else { return }

            messagesByChatID[chatID] = mergedMessages(response, with: messagesByChatID[chatID] ?? [])
            canLoadOlderMessagesByChatID[chatID] = response.count == messagesPageSize
            if activeChatID == chatID, let activeSession = currentSession {
                await markIncomingMessagesRead(chatID: chatID, session: activeSession)
            }
        } catch is CancellationError {
            return
        } catch {
            guard currentSession?.user.id == session.user.id else { return }
            messageErrorsByChatID[chatID] = userMessage(for: error)
        }
    }

    func loadOlderMessages(chatID: String) async {
        guard let session = currentSession else { return }
        guard session.user.legalDocumentsCurrent else {
            messageErrorsByChatID[chatID] = "Для загрузки сообщений необходимо принять актуальные документы."
            return
        }
        guard canLoadOlderMessages(for: chatID),
              !loadingMessageChatIDs.contains(chatID),
              !loadingOlderMessageChatIDs.contains(chatID),
              let oldestMessage = messagesByChatID[chatID]?.first else {
            return
        }

        loadingOlderMessageChatIDs.insert(chatID)
        messageErrorsByChatID[chatID] = nil
        defer { loadingOlderMessageChatIDs.remove(chatID) }

        do {
            let response = try await authorizedRequest(for: session) { accessToken in
                try await self.client.messages(
                    chatID: chatID,
                    cursor: oldestMessage.createdAt,
                    cursorID: oldestMessage.id,
                    accessToken: accessToken
                )
            }
            guard currentSession?.user.id == session.user.id else { return }

            messagesByChatID[chatID] = mergedMessages(response, with: messagesByChatID[chatID] ?? [])
            canLoadOlderMessagesByChatID[chatID] = response.count == messagesPageSize
            if activeChatID == chatID, let activeSession = currentSession {
                await markIncomingMessagesRead(chatID: chatID, session: activeSession)
            }
        } catch is CancellationError {
            return
        } catch {
            guard currentSession?.user.id == session.user.id else { return }
            messageErrorsByChatID[chatID] = userMessage(for: error)
        }
    }

    func sendPlainTextMessage(_ text: String, to chatID: String, replyingTo messageID: String? = nil) async -> Bool {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else {
            sendErrorsByChatID[chatID] = "Введите сообщение."
            return false
        }
        guard trimmedText.count <= 4_000 else {
            sendErrorsByChatID[chatID] = "Сообщение не может быть длиннее 4 000 символов."
            return false
        }
        guard let session = currentSession else {
            sendErrorsByChatID[chatID] = "Войдите в аккаунт, чтобы отправить сообщение."
            return false
        }
        guard session.user.legalDocumentsCurrent else {
            sendErrorsByChatID[chatID] = "Для отправки сообщений необходимо принять актуальные документы."
            return false
        }
        guard !sendingMessageChatIDs.contains(chatID) else { return false }

        sendingMessageChatIDs.insert(chatID)
        sendErrorsByChatID[chatID] = nil
        defer { sendingMessageChatIDs.remove(chatID) }

        do {
            let message = try await authorizedRequest(for: session) { accessToken in
                try await self.client.sendPlainTextMessage(
                    chatID: chatID,
                    text: trimmedText,
                    replyToMessageID: messageID,
                    accessToken: accessToken
                )
            }
            guard currentSession?.user.id == session.user.id else { return false }

            upsert(message)
            return true
        } catch is CancellationError {
            return false
        } catch {
            guard currentSession?.user.id == session.user.id else { return false }
            sendErrorsByChatID[chatID] = userMessage(for: error)
            return false
        }
    }

    func sendAttachment(_ draft: ChatAttachmentDraft, to chatID: String, replyingTo messageID: String? = nil) async -> (Bool, ChatAttachmentDraft) {
        guard let session = currentSession else {
            sendErrorsByChatID[chatID] = "Войдите в аккаунт, чтобы отправить вложение."
            return (false, draft)
        }
        guard session.user.legalDocumentsCurrent else {
            sendErrorsByChatID[chatID] = "Для отправки сообщений необходимо принять актуальные документы."
            return (false, draft)
        }
        guard !sendingMessageChatIDs.contains(chatID) else { return (false, draft) }

        sendingMessageChatIDs.insert(chatID)
        sendErrorsByChatID[chatID] = nil
        defer { sendingMessageChatIDs.remove(chatID) }

        var retainedDraft = draft
        do {
            let request: ChatAttachmentMessageRequest
            switch draft.content {
            case .sticker(let sticker):
                request = ChatAttachmentMessageRequest(sticker: sticker, replyToMessageID: messageID)
            case .file(let file):
                let upload: ChatUpload
                if let existing = draft.upload {
                    upload = existing
                } else {
                    upload = try await authorizedRequest(for: session) { token in
                        try await self.client.uploadChatAttachment(file, accessToken: token)
                    }
                    retainedDraft.upload = upload
                }
                request = ChatAttachmentMessageRequest(file: file, upload: upload, replyToMessageID: messageID)
            }

            let message = try await authorizedRequest(for: session) { token in
                try await self.client.sendAttachmentMessage(chatID: chatID, request: request, accessToken: token)
            }
            guard currentSession?.user.id == session.user.id else { return (false, retainedDraft) }
            upsert(message)
            return (true, retainedDraft)
        } catch is CancellationError {
            return (false, retainedDraft)
        } catch {
            guard currentSession?.user.id == session.user.id else { return (false, retainedDraft) }
            sendErrorsByChatID[chatID] = userMessage(for: error)
            return (false, retainedDraft)
        }
    }

    func downloadAttachment(_ message: RemoteChatMessage) async throws -> Data {
        guard let mediaURL = message.mediaURL, let session = currentSession else {
            throw ChatAttachmentError.unavailable
        }
        return try await authorizedRequest(for: session) { token in
            try await self.client.downloadPrivateMedia(path: mediaURL, accessToken: token)
        }
    }

    func editTextMessage(_ text: String, messageID: String, in chatID: String) async -> Bool {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.count <= 4_000 else {
            sendErrorsByChatID[chatID] = value.isEmpty ? "Введите сообщение." : "Сообщение не может быть длиннее 4 000 символов."
            return false
        }
        guard let session = currentSession else { return false }
        do {
            let message = try await authorizedRequest(for: session) { token in
                try await self.client.editTextMessage(chatID: chatID, messageID: messageID, text: value, accessToken: token)
            }
            guard currentSession?.user.id == session.user.id else { return false }
            upsert(message)
            sendErrorsByChatID[chatID] = nil
            return true
        } catch {
            guard currentSession?.user.id == session.user.id else { return false }
            sendErrorsByChatID[chatID] = userMessage(for: error)
            return false
        }
    }

    func deleteMessage(_ messageID: String, in chatID: String) async -> Bool {
        guard let session = currentSession else { return false }
        do {
            let message = try await authorizedRequest(for: session) { token in
                try await self.client.deleteMessage(chatID: chatID, messageID: messageID, accessToken: token)
            }
            guard currentSession?.user.id == session.user.id else { return false }
            upsert(message)
            return true
        } catch {
            guard currentSession?.user.id == session.user.id else { return false }
            sendErrorsByChatID[chatID] = userMessage(for: error)
            return false
        }
    }

    func toggleReaction(_ emoji: String, on messageID: String, in chatID: String) async -> Bool {
        guard let session = currentSession else { return false }
        do {
            let message = try await authorizedRequest(for: session) { token in
                try await self.client.toggleReaction(chatID: chatID, messageID: messageID, emoji: emoji, accessToken: token)
            }
            guard currentSession?.user.id == session.user.id else { return false }
            upsert(message)
            return true
        } catch {
            guard currentSession?.user.id == session.user.id else { return false }
            sendErrorsByChatID[chatID] = userMessage(for: error)
            return false
        }
    }

    func togglePin(_ messageID: String, in chatID: String) async -> Bool {
        guard let session = currentSession else { return false }
        do {
            let chat = try await authorizedRequest(for: session) { token in
                try await self.client.togglePin(chatID: chatID, messageID: messageID, accessToken: token)
            }
            guard currentSession?.user.id == session.user.id else { return false }
            if let index = chats.firstIndex(where: { $0.id == chatID }) {
                chats[index] = chat
            }
            messagesByChatID[chatID] = (messagesByChatID[chatID] ?? []).map { message in
                var updated = message
                updated.isPinned = message.id == chat.pinnedMessageID
                return updated
            }
            return true
        } catch {
            guard currentSession?.user.id == session.user.id else { return false }
            sendErrorsByChatID[chatID] = userMessage(for: error)
            return false
        }
    }

    func clearSendError(for chatID: String) {
        sendErrorsByChatID[chatID] = nil
    }

    func setAttachmentError(_ message: String, for chatID: String) {
        sendErrorsByChatID[chatID] = message
    }

    func clearError() {
        errorMessage = nil
    }

    func clearRegistrationError() {
        registrationErrorMessage = nil
    }

    private func authorizedRequest<Response>(
        for session: AuthSession,
        operation: (String) async throws -> Response
    ) async throws -> Response {
        do {
            return try await operation(session.accessToken)
        } catch {
            guard isAccessTokenFailure(error) else { throw error }
        }

        let refreshedSession: AuthSession
        do {
            refreshedSession = try await client.refresh(refreshToken: session.refreshToken)
            guard try store.saveSessionIfCurrent(session, next: refreshedSession) else {
                synchronizeStateWithStoredSession()
                throw CancellationError()
            }
            state = .authenticated(refreshedSession)
        } catch {
            if isAuthorizationFailure(error) {
                clearStoredSessionIfCurrent(session)
            }
            throw error
        }

        do {
            return try await operation(refreshedSession.accessToken)
        } catch {
            if isAccessTokenFailure(error) {
                clearStoredSessionIfCurrent(refreshedSession)
            }
            throw error
        }
    }

    private func markIncomingMessagesRead(chatID: String, session: AuthSession) async {
        let messages = messagesByChatID[chatID] ?? []
        var seenMessageIDs = Set<String>()
        let messageIDs = messages.compactMap { message -> String? in
            guard message.senderID != session.user.id,
                  message.deletedAt == nil,
                  seenMessageIDs.insert(message.id).inserted else {
                return nil
            }
            return message.id
        }

        guard !messageIDs.isEmpty else { return }

        var offset = 0
        while offset < messageIDs.count {
            guard currentSession?.user.id == session.user.id else { return }
            let endIndex = min(offset + 100, messageIDs.count)
            let chunk = Array(messageIDs[offset..<endIndex])

            do {
                let updatedMessages = try await authorizedRequest(for: session) { accessToken in
                    try await self.client.markMessagesRead(
                        chatID: chatID,
                        messageIDs: chunk,
                        accessToken: accessToken
                    )
                }
                guard currentSession?.user.id == session.user.id else { return }
                messagesByChatID[chatID] = mergedMessages(updatedMessages, with: messagesByChatID[chatID] ?? [])
                if let index = chats.firstIndex(where: { $0.id == chatID }) {
                    chats[index] = chats[index].replacingUnreadCount(with: 0)
                }
            } catch {
                return
            }

            offset = endIndex
        }
    }

    private func mergedMessages(
        _ incoming: [RemoteChatMessage],
        with existing: [RemoteChatMessage]
    ) -> [RemoteChatMessage] {
        var messages: [String: RemoteChatMessage] = [:]
        for message in existing {
            messages[message.id] = message
        }
        for message in incoming {
            messages[message.id] = message
        }
        return messages.values.sorted(by: RemoteChatMessage.isOrderedBefore)
    }

    private func upsert(_ message: RemoteChatMessage) {
        messagesByChatID[message.chatID] = mergedMessages([message], with: messagesByChatID[message.chatID] ?? [])
        guard let index = chats.firstIndex(where: { $0.id == message.chatID }) else { return }
        let chat = chats[index]

        if chat.lastMessageID == message.id {
            chats[index] = chat.replacingLatestMessage(with: message)
        } else if chat.lastMessage == nil || message.createdAt > (chat.lastMessage?.createdAt ?? "") {
            updateChatPreview(with: message)
        }
    }

    private func startRealtimeIfNeeded(for session: AuthSession) {
        guard realtimeSessionID != session.user.id else { return }
        realtimeTask?.cancel()
        realtimeSocket?.cancel(with: .goingAway, reason: nil)
        realtimeSessionID = session.user.id
        realtimeTask = Task { [weak self] in
            await self?.runRealtime(session: session)
        }
    }

    private func runRealtime(session: AuthSession) async {
        var retryDelay: UInt64 = 1
        while !Task.isCancelled, currentSession?.user.id == session.user.id {
            let activeSession = currentSession ?? session
            let socket = URLSession.shared.webSocketTask(with: client.websocketURL)
            realtimeSocket = socket
            realtimeSubscribedChatIDs = []
            socket.resume()
            do {
                try await sendRealtimeEvent(
                    ["event": "connection.authenticate", "token": activeSession.accessToken, "platform": "iphone"],
                    through: socket
                )
                retryDelay = 1
                while !Task.isCancelled, currentSession?.user.id == session.user.id {
                    let frame = try await socket.receive()
                    guard case let .string(text) = frame,
                          let data = text.data(using: .utf8),
                          let event = try? JSONDecoder().decode(RealtimeMessageEvent.self, from: data) else { continue }
                    if event.event.hasPrefix("call.") {
                        NotificationCenter.default.post(name: .araChatCallSignal, object: nil, userInfo: ["frame": data])
                    }
                    if event.event == "connection.authenticated" {
                        realtimeConnected = true
                        try await subscribeRealtimeIfNeeded(to: chats.map(\.id), through: socket)
                    }
                    await handleRealtime(event, session: session)
                }
            } catch {
                realtimeConnected = false
                socket.cancel(with: .goingAway, reason: nil)
                guard !Task.isCancelled, currentSession?.user.id == session.user.id else { return }
                try? await Task.sleep(nanoseconds: retryDelay * 1_000_000_000)
                retryDelay = min(retryDelay * 2, 15)
            }
        }
        realtimeConnected = false
    }

    private func sendRealtimeEvent(_ payload: [String: Any], through socket: URLSessionWebSocketTask) async throws {
        let data = try JSONSerialization.data(withJSONObject: payload)
        let text = String(decoding: data, as: UTF8.self)
        try await socket.send(.string(text))
    }

    private func subscribeRealtimeIfNeeded(to chatIDs: [String], session: AuthSession) async {
        guard realtimeConnected,
              realtimeSessionID == session.user.id,
              let socket = realtimeSocket else { return }
        try? await subscribeRealtimeIfNeeded(to: chatIDs, through: socket)
    }

    private func subscribeRealtimeIfNeeded(to chatIDs: [String], through socket: URLSessionWebSocketTask) async throws {
        for chatID in chatIDs where !realtimeSubscribedChatIDs.contains(chatID) {
            try await sendRealtimeEvent(["event": "chat.subscribe", "chat_id": chatID], through: socket)
            realtimeSubscribedChatIDs.insert(chatID)
        }
    }

    private func handleRealtime(_ event: RealtimeMessageEvent, session: AuthSession) async {
        guard currentSession?.user.id == session.user.id else { return }
        switch event.event {
        case "presence.status":
            guard let chatID = event.chatID,
                  let userID = event.userID,
                  userID != session.user.id,
                  let isOnline = event.isOnline else { return }
            guard let index = chats.firstIndex(where: { $0.id == chatID }) else { return }
            chats[index] = chats[index].replacingPeerPresence(
                userID: userID,
                isOnline: isOnline,
                lastSeenAt: event.lastSeenAt,
                activePlatforms: event.activePlatforms ?? []
            )
        case "typing.started":
            setActivity(.typing, for: event)
        case "file.uploading":
            let activity: ChatActivity
            switch event.mediaType {
            case "photo": activity = .sendingPhoto
            case "video": activity = .sendingVideo
            default: activity = .sendingFile
            }
            setActivity(activity, for: event, duration: 8)
        case "voice.uploading":
            setActivity(.sendingVoice, for: event, duration: 8)
        case "voice.recording":
            setActivity(.recordingVoice, for: event, duration: 6)
        case "voice.recording.stopped", "typing.stopped":
            clearActivity(for: event.chatID)
        case "message.created", "message.updated", "message.deleted", "message.reactions_updated", "message.read":
            guard let message = event.message, message.chatID == event.chatID else { return }
            upsert(message)
            if event.event == "message.created", message.senderID != session.user.id,
               activeChatID != message.chatID,
               let index = chats.firstIndex(where: { $0.id == message.chatID }) {
                chats[index] = chats[index].replacingUnreadCount(with: chats[index].unreadCount + 1)
            }
            if event.event == "message.created", message.senderID != session.user.id,
               activeChatID == message.chatID,
               loadingMessageChatIDs.contains(message.chatID) == false {
                await markIncomingMessagesRead(chatID: message.chatID, session: session)
            }
        case "message.pin_updated":
            guard let chat = event.chat, let index = chats.firstIndex(where: { $0.id == chat.id }) else { return }
            chats[index] = chat
            messagesByChatID[chat.id] = (messagesByChatID[chat.id] ?? []).map { message in
                var updated = message
                updated.isPinned = message.id == chat.pinnedMessageID
                return updated
            }
        default:
            break
        }
    }

    private func setActivity(_ activity: ChatActivity, for event: RealtimeMessageEvent, duration: UInt64 = 4) {
        guard let chatID = event.chatID,
              event.userID != nil,
              event.userID != currentSession?.user.id else { return }
        activityExpiryTasks[chatID]?.cancel()
        activitiesByChatID[chatID] = activity
        activityExpiryTasks[chatID] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: duration * 1_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.clearActivity(for: chatID)
            }
        }
    }

    private func clearActivity(for chatID: String?) {
        guard let chatID else { return }
        activityExpiryTasks[chatID]?.cancel()
        activityExpiryTasks[chatID] = nil
        activitiesByChatID[chatID] = nil
    }

    private func updateChatPreview(with message: RemoteChatMessage) {
        guard let index = chats.firstIndex(where: { $0.id == message.chatID }) else { return }
        let updatedChat = chats.remove(at: index).replacingLatestMessage(with: message)
        chats.insert(updatedChat, at: 0)
    }

    private func upsertChat(_ chat: RemoteChat) {
        if let index = chats.firstIndex(where: { $0.id == chat.id }) {
            if chat.type == "branch" && !chat.isSubscribed {
                chats.remove(at: index)
            } else {
                chats[index] = chat
            }
        } else if chat.isMainListSupported && (chat.type != "branch" || chat.isSubscribed) {
            chats.insert(chat, at: 0)
        }
        if let index = publicChannels.firstIndex(where: { $0.id == chat.id }) {
            publicChannels[index] = chat
        }
    }

    private func resetChats() {
        realtimeTask?.cancel()
        realtimeTask = nil
        realtimeSocket?.cancel(with: .goingAway, reason: nil)
        realtimeSocket = nil
        realtimeSessionID = nil
        realtimeSubscribedChatIDs = []
        realtimeConnected = false
        activityExpiryTasks.values.forEach { $0.cancel() }
        activityExpiryTasks = [:]
        activitiesByChatID = [:]
        activeChatID = nil
        chats = []
        publicChannels = []
        isLoadingPublicChannels = false
        isLoadingChats = false
        chatsErrorMessage = nil
        messagesByChatID = [:]
        loadingMessageChatIDs = []
        loadingOlderMessageChatIDs = []
        canLoadOlderMessagesByChatID = [:]
        messageErrorsByChatID = [:]
        sendingMessageChatIDs = []
        sendErrorsByChatID = [:]
        draftsByChatID = [:]
    }

    private func saveUpdatedSession(_ next: AuthSession, ifCurrent expected: AuthSession) {
        do {
            if try store.saveSessionIfCurrent(expected, next: next) {
                state = .authenticated(next)
            } else {
                synchronizeStateWithStoredSession()
            }
        } catch {
            errorMessage = userMessage(for: error)
        }
    }

    private func clearStoredSessionIfCurrent(_ expected: AuthSession) {
        do {
            if try store.clearSessionIfCurrent(expected) {
                resetChats()
                state = .anonymous
            } else {
                synchronizeStateWithStoredSession()
            }
        } catch {
            resetChats()
            state = .anonymous
        }
    }

    private func synchronizeStateWithStoredSession() {
        do {
            let storedSession = try store.loadSession()
            if storedSession?.user.id != currentSession?.user.id {
                resetChats()
            }
            state = storedSession.map(SessionState.authenticated) ?? .anonymous
        } catch {
            resetChats()
            state = .anonymous
        }
    }

    private func isAccessTokenFailure(_ error: Error) -> Bool {
        guard let apiError = error as? APIError else { return false }
        return apiError.statusCode == 401
    }

    private func isAuthorizationFailure(_ error: Error) -> Bool {
        guard let apiError = error as? APIError else { return false }
        return apiError.statusCode == 401 || apiError.statusCode == 403
    }

    func userMessage(for error: Error) -> String {
        if let apiError = error as? APIError {
            if apiError.code == "interaction_blocked" {
                return "Этот диалог недоступен."
            }
            return apiError.userMessage
        }

        if error is URLError {
            return "Не удалось подключиться к серверу. Проверьте интернет-соединение и попробуйте ещё раз."
        }

        if error is DecodingError {
            return "Сервер вернул неполные данные. Попробуйте позже."
        }

        if let localizedError = error as? LocalizedError,
           let description = localizedError.errorDescription,
           !description.isEmpty {
            return description
        }

        return "Не удалось выполнить запрос. Попробуйте ещё раз."
    }

    private func isValidRegistrationDisplayName(_ value: String) -> Bool {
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

    private func isValidRegistrationUsername(_ value: String) -> Bool {
        (3...32).contains(value.count) && value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private func isValidRegistrationPassword(_ value: String) -> Bool {
        (5...30).contains(value.count) && value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private func isValidRegistrationPIN(_ value: String) -> Bool {
        (4...8).contains(value.count) && value.allSatisfy(\.isNumber)
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
