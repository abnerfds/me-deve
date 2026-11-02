"""A assinatura cancelada no Play, que vale até o fim do período e não renova.

Sem isto `12b` seguia prometendo "Próxima cobrança" a quem já tinha cancelado (RN-142).

Revision ID: 0009
Revises: 0008
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision: str = "0009"
down_revision: str | None = "0008"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"


def upgrade() -> None:
    op.add_column(
        "assinaturas",
        sa.Column("cancelada", sa.Boolean, nullable=False, server_default=sa.false()),
        schema=ESQUEMA,
    )


def downgrade() -> None:
    op.drop_column("assinaturas", "cancelada", schema=ESQUEMA)
