"""O extrato do Resumo (`45a`) — fato, não estado."""

from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

from app.dominio import extrato
from app.dominio.modelos import Devedor, Divida, Pagamento
from app.dominio.relogio import FUSO


def _instante(ano: int, mes: int, dia: int, hora: int = 12) -> datetime:
    return datetime(ano, mes, dia, hora, 0, tzinfo=FUSO)


def _pagamento(n: int, centavos: int, dia: date, desfeito: bool = False) -> Pagamento:
    return Pagamento(
        identificador=UUID(int=n),
        valor_centavos=centavos,
        pago_em=dia,
        criado_em=_instante(dia.year, dia.month, dia.day),
        desfeito_em=_instante(dia.year, dia.month, dia.day, 13) if desfeito else None,
    )


RAFA = Devedor(
    identificador=UUID(int=1),
    nome="Rafa Moura",
    criado_em=_instante(2026, 8, 2),
    dividas=(
        Divida(
            identificador=UUID(int=11),
            valor_centavos=9000,
            emprestado_em=date(2026, 8, 2),
            criada_em=_instante(2026, 8, 2),
            pagamentos=(_pagamento(111, 9000, date(2026, 9, 12)),),
        ),
        Divida(
            identificador=UUID(int=12),
            valor_centavos=65222,
            emprestado_em=date(2026, 10, 9),
            vence_em=date(2026, 10, 30),
            criada_em=_instante(2026, 10, 9),
            pagamentos=(
                _pagamento(121, 222, date(2026, 10, 14)),
                # Desfeito: não aparece e não conta para o "Pagou tudo" de ninguém.
                _pagamento(122, 65000, date(2026, 10, 20), desfeito=True),
            ),
        ),
    ),
)


def test_sem_nenhum_movimento_nao_ha_mes_nenhum() -> None:
    """`45k` — conta nova: nada para mostrar além do total."""
    assert extrato.montar((), date(2026, 10, 30)) == ()


def test_vai_do_mes_corrente_ao_primeiro_com_movimento_inclusive_os_vazios() -> None:
    """`45m` — julho sem nada existe de verdade, com o chip e o "Nada aconteceu"."""
    meses = extrato.montar((RAFA,), date(2026, 10, 30))
    assert [(m.ano, m.mes) for m in meses] == [(2026, 10), (2026, 9), (2026, 8)]

    sem_nada = extrato.montar((RAFA,), date(2026, 12, 1))
    assert [(m.ano, m.mes) for m in sem_nada][:3] == [(2026, 12), (2026, 11), (2026, 10)]
    dezembro = sem_nada[0]
    assert (dezembro.recebido_centavos, dezembro.pagamentos, dezembro.movimentos) == (0, 0, ())


def test_o_mes_soma_o_que_entrou_e_o_que_saiu() -> None:
    outubro, setembro, agosto = extrato.montar((RAFA,), date(2026, 10, 30))
    assert (outubro.recebido_centavos, outubro.emprestado_centavos) == (222, 65222)
    assert (outubro.pagamentos, outubro.dividas_novas) == (1, 1)
    assert (setembro.recebido_centavos, setembro.emprestado_centavos) == (9000, 0)
    assert (agosto.recebido_centavos, agosto.emprestado_centavos) == (0, 9000)


def test_cada_linha_e_o_fato_do_dia() -> None:
    """Dívida no dia do empréstimo, com o vencimento; pagamento no dia em que foi pago."""
    outubro, setembro, _ = extrato.montar((RAFA,), date(2026, 10, 30))
    pagamento, divida = outubro.movimentos  # mais novo primeiro
    assert (pagamento.pagamento, pagamento.data, pagamento.valor_centavos) == (
        True,
        date(2026, 10, 14),
        222,
    )
    assert pagamento.quitou is False  # "Pagou parte"
    assert (divida.pagamento, divida.vence_em) == (False, date(2026, 10, 30))
    # "Pagou tudo": o pagamento que zerou a dívida de agosto.
    assert setembro.movimentos[0].quitou is True


def test_pagamento_desfeito_some_do_extrato() -> None:
    """RN-032."""
    outubro = extrato.montar((RAFA,), date(2026, 10, 30))[0]
    assert all(m.valor_centavos != 65000 for m in outubro.movimentos)


def test_data_adiante_de_hoje_nao_some() -> None:
    """Anotada com o relógio do aparelho adiantado, a dívida ainda aparece — no mês dela."""
    meses = extrato.montar((RAFA,), date(2026, 9, 20))
    assert (meses[0].ano, meses[0].mes) == (2026, 10)


def _parcela(n: int, centavos: int, dia: date, instante: datetime) -> Pagamento:
    return Pagamento(
        identificador=UUID(int=n), valor_centavos=centavos, pago_em=dia, criado_em=instante
    )


def test_um_pagamento_dividido_entre_dividas_e_uma_linha_so() -> None:
    """Ana deve R$ 100 e R$ 200 e paga R$ 150 de uma vez: uma linha, "Pagou parte".

    As parcelas gravadas antes do instante em comum diferem por microssegundos, e ainda assim
    são o mesmo pagamento.
    """
    dia = date(2026, 10, 14)
    instante = _instante(2026, 10, 14)
    ana = Devedor(
        identificador=UUID(int=2),
        nome="Ana Paula",
        criado_em=_instante(2026, 10, 1),
        dividas=(
            Divida(
                identificador=UUID(int=21),
                valor_centavos=10000,
                emprestado_em=date(2026, 10, 1),
                pagamentos=(_parcela(211, 10000, dia, instante),),
            ),
            Divida(
                identificador=UUID(int=22),
                valor_centavos=20000,
                emprestado_em=date(2026, 10, 2),
                pagamentos=(_parcela(221, 5000, dia, instante.replace(microsecond=417)),),
            ),
        ),
    )
    outubro = extrato.montar((ana,), date(2026, 10, 30))[0]
    pagamentos = [m for m in outubro.movimentos if m.pagamento]
    assert [(m.valor_centavos, m.quitou) for m in pagamentos] == [(15000, False)]
    assert outubro.pagamentos == 1


def test_quitar_tudo_de_uma_vez_e_uma_linha_pagou_tudo() -> None:
    """ "Marcar tudo como quitado" com duas dívidas: uma linha, e aí sim "Pagou tudo"."""
    dia = date(2026, 10, 14)
    instante = _instante(2026, 10, 14)
    ana = Devedor(
        identificador=UUID(int=3),
        nome="Ana Paula",
        criado_em=_instante(2026, 10, 1),
        dividas=(
            Divida(
                identificador=UUID(int=31),
                valor_centavos=10000,
                emprestado_em=date(2026, 10, 1),
                pagamentos=(_parcela(311, 10000, dia, instante),),
            ),
            Divida(
                identificador=UUID(int=32),
                valor_centavos=20000,
                emprestado_em=date(2026, 10, 2),
                pagamentos=(_parcela(321, 20000, dia, instante),),
            ),
        ),
    )
    outubro = extrato.montar((ana,), date(2026, 10, 30))[0]
    assert [(m.valor_centavos, m.quitou) for m in outubro.movimentos if m.pagamento] == [
        (30000, True)
    ]
