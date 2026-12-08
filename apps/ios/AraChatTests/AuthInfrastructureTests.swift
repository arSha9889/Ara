import Foundation
import XCTest
@testable import AraChat

@MainActor
final class AuthInfrastructureTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        super.tearDown()
    }

    func testLoginSendsExpectedJSONPayload() async throws {
        let client = makeCapturingClient { request in
            XCTAssertEqual(request.url?.path, "/api/auth/login")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")

            let payload = try XCTUnwrap(request.httpBody)
            let object = try JSONSerialization.jsonObject(with: payload)
            let json = try XCTUnwrap(object as? [String: Any])
            XCTAssertEqual(json["identifier"] as? String, "me@example.com")
            XCTAssertEqual(json["password"] as? String, "secret")
            XCTAssertEqual(json["device_id"] as? String, "ios-test-device")

            return self.response(statusCode: 200, data: self.tokenPairJSON(access: "access-token", refresh: "refresh-token"), request: request)
        }

        let session = try await client.login(
            identifier: "me@example.com",
            password: "secret",
            deviceID: "ios-test-device"
        )

        XCTAssertEqual(session.accessToken, "access-token")
        XCTAssertEqual(session.refreshToken, "refresh-token")
        XCTAssertEqual(session.user.nexusID, "1234567890123456")
    }

    func testRegistrationEmailVerificationSendsExpectedJSONPayload() async throws {
        let client = makeCapturingClient { request in
            XCTAssertEqual(request.url?.path, "/api/auth/email-verification/start")
            XCTAssertEqual(request.httpMethod, "POST")

            let payload = try XCTUnwrap(request.httpBody)
            let object = try JSONSerialization.jsonObject(with: payload)
            let json = try XCTUnwrap(object as? [String: Any])
            XCTAssertEqual(json["email"] as? String, "new@example.com")
            XCTAssertEqual(json["device_id"] as? String, "ios-test-device")
            XCTAssertEqual(json["language"] as? String, "ru")

            return self.response(
                statusCode: 200,
                data: Data("{\"verification_id\":\"A0F8FAD5-B9CB-469F-A165-70867728950E\",\"expires_in_seconds\":900}".utf8),
                request: request
            )
        }

        let response = try await client.startRegistrationEmailVerification(
            email: "new@example.com",
            deviceID: "ios-test-device",
            language: "ru"
        )

        XCTAssertEqual(response.verificationID.uuidString, "A0F8FAD5-B9CB-469F-A165-70867728950E")
        XCTAssertEqual(response.expiresInSeconds, 900)
    }

    func testRegistrationEmailConfirmationSendsExpectedJSONPayload() async throws {
        let verificationID = UUID(uuidString: "A0F8FAD5-B9CB-469F-A165-70867728950E")!
        let client = makeCapturingClient { request in
            XCTAssertEqual(request.url?.path, "/api/auth/email-verification/confirm")
            XCTAssertEqual(request.httpMethod, "POST")

            let payload = try XCTUnwrap(request.httpBody)
            let object = try JSONSerialization.jsonObject(with: payload)
            let json = try XCTUnwrap(object as? [String: Any])
            XCTAssertEqual(json["verification_id"] as? String, verificationID.uuidString)
            XCTAssertEqual(json["code"] as? String, "123456")

            return self.response(statusCode: 200, data: Data("{\"email\":\"new@example.com\"}".utf8), request: request)
        }

        let response = try await client.confirmRegistrationEmailVerification(
            verificationID: verificationID,
            code: "123456"
        )

        XCTAssertEqual(response.email, "new@example.com")
    }

    func testCompleteRegistrationStoresAuthenticatedSession() async throws {
        let verificationID = UUID(uuidString: "A0F8FAD5-B9CB-469F-A165-70867728950E")!
        let store = InMemorySessionStore()
        let client = makeCapturingClient { request in
            XCTAssertEqual(request.url?.path, "/api/auth/register/complete")
            XCTAssertEqual(request.httpMethod, "POST")

            let payload = try XCTUnwrap(request.httpBody)
            let object = try JSONSerialization.jsonObject(with: payload)
            let json = try XCTUnwrap(object as? [String: Any])
            XCTAssertEqual(json["email_verification_id"] as? String, verificationID.uuidString)
            XCTAssertEqual(json["display_name"] as? String, "Новый пользователь")
            XCTAssertEqual(json["username"] as? String, "newuser")
            XCTAssertEqual(json["password"] as? String, "Secret1")
            XCTAssertEqual(json["pin"] as? String, "1234")
            XCTAssertEqual(json["device_id"] as? String, "ios-test-device")
            XCTAssertEqual(json["language"] as? String, "ru")
            XCTAssertEqual(json["registration_country"] as? String, "KZ")
            XCTAssertEqual(json["design_theme"] as? String, "halo")
            XCTAssertEqual(json["avatar_type"] as? String, "built_in")
            XCTAssertEqual(json["avatar_ref"] as? String, "animal-01")
            XCTAssertEqual(json["accepted_terms"] as? Bool, true)
            XCTAssertEqual(json["accepted_privacy_policy"] as? Bool, true)

            return self.response(
                statusCode: 200,
                data: self.tokenPairJSON(access: "registration-access", refresh: "registration-refresh"),
                request: request
            )
        }
        let manager = SessionManager(client: client, store: store)

        let didRegister = await manager.completeRegistration(
            emailVerificationID: verificationID,
            displayName: "Новый пользователь",
            username: "NewUser",
            password: "Secret1",
            pin: "1234",
            registrationCountry: "KZ"
        )

        XCTAssertTrue(didRegister)
        XCTAssertEqual(manager.currentSession?.accessToken, "registration-access")
        XCTAssertEqual(manager.currentSession?.refreshToken, "registration-refresh")
        XCTAssertEqual(store.session, manager.currentSession)
        XCTAssertNil(manager.registrationErrorMessage)
    }

    func testCurrentUserSendsBearerToken() async throws {
        let client = makeClient { request in
            XCTAssertEqual(request.url?.path, "/api/auth/me")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")
            return (200, self.userJSON(displayName: "Новый профиль"))
        }

        let user = try await client.currentUser(accessToken: "access-token")

        XCTAssertEqual(user.displayName, "Новый профиль")
        XCTAssertEqual(user.username, "newprofile")
    }

    func testChatsSendBearerTokenAndDecodeFullChatContract() async throws {
        let client = makeClient { request in
            XCTAssertEqual(request.url?.path, "/api/chats")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")
            return (200, self.chatsJSON())
        }

        let chats = try await client.chats(accessToken: "access-token")

        XCTAssertEqual(chats.map(\.id), ["direct-chat", "group-chat", "branch-chat"])
        XCTAssertEqual(chats[0].displayTitle, "Алина")
        XCTAssertEqual(chats[0].previewText(currentUserID: "current-user"), "Вы: Привет")
        XCTAssertEqual(chats[1].displayTitle, "Команда")
        XCTAssertEqual(chats[2].previewText(currentUserID: "current-user"), "Зашифрованное сообщение")
        XCTAssertFalse(chats[2].isMainListSupported)
    }

    func testLoadChatsRefreshesOnceAndFiltersUnsupportedTypes() async throws {
        let store = InMemorySessionStore()
        var requestCount = 0
        let client = makeClient { request in
            requestCount += 1

            switch requestCount {
            case 1:
                XCTAssertEqual(request.url?.path, "/api/auth/login")
                return (200, self.tokenPairJSON(access: "initial-access", refresh: "initial-refresh"))
            case 2:
                XCTAssertEqual(request.url?.path, "/api/chats")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer initial-access")
                return (401, Data("{\"detail\":\"Expired access token\"}".utf8))
            case 3:
                XCTAssertEqual(request.url?.path, "/api/auth/refresh")
                return (200, self.tokenPairJSON(access: "renewed-access", refresh: "renewed-refresh"))
            case 4:
                XCTAssertEqual(request.url?.path, "/api/chats")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer renewed-access")
                return (200, self.chatsJSON())
            default:
                XCTFail("Unexpected request")
                return (500, Data())
            }
        }
        let manager = SessionManager(client: client, store: store)

        await manager.signIn(identifier: "user@example.com", password: "secret")
        await manager.loadChats()

        XCTAssertEqual(requestCount, 4)
        XCTAssertEqual(manager.chats.map(\.id), ["direct-chat", "group-chat"])
        XCTAssertEqual(manager.currentSession?.accessToken, "renewed-access")
        XCTAssertEqual(store.session?.refreshToken, "renewed-refresh")
        XCTAssertNil(manager.chatsErrorMessage)
    }

    func testForbiddenChatResponsePreservesSession() async throws {
        let store = InMemorySessionStore()
        var requestCount = 0
        let client = makeClient { request in
            requestCount += 1

            switch requestCount {
            case 1:
                return (200, self.tokenPairJSON(access: "access-token", refresh: "refresh-token"))
            case 2:
                XCTAssertEqual(request.url?.path, "/api/chats")
                return (403, Data("{\"detail\":\"This interaction is unavailable.\",\"code\":\"interaction_blocked\"}".utf8))
            default:
                XCTFail("Unexpected request")
                return (500, Data())
            }
        }
        let manager = SessionManager(client: client, store: store)

        await manager.signIn(identifier: "user@example.com", password: "secret")
        await manager.loadChats()

        XCTAssertEqual(requestCount, 2)
        XCTAssertEqual(manager.currentSession?.accessToken, "access-token")
        XCTAssertEqual(store.session?.refreshToken, "refresh-token")
        XCTAssertEqual(manager.chatsErrorMessage, "Этот диалог недоступен.")
    }

    func testLoadChatsClearsSessionWhenRetriedAccessTokenIsUnauthorized() async throws {
        let store = InMemorySessionStore()
        var requestCount = 0
        let client = makeClient { request in
            requestCount += 1

            switch requestCount {
            case 1:
                return (200, self.tokenPairJSON(access: "initial-access", refresh: "initial-refresh"))
            case 2:
                XCTAssertEqual(request.url?.path, "/api/chats")
                return (401, Data("{\"detail\":\"Expired access token\"}".utf8))
            case 3:
                XCTAssertEqual(request.url?.path, "/api/auth/refresh")
                return (200, self.tokenPairJSON(access: "renewed-access", refresh: "renewed-refresh"))
            case 4:
                XCTAssertEqual(request.url?.path, "/api/chats")
                return (401, Data("{\"detail\":\"Invalid access token\"}".utf8))
            default:
                XCTFail("Unexpected request")
                return (500, Data())
            }
        }
        let manager = SessionManager(client: client, store: store)

        await manager.signIn(identifier: "user@example.com", password: "secret")
        await manager.loadChats()

        XCTAssertEqual(requestCount, 4)
        XCTAssertEqual(manager.state, .anonymous)
        XCTAssertTrue(manager.chats.isEmpty)
        XCTAssertNil(store.session)
    }

    func testMessagesDecodeEncryptedContentAsPlaceholder() async throws {
        let client = makeClient { request in
            XCTAssertEqual(request.url?.path, "/api/chats/direct-chat/messages")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")
            return (200, self.messagesJSON())
        }

        let messages = try await client.messages(chatID: "direct-chat", accessToken: "access-token")

        XCTAssertEqual(messages.map(\.id), ["incoming-encrypted", "outgoing-text"])
        XCTAssertEqual(messages[0].displayText, "Зашифрованное сообщение")
        XCTAssertEqual(messages[1].displayText, "Проверка")
    }

    func testMessagesSendsCursorForOlderHistoryPage() async throws {
        let client = makeClient { request in
            XCTAssertEqual(request.url?.path, "/api/chats/direct-chat/messages")
            guard let url = request.url,
                  let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                XCTFail("Cursor request should contain a valid URL")
                return (500, Data())
            }
            XCTAssertEqual(
                components.queryItems,
                [
                    URLQueryItem(name: "cursor", value: "2026-12-05T10:00:00Z"),
                    URLQueryItem(name: "cursor_id", value: "oldest-message"),
                ]
            )
            return (200, Data("[]".utf8))
        }

        let messages = try await client.messages(
            chatID: "direct-chat",
            cursor: "2026-12-05T10:00:00Z",
            cursorID: "oldest-message",
            accessToken: "access-token"
        )

        XCTAssertTrue(messages.isEmpty)
    }

    func testSendPlainTextMessageSendsOnlyPlainTextContract() async throws {
        let client = makeCapturingClient { request in
            XCTAssertEqual(request.url?.path, "/api/chats/direct-chat/messages")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")

            let payload = try XCTUnwrap(request.httpBody)
            let object = try JSONSerialization.jsonObject(with: payload)
            let json = try XCTUnwrap(object as? [String: Any])
            XCTAssertEqual(json["text"] as? String, "Проверка")
            XCTAssertEqual(json["type"] as? String, "text")
            XCTAssertEqual(json["encryption_state"] as? String, "plain_web_core")
            XCTAssertEqual(json.count, 3)

            return self.response(statusCode: 200, data: self.messageJSON(id: "outgoing-text", senderID: "current-user", payload: "Проверка"), request: request)
        }

        let message = try await client.sendPlainTextMessage(
            chatID: "direct-chat",
            text: "Проверка",
            accessToken: "access-token"
        )

        XCTAssertEqual(message.id, "outgoing-text")
        XCTAssertEqual(message.encryptionState, "plain_web_core")
    }

    func testMarkMessagesReadSendsUniqueMessageIDs() async throws {
        let client = makeCapturingClient { request in
            XCTAssertEqual(request.url?.path, "/api/chats/direct-chat/read")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")

            let payload = try XCTUnwrap(request.httpBody)
            let object = try JSONSerialization.jsonObject(with: payload)
            let json = try XCTUnwrap(object as? [String: Any])
            XCTAssertEqual(json["message_ids"] as? [String], ["incoming-encrypted"])

            return self.response(statusCode: 200, data: Data("[]".utf8), request: request)
        }

        let marked = try await client.markMessagesRead(
            chatID: "direct-chat",
            messageIDs: ["incoming-encrypted"],
            accessToken: "access-token"
        )

        XCTAssertTrue(marked.isEmpty)
    }

    func testSendPlainTextUpdatesRemoteStateOnlyAfterServerResponse() async throws {
        let store = InMemorySessionStore()
        var requestCount = 0
        let client = makeClient { request in
            requestCount += 1

            switch requestCount {
            case 1:
                return (200, self.tokenPairJSON(access: "access-token", refresh: "refresh-token"))
            case 2:
                XCTAssertEqual(request.url?.path, "/api/chats/direct-chat/messages")
                return (200, self.messageJSON(id: "outgoing-text", senderID: "current-user", payload: "Проверка"))
            default:
                XCTFail("Unexpected request")
                return (500, Data())
            }
        }
        let manager = SessionManager(client: client, store: store)

        await manager.signIn(identifier: "user@example.com", password: "secret")
        let didSend = await manager.sendPlainTextMessage("  Проверка  ", to: "direct-chat")

        XCTAssertTrue(didSend)
        XCTAssertEqual(manager.messages(for: "direct-chat").map(\.id), ["outgoing-text"])
        XCTAssertNil(manager.sendError(for: "direct-chat"))
    }

    func testFailedPlainTextSendDoesNotCreateOptimisticMessage() async throws {
        let store = InMemorySessionStore()
        var requestCount = 0
        let client = makeClient { _ in
            requestCount += 1
            if requestCount == 1 {
                return (200, self.tokenPairJSON(access: "access-token", refresh: "refresh-token"))
            }
            return (503, Data("{\"detail\":\"Service unavailable\"}".utf8))
        }
        let manager = SessionManager(client: client, store: store)

        await manager.signIn(identifier: "user@example.com", password: "secret")
        let didSend = await manager.sendPlainTextMessage("Проверка", to: "direct-chat")

        XCTAssertFalse(didSend)
        XCTAssertTrue(manager.messages(for: "direct-chat").isEmpty)
        XCTAssertEqual(manager.currentSession?.accessToken, "access-token")
        XCTAssertEqual(manager.sendError(for: "direct-chat"), "Service unavailable")
    }

    func testValidationErrorUsesFirstIssueMessage() async throws {
        let client = makeClient { _ in
            let payload = """
            {"detail":[{"type":"string_too_short","loc":["body","device_id"],"msg":"String should have at least 8 characters","input":"short"}]}
            """.data(using: .utf8)!
            return (422, payload)
        }

        do {
            _ = try await client.login(identifier: "user@example.com", password: "secret", deviceID: "short")
            XCTFail("Expected APIError")
        } catch let error as APIError {
            XCTAssertEqual(error.statusCode, 422)
            XCTAssertEqual(error.validationIssues.first?.location, ["body", "device_id"])
            XCTAssertEqual(error.userMessage, "String should have at least 8 characters")
        }
    }

    func testBootstrapRefreshesPersistedSession() async throws {
        let storedSession = makeSession(access: "old-access", refresh: "old-refresh")
        let store = InMemorySessionStore(session: storedSession)
        let client = makeClient { request in
            XCTAssertEqual(request.url?.path, "/api/auth/refresh")
            return (200, self.tokenPairJSON(access: "new-access", refresh: "new-refresh"))
        }
        let manager = SessionManager(client: client, store: store)

        await manager.bootstrap()

        XCTAssertEqual(manager.currentSession?.accessToken, "new-access")
        XCTAssertEqual(manager.currentSession?.refreshToken, "new-refresh")
        XCTAssertEqual(store.session?.accessToken, "new-access")
    }

    func testBootstrapClearsRejectedPersistedSession() async throws {
        let storedSession = makeSession(access: "old-access", refresh: "old-refresh")
        let store = InMemorySessionStore(session: storedSession)
        let client = makeClient { _ in
            (401, Data("{\"detail\":\"Invalid refresh token\"}".utf8))
        }
        let manager = SessionManager(client: client, store: store)

        await manager.bootstrap()

        XCTAssertEqual(manager.state, .anonymous)
        XCTAssertNil(store.session)
    }

    func testRefreshCurrentUserRetriesOnceAfterUnauthorizedResponse() async throws {
        let store = InMemorySessionStore()
        var requestCount = 0
        let client = makeClient { request in
            requestCount += 1

            switch requestCount {
            case 1:
                XCTAssertEqual(request.url?.path, "/api/auth/login")
                return (200, self.tokenPairJSON(access: "initial-access", refresh: "initial-refresh"))
            case 2:
                XCTAssertEqual(request.url?.path, "/api/auth/me")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer initial-access")
                return (401, Data("{\"detail\":\"Expired access token\"}".utf8))
            case 3:
                XCTAssertEqual(request.url?.path, "/api/auth/refresh")
                return (200, self.tokenPairJSON(access: "renewed-access", refresh: "renewed-refresh"))
            case 4:
                XCTAssertEqual(request.url?.path, "/api/auth/me")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer renewed-access")
                return (200, self.userJSON(displayName: "Обновлённый пользователь"))
            default:
                XCTFail("Unexpected request")
                return (500, Data())
            }
        }
        let manager = SessionManager(client: client, store: store)

        await manager.signIn(identifier: "user@example.com", password: "secret")
        await manager.refreshCurrentUser()

        XCTAssertEqual(requestCount, 4)
        XCTAssertEqual(manager.currentSession?.accessToken, "renewed-access")
        XCTAssertEqual(manager.currentSession?.user.displayName, "Обновлённый пользователь")
    }

    func testRefreshCurrentUserClearsRenewedSessionWhenRetryIsUnauthorized() async throws {
        let store = InMemorySessionStore()
        var requestCount = 0
        let client = makeClient { request in
            requestCount += 1

            switch requestCount {
            case 1:
                return (200, self.tokenPairJSON(access: "initial-access", refresh: "initial-refresh"))
            case 2:
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer initial-access")
                return (401, Data("{\"detail\":\"Expired access token\"}".utf8))
            case 3:
                return (200, self.tokenPairJSON(access: "renewed-access", refresh: "renewed-refresh"))
            case 4:
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer renewed-access")
                return (401, Data("{\"detail\":\"Invalid access token\"}".utf8))
            default:
                XCTFail("Unexpected request")
                return (500, Data())
            }
        }
        let manager = SessionManager(client: client, store: store)

        await manager.signIn(identifier: "user@example.com", password: "secret")
        await manager.refreshCurrentUser()

        XCTAssertEqual(requestCount, 4)
        XCTAssertEqual(manager.state, .anonymous)
        XCTAssertNil(store.session)
    }

    func testLogoutClearsLocalSessionAfterServerFailure() async throws {
        let storedSession = makeSession(access: "access-token", refresh: "refresh-token")
        let store = InMemorySessionStore(session: storedSession)
        let client = makeClient { request in
            XCTAssertEqual(request.url?.path, "/api/auth/refresh")
            return (200, self.tokenPairJSON(access: "access-token", refresh: "refresh-token"))
        }
        let manager = SessionManager(client: client, store: store)
        await manager.bootstrap()

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url?.path, "/api/auth/logout")
            return (503, Data("{\"detail\":\"Service unavailable\"}".utf8))
        }

        await manager.signOut()

        XCTAssertEqual(manager.state, .anonymous)
        XCTAssertNil(store.session)
    }

    private func makeClient(
        handler: @escaping (URLRequest) -> (Int, Data)
    ) -> APIClient {
        MockURLProtocol.requestHandler = handler
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return APIClient(
            baseURL: URL(string: "https://example.com")!,
            transport: URLSession(configuration: configuration)
        )
    }

    private func makeCapturingClient(
        handler: @escaping (URLRequest) throws -> (Data, URLResponse)
    ) -> APIClient {
        APIClient(
            baseURL: URL(string: "https://example.com")!,
            transport: CapturingTransport(handler: handler)
        )
    }

    private func response(statusCode: Int, data: Data, request: URLRequest) -> (Data, URLResponse) {
        let response = HTTPURLResponse(
            url: request.url ?? URL(string: "https://example.com")!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (data, response)
    }

    private func makeSession(access: String, refresh: String) -> AuthSession {
        AuthSession(accessToken: access, refreshToken: refresh, user: user())
    }

    private func tokenPairJSON(access: String, refresh: String) -> Data {
        let json = """
        {
          "access_token": "\(access)",
          "refresh_token": "\(refresh)",
          "user": \(String(data: userJSON(displayName: "Тестовый пользователь"), encoding: .utf8)!)
        }
        """
        return Data(json.utf8)
    }

    private func userJSON(displayName: String) -> Data {
        let json = """
        {
          "id": "0f8fad5b-d9cb-469f-a165-70867728950e",
          "nexus_id": "1234567890123456",
          "telegram_id": null,
          "status": "active",
          "is_official": false,
          "legal_documents_current": true,
          "vpn_enabled": false,
          "profile": {
            "display_name": "\(displayName)",
            "username": "newprofile",
            "avatar_type": "built_in",
            "avatar_ref": "animal-01",
            "optional_phone": null,
            "email": "user@example.com",
            "email_verified": true,
            "registration_country": "RU",
            "phone_public": false,
            "language": "ru",
            "design_theme": "liquid_glass",
            "current_mode": "default"
          }
        }
        """
        return Data(json.utf8)
    }

    private func chatsJSON() -> Data {
        let json = """
        [
          {
            "id": "direct-chat",
            "type": "direct",
            "created_at": "2026-12-05T08:00:00Z",
            "updated_at": "2026-12-05T10:30:00Z",
            "last_message_id": "message-direct",
            "pinned_message_id": null,
            "participant_ids": ["current-user", "peer-user"],
            "peer": {
              "id": "peer-user",
              "display_name": "Алина",
              "username": "alina",
              "avatar_type": "built_in",
              "avatar_ref": "person-01",
              "is_online": true,
              "last_seen_at": null,
              "active_platforms": ["iphone"],
              "is_official": false
            },
            "last_message": {
              "id": "message-direct",
              "sender_id": "current-user",
              "type": "text",
              "payload": "Привет",
              "media_name": null,
              "encryption_state": "plain_web_core",
              "created_at": "2026-12-05T10:30:00Z"
            },
            "pinned_message": null,
            "unread_count": 2,
            "title": null,
            "slug": null,
            "description": null,
            "avatar_ref": null,
            "is_official": false,
            "is_private": false,
            "is_subscribed": true,
            "subscriber_count": 0,
            "can_post": true,
            "current_role": null,
            "notifications_enabled": true,
            "wallpaper_id": "default"
          },
          {
            "id": "group-chat",
            "type": "group",
            "created_at": "2026-12-04T08:00:00Z",
            "updated_at": "2026-12-05T09:00:00Z",
            "last_message_id": null,
            "pinned_message_id": null,
            "participant_ids": ["current-user"],
            "peer": null,
            "last_message": null,
            "pinned_message": null,
            "unread_count": 0,
            "title": "Команда",
            "slug": null,
            "description": "Рабочие обсуждения",
            "avatar_ref": null,
            "is_official": false,
            "is_private": true,
            "is_subscribed": true,
            "subscriber_count": 0,
            "can_post": true,
            "current_role": "member",
            "notifications_enabled": false,
            "wallpaper_id": "default"
          },
          {
            "id": "branch-chat",
            "type": "branch",
            "created_at": "2026-12-03T08:00:00Z",
            "updated_at": "2026-12-05T08:30:00Z",
            "last_message_id": "message-branch",
            "pinned_message_id": null,
            "participant_ids": [],
            "peer": null,
            "last_message": {
              "id": "message-branch",
              "sender_id": "official-user",
              "type": "text",
              "payload": "",
              "media_name": null,
              "encryption_state": "e2ee_web_v1",
              "created_at": "2026-12-05T08:30:00Z"
            },
            "pinned_message": null,
            "unread_count": 1,
            "title": "Ara News",
            "slug": "ara_news",
            "description": "Новости",
            "avatar_ref": "news",
            "is_official": true,
            "is_private": false,
            "is_subscribed": true,
            "subscriber_count": 42,
            "can_post": false,
            "current_role": "member",
            "notifications_enabled": true,
            "wallpaper_id": "default"
          }
        ]
        """
        return Data(json.utf8)
    }

    private func messagesJSON() -> Data {
        let json = """
        [
          {
            "id": "incoming-encrypted",
            "chat_id": "direct-chat",
            "sender_id": "peer-user",
            "author": {
              "id": "peer-user",
              "display_name": "Алина",
              "username": "alina",
              "avatar_type": "built_in",
              "avatar_ref": "person-01",
              "is_official": false
            },
            "type": "text",
            "payload": "ciphertext",
            "media_url": null,
            "media_name": null,
            "media_mime_type": null,
            "media_size_bytes": null,
            "duration_seconds": null,
            "encryption_state": "e2ee_web_v1",
            "delivery_status": "received",
            "reply_to": null,
            "reactions": [],
            "comment_count": 0,
            "comments_enabled": true,
            "created_at": "2026-12-05T10:00:00Z",
            "edited_at": null,
            "deleted_at": null,
            "is_pinned": false
          },
          {
            "id": "outgoing-text",
            "chat_id": "direct-chat",
            "sender_id": "current-user",
            "author": null,
            "type": "text",
            "payload": "Проверка",
            "media_url": null,
            "media_name": null,
            "media_mime_type": null,
            "media_size_bytes": null,
            "duration_seconds": null,
            "encryption_state": "plain_web_core",
            "delivery_status": "sent",
            "reply_to": null,
            "reactions": [],
            "comment_count": 0,
            "comments_enabled": true,
            "created_at": "2026-12-05T10:01:00Z",
            "edited_at": null,
            "deleted_at": null,
            "is_pinned": false
          }
        ]
        """
        return Data(json.utf8)
    }

    private func messageJSON(id: String, senderID: String, payload: String) -> Data {
        let json = """
        {
          "id": "\(id)",
          "chat_id": "direct-chat",
          "sender_id": "\(senderID)",
          "author": null,
          "type": "text",
          "payload": "\(payload)",
          "media_url": null,
          "media_name": null,
          "media_mime_type": null,
          "media_size_bytes": null,
          "duration_seconds": null,
          "encryption_state": "plain_web_core",
          "delivery_status": "sent",
          "reply_to": null,
          "reactions": [],
          "comment_count": 0,
          "comments_enabled": true,
          "created_at": "2026-12-05T10:01:00Z",
          "edited_at": null,
          "deleted_at": null,
          "is_pinned": false
        }
        """
        return Data(json.utf8)
    }

    private func user() -> AuthUser {
        AuthUser(
            id: "0f8fad5b-d9cb-469f-a165-70867728950e",
            nexusID: "1234567890123456",
            status: "active",
            legalDocumentsCurrent: true,
            profile: AuthUserProfile(displayName: "Тестовый пользователь", username: "test")
        )
    }
}

private final class InMemorySessionStore: AuthSessionStoring {
    var session: AuthSession?
    private var savedDeviceID = "ios-test-device"

    init(session: AuthSession? = nil) {
        self.session = session
    }

    func loadSession() throws -> AuthSession? {
        session
    }

    func saveSession(_ session: AuthSession) throws {
        self.session = session
    }

    func saveSessionIfCurrent(_ expected: AuthSession, next: AuthSession) throws -> Bool {
        guard session == expected else { return false }
        session = next
        return true
    }

    func clearSession() throws {
        session = nil
    }

    func clearSessionIfCurrent(_ expected: AuthSession) throws -> Bool {
        guard session == expected else { return false }
        session = nil
        return true
    }

    func deviceID() throws -> String {
        savedDeviceID
    }
}

private final class CapturingTransport: HTTPTransport {
    private let handler: (URLRequest) throws -> (Data, URLResponse)

    init(handler: @escaping (URLRequest) throws -> (Data, URLResponse)) {
        self.handler = handler
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try handler(request)
    }
}

private final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.requestHandler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        let result = handler(request)
        let response = HTTPURLResponse(
            url: url,
            statusCode: result.0,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: result.1)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
