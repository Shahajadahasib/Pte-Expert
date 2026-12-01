"""exam attempt submit grace snapshot (D-18, Review 2)

Revision ID: 0004
Revises: 0003
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0004"
down_revision: str | Sequence[str] | None = "0003"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column(
        "exam_attempt",
        sa.Column("submit_grace_seconds", sa.Integer(), nullable=False, server_default="5"),
    )
    op.create_check_constraint(
        "ck_attempt_grace_range", "exam_attempt", "submit_grace_seconds BETWEEN 0 AND 5"
    )


def downgrade() -> None:
    op.drop_constraint("ck_attempt_grace_range", "exam_attempt", type_="check")
    op.drop_column("exam_attempt", "submit_grace_seconds")
