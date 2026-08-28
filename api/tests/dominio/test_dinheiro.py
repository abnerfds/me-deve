"""Dinheiro em centavos — RN-020, RN-021, RN-042, RN-043."""

from __future__ import annotations

import pytest
from hypothesis import given
from hypothesis import strategies as st

from app.dominio import dinheiro
from app.dominio.erros import ErroDeRegra


@pytest.mark.parametrize(
    ("centavos", "esperado"),
    [
        (0, "R$ 0,00"),
        (799, "R$ 7,99"),
        (45000, "R$ 450,00"),
        (76000, "R$ 760,00"),
        (124000, "R$ 1.240,00"),
        (200000, "R$ 2.000,00"),
        (99999999, "R$ 999.999,99"),
        (-45000, "-R$ 450,00"),
    ],
)
def test_formata_em_pt_br_sempre_com_centavos(centavos: int, esperado: str) -> None:
    """RN-020 — os valores exatos que o design mostra em `5a`, `1k` e `2a`."""
    assert dinheiro.formatar_reais(centavos) == esperado


@pytest.mark.parametrize(
    ("centavos", "esperado"),
    [
        (76000, "R$ 760"),
        (45000, "R$ 450"),
        (799, "R$ 7,99"),
        (124000, "R$ 1.240"),
        (-3000, "-R$ 30"),
    ],
)
def test_forma_compacta_omite_centavos_zerados(centavos: int, esperado: str) -> None:
    """RN-020 — a forma usada nos textos corridos: "R$ 760 recebido", "R$ 7,99/mês"."""
    assert dinheiro.formatar_reais_compacto(centavos) == esperado


@pytest.mark.parametrize(
    ("parte", "total", "esperado"),
    [
        (15000, 60000, 25),  # Carlos, card de 5a
        (2000, 40000, 5),  # Ana
        (25000, 50000, 50),  # João
        (14000, 30000, 47),  # Mariana — 46,67% arredondado para cima
        (20000, 20000, 100),  # Rafael, quitado
        (76000, 200000, 38),  # "38% recebido" do Resumo (RN-133)
        (0, 10000, 0),
        (1, 800, 0),  # 0,125% cai para 0
        (100, 800, 13),  # 12,5% sobe para 13 — meio-para-cima
    ],
)
def test_percentual_arredonda_meio_para_cima(parte: int, total: int, esperado: int) -> None:
    """RN-042 — cálculo inteiro, sem float, com ROUND_HALF_UP."""
    assert dinheiro.percentual(parte, total) == esperado


def test_percentual_exige_total_positivo() -> None:
    """RN-043 — total zero é indefinido; RN-021 garante que não acontece na prática."""
    with pytest.raises(ErroDeRegra) as erro:
        dinheiro.percentual(100, 0)
    assert erro.value.regra == "RN-043"


@pytest.mark.parametrize("invalido", [0, -1, -45000, dinheiro.VALOR_MAXIMO_CENTAVOS + 1])
def test_valor_precisa_ser_positivo_e_dentro_do_teto(invalido: int) -> None:
    """RN-021."""
    with pytest.raises(ErroDeRegra) as erro:
        dinheiro.exigir_valor_valido(invalido)
    assert erro.value.regra == "RN-021"
    assert erro.value.campo == "valor"


def test_valor_valido_volta_intacto() -> None:
    """RN-021 — o caminho feliz devolve o mesmo inteiro."""
    assert dinheiro.exigir_valor_valido(45000) == 45000


@given(st.integers(min_value=0, max_value=10**9), st.integers(min_value=1, max_value=10**9))
def test_percentual_nunca_sai_da_faixa_quando_parte_cabe_no_total(parte: int, total: int) -> None:
    """RN-042 — propriedade: 0 <= percentual <= 100 sempre que a parte não excede o total."""
    parte = min(parte, total)
    assert 0 <= dinheiro.percentual(parte, total) <= 100


@given(st.integers(min_value=-(10**9), max_value=10**9))
def test_formatacao_e_reversivel_em_centavos(centavos: int) -> None:
    """RN-020 — propriedade: formatar nunca perde nem inventa centavo."""
    texto = dinheiro.formatar_reais(centavos)
    digitos = texto.replace("R$ ", "").replace(".", "").replace(",", "").replace("-", "")
    assert int(digitos) == abs(centavos)
    assert texto.startswith("-") == (centavos < 0)


@pytest.mark.parametrize("negativo", [-1, -100, -45000])
def test_percentual_recusa_parte_negativa(negativo: int) -> None:
    """RN-042 — o domínio é não negativo.

    A fórmula inteira é floor(x + 1/2), que arredonda para +infinito. Para parte negativa ela
    devolveria -12 onde ROUND_HALF_UP dá -13. Recusar é melhor que errar em silêncio.
    """
    with pytest.raises(ErroDeRegra) as erro:
        dinheiro.percentual(negativo, 80000)
    assert erro.value.regra == "RN-042"
