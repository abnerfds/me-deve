"""O que o Google devolve também é entrada externa (RN-140).

O `productId` e o `expiryTime` vêm de fora e vão para colunas com forma fixa. O caminho contrário
— o produto que o **cliente** manda — já era validado; o do Google, tido como confiável, não era,
e um valor fora do previsto virava 500 em quem acabou de pagar.
"""

from __future__ import annotations

from typing import Any

import pytest

from app.infra.play import TAMANHO_MAXIMO_PRODUTO, CompraInvalida, _ler


def _resposta(**mudancas: object) -> dict[str, Any]:
    """A resposta do Play como o Google a devolve, com um campo trocado por vez."""
    item: dict[str, Any] = {"productId": "pro_mensal", "expiryTime": "2026-10-01T00:00:00Z"}
    item.update(mudancas)
    return {"subscriptionState": "SUBSCRIPTION_STATE_ACTIVE", "lineItems": [item]}


def test_data_de_expiracao_sem_fuso_e_compra_invalida() -> None:
    """Ingênua, ela passa pelo `fromisoformat` e só explode no `max()` contra o `pro_ate`.

    "can't compare offset-naive and offset-aware datetimes" — 500 em quem acabou de pagar, no
    caminho em que o dinheiro já saiu.
    """
    with pytest.raises(CompraInvalida):
        _ler(_resposta(expiryTime="2026-10-01T00:00:00"))


def test_produto_maior_que_a_coluna_e_compra_invalida() -> None:
    with pytest.raises(CompraInvalida):
        _ler(_resposta(productId="p" * (TAMANHO_MAXIMO_PRODUTO + 1)))


def test_a_resposta_normal_do_play_continua_valendo() -> None:
    compra = _ler(_resposta())

    assert compra.produto == "pro_mensal"
    assert compra.expira_em.tzinfo is not None
