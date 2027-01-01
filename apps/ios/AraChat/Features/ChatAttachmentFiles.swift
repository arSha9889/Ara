import Foundation
import AVFoundation
import UniformTypeIdentifiers

enum ChatAttachmentError: LocalizedError {
    case unsupportedType, empty, tooLarge, invalidUpload, invalidLink, unavailable, readFailed, recordingFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedType: return "Сервер не поддерживает этот формат. Выберите фото, видео, аудио, PDF или TXT."
        case .empty: return "Файл пуст."
        case .tooLarge: return "Файл превышает 30 МБ."
        case .invalidUpload: return "Сервер вернул некорректные данные загрузки."
        case .invalidLink: return "Ссылка на вложение не поддерживается."
        case .unavailable: return "Вложение недоступно или удалено."
        case .readFailed: return "Не удалось прочитать файл. Попробуйте выбрать его заново."
        case .recordingFailed: return "Не удалось сохранить запись. Попробуйте записать ещё раз."
        }
    }
}

enum ChatMediaKind: String {
    case photo, video, voice, file

    var symbol: String {
        switch self {
        case .photo: return "photo"
        case .video: return "play.rectangle"
        case .voice: return "waveform"
        case .file: return "doc"
        }
    }
}

// An owning reference: requests and previews keep their input alive even if the chat closes.
final class ChatTemporaryFile: Identifiable, @unchecked Sendable {
    private static let root: URL = {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("AraChatAttachments", isDirectory: true)
        // The app does not persist attachment drafts across launches. Remove leftovers after a crash.
        try? FileManager.default.removeItem(at: root)
        return root
    }()

    let url: URL
    var id: String { url.path }
    private let directory: URL

    init(name: String) throws {
        directory = Self.root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        url = directory.appendingPathComponent(Self.safeName(name), isDirectory: false)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: directory) }

    static func safeName(_ name: String) -> String {
        let separators = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/\\\""))
        let cleaned = name.components(separatedBy: separators).joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, cleaned != ".", cleaned != ".." else { return "attachment" }
        guard cleaned.utf8.count > 200 else { return cleaned }
        let ext = (cleaned as NSString).pathExtension
        var prefix = ""
        for character in (cleaned as NSString).deletingPathExtension {
            let next = prefix + String(character)
            guard next.utf8.count <= 160 else { break }
            prefix = next
        }
        let suffix = !ext.isEmpty && ext.utf8.count <= 32 ? ".\(ext)" : ""
        return (prefix.isEmpty ? "attachment" : prefix) + suffix
    }
}

struct ChatAttachmentFile: Sendable {
    static let maximumSize = 30 * 1024 * 1024 // Default/production NEXUS_UPLOAD_MAX_SIZE_BYTES; server remains authoritative.

    // Match the existing storage service allowlist; do not invent a fallback MIME for unknown formats.
    static let mimeByExtension = [
        "jpg": "image/jpeg", "jpeg": "image/jpeg", "jpe": "image/jpeg", "png": "image/png",
        "gif": "image/gif", "webp": "image/webp", "heic": "image/heic", "heif": "image/heif", "avif": "image/avif",
        "mp4": "video/mp4", "m4v": "video/mp4", "mov": "video/quicktime", "webm": "video/webm",
        "aac": "audio/aac", "m4a": "audio/mp4", "mp3": "audio/mpeg", "ogg": "audio/ogg", "oga": "audio/ogg",
        "wav": "audio/wav", "pdf": "application/pdf", "txt": "text/plain",
    ]

    let temporaryFile: ChatTemporaryFile
    let mimeType: String
    let size: Int
    let kind: ChatMediaKind
    let duration: Int?
    var name: String { temporaryFile.url.lastPathComponent }

    static func importDocument(_ source: URL) async throws -> Self {
        // File Provider may hydrate the file during coordination. Keep the scope inside this worker.
        let worker = Task.detached(priority: .userInitiated) {
            let scoped = source.startAccessingSecurityScopedResource()
            defer { if scoped { source.stopAccessingSecurityScopedResource() } }
            var coordinationError: NSError?
            var result: Result<Self, Error>?
            NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { readableURL in
                result = Result { try importFile(readableURL, name: source.lastPathComponent, kind: .file) }
            }
            guard let result else { throw ChatAttachmentError.readFailed }
            return try result.get()
        }
        return try await withTaskCancellationHandler(operation: { try await worker.value }, onCancel: { worker.cancel() })
    }

    static func importFile(_ source: URL, name: String, kind: ChatMediaKind) throws -> Self {
        let name = ChatTemporaryFile.safeName(name)
        guard let mime = mimeByExtension[(name as NSString).pathExtension.lowercased()],
              kind != .photo || mime.hasPrefix("image/"),
              kind != .video || mime.hasPrefix("video/") else { throw ChatAttachmentError.unsupportedType }
        let expectedSize = try checkedSize(of: source)
        let target = try ChatTemporaryFile(name: name)
        let output = try createOutput(at: target.url)
        let size = try copyBytes(from: source, to: output)
        try output.close()
        guard size > 0 else { throw ChatAttachmentError.empty }
        guard size == expectedSize else { throw ChatAttachmentError.readFailed }
        return Self(temporaryFile: target, mimeType: mime, size: size, kind: kind, duration: nil)
    }

    static func voice(_ file: ChatTemporaryFile, duration: Int) throws -> Self {
        guard duration > 0 else { throw ChatAttachmentError.recordingFailed }
        return Self(temporaryFile: file, mimeType: "audio/mp4", size: try checkedSize(of: file.url), kind: .voice, duration: duration)
    }

    func multipart(boundary: String) throws -> ChatTemporaryFile {
        let target = try ChatTemporaryFile(name: "multipart.body")
        let output = try Self.createOutput(at: target.url)
        defer { try? output.close() }
        // A sanitized UTF-8 filename is the format parsed by FastAPI's multipart parser.
        let header = "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(name)\"\r\nContent-Type: \(mimeType)\r\n\r\n"
        try output.write(contentsOf: Data(header.utf8))
        guard try Self.copyBytes(from: temporaryFile.url, to: output) == size else { throw ChatAttachmentError.readFailed }
        try output.write(contentsOf: Data("\r\n--\(boundary)--\r\n".utf8))
        return target
    }

    static func checkedSize(of url: URL) throws -> Int {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize else { throw ChatAttachmentError.readFailed }
        guard size > 0 else { throw ChatAttachmentError.empty }
        guard size <= maximumSize else { throw ChatAttachmentError.tooLarge }
        return size
    }

    private static func createOutput(at url: URL) throws -> FileHandle {
        guard FileManager.default.createFile(atPath: url.path, contents: nil) else { throw ChatAttachmentError.readFailed }
        return try FileHandle(forWritingTo: url)
    }

    private static func copyBytes(from url: URL, to output: FileHandle) throws -> Int {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        var total = 0
        while let chunk = try input.read(upToCount: 256 * 1024), !chunk.isEmpty {
            try Task.checkCancellation()
            total += chunk.count
            guard total <= maximumSize else { throw ChatAttachmentError.tooLarge }
            try output.write(contentsOf: chunk)
        }
        return total
    }
}

struct ChatUpload: Decodable {
    let mediaURL: String
    let mediaName: String
    let mediaMimeType: String
    let mediaSizeBytes: Int
    let suggestedMessageType: String

    enum CodingKeys: String, CodingKey {
        case mediaURL = "media_url"
        case mediaName = "media_name"
        case mediaMimeType = "media_mime_type"
        case mediaSizeBytes = "media_size_bytes"
        case suggestedMessageType = "suggested_message_type"
    }
}

struct ChatAttachmentDraft: Identifiable {
    enum Content {
        case file(ChatAttachmentFile)
        case sticker(AraSticker)
    }

    let id = UUID()
    let content: Content
    var upload: ChatUpload? = nil
}

struct ChatAttachmentMessageRequest: Encodable {
    let type: String
    let text: String
    let replyToMessageID: String?
    let mediaURL: String?
    let mediaName: String?
    let mediaMimeType: String?
    let mediaSizeBytes: Int?
    let durationSeconds: Int?

    init(file: ChatAttachmentFile, upload: ChatUpload, replyToMessageID: String?) {
        type = file.kind.rawValue
        text = ""
        self.replyToMessageID = replyToMessageID
        mediaURL = upload.mediaURL
        mediaName = upload.mediaName
        mediaMimeType = upload.mediaMimeType
        mediaSizeBytes = upload.mediaSizeBytes
        durationSeconds = file.duration
    }

    init(sticker: AraSticker, replyToMessageID: String?) {
        type = "sticker"
        text = sticker.id
        self.replyToMessageID = replyToMessageID
        mediaURL = nil
        mediaName = nil
        mediaMimeType = nil
        mediaSizeBytes = nil
        durationSeconds = nil
    }

    enum CodingKeys: String, CodingKey {
        case type, text
        case replyToMessageID = "reply_to_message_id"
        case mediaURL = "media_url"
        case mediaName = "media_name"
        case mediaMimeType = "media_mime_type"
        case mediaSizeBytes = "media_size_bytes"
        case durationSeconds = "duration_seconds"
    }
}

struct AraSticker: Identifiable, Equatable {
    let id: String
    let name: String

    var assetName: String { id }

    static let catalog: [Self] = [
        .init(id: "ara-alt", name: "Альт"),
        .init(id: "ara-solidity", name: "Чисто для солидности"),
        .init(id: "ara-school-holiday", name: "Ура, сегодня не идём в школу"),
        .init(id: "ara-aksakal-approves", name: "Аксакал одобряет"),
        .init(id: "ara-sigma", name: "Чисто сигма"),
        .init(id: "ara-our-elephant", name: "Наш слон"),
        .init(id: "ara-civilization", name: "Ну что, поехали в цивилизацию"),
        .init(id: "ara-sakhavud", name: "Сахавуд: Голливуд отдыхает"),
        .init(id: "ara-salam-relatives", name: "Салам, родной!"),
        .init(id: "ara-rahmet", name: "Рақмет"),
        .init(id: "ara-tea", name: "Күй шай!"),
        .init(id: "ara-on-air", name: "В эфире"),
        .init(id: "ara-pure-vibe", name: "Чистый вайб"),
        .init(id: "ara-missed-train", name: "Нужно было просто сесть на поезд"),
        .init(id: "ara-game-time", name: "Го в катку, родной!"),
        .init(id: "ara-new-year-seal", name: "Режим тюленя включен"),
        .init(id: "ara-new-year-greetings", name: "С наступающим, родные!"),
        .init(id: "ara-new-year-sleep", name: "Пойду ещё посплю"),
    ]
}
