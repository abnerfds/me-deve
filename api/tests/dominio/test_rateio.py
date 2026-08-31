"""Rateio de pagamento — RN-030, RN-080 a RN-085."""

from __future__ import annotations

from datetime import date, datetime, timedelta
from uuid import UUID

import pytest
from hypothesis import given
from hypothesis import strategies as st

from app.dominio import rateio
from app.dominio.erros import ErroDeRegra
from app.dominio.modelos import Devedor, Divida, Pagamento
from app.dominio.relogio import FUSO
from tests.dominio import cenario

_INSTANTE = datetime(2026, 1, 1, 12, 0, tzinfo=FUSO)


def test_uma_divida_recebe_o_pagamento_inteiro() -> None:
    """RN-080 — com uma dívida só, o modal é o `1i` simples."""
    parcelas = rateio.ratear(cenario.CARLOS, 10000)
    assert parcelas == (rateio.ParcelaDoRateio(cenario.CARLOS.dividas[0].identificador, 10000),)


def test_mais_antiga_primeiro_e_o_padrao() -> None:
    """RN-081 — `7c`: R$ 100 do Carlos abatem do conserto (02/06), não do lanche (27/08)."""
    carlos = cenario.carlos_com_duas_dividas()
    conserto, lanche = carlos.dividas
    parcelas = rateio.ratear(carlos, 10000)
    assert parcelas == (rateio.ParcelaDoRateio(conserto.identificador, 10000),)
    assert lanche.identificador not in {p.divida_id for p in parcelas}


def test_transborda_para_a_proxima_divida_quando_a_primeira_zera() -> None:
    """RN-082 — um pagamento por dívida atingida, nunca um agregado."""
    carlos = cenario.carlos_com_duas_dividas()
    conserto, lanche = carlos.dividas
    parcelas = rateio.ratear(carlos, 46000)
    assert parcelas == (
        rateio.ParcelaDoRateio(conserto.identificador, 45000),
        rateio.ParcelaDoRateio(lanche.identificador, 1000),
    )


def test_pagar_tudo_zera_as_duas_dividas() -> None:
    """RN-083 — o atalho "Pagou tudo" de `1i` com 2 dívidas abertas."""
    carlos = cenario.carlos_com_duas_dividas()
    parcelas = rateio.ratear(carlos, carlos.total_aberto)
    assert sum(p.valor_centavos for p in parcelas) == 48000
    assert len(parcelas) == 2


def test_pagamento_maior_que_o_aberto_e_recusado() -> None:
    """RN-084 — a mensagem de `12d`."""
    with pytest.raises(ErroDeRegra) as erro:
        rateio.ratear(cenario.CARLOS, 50000)
    assert erro.value.regra == "RN-084"
    assert erro.value.mensagem == "Maior que os R$ 450 em aberto — confere o valor?"
    assert erro.value.campo == "valor"


def test_valor_zero_ou_negativo_e_recusado() -> None:
    """RN-021 aplicada ao pagamento."""
    with pytest.raises(ErroDeRegra) as erro:
        rateio.ratear(cenario.CARLOS, 0)
    assert erro.value.regra == "RN-021"


def test_dividas_quitadas_ficam_de_fora_do_rateio() -> None:
    """RN-081 — a mais antiga é quitada; o pagamento tem de pular direto para a aberta."""
    quitada = Divida(
        UUID(int=0x1A),
        10000,
        date(2026, 1, 1),
        criada_em=_INSTANTE,
        pagamentos=(Pagamento(UUID(int=0x2A), 10000, date(2026, 1, 5)),),
    )
    aberta = Divida(UUID(int=0x1B), 20000, date(2026, 6, 1), criada_em=_INSTANTE)
    devedor = Devedor(UUID(int=0x3A), "Com quitada", _INSTANTE, dividas=(quitada, aberta))

    parcelas = rateio.ratear(devedor, 5000)

    assert parcelas == (rateio.ParcelaDoRateio(aberta.identificador, 5000),)
    assert quitada.identificador not in {p.divida_id for p in parcelas}


def test_devedor_totalmente_quitado_nao_aceita_pagamento() -> None:
    """RN-084 — sem saldo em aberto, qualquer valor excede."""
    with pytest.raises(ErroDeRegra) as erro:
        rateio.ratear(cenario.RAFAEL, 100)
    assert erro.value.regra == "RN-084"


def test_desempate_por_criacao_quando_os_emprestimos_sao_no_mesmo_dia() -> None:
    """RN-081 — mesmo dia de empréstimo: quem foi anotada antes é abatida antes."""
    mesma_data = date(2026, 8, 1)
    a = Divida(UUID(int=0x0B), 10000, mesma_data, criada_em=datetime(2026, 8, 1, 9, 0, tzinfo=FUSO))
    b = Divida(
        UUID(int=0x0A), 10000, mesma_data, criada_em=datetime(2026, 8, 1, 18, 0, tzinfo=FUSO)
    )
    devedor = Devedor(UUID(int=99), "Empate", _INSTANTE, dividas=(b, a))
    parcelas = rateio.ratear(devedor, 15000)
    assert parcelas[0].divida_id == a.identificador
    assert parcelas[1].divida_id == b.identificador


# ---------------------------------------------------------------------------
# Pagamento dirigido a uma dívida escolhida
# ---------------------------------------------------------------------------


def test_divida_escolhida_recebe_o_valor_inteiro() -> None:
    """RN-085 — `7c`: o usuário toca em "Lanche · R$ 30"."""
    lanche = cenario.carlos_com_duas_dividas().dividas[1]
    parcelas = rateio.ratear_em_divida(lanche, 3000)
    assert parcelas == (rateio.ParcelaDoRateio(lanche.identificador, 3000),)


def test_divida_escolhida_recusa_valor_acima_do_saldo_dela() -> None:
    """RN-030 — contra o saldo daquela dívida, não do devedor."""
    lanche = cenario.carlos_com_duas_dividas().dividas[1]
    with pytest.raises(ErroDeRegra) as erro:
        rateio.ratear_em_divida(lanche, 3100)
    assert erro.value.regra == "RN-030"
    assert erro.value.mensagem == "Maior que os R$ 30 em aberto — confere o valor?"


def test_divida_escolhida_recusa_valor_invalido() -> None:
    """RN-021."""
    with pytest.raises(ErroDeRegra) as erro:
        rateio.ratear_em_divida(cenario.CARLOS.dividas[0], -1)
    assert erro.value.regra == "RN-021"


# ---------------------------------------------------------------------------
# Propriedade — o invariante central
# ---------------------------------------------------------------------------


@given(
    saldos=st.lists(st.integers(min_value=1, max_value=10**7), min_size=1, max_size=6),
    dados=st.data(),
)
def test_a_soma_rateada_e_exatamente_o_valor_pago(saldos: list[int], dados: st.DataObject) -> None:
    """RN-083 — nenhum centavo some nem aparece, em nenhuma combinação.

    O valor é sorteado no intervalo inteiro `[1, total]`, e não como uma fração arredondada do
    total: `total * fracao // 100` nunca chega perto de 1 num total grande, e nunca cai no
    centavo exato entre duas dívidas — justamente onde um centavo se perderia. As bordas
    (1 centavo, o total exato) entram porque o Hypothesis as procura sozinho num intervalo.
    """
    dividas = tuple(
        Divida(UUID(int=200 + i), valor, date(2026, 1, 1) + timedelta(days=i))
        for i, valor in enumerate(saldos)
    )
    devedor = Devedor(UUID(int=500), "Propriedade", _INSTANTE, dividas=dividas)
    total = sum(saldos)
    valor = dados.draw(st.integers(min_value=1, max_value=total), label="valor pago")

    parcelas = rateio.ratear(devedor, valor)

    assert sum(p.valor_centavos for p in parcelas) == valor
    assert all(p.valor_centavos > 0 for p in parcelas)
    por_divida = {d.identificador: d.saldo for d in dividas}
    assert all(p.valor_centavos <= por_divida[p.divida_id] for p in parcelas)

    # E um centavo a mais que o aberto é recusado — RN-084. Sem esta metade, a propriedade só
    # falava do caminho que sempre dá certo.
    with pytest.raises(ErroDeRegra) as erro:
        rateio.ratear(devedor, total + 1)
    assert erro.value.regra == "RN-084"


@given(saldo=st.integers(min_value=2, max_value=10**7))
def test_rateio_respeita_pagamentos_ja_feitos(saldo: int) -> None:
    """RN-041 + RN-084 — o teto é o saldo, não o valor original da dívida."""
    ja_pago = saldo // 2
    divida = Divida(
        UUID(int=777),
        saldo,
        date(2026, 1, 1),
        pagamentos=(Pagamento(UUID(int=778), ja_pago, date(2026, 1, 2)),),
    )
    devedor = Devedor(UUID(int=779), "Meio pago", _INSTANTE, dividas=(divida,))
    parcelas = rateio.ratear(devedor, divida.saldo)
    assert sum(p.valor_centavos for p in parcelas) == saldo - ja_pago
