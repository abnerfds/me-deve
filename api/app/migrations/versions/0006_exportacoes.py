"""Registro das exportações — `12b` mostra quantos relatórios saíram no mês.

O desenho pede um **dado real da conta** no card "CSV e PDF ilimitados", e não uma frase fixa:
"4 relatórios gerados este mês". Sem esta tabela o número teria de ser inventado na tela.

Guardar a linha, e não um contador no usuário, é o que faz "este mês" continuar certo na virada
do mês sem ninguém zerar nada — e é o que permite responder outra janela depois, se a tela pedir.

Revision ID: 0006
Revises: 0005
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0006"
down_revision: str | None = "0005"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"
_UUID = postgresql.UUID(as_uuid=True)


def upgrade() -> None:
    op.create_table(
        "exportacoes",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column(
            "usuario_id",
            _UUID,
            sa.ForeignKey(f"{ESQUEMA}.usuarios.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("formato", sa.String(3), nullable=False),
        sa.Column(
            "criado_em", sa.DateTime(timezone=True), nullable=False, server_default=sa.text("now()")
        ),
        sa.CheckConstraint("formato IN ('pdf', 'csv')", name="ck_exportacoes_formato"),
        schema=ESQUEMA,
    )
    # A contagem é sempre "deste usuário, neste mês": o índice cobre as duas colunas na ordem
    # em que a consulta filtra.
    op.create_index(
        "ix_exportacoes_usuario_criado",
        "exportacoes",
        ["usuario_id", "criado_em"],
        schema=ESQUEMA,
    )


def downgrade() -> None:
    op.drop_index("ix_exportacoes_usuario_criado", "exportacoes", schema=ESQUEMA)
    op.drop_table("exportacoes", schema=ESQUEMA)
