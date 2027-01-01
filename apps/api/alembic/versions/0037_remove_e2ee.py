"""remove the deferred end-to-end encryption implementation

Revision ID: 0037_remove_e2ee
Revises: 0036_message_cursor_index
Create Date: 2026-12-28
"""

from alembic import op
import sqlalchemy as sa


revision = '0037_remove_e2ee'
down_revision = '0036_message_cursor_index'
branch_labels = None
depends_on = None


def upgrade() -> None:
    # E2EE envelopes cannot be rendered after the client implementation is
    # removed. Remove their message records, and retain their upload records
    # only long enough for the existing retention worker to delete the blobs.
    op.execute(
        """
        UPDATE stored_objects
        SET message_id = NULL, status = 'deletion_pending', delete_after = CURRENT_TIMESTAMP
        WHERE purpose = 'e2ee_attachment'
           OR message_id IN (
               SELECT id FROM messages WHERE encryption_state = 'e2ee_web_v1'
           )
        """
    )
    op.execute(
        """
        UPDATE chats
        SET last_message_id = NULL
        WHERE last_message_id IN (
            SELECT id FROM messages WHERE encryption_state = 'e2ee_web_v1'
        )
        """
    )
    op.execute(
        """
        UPDATE chats
        SET pinned_message_id = NULL
        WHERE pinned_message_id IN (
            SELECT id FROM messages WHERE encryption_state = 'e2ee_web_v1'
        )
        """
    )
    op.execute(
        """
        UPDATE chat_participants
        SET last_read_message_id = NULL
        WHERE last_read_message_id IN (
            SELECT id FROM messages WHERE encryption_state = 'e2ee_web_v1'
        )
        """
    )
    op.execute("DELETE FROM messages WHERE encryption_state = 'e2ee_web_v1'")
    op.drop_table('e2ee_web_keys')
    op.drop_column('messages', 'encryption_state')


def downgrade() -> None:
    op.add_column(
        'messages',
        sa.Column('encryption_state', sa.String(length=32), nullable=False, server_default='plain_web_core'),
    )
    op.create_table(
        'e2ee_web_keys',
        sa.Column('user_id', sa.Uuid(), nullable=False),
        sa.Column('device_id', sa.String(length=128), nullable=False),
        sa.Column('encryption_public_key', sa.Text(), nullable=False),
        sa.Column('signing_public_key', sa.Text(), nullable=False),
        sa.Column('algorithm', sa.String(length=64), nullable=False, server_default='ECDH_P256_HKDF_SHA256_A256GCM_ECDSA_P256'),
        sa.Column('envelope_version', sa.Integer(), nullable=False, server_default='1'),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.text('now()')),
        sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.text('now()')),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('user_id', 'device_id'),
    )
    op.create_index('ix_e2ee_web_keys_device_id', 'e2ee_web_keys', ['device_id'])
