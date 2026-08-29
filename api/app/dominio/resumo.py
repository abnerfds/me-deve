"""Agregações da tela Resumo (`1k`) — RN-130 a RN-134.

Confere com o cenário canônico do design: emprestado R$ 2.000, recebido R$ 760, em aberto
R$ 1.240, 38% recebido, R$ 320 em agosto.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date

from app.dominio import dinheiro
from app.dominio.modelos import Devedor, StatusDivida

#: Quantidade de meses no gráfico "Recebi por mês" (RN-134).
MESES_NO_GRAFICO = 6


@dataclass(frozen=True, slots=True)
class MesRecebido:
    ano: int
    mes: int
    recebido_centavos: int


@dataclass(frozen=True, slots=True)
class Resumo:
    recebido_no_mes_centavos: int
    melhor_mes: bool
    devedores_ativos: int
    devedores_atrasados: int
    total_emprestado_centavos: int
    total_recebido_centavos: int
    total_aberto_centavos: int
    percentual_recebido: int
    grafico: tuple[MesRecebido, ...]


def _recuar_um_mes(ano: int, mes: int) -> tuple[int, int]:
    return (ano - 1, 12) if mes == 1 else (ano, mes - 1)


def _recebidos_por_mes(devedores: tuple[Devedor, ...]) -> dict[tuple[int, int], int]:
    totais: dict[tuple[int, int], int] = {}
    for devedor in devedores:
        for divida in devedor.dividas:
            for pagamento in divida.pagamentos:
                if not pagamento.vale:
                    continue  # RN-032
                chave = (pagamento.pago_em.year, pagamento.pago_em.month)
                totais[chave] = totais.get(chave, 0) + pagamento.valor_centavos
    return totais


def calcular(devedores: tuple[Devedor, ...], hoje: date) -> Resumo:
    """Monta o Resumo inteiro a partir dos devedores do usuário."""
    por_mes = _recebidos_por_mes(devedores)
    recebido_no_mes = por_mes.get((hoje.year, hoje.month), 0)

    # RN-131: empate conta como melhor mês. Sem nenhum recebimento na série não há "melhor".
    melhor_mes = bool(por_mes) and recebido_no_mes >= max(por_mes.values())

    # `and d.dividas` como em `ordenar_para_lista`: quem ficou sem dívida nenhuma não aparece em
    # tela alguma, e contá-lo aqui faria o Resumo dizer um número que a lista não confirma.
    ativos = [d for d in devedores if not d.quitado and d.dividas]
    atrasados = [d for d in ativos if d.status(hoje) is StatusDivida.ATRASADA]

    total_emprestado = sum(d.total_emprestado for d in devedores)
    total_recebido = sum(d.total_pago for d in devedores)
    total_aberto = sum(d.total_aberto for d in devedores)

    # RN-133 — mesma regra de arredondamento de RN-042.
    percentual = dinheiro.percentual(total_recebido, total_emprestado) if total_emprestado else 0

    return Resumo(
        recebido_no_mes_centavos=recebido_no_mes,
        melhor_mes=melhor_mes,
        devedores_ativos=len(ativos),
        devedores_atrasados=len(atrasados),
        total_emprestado_centavos=total_emprestado,
        total_recebido_centavos=total_recebido,
        total_aberto_centavos=total_aberto,
        percentual_recebido=percentual,
        grafico=_montar_grafico(por_mes, hoje),
    )


def _montar_grafico(por_mes: dict[tuple[int, int], int], hoje: date) -> tuple[MesRecebido, ...]:
    """RN-134 — os 6 últimos meses incluindo o corrente, com zero onde não houve recebimento."""
    meses: list[MesRecebido] = []
    ano, mes = hoje.year, hoje.month
    for _ in range(MESES_NO_GRAFICO):
        meses.append(MesRecebido(ano, mes, por_mes.get((ano, mes), 0)))
        ano, mes = _recuar_um_mes(ano, mes)
    return tuple(reversed(meses))
