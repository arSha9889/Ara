import AVFoundation
import Combine
import Foundation
import WebRTC

extension Notification.Name {
    static let araChatCallSignal = Notification.Name("AraChatCallSignal")
}

@MainActor
final class CallCoordinator: NSObject, ObservableObject {
    @Published private(set) var callID: String?
    @Published private(set) var chatID: String?
    @Published private(set) var peerName = ""
    @Published private(set) var isIncoming = false
    @Published private(set) var isConnecting = false
    @Published private(set) var isActive = false
    @Published private(set) var isMuted = false
    @Published private(set) var errorMessage: String?

    private weak var sessionManager: SessionManager?
    private var observer: NSObjectProtocol?
    private var peerConnection: RTCPeerConnection?
    private let factory = RTCPeerConnectionFactory()
    private var pendingCandidates: [RTCIceCandidate] = []

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func connect(to manager: SessionManager) {
        guard sessionManager !== manager else { return }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        sessionManager = manager
        observer = NotificationCenter.default.addObserver(
            forName: .araChatCallSignal,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let data = notification.userInfo?["frame"] as? Data else { return }
            Task { @MainActor in await self?.receive(data) }
        }
    }

    func start(chat: RemoteChat) {
        guard chat.type == "direct", let peer = chat.peer, callID == nil else { return }
        Task {
            let id = "call-ios-\(UUID().uuidString)"
            callID = id
            chatID = chat.id
            peerName = peer.displayName
            isIncoming = false
            isConnecting = true
            errorMessage = nil
            do {
                try await preparePeerConnection()
                guard sessionManager?.sendCallSignal([
                    "event": "call.invite", "call_id": id, "chat_id": chat.id, "call_type": "audio"
                ]) == true else { throw CallCoordinatorError.realtimeUnavailable }
            } catch {
                finish(message: sessionManager?.userMessage(for: error) ?? error.localizedDescription)
            }
        }
    }

    func accept() {
        guard let callID, let chatID else { return }
        Task {
            isConnecting = true
            do {
                try await preparePeerConnection()
                guard sessionManager?.sendCallSignal([
                    "event": "call.accept", "call_id": callID, "chat_id": chatID
                ]) == true else { throw CallCoordinatorError.realtimeUnavailable }
            } catch {
                _ = sessionManager?.sendCallSignal([
                    "event": "call.reject", "call_id": callID, "chat_id": chatID, "reason": "media_failed"
                ])
                finish(message: sessionManager?.userMessage(for: error) ?? error.localizedDescription)
            }
        }
    }

    func reject() {
        signalEnd(event: isIncoming ? "call.reject" : "call.cancel")
        finish(message: nil)
    }

    func end() {
        signalEnd(event: isActive || isConnecting && isIncoming ? "call.end" : (isIncoming ? "call.reject" : "call.cancel"))
        finish(message: nil)
    }

    func toggleMute() {
        isMuted.toggle()
        peerConnection?.senders
            .compactMap(\.track)
            .filter { $0.kind == "audio" }
            .forEach { $0.isEnabled = !isMuted }
    }

    func dismissError() {
        guard callID == nil else { return }
        errorMessage = nil
    }

    private func preparePeerConnection() async throws {
        guard peerConnection == nil, let sessionManager else { return }
        let permission = await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        guard permission else { throw CallCoordinatorError.microphoneDenied }
        let ice = try await sessionManager.callIceConfiguration()
        guard ice.iceTransportPolicy == "relay", !ice.iceServers.isEmpty else {
            throw CallCoordinatorError.invalidIceConfiguration
        }

        let configuration = RTCConfiguration()
        configuration.iceTransportPolicy = .relay
        configuration.iceServers = ice.iceServers.map { server in
            RTCIceServer(urlStrings: server.urls, username: server.username, credential: server.credential)
        }
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        guard let connection = factory.peerConnection(with: configuration, constraints: constraints, delegate: self) else {
            throw CallCoordinatorError.peerConnectionUnavailable
        }
        let audioSource = factory.audioSource(with: constraints)
        let audioTrack = factory.audioTrack(with: audioSource, trackId: "arachat-audio-\(UUID().uuidString)")
        connection.add(audioTrack, streamIds: ["arachat-call"])
        peerConnection = connection
        try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth, .defaultToSpeaker])
        try AVAudioSession.sharedInstance().setActive(true)
    }

    private func receive(_ data: Data) async {
        guard let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = event["event"] as? String else { return }
        if name == "call.history_created" {
            Task { await sessionManager?.loadCallHistory() }
            return
        }
        guard let incomingID = event["call_id"] as? String else { return }
        let incomingChatID = event["chat_id"] as? String

        if name == "call.invite" {
            guard callID == nil, let incomingChatID else {
                if let incomingChatID {
                    _ = sessionManager?.sendCallSignal([
                        "event": "call.reject", "call_id": incomingID, "chat_id": incomingChatID, "reason": "busy"
                    ])
                }
                return
            }
            callID = incomingID
            chatID = incomingChatID
            peerName = sessionManager?.chats.first(where: { $0.id == incomingChatID })?.displayTitle ?? "Звонок"
            isIncoming = true
            isConnecting = false
            return
        }

        guard incomingID == callID else { return }
        switch name {
        case "call.failed":
            finish(message: callFailureMessage(event["reason"] as? String))
        case "call.reject":
            finish(message: "Звонок отклонён")
        case "call.cancel", "call.end":
            finish(message: nil)
        case "call.accept" where !isIncoming:
            do {
                guard let connection = peerConnection else { throw CallCoordinatorError.peerConnectionUnavailable }
                let offer = try await connection.offer(for: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
                try await connection.setLocalDescription(offer)
                if let sdp = connection.localDescription?.sdp, let chatID {
                    _ = sessionManager?.sendCallSignal([
                        "event": "call.offer", "call_id": incomingID, "chat_id": chatID,
                        "description": ["type": "offer", "sdp": sdp]
                    ])
                }
            } catch { finish(message: sessionManager?.userMessage(for: error) ?? error.localizedDescription) }
        case "call.offer" where isIncoming:
            do {
                guard let description = event["description"] as? [String: String],
                      let sdp = description["sdp"], let chatID, let peerConnection else {
                    throw CallCoordinatorError.invalidSignal
                }
                try await peerConnection.setRemoteDescription(RTCSessionDescription(type: .offer, sdp: sdp))
                let answer = try await peerConnection.answer(for: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
                try await peerConnection.setLocalDescription(answer)
                if let answerSDP = peerConnection.localDescription?.sdp {
                    _ = sessionManager?.sendCallSignal([
                        "event": "call.answer", "call_id": incomingID, "chat_id": chatID,
                        "description": ["type": "answer", "sdp": answerSDP]
                    ])
                }
                await flushCandidates()
            } catch { finish(message: sessionManager?.userMessage(for: error) ?? error.localizedDescription) }
        case "call.answer" where !isIncoming:
            do {
                guard let description = event["description"] as? [String: String], let sdp = description["sdp"], let peerConnection else {
                    throw CallCoordinatorError.invalidSignal
                }
                try await peerConnection.setRemoteDescription(RTCSessionDescription(type: .answer, sdp: sdp))
                await flushCandidates()
            } catch { finish(message: sessionManager?.userMessage(for: error) ?? error.localizedDescription) }
        case "call.ice_candidate":
            if let raw = event["candidate"] as? [String: Any], let value = raw["candidate"] as? String {
                let candidate = RTCIceCandidate(
                    sdp: value,
                    sdpMLineIndex: (raw["sdpMLineIndex"] as? NSNumber)?.int32Value ?? 0,
                    sdpMid: raw["sdpMid"] as? String
                )
                if peerConnection?.remoteDescription == nil { pendingCandidates.append(candidate) }
                else { try? await peerConnection?.add(candidate) }
            }
        default:
            break
        }
    }

    private func flushCandidates() async {
        let candidates = pendingCandidates
        pendingCandidates = []
        for candidate in candidates { try? await peerConnection?.add(candidate) }
    }

    private func signalEnd(event: String) {
        guard let callID, let chatID else { return }
        _ = sessionManager?.sendCallSignal(["event": event, "call_id": callID, "chat_id": chatID])
    }

    private func finish(message: String?) {
        callID = nil
        chatID = nil
        isIncoming = false
        isConnecting = false
        isActive = false
        isMuted = false
        errorMessage = message
        peerConnection?.close()
        peerConnection = nil
        pendingCandidates = []
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func callFailureMessage(_ reason: String?) -> String {
        switch reason {
        case "caller_busy", "peer_busy": return "Собеседник уже разговаривает"
        case "direct_chat_required": return "Звонки доступны только в личном чате"
        case "calls_not_configured": return "Звонки сейчас не настроены на сервере"
        default: return "Не удалось подключить звонок"
        }
    }
}

extension CallCoordinator: RTCPeerConnectionDelegate {
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}
    nonisolated func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        Task { @MainActor [weak self] in
            guard let self, self.peerConnection === peerConnection else { return }
            switch newState {
            case .connected, .completed:
                self.isConnecting = false
                self.isActive = true
                if let callID = self.callID, let chatID = self.chatID {
                    _ = self.sessionManager?.sendCallSignal(["event": "call.connected", "call_id": callID, "chat_id": chatID])
                }
            case .failed, .closed:
                self.finish(message: "Не удалось подключить звонок")
            default:
                break
            }
        }
    }
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        Task { @MainActor [weak self] in
            guard let self, let callID = self.callID, let chatID = self.chatID else { return }
            _ = self.sessionManager?.sendCallSignal([
                "event": "call.ice_candidate", "call_id": callID, "chat_id": chatID,
                "candidate": ["candidate": candidate.sdp, "sdpMid": candidate.sdpMid as Any? ?? NSNull(), "sdpMLineIndex": candidate.sdpMLineIndex]
            ])
        }
    }
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {}
}

private enum CallCoordinatorError: LocalizedError {
    case microphoneDenied, invalidIceConfiguration, peerConnectionUnavailable, realtimeUnavailable, invalidSignal
    var errorDescription: String? {
        switch self {
        case .microphoneDenied: return "Разрешите доступ к микрофону в настройках iOS."
        case .invalidIceConfiguration, .peerConnectionUnavailable: return "Звонки сейчас недоступны. Попробуйте позже."
        case .realtimeUnavailable: return "Нет соединения с сервером. Подождите и попробуйте снова."
        case .invalidSignal: return "Получены некорректные данные звонка."
        }
    }
}
