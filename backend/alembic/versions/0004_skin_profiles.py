"""skin profiles (undertone)

Revision ID: 0004
Revises: 0003
Create Date: 2026-12-01
"""
import sqlalchemy as sa
from alembic import op

revision = "0004"
down_revision = "0003"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "skin_profiles",
        sa.Column("user_id", sa.Uuid(), primary_key=True),
        sa.Column("undertone", sa.String(10), nullable=True),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["auth.users.id"], ondelete="CASCADE"),
        sa.CheckConstraint(
            "undertone IS NULL OR undertone IN ('cool', 'warm', 'neutral')",
            name="ck_skin_profiles_undertone",
        ),
    )
    op.execute("ALTER TABLE skin_profiles ENABLE ROW LEVEL SECURITY")


def downgrade() -> None:
    op.drop_table("skin_profiles")