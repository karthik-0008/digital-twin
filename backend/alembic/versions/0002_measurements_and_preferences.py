"""measurements on profiles and preferences table

Revision ID: 0002
Revises: 0001
Create Date: 2026-11-29
"""
import sqlalchemy as sa
from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("profiles", sa.Column("height_cm", sa.Float(), nullable=True))
    op.add_column("profiles", sa.Column("weight_kg", sa.Float(), nullable=True))
    op.create_check_constraint(
        "ck_profiles_height", "profiles", "height_cm IS NULL OR (height_cm >= 100 AND height_cm <= 250)"
    )
    op.create_check_constraint(
        "ck_profiles_weight", "profiles", "weight_kg IS NULL OR (weight_kg >= 20 AND weight_kg <= 300)"
    )

    op.create_table(
        "preferences",
        sa.Column("user_id", sa.Uuid(), primary_key=True),
        sa.Column("clothing_styles", sa.JSON(), nullable=False, server_default=sa.text("'[]'::json")),
        sa.Column("categories", sa.JSON(), nullable=False, server_default=sa.text("'[]'::json")),
        sa.Column("budget_min", sa.Integer(), nullable=True),
        sa.Column("budget_max", sa.Integer(), nullable=True),
        sa.Column("currency", sa.String(3), nullable=False, server_default="INR"),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["auth.users.id"], ondelete="CASCADE"),
        sa.CheckConstraint("budget_min IS NULL OR budget_min >= 0", name="ck_preferences_budget_min"),
        sa.CheckConstraint("budget_max IS NULL OR budget_max >= 0", name="ck_preferences_budget_max"),
        sa.CheckConstraint(
            "budget_min IS NULL OR budget_max IS NULL OR budget_max >= budget_min",
            name="ck_preferences_budget_order",
        ),
    )
    op.execute("ALTER TABLE preferences ENABLE ROW LEVEL SECURITY")


def downgrade() -> None:
    op.drop_table("preferences")
    op.drop_constraint("ck_profiles_weight", "profiles", type_="check")
    op.drop_constraint("ck_profiles_height", "profiles", type_="check")
    op.drop_column("profiles", "weight_kg")
    op.drop_column("profiles", "height_cm")