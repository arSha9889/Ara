import Foundation

protocol HTTPTransport {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: HTTPTransport {}

enum AppAPIConfiguration {
    static var baseURL: URL {
        let configuredURL = Bundle.main.object(forInfoDictionaryKey: "AraChatAPIBaseURL") as? String
        let url = configuredURL.flatMap(URL.init(string:))

        if let url, url.scheme?.lowercased() == "https", url.host != nil {
            return url
        }

        return URL(string: "https://aramsg.ru")!
    }
}

struct RemoteChatPeer: Decodable, Equatable {
    let id: String
    let displayName: String
    let username: String
    let avatarType: String
    let avatarReference: String
    let isOnline: Bool
    let lastSeenAt: String?
    let activePlatforms: [String]
    let isOfficial: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case username
        case avatarType = "avatar_type"
        case avatarReference = "avatar_ref"
        case isOnline = "is_online"
        case lastSeenAt = "last_seen_at"
        case activePlatforms = "active_platforms"
        case isOfficial = "is_official"
    }
}

struct RemoteChatPreviewMessage: Decodable, Equatable {
    let id: String
    let senderID: String
    let type: String
    let payload: String
    let mediaName: String?
    let encryptionState: String
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case senderID = "sender_id"
        case type
        case payload
        case mediaName = "media_name"
        case encryptionState = "encryption_state"
        case createdAt = "created_at"
    }
}

struct RemoteChat: Decodable, Equatable, Identifiable {
    let id: String
    let type: String
    let createdAt: String
    let updatedAt: String
    let lastMessageID: String?
    let pinnedMessageID: String?
    let participantIDs: [String]
    let peer: RemoteChatPeer?
    let lastMessage: RemoteChatPreviewMessage?
    let pinnedMessage: RemoteChatPreviewMessage?
    let unreadCount: Int
    let title: String?
    let slug: String?
    let description: String?
    let avatarReference: String?
    let isOfficial: Bool
    let isPrivate: Bool
    let isSubscribed: Bool
    let subscriberCount: Int
    let canPost: Bool
    let currentRole: String?
    let notificationsEnabled: Bool
    let wallpaperID: String

    enum CodingKeys: String, CodingKey {
        case id
        case type
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case lastMessageID = "last_message_id"
        case pinnedMessageID = "pinned_message_id"
        case participantIDs = "participant_ids"
        case peer
        case lastMessage = "last_message"
        case pinnedMessage = "pinned_message"
        case unreadCount = "unread_count"
        case title
        case slug
        case description
        case avatarReference = "avatar_ref"
        case isOfficial = "is_official"
        case isPrivate = "is_private"
        case isSubscribed = "is_subscribed"
        case subscriberCount = "subscriber_count"
        case canPost = "can_post"
        case currentRole = "current_role"
        case notificationsEnabled = "notifications_enabled"
        case wallpaperID = "wallpaper_id"
    }

    var isMainListSupported: Bool {
        switch type {
        case "direct", "saved", "group":
            return true
        default:
            return false
        }
    }

    var displayTitle: String {
        switch type {
        case "saved":
            return "Сохранённые сообщения"
        case "group":
            return title?.trimmedNonEmpty ?? "Группа"
        case "direct":
            return peer?.displayName.trimmedNonEmpty ?? peer?.username.trimmedNonEmpty ?? "Личный чат"
        default:
            return title?.trimmedNonEmpty ?? "Чат"
        }
    }

    var symbol: String {
        switch type {
        case "saved": return "bookmark.fill"
        case "group": return "person.3.fill"
        case "branch": return "megaphone.fill"
        default: return "person.fill"
        }
    }

    var isOnline: Bool {
        type == "direct" && (peer?.isOnline ?? false)
    }

    var isOfficialAccount: Bool {
        isOfficial || (peer?.isOfficial ?? false)
    }

    func previewText(currentUserID: String) -> String {
        guard let lastMessage else {
            return "Нет сообщений"
        }

        let content: String
        if lastMessage.encryptionState == "e2ee_web_v1" {
            content = "Зашифрованное сообщение"
        } else {
            switch lastMessage.type {
            case "text", "emoji":
                content = lastMessage.payload.trimmedNonEmpty ?? "Сообщение"
            case "photo":
                content = "Фото"
            case "video":
                content = "Видео"
            case "video_note":
                content = "Видеосообщение"
            case "voice":
                content = "Голосовое сообщение"
            case "sticker":
                content = "Стикер"
            case "file":
                content = lastMessage.mediaName?.trimmedNonEmpty ?? "Файл"
            case "call":
                content = "Звонок"
            case "system":
                content = lastMessage.payload.trimmedNonEmpty ?? "Системное сообщение"
            default:
                content = lastMessage.payload.trimmedNonEmpty ?? "Сообщение"
            }
        }

        return lastMessage.senderID == currentUserID ? "Вы: \(content)" : content
    }

    func updatedTimeLabel(now: Date = Date()) -> String {
        guard let date = Self.decodeDate(updatedAt) else { return "" }
        let calendar = Calendar.current

        if calendar.isDateInToday(date) {
            return DateFormatter.localizedString(from: date, dateStyle: .none, timeStyle: .short)
        }

        if calendar.isDateInYesterday(date) {
            return "Вчера"
        }

        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            return DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .none)
        }

        return DateFormatter.localizedString(from: date, dateStyle: .short, timeStyle: .none)
    }

    func replacingLatestMessage(with message: RemoteChatMessage) -> RemoteChat {
        RemoteChat(
            id: id,
            type: type,
            createdAt: createdAt,
            updatedAt: message.createdAt,
            lastMessageID: message.id,
            pinnedMessageID: pinnedMessageID,
            participantIDs: participantIDs,
            peer: peer,
            lastMessage: message.preview,
            pinnedMessage: pinnedMessage,
            unreadCount: unreadCount,
            title: title,
            slug: slug,
            description: description,
            avatarReference: avatarReference,
            isOfficial: isOfficial,
            isPrivate: isPrivate,
            isSubscribed: isSubscribed,
            subscriberCount: subscriberCount,
            canPost: canPost,
            currentRole: currentRole,
            notificationsEnabled: notificationsEnabled,
            wallpaperID: wallpaperID
        )
    }

    private static func decodeDate(_ value: String) -> Date? {
        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractionalFormatter.date(from: value) {
            return date
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }
}

struct RemoteChatMessageAuthor: Decodable, Equatable {
    let id: String
    let displayName: String
    let username: String
    let avatarType: String
    let avatarReference: String
    let isOfficial: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case username
        case avatarType = "avatar_type"
        case avatarReference = "avatar_ref"
        case isOfficial = "is_official"
    }
}

struct RemoteChatMessageReply: Decodable, Equatable {
    let id: String
    let senderID: String
    let type: String
    let payload: String
    let mediaName: String?
    let encryptionState: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case senderID = "sender_id"
        case type
        case payload
        case mediaName = "media_name"
        case encryptionState = "encryption_state"
        case deletedAt = "deleted_at"
    }

    var displayText: String {
        if deletedAt != nil {
            return "Сообщение удалено"
        }
        if encryptionState == "e2ee_web_v1" {
            return "Зашифрованное сообщение"
        }
        if type == "text" || type == "emoji" {
            return payload.trimmedNonEmpty ?? "Сообщение"
        }
        return mediaName?.trimmedNonEmpty ?? RemoteChatMessage.label(for: type)
    }
}

struct RemoteMessageReaction: Decodable, Equatable {
    let emoji: String
    let count: Int
    let reactedByMe: Bool

    enum CodingKeys: String, CodingKey {
        case emoji
        case count
        case reactedByMe = "reacted_by_me"
    }
}

struct RemoteChatMessage: Decodable, Equatable, Identifiable {
    let id: String
    let chatID: String
    let senderID: String
    let author: RemoteChatMessageAuthor?
    let type: String
    let payload: String
    let mediaURL: String?
    let mediaName: String?
    let mediaMimeType: String?
    let mediaSizeBytes: Int?
    let durationSeconds: Double?
    let encryptionState: String
    let deliveryStatus: String
    let replyTo: RemoteChatMessageReply?
    let reactions: [RemoteMessageReaction]
    let commentCount: Int
    let commentsEnabled: Bool
    let createdAt: String
    let editedAt: String?
    let deletedAt: String?
    let isPinned: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case chatID = "chat_id"
        case senderID = "sender_id"
        case author
        case type
        case payload
        case mediaURL = "media_url"
        case mediaName = "media_name"
        case mediaMimeType = "media_mime_type"
        case mediaSizeBytes = "media_size_bytes"
        case durationSeconds = "duration_seconds"
        case encryptionState = "encryption_state"
        case deliveryStatus = "delivery_status"
        case replyTo = "reply_to"
        case reactions
        case commentCount = "comment_count"
        case commentsEnabled = "comments_enabled"
        case createdAt = "created_at"
        case editedAt = "edited_at"
        case deletedAt = "deleted_at"
        case isPinned = "is_pinned"
    }

    var displayText: String {
        if deletedAt != nil {
            return "Сообщение удалено"
        }
        if encryptionState == "e2ee_web_v1" {
            return "Зашифрованное сообщение"
        }
        if type == "text" || type == "emoji" {
            return payload.trimmedNonEmpty ?? "Сообщение"
        }
        return mediaName?.trimmedNonEmpty ?? Self.label(for: type)
    }

    var timeLabel: String {
        guard let date = Self.decodeDate(createdAt) else { return "" }
        return DateFormatter.localizedString(from: date, dateStyle: .none, timeStyle: .short)
    }

    var preview: RemoteChatPreviewMessage {
        RemoteChatPreviewMessage(
            id: id,
            senderID: senderID,
            type: type,
            payload: payload,
            mediaName: mediaName,
            encryptionState: encryptionState,
            createdAt: createdAt
        )
    }

    static func label(for type: String) -> String {
        switch type {
        case "photo": return "Фото"
        case "video": return "Видео"
        case "video_note": return "Видеосообщение"
        case "voice": return "Голосовое сообщение"
        case "sticker": return "Стикер"
        case "file": return "Файл"
        case "call": return "Звонок"
        case "system": return "Системное сообщение"
        default: return "Сообщение"
        }
    }

    static func isOrderedBefore(_ lhs: RemoteChatMessage, _ rhs: RemoteChatMessage) -> Bool {
        switch (decodeDate(lhs.createdAt), decodeDate(rhs.createdAt)) {
        case let (lhsDate?, rhsDate?) where lhsDate != rhsDate:
            return lhsDate < rhsDate
        default:
            return lhs.id < rhs.id
        }
    }

    private static func decodeDate(_ value: String) -> Date? {
        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractionalFormatter.date(from: value) {
            return date
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }
}

private extension String {
    var trimmedNonEmpty: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

struct APIValidationIssue: Decodable, Equatable {
    let location: [String]
    let message: String

    enum CodingKeys: String, CodingKey {
        case location = "loc"
        case message = "msg"
    }

    init(location: [String], message: String) {
        self.location = location
        self.message = message
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        message = try container.decodeIfPresent(String.self, forKey: .message) ?? "Некорректные данные запроса."

        if let values = try? container.decode([String].self, forKey: .location) {
            location = values
        } else if let values = try? container.decode([Int].self, forKey: .location) {
            location = values.map(String.init)
        } else {
            location = []
        }
    }
}

struct APIError: Error, LocalizedError, Equatable {
    let statusCode: Int?
    let code: String?
    let detail: String?
    let validationIssues: [APIValidationIssue]

    init(
        statusCode: Int?,
        code: String? = nil,
        detail: String? = nil,
        validationIssues: [APIValidationIssue] = []
    ) {
        self.statusCode = statusCode
        self.code = code
        self.detail = detail
        self.validationIssues = validationIssues
    }

    var errorDescription: String? {
        userMessage
    }

    var userMessage: String {
        if let firstIssue = validationIssues.first?.message, !firstIssue.isEmpty {
            return firstIssue
        }

        if let detail, !detail.isEmpty {
            return detail
        }

        if let statusCode, (500...599).contains(statusCode) {
            return "Сервер временно недоступен. Попробуйте позже."
        }

        switch statusCode {
        case 401?, 403?:
            return "Не удалось подтвердить авторизацию."
        case 429?:
            return "Слишком много попыток. Попробуйте позже."
        default:
            return "Не удалось выполнить запрос. Попробуйте ещё раз."
        }
    }
}

private struct SendPlainTextMessageRequest: Encodable {
    let text: String
    let type = "text"
    let encryptionState = "plain_web_core"

    enum CodingKeys: String, CodingKey {
        case text
        case type
        case encryptionState = "encryption_state"
    }
}

private struct ReadMessagesRequest: Encodable {
    let messageIDs: [String]

    enum CodingKeys: String, CodingKey {
        case messageIDs = "message_ids"
    }
}

struct APIClient {
    static let live = APIClient(baseURL: AppAPIConfiguration.baseURL)

    private let baseURL: URL
    private let transport: HTTPTransport
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(baseURL: URL, transport: HTTPTransport = URLSession.shared) {
        self.baseURL = baseURL
        self.transport = transport
        encoder = JSONEncoder()
        decoder = JSONDecoder()
    }

    func login(identifier: String, password: String, deviceID: String) async throws -> AuthSession {
        let body = LoginRequest(identifier: identifier, password: password, deviceID: deviceID)
        let response: TokenPairResponse = try await request(
            path: "/api/auth/login",
            method: "POST",
            body: body
        )
        return AuthSession(tokenPair: response)
    }

    func refresh(refreshToken: String) async throws -> AuthSession {
        let body = RefreshRequest(refreshToken: refreshToken)
        let response: TokenPairResponse = try await request(
            path: "/api/auth/refresh",
            method: "POST",
            body: body
        )
        return AuthSession(tokenPair: response)
    }

    func logout(refreshToken: String) async throws {
        let body = LogoutRequest(refreshToken: refreshToken)
        let _: LogoutResponse = try await request(
            path: "/api/auth/logout",
            method: "POST",
            body: body
        )
    }

    func startRegistrationEmailVerification(
        email: String,
        deviceID: String,
        language: String
    ) async throws -> EmailVerificationStartResponse {
        try await request(
            path: "/api/auth/email-verification/start",
            method: "POST",
            body: EmailVerificationStartRequest(email: email, deviceID: deviceID, language: language)
        )
    }

    func confirmRegistrationEmailVerification(
        verificationID: UUID,
        code: String
    ) async throws -> EmailVerificationConfirmResponse {
        try await request(
            path: "/api/auth/email-verification/confirm",
            method: "POST",
            body: EmailVerificationConfirmRequest(verificationID: verificationID, code: code)
        )
    }

    func completeRegistration(_ registration: RegistrationCompletionRequest) async throws -> AuthSession {
        let response: TokenPairResponse = try await request(
            path: "/api/auth/register/complete",
            method: "POST",
            body: registration
        )
        return AuthSession(tokenPair: response)
    }

    func currentUser(accessToken: String) async throws -> AuthUser {
        try await request(
            path: "/api/auth/me",
            method: "GET",
            accessToken: accessToken
        )
    }

    func chats(accessToken: String) async throws -> [RemoteChat] {
        try await request(
            path: "/api/chats",
            method: "GET",
            accessToken: accessToken
        )
    }

    func messages(
        chatID: String,
        cursor: String? = nil,
        cursorID: String? = nil,
        accessToken: String
    ) async throws -> [RemoteChatMessage] {
        var queryItems: [URLQueryItem] = []
        if let cursor {
            queryItems.append(URLQueryItem(name: "cursor", value: cursor))
        }
        if let cursorID {
            queryItems.append(URLQueryItem(name: "cursor_id", value: cursorID))
        }
        return try await request(
            path: "/api/chats/\(chatID)/messages",
            method: "GET",
            queryItems: queryItems,
            accessToken: accessToken
        )
    }

    func sendPlainTextMessage(chatID: String, text: String, accessToken: String) async throws -> RemoteChatMessage {
        try await request(
            path: "/api/chats/\(chatID)/messages",
            method: "POST",
            body: SendPlainTextMessageRequest(text: text),
            accessToken: accessToken
        )
    }

    func markMessagesRead(chatID: String, messageIDs: [String], accessToken: String) async throws -> [RemoteChatMessage] {
        try await request(
            path: "/api/chats/\(chatID)/read",
            method: "POST",
            body: ReadMessagesRequest(messageIDs: messageIDs),
            accessToken: accessToken
        )
    }

    private func request<Response: Decodable>(
        path: String,
        method: String,
        body: Encodable? = nil,
        queryItems: [URLQueryItem] = [],
        accessToken: String? = nil
    ) async throws -> Response {
        var request = URLRequest(url: endpoint(for: path, queryItems: queryItems))
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }

        if let body {
            request.httpBody = try encoder.encode(AnyEncodable(body))
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw error
        }

        guard let response = response as? HTTPURLResponse else {
            throw APIError(statusCode: nil, detail: "Сервер вернул некорректный ответ.")
        }

        guard (200..<300).contains(response.statusCode) else {
            throw apiError(from: data, statusCode: response.statusCode)
        }

        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw APIError(statusCode: response.statusCode, detail: "Сервер вернул неполные данные.")
        }
    }

    private func endpoint(for path: String, queryItems: [URLQueryItem] = []) -> URL {
        let trimmedPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let endpoint = baseURL.appendingPathComponent(trimmedPath)
        guard !queryItems.isEmpty else { return endpoint }

        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        components?.queryItems = queryItems
        return components?.url ?? endpoint
    }

    private func apiError(from data: Data, statusCode: Int) -> APIError {
        guard let payload = try? decoder.decode(APIErrorPayload.self, from: data) else {
            return APIError(statusCode: statusCode)
        }

        return APIError(
            statusCode: statusCode,
            code: payload.code,
            detail: payload.detail,
            validationIssues: payload.validationIssues
        )
    }
}

private struct LogoutResponse: Decodable {
    let status: String
}

private struct APIErrorPayload: Decodable {
    let code: String?
    let detail: String?
    let validationIssues: [APIValidationIssue]

    private enum CodingKeys: String, CodingKey {
        case code
        case detail
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try container.decodeIfPresent(String.self, forKey: .code)

        if let detail = try? container.decode(String.self, forKey: .detail) {
            self.detail = detail
            validationIssues = []
        } else if let issues = try? container.decode([APIValidationIssue].self, forKey: .detail) {
            detail = nil
            validationIssues = issues
        } else {
            detail = nil
            validationIssues = []
        }
    }
}

private struct AnyEncodable: Encodable {
    private let encodeValue: (Encoder) throws -> Void

    init(_ value: Encodable) {
        encodeValue = value.encode
    }

    func encode(to encoder: Encoder) throws {
        try encodeValue(encoder)
    }
}
