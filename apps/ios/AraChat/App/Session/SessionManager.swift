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
    @Published private(set) var isLoadingChats = false
    @Published private(set) var chatsErrorMessage: String?
    @Published private(set) var messagesByChatID: [String: [RemoteChatMessage]] = [:]
    @Published private(set) var loadingMessageChatIDs: Set<String> = []
    @Published private(set) var loadingOlderMessageChatIDs: Set<String> = []
    @Published private(set) var canLoadOlderMessagesByChatID: [String: Bool] = [:]
    @Published private(set) var messageErrorsByChatID: [String: String] = [:]
    @Published private(set) var sendingMessageChatIDs: Set<String> = []
    @Published private(set) var sendErrorsByChatID: [String: String] = [:]

    private let client: APIClient
    private let store: AuthSessionStoring
    private let messagesPageSize = 100
    private var didBootstrap = false
    private var isBootstrapping = false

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

            chats = response.filter(\.isMainListSupported)
        } catch is CancellationError {
            return
        } catch {
            guard currentSession?.user.id == session.user.id else { return }
            chatsErrorMessage = userMessage(for: error)
        }
    }

    func messages(for chatID: String) -> [RemoteChatMessage] {
        messagesByChatID[chatID] ?? []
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
            if let activeSession = currentSession {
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
            if let activeSession = currentSession {
                await markIncomingMessagesRead(chatID: chatID, session: activeSession)
            }
        } catch is CancellationError {
            return
        } catch {
            guard currentSession?.user.id == session.user.id else { return }
            messageErrorsByChatID[chatID] = userMessage(for: error)
        }
    }

    func sendPlainTextMessage(_ text: String, to chatID: String) async -> Bool {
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
                    accessToken: accessToken
                )
            }
            guard currentSession?.user.id == session.user.id else { return false }

            messagesByChatID[chatID] = mergedMessages([message], with: messagesByChatID[chatID] ?? [])
            updateChatPreview(with: message)
            return true
        } catch is CancellationError {
            return false
        } catch {
            guard currentSession?.user.id == session.user.id else { return false }
            sendErrorsByChatID[chatID] = userMessage(for: error)
            return false
        }
    }

    func clearSendError(for chatID: String) {
        sendErrorsByChatID[chatID] = nil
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

    private func updateChatPreview(with message: RemoteChatMessage) {
        guard let index = chats.firstIndex(where: { $0.id == message.chatID }) else { return }
        let updatedChat = chats.remove(at: index).replacingLatestMessage(with: message)
        chats.insert(updatedChat, at: 0)
    }

    private func resetChats() {
        chats = []
        isLoadingChats = false
        chatsErrorMessage = nil
        messagesByChatID = [:]
        loadingMessageChatIDs = []
        loadingOlderMessageChatIDs = []
        canLoadOlderMessagesByChatID = [:]
        messageErrorsByChatID = [:]
        sendingMessageChatIDs = []
        sendErrorsByChatID = [:]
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

    private func userMessage(for error: Error) -> String {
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
