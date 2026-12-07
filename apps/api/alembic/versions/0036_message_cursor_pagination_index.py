"""add message cursor pagination index

Revision ID: 0036_message_cursor_pagination_index
Revises: 0035_e2ee_envelope_versions
Create Date: 2026-12-07
"""
from alembic import op


revision = '0036_message_cursor_pagination_index'
down_revision = '0035_e2ee_envelope_versions'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_index(
        'ix_messages_chat_id_created_at_id',
        'messages',
        ['chat_id', 'created_at', 'id'],
    )


def downgrade() -> None:
    op.drop_index('ix_messages_chat_id_created_at_id', table_name='messages')
