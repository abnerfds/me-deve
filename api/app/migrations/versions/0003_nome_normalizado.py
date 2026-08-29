"""Nome normalizado do devedor — RN-011 comparada do mesmo jeito no Python e no Postgres.

O índice único era sobre `lower(nome)`, e o Python compara com `casefold` e espaços colapsados.
As duas normalizações discordam: "Carlos  Silva" com dois espaços nascia como pessoa separada, e
"Weiß" estourava o índice depois de o Python não achar a pessoa que já existia.

Revision ID: 0003
Revises: 0002
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision: str = "0003"
down_revision: str | None = "0002"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"


def upgrade() -> None:
    op.add_column(
        "devedores",
        sa.Column("nome_normalizado", sa.String(120), nullable=True),
        schema=ESQUEMA,
    )
    # Backfill com o que o Postgres consegue fazer sozinho: minúsculas e espaços colapsados.
    # `casefold` só difere de `lower` em alfabetos que o backfill de uma base nova não tem.
    op.execute(
        sa.text(
            f'UPDATE "{ESQUEMA}".devedores '
            "SET nome_normalizado = lower(regexp_replace(btrim(nome), '\\s+', ' ', 'g'))"
        )
    )
    op.alter_column("devedores", "nome_normalizado", nullable=False, schema=ESQUEMA)

    op.drop_index("uq_devedores_usuario_nome", table_name="devedores", schema=ESQUEMA)
    op.create_index(
        "uq_devedores_usuario_nome",
        "devedores",
        ["usuario_id", "nome_normalizado"],
        unique=True,
        schema=ESQUEMA,
    )


def downgrade() -> None:
    op.drop_index("uq_devedores_usuario_nome", table_name="devedores", schema=ESQUEMA)
    op.create_index(
        "uq_devedores_usuario_nome",
        "devedores",
        ["usuario_id", sa.text("lower(nome)")],
        unique=True,
        schema=ESQUEMA,
    )
    op.drop_column("devedores", "nome_normalizado", schema=ESQUEMA)
