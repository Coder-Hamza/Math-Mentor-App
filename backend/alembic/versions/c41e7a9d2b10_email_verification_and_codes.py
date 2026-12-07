"""email verification flag and email codes

Revision ID: c41e7a9d2b10
Revises: 8fb3315cb533
Create Date: 2026-12-07 22:30:00.000000

Accounts that already exist are marked verified: they were created before email codes
existed, and their owners must not be locked out.
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "c41e7a9d2b10"
down_revision: str | Sequence[str] | None = "8fb3315cb533"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    """Upgrade schema."""
    op.add_column(
        "users",
        sa.Column("email_verified", sa.Boolean(), server_default=sa.false(), nullable=False),
    )
    op.execute("UPDATE users SET email_verified = true")  # grandfather existing accounts
    op.create_table(
        "email_codes",
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("purpose", sa.String(length=20), nullable=False),
        sa.Column("code_hash", sa.String(length=64), nullable=False),
        sa.Column("attempts", sa.Integer(), server_default="0", nullable=False),
        sa.Column("used", sa.Boolean(), server_default=sa.false(), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column("id", sa.Integer(), nullable=False),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_email_codes_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_email_codes")),
    )
    op.create_index(op.f("ix_email_codes_created_at"), "email_codes", ["created_at"], unique=False)
    op.create_index(op.f("ix_email_codes_user_id"), "email_codes", ["user_id"], unique=False)


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_index(op.f("ix_email_codes_user_id"), table_name="email_codes")
    op.drop_index(op.f("ix_email_codes_created_at"), table_name="email_codes")
    op.drop_table("email_codes")
    op.drop_column("users", "email_verified")
