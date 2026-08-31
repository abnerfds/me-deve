"""Rateio de pagamento entre as dívidas de uma pessoa (RN-080 a RN-085).

Só inteiros. O invariante central — a soma do que foi rateado é exatamente o valor pago — é
verificado por propriedade com Hypothesis, não só por exemplos escolhidos a dedo.
"""

from __future__ import annotations

from dataclasses import dataclass
from uuid import UUID

from app.dominio import dinheiro
from app.dominio.erros import ErroDeRegra
from app.dominio.modelos import Devedor, Divida


@dataclass(frozen=True, slots=True)
class ParcelaDoRateio:
    """Quanto de um pagamento cabe a uma dívida específica."""

    divida_id: UUID
    valor_centavos: int


def _mais_antiga_primeiro(dividas: tuple[Divida, ...]) -> list[Divida]:
    """Ordem total e estável: empréstimo, criação, id (RN-081)."""
    return sorted(dividas, key=lambda d: d.chave_de_antiguidade())


def ratear(devedor: Devedor, valor_centavos: int) -> tuple[ParcelaDoRateio, ...]:
    """Distribui um pagamento pelas dívidas abertas, da mais antiga para a mais nova.

    RN-081 (ordem), RN-082 (um pagamento por dívida atingida), RN-083 (a soma bate),
    RN-084 (não pode passar do total em aberto).
    """
    dinheiro.exigir_valor_valido(valor_centavos)
    abertas = _mais_antiga_primeiro(devedor.dividas_abertas())
    disponivel = sum(d.saldo for d in abertas)
    if valor_centavos > disponivel:
        raise ErroDeRegra(
            "RN-084",
            # `12d` escreve o valor na forma curta: "Maior que os R$ 450 em aberto".
            f"Maior que os {dinheiro.formatar_reais_compacto(disponivel)} em aberto — "
            "confere o valor?",
            "valor",
        )

    parcelas: list[ParcelaDoRateio] = []
    restante = valor_centavos
    for divida in abertas:
        if restante == 0:
            break
        fatia = min(divida.saldo, restante)
        parcelas.append(ParcelaDoRateio(divida.identificador, fatia))
        restante -= fatia
    return tuple(parcelas)


def ratear_em_divida(divida: Divida, valor_centavos: int) -> tuple[ParcelaDoRateio, ...]:
    """Pagamento dirigido a uma dívida escolhida pelo usuário (RN-085).

    O valor vai inteiro para ela e RN-030 vale contra o saldo dela.
    """
    dinheiro.exigir_valor_valido(valor_centavos)
    if valor_centavos > divida.saldo:
        raise ErroDeRegra(
            "RN-030",
            f"Maior que os {dinheiro.formatar_reais_compacto(divida.saldo)} em aberto — "
            "confere o valor?",
            "valor",
        )
    return (ParcelaDoRateio(divida.identificador, valor_centavos),)
