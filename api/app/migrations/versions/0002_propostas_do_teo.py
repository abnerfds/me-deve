"""Propostas do Téo — o padrão de duas fases de RN-171 — e a ordem da conversa.

Escrita à mão, como a 0001: `--autogenerate` continua proibido enquanto o usuário restrito ao
schema `medeve` não existir.

Revision ID: 0002
Revises: 0001
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0002"
down_revision: str | None = "0001"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"
_UUID = postgresql.UUID(as_uuid=True)
_AGORA = sa.text("now()")


def upgrade() -> None:
    op.create_table(
        "teo_propostas",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("tipo", sa.String(32), nullable=False),
        sa.Column("payload", postgresql.JSONB, nullable=False),
        sa.Column("criada_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.Column("confirmada_em", sa.DateTime(timezone=True)),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_teo_propostas_usuario",
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("id", "usuario_id", name="uq_teo_propostas_id_usuario"),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_teo_propostas_usuario_id", "teo_propostas", ["usuario_id"], schema=ESQUEMA
    )

    # A conversa é ordenada pela inserção: pergunta e resposta nascem no mesmo instante.
    op.add_column(
        "teo_mensagens",
        sa.Column("ordem", sa.BigInteger, sa.Identity(), nullable=False),
        schema=ESQUEMA,
    )


def downgrade() -> None:
    op.drop_column("teo_mensagens", "ordem", schema=ESQUEMA)
    op.drop_table("teo_propostas", schema=ESQUEMA)
