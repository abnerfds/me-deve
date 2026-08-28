"""Esquema inicial do Me Deve.

Escrita à mão, sem `--autogenerate`: o Postgres é compartilhado com outra aplicação do usuário e
o autogenerate emite `DROP TABLE` para tudo que ele não reconhece. Toda referência aqui é
qualificada com o schema `medeve`.

Revision ID: 0001
Revises:
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0001"
down_revision: str | None = None
branch_labels = None
depends_on = None

ESQUEMA = "medeve"
_UUID = postgresql.UUID(as_uuid=True)
_AGORA = sa.text("now()")


def upgrade() -> None:
    op.execute(sa.text(f'CREATE SCHEMA IF NOT EXISTS "{ESQUEMA}"'))

    op.create_table(
        "usuarios",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("nome", sa.String(60), nullable=False),
        sa.Column("email", sa.String(320), nullable=False),
        sa.Column("senha_hash", sa.Text, nullable=False),
        sa.Column("lembrete_atraso", sa.Boolean, nullable=False, server_default=sa.true()),
        sa.Column("lembrete_diario", sa.Boolean, nullable=False, server_default=sa.false()),
        sa.Column("pro_ate", sa.DateTime(timezone=True)),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.UniqueConstraint("email", name="uq_usuarios_email"),
        sa.CheckConstraint("email = lower(email)", name="ck_usuarios_email_minusculo"),
        sa.CheckConstraint("char_length(nome) between 1 and 60", name="ck_usuarios_nome"),
        schema=ESQUEMA,
    )

    op.create_table(
        "devedores",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("nome", sa.String(60), nullable=False),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_devedores_usuario",
            ondelete="CASCADE",
        ),
        sa.CheckConstraint("char_length(nome) between 1 and 60", name="ck_devedores_nome"),
        schema=ESQUEMA,
    )
    # RN-011 — nome único por usuário, sem diferenciar maiúsculas.
    op.execute(
        sa.text(
            f'CREATE UNIQUE INDEX uq_devedores_usuario_nome ON "{ESQUEMA}".devedores '
            "(usuario_id, lower(nome))"
        )
    )

    op.create_table(
        "dividas",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("devedor_id", _UUID, nullable=False),
        sa.Column("valor_centavos", sa.BigInteger, nullable=False),
        sa.Column("descricao", sa.String(120)),
        sa.Column("emprestado_em", sa.Date, nullable=False),
        sa.Column("vence_em", sa.Date),
        sa.Column("criada_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.ForeignKeyConstraint(
            ["devedor_id"],
            [f"{ESQUEMA}.devedores.id"],
            name="fk_dividas_devedor",
            ondelete="CASCADE",
        ),
        sa.CheckConstraint("valor_centavos > 0", name="ck_dividas_valor_positivo"),
        sa.CheckConstraint(
            "vence_em is null or vence_em >= emprestado_em", name="ck_dividas_vencimento"
        ),
        schema=ESQUEMA,
    )
    op.create_index("ix_medeve_dividas_devedor_id", "dividas", ["devedor_id"], schema=ESQUEMA)

    op.create_table(
        "pagamentos",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("divida_id", _UUID, nullable=False),
        sa.Column("valor_centavos", sa.BigInteger, nullable=False),
        sa.Column("pago_em", sa.Date, nullable=False),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.Column("desfeito_em", sa.DateTime(timezone=True)),
        sa.ForeignKeyConstraint(
            ["divida_id"],
            [f"{ESQUEMA}.dividas.id"],
            name="fk_pagamentos_divida",
            ondelete="CASCADE",
        ),
        sa.CheckConstraint("valor_centavos > 0", name="ck_pagamentos_valor_positivo"),
        schema=ESQUEMA,
    )
    op.create_index("ix_medeve_pagamentos_divida_id", "pagamentos", ["divida_id"], schema=ESQUEMA)

    op.create_table(
        "journal_acoes",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("tipo", sa.String(40), nullable=False),
        sa.Column("payload_reversao", postgresql.JSONB, nullable=False),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.Column("revertido_em", sa.DateTime(timezone=True)),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_journal_usuario",
            ondelete="CASCADE",
        ),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_journal_acoes_usuario_id", "journal_acoes", ["usuario_id"], schema=ESQUEMA
    )

    op.create_table(
        "sessoes",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("token_hash", sa.String(64), nullable=False),
        sa.Column("expira_em", sa.DateTime(timezone=True), nullable=False),
        sa.Column("revogada_em", sa.DateTime(timezone=True)),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_sessoes_usuario",
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("token_hash", name="uq_sessoes_token_hash"),
        schema=ESQUEMA,
    )
    op.create_index("ix_medeve_sessoes_usuario_id", "sessoes", ["usuario_id"], schema=ESQUEMA)

    op.create_table(
        "tokens_de_redefinicao",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("token_hash", sa.String(64), nullable=False),
        sa.Column("expira_em", sa.DateTime(timezone=True), nullable=False),
        sa.Column("usado_em", sa.DateTime(timezone=True)),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_redefinicao_usuario",
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("token_hash", name="uq_redefinicao_token_hash"),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_tokens_de_redefinicao_usuario_id",
        "tokens_de_redefinicao",
        ["usuario_id"],
        schema=ESQUEMA,
    )

    op.create_table(
        "teo_mensagens",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("papel", sa.String(16), nullable=False),
        sa.Column("conteudo", sa.Text, nullable=False),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_teo_mensagens_usuario",
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("id", "usuario_id", name="uq_teo_mensagens_id_usuario"),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_teo_mensagens_usuario_id", "teo_mensagens", ["usuario_id"], schema=ESQUEMA
    )

    op.create_table(
        "teo_comandos",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("dia", sa.Date, nullable=False),
        sa.Column("usados", sa.BigInteger, nullable=False, server_default=sa.text("0")),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_teo_comandos_usuario",
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("usuario_id", "dia", name="uq_teo_comandos_usuario_dia"),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_teo_comandos_usuario_id", "teo_comandos", ["usuario_id"], schema=ESQUEMA
    )

    op.create_table(
        "assinaturas",
        sa.Column("id", _UUID, primary_key=True),
        sa.Column("usuario_id", _UUID, nullable=False),
        sa.Column("token_de_compra", sa.Text, nullable=False),
        sa.Column("produto", sa.String(80), nullable=False),
        sa.Column("inicia_em", sa.DateTime(timezone=True), nullable=False),
        sa.Column("expira_em", sa.DateTime(timezone=True), nullable=False),
        sa.Column("em_carencia", sa.Boolean, nullable=False, server_default=sa.false()),
        sa.Column("criado_em", sa.DateTime(timezone=True), nullable=False, server_default=_AGORA),
        sa.ForeignKeyConstraint(
            ["usuario_id"],
            [f"{ESQUEMA}.usuarios.id"],
            name="fk_assinaturas_usuario",
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("token_de_compra", name="uq_assinaturas_token_de_compra"),
        schema=ESQUEMA,
    )
    op.create_index(
        "ix_medeve_assinaturas_usuario_id", "assinaturas", ["usuario_id"], schema=ESQUEMA
    )


def downgrade() -> None:
    for tabela in (
        "assinaturas",
        "teo_comandos",
        "teo_mensagens",
        "tokens_de_redefinicao",
        "sessoes",
        "journal_acoes",
        "pagamentos",
        "dividas",
        "devedores",
        "usuarios",
    ):
        op.drop_table(tabela, schema=ESQUEMA)
