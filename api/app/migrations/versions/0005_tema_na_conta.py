"""Aparência na conta — `16d` deixa de ser preferência do aparelho.

O tema vivia no cofre do celular. Isso tem dois defeitos que só aparecem fora do aparelho de
teste: quem entra na conta em outro aparelho escolhe de novo, e reinstalar o app devolve o tema
do sistema — o cofre seguro do Android não sobrevive a uma desinstalação.

`sistema` é o padrão porque é o que o desenho pede: quem já escolheu escuro no Android espera o
app escuro sem pedir. Quem já tinha conta nasce assim, e a primeira escolha grava por cima.

Revision ID: 0005
Revises: 0004
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision: str = "0005"
down_revision: str | None = "0004"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"


def upgrade() -> None:
    op.add_column(
        "usuarios",
        sa.Column("tema", sa.String(8), nullable=False, server_default="sistema"),
        schema=ESQUEMA,
    )
    op.create_check_constraint(
        "ck_usuarios_tema",
        "usuarios",
        "tema IN ('sistema', 'claro', 'escuro')",
        schema=ESQUEMA,
    )


def downgrade() -> None:
    op.drop_constraint("ck_usuarios_tema", "usuarios", schema=ESQUEMA, type_="check")
    op.drop_column("usuarios", "tema", schema=ESQUEMA)
