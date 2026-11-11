"""O desfazer de um pagamento encerra quando ele é editado (RN-200, `52f`).

Revision ID: 0011
Revises: 0010
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision: str = "0011"
down_revision: str | None = "0010"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"


def upgrade() -> None:
    op.add_column(
        "journal_acoes", sa.Column("encerrado_em", sa.DateTime(timezone=True)), schema=ESQUEMA
    )


def downgrade() -> None:
    op.drop_column("journal_acoes", "encerrado_em", schema=ESQUEMA)
