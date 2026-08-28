"""Exportação do histórico — recurso do Me Deve Pro (`11f`, `2a`).

RN-145: sem assinatura, responde 402 e o app abre o convite do plano (`4f`).
"""

from __future__ import annotations

import csv
import io
import uuid
from datetime import datetime

from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio import dinheiro
from app.dominio.erros import PrecisaSerPro
from app.infra import repositorio, tabelas

CABECALHO = (
    "pessoa",
    "divida",
    "valor_emprestado",
    "emprestado_em",
    "vence_em",
    "pagamento",
    "pago_em",
    "saldo",
)


def exigir_pro(usuario: tabelas.Usuario, agora: datetime) -> None:
    """RN-141 e RN-145."""
    if usuario.pro_ate is None or usuario.pro_ate <= agora:
        raise PrecisaSerPro


async def historico_em_csv(
    sessao: AsyncSession, usuario: tabelas.Usuario, devedor_id: uuid.UUID, agora: datetime
) -> tuple[str, str]:
    """Devolve (nome do arquivo, conteúdo). O nome segue o de `11f`: `Carlos-Silva-historico`."""
    # A posse vem ANTES do plano (RN-091 antes de RN-145): quem não é dono recebe 404 seja
    # assinante ou não. Na ordem inversa, um invasor sem Pro recebia 402 e aprendia que a rota
    # existe — e um invasor com Pro receberia 404 só por acidente da ordem das checagens.
    devedor = await repositorio.carregar_devedor(sessao, usuario.id, devedor_id)
    exigir_pro(usuario, agora)

    buffer = io.StringIO()
    escritor = csv.writer(buffer, delimiter=";")
    escritor.writerow(CABECALHO)
    for divida in devedor.dividas:
        base = [
            devedor.nome,
            divida.descricao or "",
            dinheiro.formatar_reais(divida.valor_centavos),
            divida.emprestado_em.isoformat(),
            divida.vence_em.isoformat() if divida.vence_em else "",
        ]
        validos = [p for p in divida.pagamentos if p.vale]
        if not validos:
            escritor.writerow([*base, "", "", dinheiro.formatar_reais(divida.saldo)])
            continue
        restante = divida.valor_centavos
        for pagamento in sorted(validos, key=lambda p: (p.pago_em, str(p.identificador))):
            restante -= pagamento.valor_centavos
            escritor.writerow(
                [
                    *base,
                    dinheiro.formatar_reais(pagamento.valor_centavos),
                    pagamento.pago_em.isoformat(),
                    dinheiro.formatar_reais(restante),
                ]
            )

    arquivo = f"{devedor.nome.replace(' ', '-')}-historico.csv"
    return arquivo, buffer.getvalue()
