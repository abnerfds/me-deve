"""Acompanhamento pelos dois lados: vínculo, convites, prova do e-mail e aviso de fim.

Quem emprestou convida, por e-mail ou link, e quem deve passa a ver as dívidas só para ler
(RN-185 a RN-199).

Revision ID: 0010
Revises: 0009
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0010"
down_revision: str | None = "0009"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"
_UUID = postgresql.UUID(as_uuid=True)
_AGORA = sa.text("now()")


def upgrade() -> None:
    op.add_column(
        "usuarios", sa.Column("email_confirmado_em", sa.DateTime(timezone=True)), schema=ESQUEMA
    )
    op.add_column(
        "usuarios",
        sa.Column("notificacoes_vistas_em", sa.DateTime(timezone=True)),
        schema=ESQUEMA,
    )

    op.add_column(
        "devedores",
        sa.Column(
            "acompanhante_id",
            _UUID,
            sa.ForeignKey(f"{ESQUEMA}.usuarios.id", ondelete="SET NULL"),
        ),
        schema=ESQUEMA,
    )
    op.add_column(
        "devedores", sa.Column("acompanhado_desde", sa.DateTime(timezone=True)), schema=ESQUEMA
    )
    op.add_column("devedores", sa.Column("ultimo_acompanhante_nome", sa.String(60)), schema=ESQUEMA)
    op.add_column(
        "devedores",
        sa.Column("acompanhamento_encerrado_em", sa.DateTime(timezone=True)),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_devedores_acompanhante_id", "devedores", ["acompanhante_id"], schema=ESQUEMA
    )

    op.create_table(
        "convites",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column(
            "devedor_id",
            _UUID,
            sa.ForeignKey(f"{ESQUEMA}.devedores.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("token_hash", sa.String(64), nullable=False),
        sa.Column("email_destino", sa.String(320)),
        sa.Column("expira_em", sa.DateTime(timezone=True), nullable=False),
        sa.Column("usado_em", sa.DateTime(timezone=True)),
        sa.Column("cancelado_em", sa.DateTime(timezone=True)),
        sa.Column("recusado_em", sa.DateTime(timezone=True)),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.UniqueConstraint("token_hash", name="uq_convites_token_hash"),
        sa.CheckConstraint(
            "email_destino is null or email_destino = lower(email_destino)",
            name="ck_convites_email_minusculo",
        ),
        schema=ESQUEMA,
    )
    op.create_index("ix_medeve_convites_devedor_id", "convites", ["devedor_id"], schema=ESQUEMA)
    op.create_index(
        "ix_medeve_convites_email_destino", "convites", ["email_destino"], schema=ESQUEMA
    )

    op.create_table(
        "codigos_de_confirmacao",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column(
            "usuario_id",
            _UUID,
            sa.ForeignKey(f"{ESQUEMA}.usuarios.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("codigo_hash", sa.String(64), nullable=False),
        sa.Column("expira_em", sa.DateTime(timezone=True), nullable=False),
        sa.Column("usado_em", sa.DateTime(timezone=True)),
        sa.Column("erros", sa.SmallInteger, nullable=False),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_codigos_de_confirmacao_usuario_id",
        "codigos_de_confirmacao",
        ["usuario_id"],
        schema=ESQUEMA,
    )

    op.create_table(
        "avisos_de_fim",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column(
            "usuario_id",
            _UUID,
            sa.ForeignKey(f"{ESQUEMA}.usuarios.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "quem_emprestou_id",
            _UUID,
            sa.ForeignKey(f"{ESQUEMA}.usuarios.id", ondelete="SET NULL"),
        ),
        sa.Column("nome_quem_emprestou", sa.String(60), nullable=False),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_avisos_de_fim_usuario_id", "avisos_de_fim", ["usuario_id"], schema=ESQUEMA
    )


def downgrade() -> None:
    op.drop_table("avisos_de_fim", schema=ESQUEMA)
    op.drop_table("codigos_de_confirmacao", schema=ESQUEMA)
    op.drop_table("convites", schema=ESQUEMA)
    op.drop_index("ix_medeve_devedores_acompanhante_id", "devedores", schema=ESQUEMA)
    for coluna in (
        "acompanhamento_encerrado_em",
        "ultimo_acompanhante_nome",
        "acompanhado_desde",
        "acompanhante_id",
    ):
        op.drop_column("devedores", coluna, schema=ESQUEMA)
    op.drop_column("usuarios", "notificacoes_vistas_em", schema=ESQUEMA)
    op.drop_column("usuarios", "email_confirmado_em", schema=ESQUEMA)
