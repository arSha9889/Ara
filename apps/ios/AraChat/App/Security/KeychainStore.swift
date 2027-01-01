import Foundation
import Security

protocol AuthSessionStoring: AnyObject {
    func loadSession() throws -> AuthSession?
    func saveSession(_ session: AuthSession) throws
    func saveSessionIfCurrent(_ expected: AuthSession, next: AuthSession) throws -> Bool
    func clearSession() throws
    func clearSessionIfCurrent(_ expected: AuthSession) throws -> Bool
    func deviceID() throws -> String
}

enum KeychainStoreError: Error, LocalizedError {
    case unexpectedStatus(OSStatus)
    case invalidStoredValue

    var errorDescription: String? {
        switch self {
        case .unexpectedStatus(errSecMissingEntitlement):
            return "У этой сборки нет доступа к связке ключей. Запустите подписанную сборку AraChat."
        case .unexpectedStatus:
            return "Не удалось безопасно сохранить данные аккаунта."
        case .invalidStoredValue:
            return "Не удалось прочитать сохранённые данные аккаунта."
        }
    }
}

final class KeychainSessionStore: AuthSessionStoring {
    private enum Keys {
        static let sessionAccount = "session"
        static let deviceIDAccount = "device-id"
    }

    private let sessionService: String
    private let deviceIDService: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(servicePrefix: String = "arachat.messenger.auth") {
        sessionService = "\(servicePrefix).session"
        deviceIDService = "\(servicePrefix).device-id"
    }

    func loadSession() throws -> AuthSession? {
        guard let data = try loadData(service: sessionService, account: Keys.sessionAccount) else {
            return nil
        }

        do {
            let session = try decoder.decode(AuthSession.self, from: data)
            guard session.isValid else {
                try clearSession()
                return nil
            }
            return session
        } catch {
            try clearSession()
            return nil
        }
    }

    func saveSession(_ session: AuthSession) throws {
        guard session.isValid else {
            throw KeychainStoreError.invalidStoredValue
        }
        try saveData(
            encoder.encode(session),
            service: sessionService,
            account: Keys.sessionAccount
        )
    }

    func saveSessionIfCurrent(_ expected: AuthSession, next: AuthSession) throws -> Bool {
        guard try loadSession() == expected else {
            return false
        }
        try saveSession(next)
        return true
    }

    func clearSession() throws {
        try removeData(service: sessionService, account: Keys.sessionAccount)
    }

    func clearSessionIfCurrent(_ expected: AuthSession) throws -> Bool {
        guard try loadSession() == expected else {
            return false
        }
        try clearSession()
        return true
    }

    func deviceID() throws -> String {
        if let data = try loadData(service: deviceIDService, account: Keys.deviceIDAccount),
           let identifier = String(data: data, encoding: .utf8),
           identifier.count >= 8 {
            return identifier
        }

        let identifier = "ios-\(UUID().uuidString.lowercased())"
        try saveData(
            Data(identifier.utf8),
            service: deviceIDService,
            account: Keys.deviceIDAccount
        )
        return identifier
    }

    private func loadData(service: String, account: String) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        switch status {
        case errSecSuccess:
            guard let data = result as? Data else {
                throw KeychainStoreError.invalidStoredValue
            }
            return data
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }

    private func saveData(_ data: Data, service: String, account: String) throws {
        let lookupQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(lookupQuery as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        guard updateStatus == errSecItemNotFound else {
            throw KeychainStoreError.unexpectedStatus(updateStatus)
        }

        var addQuery = lookupQuery
        attributes.forEach { key, value in
            addQuery[key] = value
        }

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainStoreError.unexpectedStatus(addStatus)
        }
    }

    private func removeData(service: String, account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)

        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }
}
