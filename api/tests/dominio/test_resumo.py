"""Agregações do Resumo (`1k`) — RN-130 a RN-134."""

from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

from app.dominio import resumo
from app.dominio.modelos import Devedor, Divida, Pagamento
from app.dominio.relogio import FUSO
from tests.dominio import cenario


def test_resumo_do_cenario_canonico_bate_com_o_desenho() -> None:
    """RN-130 a RN-133 — todos os números que `1k` mostra, de uma vez."""
    r = resumo.calcular(cenario.TODOS, cenario.HOJE)
    assert r.recebido_no_mes_centavos == 32000  # "Recebi em agosto R$ 320"
    assert r.melhor_mes is True  # "▲ melhor mês"
    assert r.devedores_ativos == 4  # "Devedores ativos 4"
    assert r.devedores_atrasados == 1  # "1 atrasado"
    assert r.total_emprestado_centavos == 200000  # "Emprestei R$ 2.000"
    assert r.total_recebido_centavos == 76000  # "Recebi R$ 760"
    assert r.total_aberto_centavos == 124000  # "Em aberto R$ 1.240"
    assert r.percentual_recebido == 38  # "38% recebido"


def test_grafico_tem_seis_meses_terminando_no_corrente() -> None:
    """RN-134."""
    r = resumo.calcular(cenario.TODOS, cenario.HOJE)
    assert len(r.grafico) == resumo.MESES_NO_GRAFICO
    assert (r.grafico[-1].ano, r.grafico[-1].mes) == (2026, 8)
    assert (r.grafico[0].ano, r.grafico[0].mes) == (2026, 3)


def test_grafico_traz_os_valores_de_cada_mes() -> None:
    """RN-134 — meses sem recebimento aparecem com zero, não somem do eixo."""
    r = resumo.calcular(cenario.TODOS, cenario.HOJE)
    por_mes = {(m.ano, m.mes): m.recebido_centavos for m in r.grafico}
    assert por_mes[(2026, 8)] == 32000
    assert por_mes[(2026, 7)] == 30000
    assert por_mes[(2026, 6)] == 14000
    assert por_mes[(2026, 5)] == 0
    assert por_mes[(2026, 4)] == 0
    assert por_mes[(2026, 3)] == 0


def test_grafico_atravessa_a_virada_do_ano() -> None:
    """RN-134 — janeiro precisa mostrar agosto a janeiro, não meses inexistentes."""
    r = resumo.calcular((), date(2026, 1, 15))
    assert [(m.ano, m.mes) for m in r.grafico] == [
        (2025, 8),
        (2025, 9),
        (2025, 10),
        (2025, 11),
        (2025, 12),
        (2026, 1),
    ]


def test_pagamento_desfeito_nao_entra_no_resumo() -> None:
    """RN-032 — desfazer tira o valor do mês e do total."""
    devedor = Devedor(
        UUID(int=1),
        "Desfeito",
        datetime(2026, 8, 1, 12, 0, tzinfo=FUSO),
        dividas=(
            Divida(
                UUID(int=11),
                10000,
                date(2026, 8, 1),
                pagamentos=(
                    Pagamento(UUID(int=21), 3000, date(2026, 8, 5)),
                    Pagamento(
                        UUID(int=22),
                        4000,
                        date(2026, 8, 6),
                        desfeito_em=datetime(2026, 8, 6, 10, 0, tzinfo=FUSO),
                    ),
                ),
            ),
        ),
    )
    r = resumo.calcular((devedor,), cenario.HOJE)
    assert r.recebido_no_mes_centavos == 3000
    assert r.total_recebido_centavos == 3000


def test_sem_nenhum_recebimento_na_serie_nao_ha_melhor_mes() -> None:
    """RN-131 — sem nenhum pagamento não existe "maior da série" para comparar."""
    r = resumo.calcular((), cenario.HOJE)
    assert r.recebido_no_mes_centavos == 0
    assert r.melhor_mes is False
    assert r.percentual_recebido == 0


def test_empate_conta_como_melhor_mes() -> None:
    """RN-131."""
    devedor = Devedor(
        UUID(int=2),
        "Empate",
        datetime(2026, 7, 1, 12, 0, tzinfo=FUSO),
        dividas=(
            Divida(
                UUID(int=12),
                20000,
                date(2026, 7, 1),
                pagamentos=(
                    Pagamento(UUID(int=23), 5000, date(2026, 7, 10)),
                    Pagamento(UUID(int=24), 5000, date(2026, 8, 10)),
                ),
            ),
        ),
    )
    assert resumo.calcular((devedor,), cenario.HOJE).melhor_mes is True


def test_mes_pior_que_um_anterior_nao_e_melhor_mes() -> None:
    """RN-131 — o selo é comparativo, não decorativo."""
    devedor = Devedor(
        UUID(int=3),
        "Caindo",
        datetime(2026, 7, 1, 12, 0, tzinfo=FUSO),
        dividas=(
            Divida(
                UUID(int=13),
                20000,
                date(2026, 7, 1),
                pagamentos=(
                    Pagamento(UUID(int=25), 9000, date(2026, 7, 10)),
                    Pagamento(UUID(int=26), 1000, date(2026, 8, 10)),
                ),
            ),
        ),
    )
    assert resumo.calcular((devedor,), cenario.HOJE).melhor_mes is False


def test_devedor_quitado_conta_no_total_mas_nao_entre_os_ativos() -> None:
    """RN-132 — Rafael entra nos R$ 2.000 emprestados e fica fora dos 4 ativos."""
    r = resumo.calcular(cenario.TODOS, cenario.HOJE)
    assert r.devedores_ativos == 4
    assert r.total_emprestado_centavos == 200000


def test_rn132_devedor_sem_divida_nenhuma_nao_conta_como_ativo() -> None:
    """Quem ficou sem dívidas não aparece no Início nem em Quitados; contar aqui seria mentir."""
    orfao = Devedor(
        identificador=UUID(int=99),
        nome="Fantasma",
        criado_em=datetime(2026, 7, 1, 12, 0, tzinfo=FUSO),
        dividas=(),
    )

    com_orfao = resumo.calcular((*cenario.TODOS, orfao), cenario.HOJE)
    sem_orfao = resumo.calcular(cenario.TODOS, cenario.HOJE)

    assert com_orfao.devedores_ativos == sem_orfao.devedores_ativos
