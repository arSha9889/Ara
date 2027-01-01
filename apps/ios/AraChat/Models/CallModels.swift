import Foundation

struct CallIceServer: Decodable, Equatable {
    let urls: [String]
    let username: String
    let credential: String
}

struct CallIceConfiguration: Decodable, Equatable {
    let iceServers: [CallIceServer]
    let iceTransportPolicy: String
    let expiresAt: String

    enum CodingKeys: String, CodingKey {
        case iceServers = "ice_servers"
        case iceTransportPolicy = "ice_transport_policy"
        case expiresAt = "expires_at"
    }
}

struct CallHistoryPeer: Decodable, Equatable, Identifiable {
    let id: UUID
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

struct CallHistoryItem: Decodable, Equatable, Identifiable {
    let id: UUID
    let callID: String
    let chatID: UUID
    let callType: String
    let direction: String
    let outcome: String
    let peer: CallHistoryPeer
    let startedAt: String
    let connectedAt: String?
    let endedAt: String
    let durationSeconds: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case callID = "call_id"
        case chatID = "chat_id"
        case callType = "call_type"
        case direction
        case outcome
        case peer
        case startedAt = "started_at"
        case connectedAt = "connected_at"
        case endedAt = "ended_at"
        case durationSeconds = "duration_seconds"
    }
}
