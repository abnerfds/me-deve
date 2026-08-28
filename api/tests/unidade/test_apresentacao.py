"""Montagem dos cards e do texto de cobrança — `5a`, `5b`, `1h`, `7b`.

Camada pura: recebe modelos do domínio e devolve o contrato do app. Os caminhos aqui são os que
a API sozinha não alcança — pessoa sem nenhuma dívida (RN-123) e cobrança sem observação.
"""

from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

from app.dominio.modelos import Devedor, Divida
from app.dominio.relogio import FUSO
from app.servicos import apresentacao
from tests.dominio import cenario

CRIADO_EM = datetime(2026, 3, 10, 12, 0, tzinfo=FUSO)


def test_card_de_quem_ficou_sem_divida_nao_estoura() -> None:
    """RN-123 — apagar a última dívida deixa a pessoa sem nada para mostrar, e tudo bem."""
    vazio = Devedor(UUID(int=1), "Sem dívida", CRIADO_EM)

    card = apresentacao.devedor_na_lista(vazio, cenario.HOJE)

    assert card.descricao is None
    assert card.data_de_referencia == CRIADO_EM.date()
    assert card.saldo_formatado == "R$ 0,00"
    assert card.percentual_pago == 0
    assert card.inicial == "S"
    assert card.quantidade_de_dividas == 0


def test_detalhe_de_quem_ficou_sem_divida_convida_a_anotar() -> None:
    """RN-123 — o detalhe continua abrindo, com a cobrança de quem já acertou."""
    vazio = Devedor(UUID(int=2), "Sem dívida", CRIADO_EM)

    detalhe = apresentacao.detalhe_do_devedor(vazio, cenario.HOJE)

    assert detalhe.total_aberto_formatado == "R$ 0,00"
    assert detalhe.percentual_pago == 0
    assert detalhe.dividas == []
    assert "Tudo certo entre a gente" in detalhe.mensagem_de_cobranca


def test_cobranca_de_quem_ja_quitou_agradece() -> None:
    """`1t` — o momento de agradecer, em vez de cobrar."""
    mensagem = apresentacao.mensagem_de_cobranca(cenario.RAFAEL)
    assert mensagem == "Oi Rafael! Tudo certo entre a gente — obrigado por acertar. 🙌"


def test_cobranca_com_duas_dividas_sem_observacao_omite_os_parenteses() -> None:
    """`7b` — sem observação não há o que listar entre parênteses."""
    devedor = Devedor(
        UUID(int=3),
        "Carlos Silva",
        CRIADO_EM,
        dividas=(
            Divida(UUID(int=31), 45000, date(2026, 6, 2), criada_em=CRIADO_EM),
            Divida(UUID(int=32), 3000, date(2026, 8, 27), criada_em=CRIADO_EM),
        ),
    )

    mensagem = apresentacao.mensagem_de_cobranca(devedor)

    assert mensagem == (
        "Oi Carlos! Passando pra lembrar dos R$ 480 que ficaram do dia 02/06. "
        "Consegue acertar essa semana?"
    )


def test_cobranca_usa_so_o_primeiro_nome() -> None:
    """`1h` — "Oi Carlos!", não "Oi Carlos Silva!"."""
    assert apresentacao.mensagem_de_cobranca(cenario.CARLOS).startswith("Oi Carlos!")
