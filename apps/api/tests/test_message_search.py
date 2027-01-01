import json
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import urlencode
from uuid import UUID, uuid4

import pytest
from alembic.migration import MigrationContext
from alembic.operations import Operations
from alembic.script import ScriptDirectory
from sqlalchemy import text
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from app.db.base import Base
from app.db.session import get_db_session
from app.domain.tokens import create_access_token
from app.main import create_app
from app.models.chats import Chat, ChatParticipant, Message
from app.models.safety import UserBlock
from app.models.sessions import Session
from app.models.users import User
from app.schemas.chats import MessageOut
from app.services.chat_service import list_chats, list_messages, search_messages


@pytest.fixture
def anyio_backend() -> str:
    return 'asyncio'


@pytest.fixture
async def search_db():
    engine = create_async_engine('sqlite+aiosqlite:///:memory:')
    try:
        async with engine.begin() as connection:
            await connection.run_sync(Base.metadata.create_all)
        async with async_sessionmaker(engine, expire_on_commit=False)() as session:
            users = [User(id=uuid4(), nexus_id=f'{i:016d}') for i in range(4)]
            session.add_all(users)
            await session.commit()
            yield session, [user.id for user in users]
    finally:
        await engine.dispose()


@pytest.mark.anyio
async def test_search_respects_chat_visibility_and_deletion(search_db) -> None:
    session, (viewer, peer, blocker, blocked) = search_db
    now = datetime.now(timezone.utc)

    def add_chat(chat_type, *, role='member', hidden=False, archived=False, private=False, peer_id=None):
        chat = Chat(id=uuid4(), type=chat_type, is_archived=archived, is_private=private)
        session.add(chat)
        if role:
            session.add(ChatParticipant(chat_id=chat.id, user_id=viewer, role=role, hidden_at=now if hidden else None))
        if peer_id:
            session.add(ChatParticipant(chat_id=chat.id, user_id=peer_id, role='member'))
        return chat.id

    visible = [
        add_chat('direct', peer_id=peer), add_chat('saved'), add_chat('group', peer_id=peer),
        add_chat('branch', peer_id=peer), add_chat('branch', private=True, peer_id=peer),
    ]
    invisible = [
        add_chat('direct', role='pending', peer_id=peer), add_chat('direct', hidden=True, peer_id=peer),
        add_chat('direct', peer_id=blocker), add_chat('direct', peer_id=blocked), add_chat('direct'),
        add_chat('group', role=None, peer_id=peer), add_chat('branch', role=None, peer_id=peer),
        add_chat('branch', role=None, private=True, peer_id=peer), add_chat('branch', archived=True, peer_id=peer),
    ]
    session.add_all([
        UserBlock(blocker_user_id=blocker, blocked_user_id=viewer),
        UserBlock(blocker_user_id=viewer, blocked_user_id=blocked),
    ])
    await session.flush()
    # Use a matching payload even on the deleted row, to exercise deleted_at independently.
    deleted = Message(id=uuid4(), chat_id=visible[0], sender_id=peer, payload='needle', deleted_at=now)
    matches = [
        Message(id=uuid4(), chat_id=chat_id, sender_id=viewer, payload='Sample NEEDLE text', created_at=now - timedelta(days=1))
        for chat_id in visible
    ]
    session.add(deleted)
    await session.flush()
    matches[0].reply_to_message_id = deleted.id
    session.add_all(matches + [
        Message(chat_id=chat_id, sender_id=peer, payload='needle') for chat_id in invisible
    ] + [
        Message(chat_id=visible[0], sender_id=viewer, type='system', payload='needle'),
        Message(chat_id=visible[0], sender_id=viewer, type='file', payload='needle'),
    ])
    await session.commit()

    listed_ids = {chat.id for chat in await list_chats(session, viewer)}
    assert listed_ids == set(visible)
    results = await search_messages(session, viewer, '  needle  ')
    assert [message.id for message in results] == sorted((message.id for message in matches), reverse=True)
    assert {message.chat_id for message in results} == listed_ids
    assert all(message.reply_to is None and message.deleted_at is None for message in results)


@pytest.mark.anyio
async def test_search_full_history_literal_matching_and_global_limit(search_db) -> None:
    session, (viewer, *_) = search_db
    chats = [Chat(id=uuid4(), type='saved'), Chat(id=uuid4(), type='group')]
    session.add_all(chats)
    await session.flush()
    session.add_all(ChatParticipant(chat_id=chat.id, user_id=viewer) for chat in chats)

    now = datetime.now(timezone.utc)
    oldest = Message(id=uuid4(), chat_id=chats[0].id, sender_id=viewer, payload='Архив 100%_/', created_at=now - timedelta(days=1))
    common = [
        Message(id=UUID(int=i), chat_id=chat.id, sender_id=viewer, payload='Common 100xy/', created_at=now)
        for i, chat in enumerate([chats[0]] * 101 + [chats[1]] * 30, start=1)
    ]
    session.add_all([oldest, *common])
    await session.commit()

    assert oldest.id not in {message.id for message in await list_messages(session, viewer, oldest.chat_id)}
    assert [message.id for message in await search_messages(session, viewer, '100%_/')] == [oldest.id]
    assert [message.id for message in await search_messages(session, viewer, 'Архив')] == [oldest.id]
    results = await search_messages(session, viewer, 'common')
    assert [message.id for message in results] == [message.id for message in reversed(common[-50:])]
    assert {message.chat_id for message in results} == {chat.id for chat in chats}
    assert await search_messages(session, viewer, ' \t ') == []
    assert await search_messages(session, viewer, 'not present') == []


@pytest.mark.anyio
async def test_search_after_existing_e2ee_cleanup(search_db) -> None:
    session, (viewer, peer, *_) = search_db
    chat = Chat(id=uuid4(), type='direct')
    session.add(chat)
    await session.flush()
    plaintext = Message(id=uuid4(), chat_id=chat.id, sender_id=viewer, payload='legacy search term')
    envelope = Message(id=uuid4(), chat_id=chat.id, sender_id=peer, payload='legacy envelope that matches the same search')
    session.add_all([ChatParticipant(chat_id=chat.id, user_id=user_id) for user_id in (viewer, peer)])
    session.add_all([plaintext, envelope])
    await session.flush()

    revisions = ScriptDirectory(str(Path(__file__).resolve().parents[1] / 'alembic'))
    migration = revisions.get_revision('0037_remove_e2ee').module

    def apply_cleanup(connection):
        with Operations.context(MigrationContext.configure(connection)):
            migration.downgrade()
            connection.execute(
                text("UPDATE messages SET encryption_state = 'e2ee_web_v1' WHERE id = :id"),
                {'id': envelope.id.hex},
            )
            migration.upgrade()

    await (await session.connection()).run_sync(apply_cleanup)
    assert [message.id for message in await search_messages(session, viewer, 'legacy')] == [plaintext.id]


@pytest.mark.anyio
async def test_search_http_contract_and_authentication(search_db) -> None:
    session, (viewer, *_) = search_db
    chat = Chat(id=uuid4(), type='saved')
    access_session = Session(
        id=uuid4(), user_id=viewer, device_id='test-device',
        refresh_token_lookup_hash='test-lookup', refresh_token_hash='test-hash',
        expires_at=datetime.now(timezone.utc) + timedelta(hours=1),
    )
    session.add_all([chat, access_session])
    await session.flush()
    message = Message(id=uuid4(), chat_id=chat.id, sender_id=viewer, payload='Поиск сообщений')
    session.add_all([message, ChatParticipant(chat_id=chat.id, user_id=viewer)])
    await session.commit()
    token = create_access_token(viewer, access_session.id)

    app = create_app()

    async def test_session():
        yield session

    app.dependency_overrides[get_db_session] = test_session
    path = '/api/chats/messages/search'

    async def request(params, access_token=None):
        sent = []

        async def send(event):
            sent.append(event)

        async def receive():
            return {'type': 'http.request', 'body': b''}

        await app({
            'type': 'http', 'http_version': '1.1', 'method': 'GET', 'scheme': 'http',
            'path': path, 'query_string': urlencode(params).encode(),
            'headers': [(b'authorization', f'Bearer {access_token}'.encode())] if access_token else [],
        }, receive, send)
        return sent[0]['status'], json.loads(b''.join(event['body'] for event in sent[1:]))

    routes = [route.path for route in app.routes]
    assert routes.index(path) < routes.index('/api/chats/{chat_id}')
    assert (await request({'query': 'сообщений'}))[0] == 403
    assert (await request({'query': 'сообщений'}, 'invalid-token'))[0] == 401
    for params in ({}, {'query': 'a' * 201}, {'query': '\x00'}):
        assert (await request(params, token))[0] == 422
    assert await request({'query': '  '}, token) == (200, [])
    status, body = await request({'query': 'сообщений'}, token)
    assert status == 200
    match, = [MessageOut.model_validate(item) for item in body]
    assert (match.chat_id, match.id, match.payload) == (chat.id, message.id, message.payload)

    access_session.revoked_at = datetime.now(timezone.utc)
    await session.commit()
    assert (await request({'query': 'сообщений'}, token))[0] == 401
