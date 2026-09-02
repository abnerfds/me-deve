"""Origem do pagamento — `11d` mostra "pelo Téo" ou "à mão" em cada linha.

Quem registrou o pagamento é informação que a pessoa usa para conferir o histórico: um valor que
ela não reconhece é diferente de um que o Téo ouviu errado. Sem a coluna, a tela teria de
adivinhar, e adivinhar sobre dinheiro é o que este app não faz.

Tudo que já existe nasceu do caminho manual — o Téo passou a registrar depois.

Revision ID: 0004
Revises: 0003
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision: str = "0004"
down_revision: str | None = "0003"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"


def upgrade() -> None:
    op.add_column(
        "pagamentos",
        sa.Column("origem", sa.String(10), nullable=False, server_default="manual"),
        schema=ESQUEMA,
    )
    op.create_check_constraint(
        "ck_pagamentos_origem",
        "pagamentos",
        "origem IN ('manual', 'teo')",
        schema=ESQUEMA,
    )


def downgrade() -> None:
    op.drop_constraint("ck_pagamentos_origem", "pagamentos", schema=ESQUEMA, type_="check")
    op.drop_column("pagamentos", "origem", schema=ESQUEMA)
