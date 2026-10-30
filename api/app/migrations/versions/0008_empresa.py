"""Quem assina os e-mails — razão social, CNPJ e endereço numa linha só.

O rodapé do e-mail de "esqueci minha senha" pede esses dados. No banco, mudar é um `UPDATE`,
sem deploy. A linha nasce com o que o dono já informou; o endereço fica para ele preencher.

Revision ID: 0008
Revises: 0007
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision: str = "0008"
down_revision: str | None = "0007"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"


def upgrade() -> None:
    empresa = op.create_table(
        "empresa",
        sa.Column("id", sa.SmallInteger, primary_key=True),
        sa.Column("razao_social", sa.String(120), nullable=False),
        sa.Column("cnpj", sa.String(18), nullable=False),
        sa.Column("endereco", sa.String(200), nullable=True),
        sa.CheckConstraint("id = 1", name="ck_empresa_linha_unica"),
        schema=ESQUEMA,
    )
    op.bulk_insert(
        empresa,
        [{"id": 1, "razao_social": "ABNER FERREIRA DE SOUSA", "cnpj": "62.385.918/0001-53"}],
    )


def downgrade() -> None:
    op.drop_table("empresa", schema=ESQUEMA)
