"""Saldo, status e atraso — RN-032, RN-040 a RN-046, RN-050 a RN-053, RN-062, RN-063."""

from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

import pytest
from hypothesis import given
from hypothesis import strategies as st

from app.dominio.erros import ErroDeRegra
from app.dominio.modelos import Devedor, Divida, Pagamento, StatusDivida
from app.dominio.relogio import FUSO
from tests.dominio import cenario


def _divida(
    valor: int = 60000,
    *,
    vence_em: date | None = None,
    pagamentos: tuple[Pagamento, ...] = (),
) -> Divida:
    return Divida(
        identificador=UUID(int=900),
        valor_centavos=valor,
        emprestado_em=date(2026, 6, 2),
        vence_em=vence_em,
        pagamentos=pagamentos,
    )


# ---------------------------------------------------------------------------
# Saldo e percentual
# ---------------------------------------------------------------------------


def test_total_pago_soma_so_pagamentos_validos() -> None:
    """RN-040."""
    assert cenario.CARLOS.dividas[0].total_pago == 15000


def test_pagamento_desfeito_nao_conta_em_lugar_nenhum() -> None:
    """RN-032 — desfazer devolve o saldo, o percentual e o status ao que eram antes."""
    divida = _divida(
        pagamentos=(
            Pagamento(UUID(int=1), 10000, date(2026, 7, 10)),
            Pagamento(
                UUID(int=2),
                5000,
                date(2026, 7, 20),
                desfeito_em=datetime(2026, 7, 21, 9, 0, tzinfo=FUSO),
            ),
        )
    )
    assert divida.total_pago == 10000
    assert divida.saldo == 50000
    assert divida.percentual_pago == 17


def test_saldo_e_valor_menos_pago() -> None:
    """RN-041 — o card mostra o saldo, não o valor emprestado (RN-046)."""
    divida = cenario.CARLOS.dividas[0]
    assert divida.valor_centavos == 60000
    assert divida.saldo == 45000
    assert divida.percentual_pago == 25


# ---------------------------------------------------------------------------
# Máquina de estados
# ---------------------------------------------------------------------------


def test_quitada_quando_saldo_zera() -> None:
    """RN-050 — estado terminal por valor."""
    divida = cenario.RAFAEL.dividas[0]
    assert divida.quitada
    assert divida.status(cenario.HOJE) is StatusDivida.QUITADA
    assert divida.quitada_em == date(2026, 8, 20)


def test_sem_vencimento_nunca_atrasa() -> None:
    """RN-053 — dívida sem data combinada fica em dia por mais antiga que seja."""
    divida = _divida(vence_em=None)
    assert divida.status(date(2030, 1, 1)) is StatusDivida.EM_DIA
    assert divida.dias_de_atraso(date(2030, 1, 1)) == 0


def test_atrasada_quando_vencimento_ja_passou() -> None:
    """RN-052 e RN-062 — Carlos, vencimento 15/08, hoje 27/08: 12 dias, o número de `5a`."""
    divida = cenario.CARLOS.dividas[0]
    assert divida.status(cenario.HOJE) is StatusDivida.ATRASADA
    assert divida.dias_de_atraso(cenario.HOJE) == 12


@pytest.mark.parametrize(
    ("hoje", "esperado", "dias"),
    [
        (date(2026, 8, 14), StatusDivida.EM_DIA, 0),
        (date(2026, 8, 15), StatusDivida.EM_DIA, 0),  # o dia do vencimento ainda é em dia
        (date(2026, 8, 16), StatusDivida.ATRASADA, 1),  # vira atrasada na meia-noite seguinte
    ],
)
def test_virada_do_dia_no_vencimento(hoje: date, esperado: StatusDivida, dias: int) -> None:
    """RN-063 — em dia até 23:59:59 de 15/08, atrasada a partir de 00:00 de 16/08."""
    divida = _divida(vence_em=date(2026, 8, 15))
    assert divida.status(hoje) is esperado
    assert divida.dias_de_atraso(hoje) == dias


def test_quitada_vencida_nao_e_atrasada() -> None:
    """RN-050 tem precedência sobre RN-052: quem pagou não está atrasado."""
    divida = _divida(
        valor=10000,
        vence_em=date(2026, 1, 1),
        pagamentos=(Pagamento(UUID(int=3), 10000, date(2026, 1, 5)),),
    )
    assert divida.status(cenario.HOJE) is StatusDivida.QUITADA
    assert divida.dias_de_atraso(cenario.HOJE) == 0


def test_divida_aberta_sem_quitacao_nao_tem_data_de_quitacao() -> None:
    """RN-050 — `quitada_em` só existe quando o saldo zerou."""
    assert cenario.CARLOS.dividas[0].quitada_em is None


# ---------------------------------------------------------------------------
# Agregações do devedor
# ---------------------------------------------------------------------------


def test_totais_do_devedor() -> None:
    """RN-044 e RN-046."""
    carlos = cenario.CARLOS
    assert carlos.total_emprestado == 60000
    assert carlos.total_pago == 15000
    assert carlos.total_aberto == 45000
    assert carlos.percentual_pago == 25


def test_soma_da_lista_bate_com_o_topo_do_inicio() -> None:
    """RN-045 — "Ainda tenho a receber R$ 1.240,00" em `5a`."""
    assert sum(d.total_aberto for d in cenario.TODOS) == 124000


def test_devedor_com_duas_dividas_agrega_as_duas() -> None:
    """RN-010 — um card é uma pessoa; `7b` mostra R$ 480 no total."""
    carlos = cenario.carlos_com_duas_dividas()
    assert len(carlos.dividas_abertas()) == 2
    assert carlos.total_aberto == 48000
    assert carlos.total_emprestado == 63000


def test_status_do_devedor_e_o_pior_das_dividas() -> None:
    """`7b`: "2 dívidas · 1 atrasada" — a pessoa aparece como atrasada."""
    carlos = cenario.carlos_com_duas_dividas()
    assert carlos.status(cenario.HOJE) is StatusDivida.ATRASADA
    assert carlos.dias_de_atraso(cenario.HOJE) == 12


def test_devedor_quitado_sai_da_lista_principal() -> None:
    """RN-070 — Rafael vive em `11c`, não em `5a`."""
    assert cenario.RAFAEL.quitado
    assert cenario.RAFAEL.status(cenario.HOJE) is StatusDivida.QUITADA
    assert cenario.RAFAEL.total_aberto == 0


def test_devedor_em_dia_quando_nenhuma_divida_venceu() -> None:
    """RN-051."""
    assert cenario.ANA.status(cenario.HOJE) is StatusDivida.EM_DIA
    assert cenario.ANA.dias_de_atraso(cenario.HOJE) == 0


def test_proximo_vencimento_ignora_dividas_quitadas() -> None:
    """RN-071 — a ordenação olha só para o que ainda está em aberto."""
    quitada_com_prazo = Divida(
        identificador=UUID(int=910),
        valor_centavos=1000,
        emprestado_em=date(2026, 1, 1),
        vence_em=date(2026, 1, 10),
        pagamentos=(Pagamento(UUID(int=4), 1000, date(2026, 1, 5)),),
    )
    aberta_com_prazo = _divida(vence_em=date(2026, 12, 1))
    devedor = Devedor(
        identificador=UUID(int=911),
        nome="Teste",
        criado_em=datetime(2026, 1, 1, 12, 0, tzinfo=FUSO),
        dividas=(quitada_com_prazo, aberta_com_prazo),
    )
    assert devedor.proximo_vencimento() == date(2026, 12, 1)


def test_devedor_sem_vencimento_nenhum_nao_tem_proximo() -> None:
    """RN-071 — vai para o fim da lista."""
    assert cenario.ANA.proximo_vencimento() is None


# ---------------------------------------------------------------------------
# Invariantes
# ---------------------------------------------------------------------------


@given(
    valor=st.integers(min_value=1, max_value=10**8),
    fracoes=st.lists(st.integers(min_value=0, max_value=100), min_size=0, max_size=8),
)
def test_saldo_nunca_sai_da_faixa(valor: int, fracoes: list[int]) -> None:
    """RN-041 — propriedade: 0 <= saldo <= valor em todo histórico construtível."""
    restante = valor
    pagamentos = []
    for i, fracao in enumerate(fracoes):
        fatia = restante * fracao // 100
        if fatia == 0:
            continue
        pagamentos.append(Pagamento(UUID(int=5000 + i), fatia, date(2026, 7, 1)))
        restante -= fatia
    divida = _divida(valor=valor, pagamentos=tuple(pagamentos))
    assert 0 <= divida.saldo <= valor
    assert divida.total_pago + divida.saldo == valor


@given(
    valor=st.integers(min_value=1, max_value=10**6),
    valores=st.lists(st.integers(min_value=1, max_value=10**6), min_size=1, max_size=6),
)
def test_divida_sobrepaga_nao_pode_ser_construida(valor: int, valores: list[int]) -> None:
    """RN-041 — propriedade adversarial: pagamentos arbitrários, sem construção "segura".

    Sem esta trava, uma dívida sobrepaga teria saldo negativo, jamais ficaria quitada (RN-050
    compara com zero) e apareceria como eternamente atrasada na lista.
    """
    pagamentos = tuple(
        Pagamento(UUID(int=6000 + i), v, date(2026, 7, 1)) for i, v in enumerate(valores)
    )
    if sum(valores) > valor:
        with pytest.raises(ErroDeRegra) as erro:
            _divida(valor=valor, pagamentos=pagamentos)
        assert erro.value.regra == "RN-041"
    else:
        assert _divida(valor=valor, pagamentos=pagamentos).saldo >= 0


def test_divida_com_valor_zero_nao_pode_ser_construida() -> None:
    """RN-021 — valor zero deixaria `percentual_pago` e `quitada_em` indefinidos."""
    with pytest.raises(ErroDeRegra) as erro:
        Divida(UUID(int=920), 0, date(2026, 1, 1))
    assert erro.value.regra == "RN-021"


def test_marcar_como_quitado_usa_o_saldo_exato() -> None:
    """RN-055 — o pagamento de ajuste vale exatamente o que falta, nem um centavo a mais."""
    divida = cenario.CARLOS.dividas[0]
    assert divida.valor_para_quitar == 45000

    ajuste = Pagamento(UUID(int=930), divida.valor_para_quitar, cenario.HOJE)
    quitada = Divida(
        identificador=divida.identificador,
        valor_centavos=divida.valor_centavos,
        emprestado_em=divida.emprestado_em,
        vence_em=divida.vence_em,
        pagamentos=(*divida.pagamentos, ajuste),
    )
    assert quitada.quitada
    assert quitada.status(cenario.HOJE) is StatusDivida.QUITADA
    assert quitada.quitada_em == cenario.HOJE


def test_devedor_sem_divida_nao_e_quitado_e_nao_estoura() -> None:
    """RN-123 — apagar a última dívida não pode quebrar o card nem esconder a pessoa."""
    vazio = Devedor(UUID(int=940), "Sem dívida", datetime(2026, 1, 1, 12, 0, tzinfo=FUSO))
    assert vazio.quitado is False
    assert vazio.percentual_pago == 0
    assert vazio.total_aberto == 0
    assert vazio.status(cenario.HOJE) is StatusDivida.EM_DIA
    assert vazio.quitado_em is None
