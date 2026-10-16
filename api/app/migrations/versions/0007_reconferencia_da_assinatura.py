"""A assinatura que se renova — o servidor volta a perguntar ao Google quando o período vence.

`pro_ate` guardava só o fim do período validado na compra. O Google renova e cobra, e o servidor
continuava com a data velha: no segundo mês a pessoa pagava e perdia o Pro.

`conferida_em` é o freio da reconferência (uma pergunta por janela, não uma por requisição), e
`encerrada` marca a compra que o Google deu por acabada — essa ninguém pergunta mais.

Revision ID: 0007
Revises: 0006
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision: str = "0007"
down_revision: str | None = "0006"
branch_labels = None
depends_on = None

ESQUEMA = "medeve"


def upgrade() -> None:
    op.add_column(
        "assinaturas",
        sa.Column("conferida_em", sa.DateTime(timezone=True), nullable=True),
        schema=ESQUEMA,
    )
    op.add_column(
        "assinaturas",
        sa.Column("encerrada", sa.Boolean, nullable=False, server_default=sa.false()),
        schema=ESQUEMA,
    )


def downgrade() -> None:
    op.drop_column("assinaturas", "encerrada", schema=ESQUEMA)
    op.drop_column("assinaturas", "conferida_em", schema=ESQUEMA)
