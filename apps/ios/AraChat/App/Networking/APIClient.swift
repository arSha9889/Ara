import Foundation

protocol HTTPTransport {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
    func upload(for request: URLRequest, fromFile url: URL) async throws -> (Data, URLResponse)
}

extension URLSession: HTTPTransport {}

extension HTTPTransport {
    func upload(for request: URLRequest, fromFile url: URL) async throws -> (Data, URLResponse) {
        try await URLSession.shared.upload(for: request, fromFile: url)
    }
}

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

    func replacingPresence(isOnline: Bool, lastSeenAt: String?, activePlatforms: [String]) -> RemoteChatPeer {
        RemoteChatPeer(
            id: id,
            displayName: displayName,
            username: username,
            avatarType: avatarType,
            avatarReference: avatarReference,
            isOnline: isOnline,
            lastSeenAt: lastSeenAt,
            activePlatforms: activePlatforms,
            isOfficial: isOfficial
        )
    }

    func presenceLabel(language: AppLanguage, now: Date = Date()) -> String {
        guard !isOnline else {
            return AppLocalization.string("Online", language: language)
        }
        guard let lastSeenAt, let date = Self.decodeDate(lastSeenAt) else {
            return AppLocalization.string("Offline", language: language)
        }

        if now.timeIntervalSince(date) < 24 * 60 * 60 {
            let formatter = DateFormatter()
            formatter.locale = language.locale
            formatter.dateStyle = .none
            formatter.timeStyle = .short
            return AppLocalization.formatted(
                "Was recently at %@",
                language: language,
                formatter.string(from: date)
            )
        }

        let formatter = DateFormatter()
        formatter.locale = language.locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private static func decodeDate(_ value: String) -> Date? {
        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractionalFormatter.date(from: value) { return date }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }
}

struct RemoteChatMember: Decodable, Equatable, Identifiable {
    let userID: UUID
    let displayName: String
    let username: String
    let avatarType: String
    let avatarReference: String
    let role: String
    let joinedAt: String

    var id: UUID { userID }

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case displayName = "display_name"
        case username
        case avatarType = "avatar_type"
        case avatarReference = "avatar_ref"
        case role
        case joinedAt = "joined_at"
    }
}

private struct BranchNotificationsUpdateRequest: Encodable {
    let enabled: Bool
}

struct RemoteChatPreviewMessage: Decodable, Equatable {
    let id: String
    let senderID: String
    let type: String
    let payload: String
    let mediaName: String?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case senderID = "sender_id"
        case type
        case payload
        case mediaName = "media_name"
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
        case "direct", "saved", "group", "branch":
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

    func replacingPeerPresence(
        userID: String,
        isOnline: Bool,
        lastSeenAt: String?,
        activePlatforms: [String]
    ) -> RemoteChat {
        guard let peer, peer.id == userID else { return self }
        return RemoteChat(
            id: id,
            type: type,
            createdAt: createdAt,
            updatedAt: updatedAt,
            lastMessageID: lastMessageID,
            pinnedMessageID: pinnedMessageID,
            participantIDs: participantIDs,
            peer: peer.replacingPresence(isOnline: isOnline, lastSeenAt: lastSeenAt, activePlatforms: activePlatforms),
            lastMessage: lastMessage,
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

    var isOfficialAccount: Bool {
        isOfficial || (peer?.isOfficial ?? false)
    }

    func previewText(currentUserID: String) -> String {
        guard let lastMessage else {
            return "Нет сообщений"
        }

        let content: String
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

    func replacingUnreadCount(with unreadCount: Int) -> RemoteChat {
        RemoteChat(
            id: id,
            type: type,
            createdAt: createdAt,
            updatedAt: updatedAt,
            lastMessageID: lastMessageID,
            pinnedMessageID: pinnedMessageID,
            participantIDs: participantIDs,
            peer: peer,
            lastMessage: lastMessage,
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
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case senderID = "sender_id"
        case type
        case payload
        case mediaName = "media_name"
        case deletedAt = "deleted_at"
    }

    var displayText: String {
        if deletedAt != nil {
            return "Сообщение удалено"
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
    let deliveryStatus: String
    let replyTo: RemoteChatMessageReply?
    let reactions: [RemoteMessageReaction]
    let commentCount: Int
    let commentsEnabled: Bool
    let createdAt: String
    let editedAt: String?
    let deletedAt: String?
    var isPinned: Bool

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
    let replyToMessageID: String?

    enum CodingKeys: String, CodingKey {
        case text
        case type
        case replyToMessageID = "reply_to_message_id"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(text, forKey: .text)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(replyToMessageID, forKey: .replyToMessageID)
    }
}

private struct ReadMessagesRequest: Encodable {
    let messageIDs: [String]

    enum CodingKeys: String, CodingKey {
        case messageIDs = "message_ids"
    }
}

private struct UpdateMessageRequest: Encodable {
    let text: String
}

private struct MessageReactionRequest: Encodable {
    let emoji: String
}

struct RealtimeMessageEvent: Decodable {
    let event: String
    let chatID: String?
    let userID: String?
    let isOnline: Bool?
    let lastSeenAt: String?
    let activePlatforms: [String]?
    let mediaType: String?
    let message: RemoteChatMessage?
    let chat: RemoteChat?

    enum CodingKeys: String, CodingKey {
        case event
        case chatID = "chat_id"
        case userID = "user_id"
        case isOnline = "is_online"
        case lastSeenAt = "last_seen_at"
        case activePlatforms = "active_platforms"
        case mediaType = "media_type"
        case message
        case chat
    }
}

enum ChatActivity: Equatable {
    case typing
    case sendingPhoto
    case sendingVideo
    case sendingFile
    case sendingVoice
    case recordingVoice

    func label(language: AppLanguage) -> String {
        switch self {
        case .typing: return AppLocalization.string("Typing", language: language)
        case .sendingPhoto: return AppLocalization.string("Sending photo", language: language)
        case .sendingVideo: return AppLocalization.string("Sending video", language: language)
        case .sendingFile: return AppLocalization.string("Sending file", language: language)
        case .sendingVoice: return AppLocalization.string("Sending voice message", language: language)
        case .recordingVoice: return AppLocalization.string("Recording voice message", language: language)
        }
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

    func updateProfile(_ profile: ProfileUpdateRequest, accessToken: String) async throws -> AuthUser {
        try await request(
            path: "/api/users/me/profile",
            method: "PATCH",
            body: profile,
            accessToken: accessToken
        )
    }

    func callHistory(accessToken: String) async throws -> [CallHistoryItem] {
        try await request(path: "/api/calls/history", method: "GET", accessToken: accessToken)
    }

    func callIceConfiguration(accessToken: String) async throws -> CallIceConfiguration {
        try await request(path: "/api/calls/ice-servers", method: "GET", accessToken: accessToken)
    }

    func uploadAvatar(_ file: ChatAttachmentFile, accessToken: String) async throws -> ChatUpload {
        guard file.kind == .photo, file.mimeType.hasPrefix("image/") else {
            throw ChatAttachmentError.unsupportedType
        }

        let boundary = "AraChatAvatarBoundary-\(UUID().uuidString)"
        let multipartFile = try file.multipart(boundary: boundary)
        var request = URLRequest(url: endpoint(for: "/api/uploads/avatar"))
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport.upload(for: request, fromFile: multipartFile.url)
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
            let upload = try decoder.decode(ChatUpload.self, from: data)
            guard upload.mediaSizeBytes > 0,
                  upload.mediaSizeBytes <= ChatAttachmentFile.maximumSize,
                  !upload.mediaURL.isEmpty,
                  upload.mediaMimeType.hasPrefix("image/") else {
                throw ChatAttachmentError.invalidUpload
            }
            return upload
        } catch let error as ChatAttachmentError {
            throw error
        } catch {
            throw APIError(statusCode: response.statusCode, detail: "Сервер вернул неполные данные загрузки.")
        }
    }

    func chats(accessToken: String) async throws -> [RemoteChat] {
        try await request(
            path: "/api/chats",
            method: "GET",
            accessToken: accessToken
        )
    }

    func publicChannels(accessToken: String) async throws -> [RemoteChat] {
        try await request(path: "/api/chats/branches/public", method: "GET", accessToken: accessToken)
    }

    func searchPeople(query: String, accessToken: String) async throws -> [RemoteSearchPerson] {
        try await request(path: "/api/users/search", method: "GET",
                          queryItems: [.init(name: "query", value: query)], accessToken: accessToken)
    }

    func searchMessages(query: String, accessToken: String) async throws -> [RemoteChatMessage] {
        try await request(path: "/api/chats/messages/search", method: "GET",
                          queryItems: [.init(name: "query", value: query)], accessToken: accessToken)
    }

    func directChat(userID: UUID, accessToken: String) async throws -> RemoteChat {
        try await request(path: "/api/chats/direct/users/\(userID.uuidString.lowercased())", method: "POST", accessToken: accessToken)
    }

    func chat(chatID: UUID, accessToken: String) async throws -> RemoteChat {
        try await request(path: "/api/chats/\(chatID.uuidString.lowercased())", method: "GET", accessToken: accessToken)
    }

    func chatMembers(chatID: UUID, isChannel: Bool, accessToken: String) async throws -> [RemoteChatMember] {
        let kind = isChannel ? "branches" : "groups"
        return try await request(path: "/api/chats/\(kind)/\(chatID.uuidString.lowercased())/members", method: "GET", accessToken: accessToken)
    }

    func updateChannelNotifications(chatID: UUID, enabled: Bool, accessToken: String) async throws -> RemoteChat {
        try await request(
            path: "/api/chats/branches/\(chatID.uuidString.lowercased())/notifications",
            method: "PATCH",
            body: BranchNotificationsUpdateRequest(enabled: enabled),
            accessToken: accessToken
        )
    }

    func setChannelSubscription(chatID: UUID, subscribed: Bool, accessToken: String) async throws -> RemoteChat {
        try await request(
            path: "/api/chats/branches/\(chatID.uuidString.lowercased())/subscribe",
            method: subscribed ? "POST" : "DELETE",
            accessToken: accessToken
        )
    }

    var websocketURL: URL {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        components.scheme = components.scheme == "https" ? "wss" : "ws"
        components.path = "/ws"
        components.query = nil
        components.fragment = nil
        return components.url!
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

    func sendPlainTextMessage(chatID: String, text: String, replyToMessageID: String? = nil, accessToken: String) async throws -> RemoteChatMessage {
        try await request(
            path: "/api/chats/\(chatID)/messages",
            method: "POST",
            body: SendPlainTextMessageRequest(text: text, replyToMessageID: replyToMessageID),
            accessToken: accessToken
        )
    }

    func uploadChatAttachment(_ file: ChatAttachmentFile, accessToken: String) async throws -> ChatUpload {
        let boundary = "AraChatBoundary-\(UUID().uuidString)"
        let multipartFile = try file.multipart(boundary: boundary)
        var request = URLRequest(url: endpoint(for: "/api/uploads"))
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport.upload(for: request, fromFile: multipartFile.url)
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
            let upload = try decoder.decode(ChatUpload.self, from: data)
            guard upload.mediaSizeBytes > 0,
                  upload.mediaSizeBytes <= ChatAttachmentFile.maximumSize,
                  !upload.mediaURL.isEmpty,
                  !upload.mediaMimeType.isEmpty,
                  ["photo", "video", "voice", "file"].contains(upload.suggestedMessageType) else {
                throw ChatAttachmentError.invalidUpload
            }
            return upload
        } catch let error as ChatAttachmentError {
            throw error
        } catch {
            throw APIError(statusCode: response.statusCode, detail: "Сервер вернул неполные данные загрузки.")
        }
    }

    func sendAttachmentMessage(chatID: String, request body: ChatAttachmentMessageRequest, accessToken: String) async throws -> RemoteChatMessage {
        try await request(
            path: "/api/chats/\(chatID)/messages",
            method: "POST",
            body: body,
            accessToken: accessToken
        )
    }

    func downloadPrivateMedia(path: String, accessToken: String) async throws -> Data {
        guard let url = mediaURL(for: path) else { throw ChatAttachmentError.invalidLink }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 120
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await transport.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw ChatAttachmentError.unavailable }
        guard (200..<300).contains(response.statusCode) else {
            if response.statusCode == 401 || response.statusCode == 403 {
                throw APIError(statusCode: response.statusCode)
            }
            throw ChatAttachmentError.unavailable
        }
        guard !data.isEmpty, data.count <= ChatAttachmentFile.maximumSize else {
            throw data.isEmpty ? ChatAttachmentError.unavailable : ChatAttachmentError.tooLarge
        }
        return data
    }

    private func mediaURL(for value: String) -> URL? {
        if let absolute = URL(string: value), absolute.scheme != nil {
            guard absolute.scheme?.lowercased() == "https",
                  absolute.host?.lowercased() == baseURL.host?.lowercased() else { return nil }
            return absolute
        }
        guard value.hasPrefix("/") else { return nil }
        guard let resolved = URL(string: value, relativeTo: baseURL)?.absoluteURL,
              resolved.scheme?.lowercased() == "https",
              resolved.host?.lowercased() == baseURL.host?.lowercased() else { return nil }
        return resolved
    }

    func editTextMessage(chatID: String, messageID: String, text: String, accessToken: String) async throws -> RemoteChatMessage {
        try await request(
            path: "/api/chats/\(chatID)/messages/\(messageID)",
            method: "PATCH",
            body: UpdateMessageRequest(text: text),
            accessToken: accessToken
        )
    }

    func deleteMessage(chatID: String, messageID: String, accessToken: String) async throws -> RemoteChatMessage {
        try await request(
            path: "/api/chats/\(chatID)/messages/\(messageID)",
            method: "DELETE",
            accessToken: accessToken
        )
    }

    func toggleReaction(chatID: String, messageID: String, emoji: String, accessToken: String) async throws -> RemoteChatMessage {
        try await request(
            path: "/api/chats/\(chatID)/messages/\(messageID)/reactions",
            method: "POST",
            body: MessageReactionRequest(emoji: emoji),
            accessToken: accessToken
        )
    }

    func togglePin(chatID: String, messageID: String, accessToken: String) async throws -> RemoteChat {
        try await request(
            path: "/api/chats/\(chatID)/messages/\(messageID)/pin",
            method: "POST",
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

struct RemoteSearchPerson: Decodable, Identifiable {
    struct Profile: Decodable {
        let displayName: String
        let username: String

        enum CodingKeys: String, CodingKey {
            case displayName = "display_name"
            case username
        }
    }

    let id: UUID
    let profile: Profile?
    let nexusID: String

    enum CodingKeys: String, CodingKey {
        case id, profile
        case nexusID = "nexus_id"
    }

    var name: String { profile?.displayName.trimmedNonEmpty ?? nexusID }
    var handle: String { profile?.username.trimmedNonEmpty.map { "@\($0)" } ?? nexusID }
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
