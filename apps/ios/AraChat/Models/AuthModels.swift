import Foundation

struct AuthUserProfile: Codable, Equatable {
    let displayName: String?
    let username: String?
    let avatarType: String?
    let avatarReference: String?
    let optionalPhone: String?
    let email: String?
    let emailVerified: Bool
    let registrationCountry: String?
    let phonePublic: Bool
    let language: String?
    let designTheme: String?
    let currentMode: String?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case username
        case avatarType = "avatar_type"
        case avatarReference = "avatar_ref"
        case optionalPhone = "optional_phone"
        case email
        case emailVerified = "email_verified"
        case registrationCountry = "registration_country"
        case phonePublic = "phone_public"
        case language
        case designTheme = "design_theme"
        case currentMode = "current_mode"
    }

    init(
        displayName: String? = nil,
        username: String? = nil,
        avatarType: String? = nil,
        avatarReference: String? = nil,
        optionalPhone: String? = nil,
        email: String? = nil,
        emailVerified: Bool = false,
        registrationCountry: String? = nil,
        phonePublic: Bool = false,
        language: String? = nil,
        designTheme: String? = nil,
        currentMode: String? = nil
    ) {
        self.displayName = displayName
        self.username = username
        self.avatarType = avatarType
        self.avatarReference = avatarReference
        self.optionalPhone = optionalPhone
        self.email = email
        self.emailVerified = emailVerified
        self.registrationCountry = registrationCountry
        self.phonePublic = phonePublic
        self.language = language
        self.designTheme = designTheme
        self.currentMode = currentMode
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        username = try container.decodeIfPresent(String.self, forKey: .username)
        avatarType = try container.decodeIfPresent(String.self, forKey: .avatarType)
        avatarReference = try container.decodeIfPresent(String.self, forKey: .avatarReference)
        optionalPhone = try container.decodeIfPresent(String.self, forKey: .optionalPhone)
        email = try container.decodeIfPresent(String.self, forKey: .email)
        emailVerified = try container.decodeIfPresent(Bool.self, forKey: .emailVerified) ?? false
        registrationCountry = try container.decodeIfPresent(String.self, forKey: .registrationCountry)
        phonePublic = try container.decodeIfPresent(Bool.self, forKey: .phonePublic) ?? false
        language = try container.decodeIfPresent(String.self, forKey: .language)
        designTheme = try container.decodeIfPresent(String.self, forKey: .designTheme)
        currentMode = try container.decodeIfPresent(String.self, forKey: .currentMode)
    }
}

struct AuthUser: Codable, Equatable, Identifiable {
    let id: String
    let nexusID: String
    let telegramID: String?
    let status: String
    let isOfficial: Bool
    let legalDocumentsCurrent: Bool
    let vpnEnabled: Bool
    let profile: AuthUserProfile?

    enum CodingKeys: String, CodingKey {
        case id
        case nexusID = "nexus_id"
        case telegramID = "telegram_id"
        case status
        case isOfficial = "is_official"
        case legalDocumentsCurrent = "legal_documents_current"
        case vpnEnabled = "vpn_enabled"
        case profile
    }

    init(
        id: String,
        nexusID: String,
        telegramID: String? = nil,
        status: String,
        isOfficial: Bool = false,
        legalDocumentsCurrent: Bool = false,
        vpnEnabled: Bool = false,
        profile: AuthUserProfile? = nil
    ) {
        self.id = id
        self.nexusID = nexusID
        self.telegramID = telegramID
        self.status = status
        self.isOfficial = isOfficial
        self.legalDocumentsCurrent = legalDocumentsCurrent
        self.vpnEnabled = vpnEnabled
        self.profile = profile
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        nexusID = try container.decode(String.self, forKey: .nexusID)
        telegramID = try container.decodeIfPresent(String.self, forKey: .telegramID)
        status = try container.decode(String.self, forKey: .status)
        isOfficial = try container.decodeIfPresent(Bool.self, forKey: .isOfficial) ?? false
        legalDocumentsCurrent = try container.decodeIfPresent(Bool.self, forKey: .legalDocumentsCurrent) ?? false
        vpnEnabled = try container.decodeIfPresent(Bool.self, forKey: .vpnEnabled) ?? false
        profile = try container.decodeIfPresent(AuthUserProfile.self, forKey: .profile)
    }

    var displayName: String {
        profile?.displayName?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? "AraChat"
    }

    var username: String? {
        profile?.username?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
    }
}

struct AuthSession: Codable, Equatable {
    let accessToken: String
    let refreshToken: String
    let user: AuthUser

    init(accessToken: String, refreshToken: String, user: AuthUser) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.user = user
    }

    init(tokenPair: TokenPairResponse) {
        self.init(
            accessToken: tokenPair.accessToken,
            refreshToken: tokenPair.refreshToken,
            user: tokenPair.user
        )
    }

    var isValid: Bool {
        !accessToken.isEmpty && !refreshToken.isEmpty && !user.id.isEmpty
    }
}

struct LoginRequest: Encodable {
    let identifier: String
    let password: String
    let deviceID: String

    enum CodingKeys: String, CodingKey {
        case identifier
        case password
        case deviceID = "device_id"
    }
}

struct RefreshRequest: Encodable {
    let refreshToken: String

    enum CodingKeys: String, CodingKey {
        case refreshToken = "refresh_token"
    }
}

struct LogoutRequest: Encodable {
    let refreshToken: String

    enum CodingKeys: String, CodingKey {
        case refreshToken = "refresh_token"
    }
}

struct ProfileUpdateRequest: Encodable {
    let displayName: String?
    let optionalPhone: String?
    let phonePublic: Bool?
    let avatarType: String?
    let avatarReference: String?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case optionalPhone = "optional_phone"
        case phonePublic = "phone_public"
        case avatarType = "avatar_type"
        case avatarReference = "avatar_ref"
    }

    init(
        displayName: String? = nil,
        optionalPhone: String? = nil,
        phonePublic: Bool? = nil,
        avatarType: String? = nil,
        avatarReference: String? = nil
    ) {
        self.displayName = displayName
        self.optionalPhone = optionalPhone
        self.phonePublic = phonePublic
        self.avatarType = avatarType
        self.avatarReference = avatarReference
    }
}

struct EmailVerificationStartRequest: Encodable {
    let email: String
    let deviceID: String
    let language: String

    enum CodingKeys: String, CodingKey {
        case email
        case deviceID = "device_id"
        case language
    }
}

struct EmailVerificationStartResponse: Decodable, Equatable {
    let verificationID: UUID
    let expiresInSeconds: Int

    enum CodingKeys: String, CodingKey {
        case verificationID = "verification_id"
        case expiresInSeconds = "expires_in_seconds"
    }
}

struct EmailVerificationConfirmRequest: Encodable {
    let verificationID: UUID
    let code: String

    enum CodingKeys: String, CodingKey {
        case verificationID = "verification_id"
        case code
    }
}

struct EmailVerificationConfirmResponse: Decodable, Equatable {
    let email: String
}

struct RegistrationCompletionRequest: Encodable {
    let emailVerificationID: UUID
    let username: String
    let password: String
    let pin: String?
    let deviceID: String
    let language: String
    let registrationCountry: String
    let designTheme: String
    let displayName: String
    let avatarType: String
    let avatarReference: String
    let acceptedTerms: Bool
    let acceptedPrivacyPolicy: Bool

    enum CodingKeys: String, CodingKey {
        case emailVerificationID = "email_verification_id"
        case username
        case password
        case pin
        case deviceID = "device_id"
        case language
        case registrationCountry = "registration_country"
        case designTheme = "design_theme"
        case displayName = "display_name"
        case avatarType = "avatar_type"
        case avatarReference = "avatar_ref"
        case acceptedTerms = "accepted_terms"
        case acceptedPrivacyPolicy = "accepted_privacy_policy"
    }
}

struct TokenPairResponse: Decodable {
    let accessToken: String
    let refreshToken: String
    let user: AuthUser

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case user
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
