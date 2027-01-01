from datetime import datetime, timezone
from uuid import UUID, uuid4

import pytest
from starlette.websockets import WebSocketDisconnect

from app import main
from app.domain.tokens import AccessTokenClaims
from app.models.chats import Chat
from app.models.users import User
from app.services.call_signaling import CallSignalingManager
from app.services.realtime_manager import RealtimeManager
from app.services.realtime_revocation_service import RealtimeRevocationService, SESSION_REVOKED_CLOSE_CODE


class WebSocketStub:
    def __init__(self, message: object) -> None:
        self.message = message
        self.sent: list[dict] = []
        self.close_codes: list[int] = []

    async def receive_json(self) -> object:
        return self.message

    async def send_json(self, payload: dict) -> None:
        self.sent.append(payload)

    async def close(self, code: int = 1000) -> None:
        self.close_codes.append(code)


class InvalidJsonWebSocketStub(WebSocketStub):
    async def receive_json(self) -> object:
        raise ValueError('Invalid JSON')


def test_file_upload_activity_includes_only_supported_media_type() -> None:
    chat_id = uuid4()
    user_id = uuid4()

    assert main._chat_activity_payload('file.uploading', chat_id, user_id, 'photo') == {
        'event': 'file.uploading',
        'chat_id': str(chat_id),
        'user_id': str(user_id),
        'media_type': 'photo',
    }
    assert main._chat_activity_payload('file.uploading', chat_id, user_id, 'audio') == {
        'event': 'file.uploading',
        'chat_id': str(chat_id),
        'user_id': str(user_id),
    }

    assert main._chat_activity_payload('voice.recording', chat_id, user_id, None) == {
        'event': 'voice.recording',
        'chat_id': str(chat_id),
        'user_id': str(user_id),
    }


@pytest.mark.anyio
async def test_websocket_authenticates_only_with_the_first_authentication_message(monkeypatch: pytest.MonkeyPatch) -> None:
    user_id = uuid4()
    session_id = uuid4()
    claims = AccessTokenClaims(user_id, session_id, datetime.now(timezone.utc))
    websocket = WebSocketStub({'event': 'connection.authenticate', 'token': 'access-token'})

    monkeypatch.setattr(main, 'decode_access_token', lambda token: claims if token == 'access-token' else None)

    async def active_session(candidate: AccessTokenClaims) -> bool:
        return candidate == claims

    monkeypatch.setattr(main, '_is_active_access_token_session', active_session)

    assert await main._authenticate_websocket(websocket) == main.WebSocketAuthentication(claims, None)
    assert websocket.sent == [{'event': 'connection.authenticated', 'user_id': str(user_id)}]
    assert websocket.close_codes == []


@pytest.mark.anyio
@pytest.mark.parametrize(
    ('platform', 'expected_platform'),
    [
        pytest.param('android', 'android', id='known-platform'),
        pytest.param('unknown', None, id='unknown-platform'),
        pytest.param(['android'], None, id='invalid-platform-type'),
    ],
)
async def test_websocket_authentication_accepts_only_known_client_platforms(
    monkeypatch: pytest.MonkeyPatch,
    platform: object,
    expected_platform: str | None,
) -> None:
    claims = AccessTokenClaims(uuid4(), uuid4(), datetime.now(timezone.utc))
    websocket = WebSocketStub({
        'event': 'connection.authenticate',
        'token': 'access-token',
        'platform': platform,
    })
    monkeypatch.setattr(main, 'decode_access_token', lambda _: claims)

    async def active_session(candidate: AccessTokenClaims) -> bool:
        return candidate == claims

    monkeypatch.setattr(main, '_is_active_access_token_session', active_session)

    assert await main._authenticate_websocket(websocket) == main.WebSocketAuthentication(claims, expected_platform)
    assert websocket.close_codes == []


@pytest.mark.anyio
async def test_websocket_rejects_events_before_authentication() -> None:
    websocket = WebSocketStub({'event': 'ping'})

    assert await main._authenticate_websocket(websocket) is None
    assert websocket.sent == [{'event': 'connection.rejected', 'reason': 'authentication_required'}]
    assert websocket.close_codes == [1008]


@pytest.mark.anyio
async def test_websocket_rejects_an_invalid_first_json_message() -> None:
    websocket = InvalidJsonWebSocketStub(None)

    assert await main._authenticate_websocket(websocket) is None
    assert websocket.sent == [{'event': 'connection.rejected', 'reason': 'invalid_authentication_message'}]
    assert websocket.close_codes == [1008]


@pytest.mark.anyio
async def test_websocket_rejects_missing_access_token() -> None:
    websocket = WebSocketStub({'event': 'connection.authenticate'})

    assert await main._authenticate_websocket(websocket) is None
    assert websocket.sent == [{'event': 'connection.rejected', 'reason': 'missing_token'}]
    assert websocket.close_codes == [1008]


@pytest.mark.anyio
async def test_websocket_rejects_invalid_access_token(monkeypatch: pytest.MonkeyPatch) -> None:
    websocket = WebSocketStub({'event': 'connection.authenticate', 'token': 'invalid-token'})

    def reject_token(_: str) -> AccessTokenClaims:
        raise ValueError('Invalid access token')

    monkeypatch.setattr(main, 'decode_access_token', reject_token)

    assert await main._authenticate_websocket(websocket) is None
    assert websocket.sent == [{'event': 'connection.rejected', 'reason': 'invalid_token'}]
    assert websocket.close_codes == [1008]


class ScalarResultStub:
    def __init__(self, values: list[UUID]) -> None:
        self.values = values

    def scalars(self) -> 'ScalarResultStub':
        return self

    def __iter__(self):
        return iter(self.values)


class PresenceSessionStub:
    def __init__(self, chat: Chat, peer: User, participant_ids: list[UUID]) -> None:
        self.chat = chat
        self.peer = peer
        self.participant_ids = participant_ids

    async def __aenter__(self) -> 'PresenceSessionStub':
        return self

    async def __aexit__(self, *args: object) -> None:
        return None

    async def get(self, model: type[object], identifier: UUID) -> object | None:
        if model is Chat:
            return self.chat
        if model is User and identifier == self.peer.id:
            return self.peer
        return None

    async def execute(self, statement: object) -> ScalarResultStub:
        return ScalarResultStub(self.participant_ids)


class BroadcastWebSocketStub:
    def __init__(self) -> None:
        self.sent: list[dict] = []

    async def send_json(self, payload: dict) -> None:
        self.sent.append(payload)


class StaleBroadcastWebSocketStub(BroadcastWebSocketStub):
    async def send_json(self, payload: dict) -> None:
        raise WebSocketDisconnect


class RevocableWebSocketStub(BroadcastWebSocketStub):
    def __init__(self) -> None:
        super().__init__()
        self.close_codes: list[int] = []

    async def close(self, code: int = 1000) -> None:
        self.close_codes.append(code)


@pytest.mark.anyio
async def test_direct_peer_presence_snapshot_uses_online_state_and_persisted_last_seen(monkeypatch: pytest.MonkeyPatch) -> None:
    user_id = uuid4()
    peer_id = uuid4()
    chat_id = uuid4()
    last_seen_at = datetime(2026, 9, 12, 8, 0, tzinfo=timezone.utc)
    chat = Chat(id=chat_id, type='direct')
    peer = User(id=peer_id, nexus_id='peer', last_seen_at=last_seen_at)

    monkeypatch.setattr(
        main,
        'AsyncSessionLocal',
        lambda: PresenceSessionStub(chat, peer, [user_id, peer_id]),
    )

    async def interaction_not_blocked(*_: object) -> bool:
        return False

    monkeypatch.setattr(main, 'is_user_interaction_blocked', interaction_not_blocked)
    monkeypatch.setattr(main.realtime_manager, 'is_user_online', lambda candidate: candidate == peer_id)
    monkeypatch.setattr(main.realtime_manager, 'active_platforms', lambda candidate: ['android'] if candidate == peer_id else [])

    assert await main._direct_peer_presence(user_id, chat_id) == {
        'event': 'presence.status',
        'chat_id': str(chat_id),
        'user_id': str(peer_id),
        'is_online': True,
        'last_seen_at': None,
        'active_platforms': ['android'],
    }

    monkeypatch.setattr(main.realtime_manager, 'is_user_online', lambda _: False)

    assert await main._direct_peer_presence(user_id, chat_id) == {
        'event': 'presence.status',
        'chat_id': str(chat_id),
        'user_id': str(peer_id),
        'is_online': False,
        'last_seen_at': last_seen_at.isoformat(),
        'active_platforms': [],
    }


@pytest.mark.anyio
async def test_realtime_manager_tracks_active_client_platforms() -> None:
    manager = RealtimeManager()
    user_id = uuid4()
    android_socket = BroadcastWebSocketStub()
    second_android_socket = BroadcastWebSocketStub()
    web_socket = BroadcastWebSocketStub()

    await manager.connect_user(android_socket, user_id, uuid4(), 'android')
    await manager.connect_user(second_android_socket, user_id, uuid4(), 'android')
    await manager.connect_user(web_socket, user_id, uuid4(), 'web')
    assert manager.active_platforms(user_id) == ['android', 'web']

    await manager.disconnect(android_socket)
    assert manager.active_platforms(user_id) == ['android', 'web']

    await manager.disconnect(second_android_socket)
    assert manager.active_platforms(user_id) == ['web']

    await manager.disconnect(web_socket)
    assert manager.active_platforms(user_id) == []


@pytest.mark.anyio
async def test_stale_connection_publishes_a_presence_change() -> None:
    manager = RealtimeManager()
    user_id = uuid4()
    socket = StaleBroadcastWebSocketStub()
    presence_changes: list[tuple[UUID, bool]] = []

    async def record_presence_change(changed_user_id: UUID, went_offline: bool) -> None:
        presence_changes.append((changed_user_id, went_offline))

    manager.set_presence_change_handler(record_presence_change)
    await manager.connect_user(socket, user_id, uuid4(), 'android')

    await manager.broadcast_to_user(user_id, {'event': 'test'})

    assert manager.active_platforms(user_id) == []
    assert presence_changes == [(user_id, True)]


@pytest.mark.anyio
async def test_chat_broadcast_can_exclude_all_connections_for_the_sender() -> None:
    manager = RealtimeManager()
    chat_id = uuid4()
    sender_id = uuid4()
    recipient_id = uuid4()
    sender_socket = BroadcastWebSocketStub()
    sender_second_socket = BroadcastWebSocketStub()
    recipient_socket = BroadcastWebSocketStub()

    await manager.connect_user(sender_socket, sender_id, uuid4())
    await manager.connect_user(sender_second_socket, sender_id, uuid4())
    await manager.connect_user(recipient_socket, recipient_id, uuid4())
    await manager.subscribe(sender_socket, chat_id)
    await manager.subscribe(sender_second_socket, chat_id)
    await manager.subscribe(recipient_socket, chat_id)

    payload = {'event': 'typing.started', 'chat_id': str(chat_id), 'user_id': str(sender_id)}
    await manager.broadcast_to_chat(chat_id, payload, exclude_user_id=sender_id)

    assert sender_socket.sent == []
    assert sender_second_socket.sent == []
    assert recipient_socket.sent == [payload]


@pytest.mark.anyio
async def test_unsubscribing_users_from_chats_removes_all_of_their_connections_only() -> None:
    manager = RealtimeManager()
    chat_id = uuid4()
    departed_user_id = uuid4()
    remaining_user_id = uuid4()
    first_departed_socket = BroadcastWebSocketStub()
    second_departed_socket = BroadcastWebSocketStub()
    remaining_socket = BroadcastWebSocketStub()

    await manager.connect_user(first_departed_socket, departed_user_id, uuid4())
    await manager.connect_user(second_departed_socket, departed_user_id, uuid4())
    await manager.connect_user(remaining_socket, remaining_user_id, uuid4())
    await manager.subscribe(first_departed_socket, chat_id)
    await manager.subscribe(second_departed_socket, chat_id)
    await manager.subscribe(remaining_socket, chat_id)

    await manager.unsubscribe_users_from_chats({departed_user_id}, [chat_id])
    await manager.broadcast_to_chat(chat_id, {'event': 'message.created'})

    assert first_departed_socket.sent == []
    assert second_departed_socket.sent == []
    assert remaining_socket.sent == [{'event': 'message.created'}]


@pytest.mark.anyio
async def test_offline_call_invite_is_queued_and_sent_as_a_mobile_push(monkeypatch: pytest.MonkeyPatch) -> None:
    caller_id = uuid4()
    callee_id = uuid4()
    chat_id = uuid4()
    websocket = WebSocketStub({})
    manager = CallSignalingManager()
    pushes: list[dict[str, object]] = []
    broadcasts: list[dict[str, object]] = []

    async def direct_call_peer(user_id: UUID, candidate_chat_id: UUID) -> UUID | None:
        return callee_id if user_id == caller_id and candidate_chat_id == chat_id else None

    async def send_push(**payload: object) -> None:
        pushes.append(payload)

    async def broadcast_to_user(user_id: UUID, payload: dict) -> None:
        broadcasts.append({'user_id': user_id, 'payload': payload})

    monkeypatch.setattr(main, '_get_direct_call_peer', direct_call_peer)
    monkeypatch.setattr(main, '_send_call_invite_push', send_push)
    monkeypatch.setattr(main, 'call_signaling_manager', manager)
    monkeypatch.setattr(main.realtime_manager, 'broadcast_to_user', broadcast_to_user)
    monkeypatch.setattr(main.realtime_manager, 'is_user_online', lambda _: False)

    await main._handle_call_signal(websocket, {
        'event': 'call.invite',
        'call_id': 'call-123',
        'call_type': 'video',
        'chat_id': str(chat_id),
    }, caller_id)

    assert websocket.sent == []
    assert broadcasts == [{
        'user_id': callee_id,
        'payload': {
            'event': 'call.invite',
            'call_id': 'call-123',
            'call_type': 'video',
            'chat_id': str(chat_id),
            'user_id': str(caller_id),
        },
    }]
    assert pushes == [{
        'recipient_user_id': callee_id,
        'caller_user_id': caller_id,
        'chat_id': chat_id,
        'call_id': 'call-123',
        'call_type': 'video',
    }]
    assert (await manager.get_pending_incoming_call(callee_id)).call_id == 'call-123'


@pytest.mark.anyio
async def test_pending_video_call_invite_is_resent_when_callee_connects(monkeypatch: pytest.MonkeyPatch) -> None:
    caller_id = uuid4()
    callee_id = uuid4()
    chat_id = uuid4()
    websocket = WebSocketStub({})
    manager = CallSignalingManager()
    await manager.start_call('call-123', chat_id, caller_id, callee_id, 'video')
    monkeypatch.setattr(main, 'call_signaling_manager', manager)

    await main._send_pending_call_invite(websocket, callee_id)

    assert websocket.sent == [{
        'event': 'call.invite',
        'call_id': 'call-123',
        'call_type': 'video',
        'chat_id': str(chat_id),
        'user_id': str(caller_id),
    }]


@pytest.mark.anyio
async def test_session_revocation_closes_only_connections_for_that_session() -> None:
    manager = RealtimeManager()
    user_id = uuid4()
    revoked_session_id = uuid4()
    active_session_id = uuid4()
    revoked_socket = RevocableWebSocketStub()
    active_socket = RevocableWebSocketStub()

    await manager.connect_user(revoked_socket, user_id, revoked_session_id)
    await manager.connect_user(active_socket, user_id, active_session_id)

    await manager.disconnect_session(revoked_session_id, code=SESSION_REVOKED_CLOSE_CODE)

    assert revoked_socket.close_codes == [SESSION_REVOKED_CLOSE_CODE]
    assert active_socket.close_codes == []


@pytest.mark.anyio
async def test_remote_session_revocation_closes_the_local_session_connection() -> None:
    manager = RealtimeManager()
    local_session_id = uuid4()
    socket = RevocableWebSocketStub()
    await manager.connect_user(socket, uuid4(), local_session_id)
    service = RealtimeRevocationService(manager, redis=None, instance_id='instance-a')

    await service._handle_message(
        f'{{"source":"instance-b","scope":"session","id":"{local_session_id}"}}',
    )

    assert socket.close_codes == [SESSION_REVOKED_CLOSE_CODE]
