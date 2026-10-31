"""O retrato de `design/Relatorio PDF Template.dc.html`, em código.

Os números do desenho fecham entre si — R$ 985.931,25 atrasados e R$ 3.377,79 em dia somam os
R$ 989.309,04 a receber —, então montar as mesmas pessoas aqui faz qualquer conta errada do
relatório aparecer como teste vermelho, e não como número estranho no papel.
"""

from __future__ import annotations

from datetime import date, datetime
from itertools import count
from uuid import UUID

from app.dominio.modelos import Devedor, Divida, Pagamento
from app.dominio.relogio import FUSO

#: "gerado em 30/10/2026 às 17:42".
AGORA = datetime(2026, 10, 30, 17, 42, tzinfo=FUSO)
#: O período do desenho: "01/09/2026 a 30/10/2026".
PERIODO = (date(2026, 9, 1), date(2026, 10, 30))

_ids = count(1)


def _id() -> UUID:
    return UUID(int=next(_ids))


def pagamento(valor: int, dia: date, *, desfeito: bool = False) -> Pagamento:
    return Pagamento(_id(), valor, dia, desfeito_em=AGORA if desfeito else None)


def divida(
    valor: int,
    emprestado: date,
    vence: date | None = None,
    descricao: str | None = None,
    *pagamentos: Pagamento,
) -> Divida:
    return Divida(
        _id(),
        valor,
        emprestado,
        vence,
        descricao,
        datetime(emprestado.year, emprestado.month, emprestado.day, 12, tzinfo=FUSO),
        pagamentos,
    )


def pessoa(nome: str, *dividas: Divida) -> Devedor:
    primeiro = min(d.emprestado_em for d in dividas)
    criado = datetime(primeiro.year, primeiro.month, primeiro.day, 12, tzinfo=FUSO)
    return Devedor(_id(), nome, criado, dividas)


def desenho() -> list[Devedor]:
    """As oito pessoas em aberto, a Carla e mais onze que já quitaram (R$ 606,65 entre elas)."""
    construtora = pessoa(
        "Construtora Horizonte",
        divida(
            99905432,
            date(2026, 5, 12),
            date(2026, 6, 30),
            "Material da obra, nota 4471",
            pagamento(1640000, date(2026, 6, 18)),
            # RN-032: o desfeito não entra em conta nenhuma, nem aparece no histórico.
            pagamento(50000, date(2026, 9, 20), desfeito=True),
        ),
    )
    lucia = pessoa(
        "Dona Lúcia",
        divida(120000, date(2026, 9, 22), date(2026, 10, 22), "Remédios e mercado"),
    )
    bruno = pessoa(
        "Bruno Sales", divida(207693, date(2026, 8, 14), date(2026, 10, 29), "Conserto do carro")
    )
    rafa = pessoa(
        "Rafa Moura",
        divida(9000, date(2026, 8, 2), None, "Churrasco", pagamento(9000, date(2026, 9, 12))),
        divida(
            65222,
            date(2026, 10, 9),
            date(2026, 10, 30),
            "Ingressos",
            pagamento(222, date(2026, 10, 14)),
        ),
    )
    marcos = pessoa("Marcos Vinícius", divida(89000, date(2026, 10, 2), date(2026, 10, 31)))
    pedro = pessoa("Pedro Alencar", divida(120000, date(2026, 10, 5), date(2026, 11, 6)))
    ana = pessoa("Ana Paula", divida(48000, date(2026, 10, 12), date(2026, 11, 11)))
    juliana = pessoa("Juliana Reis", divida(15779, date(2026, 8, 20), None, "Farmácia"))
    carla = pessoa(
        "Carla Mendes",
        divida(
            240000,
            date(2026, 7, 3),
            None,
            "Passagem pra Recife",
            pagamento(240000, date(2026, 9, 26)),
        ),
    )
    quitaram = [
        pessoa(
            f"Quitou {indice:02d}",
            divida(
                valor,
                date(2026, 6, indice + 1),
                None,
                "Lanche",
                pagamento(valor, date(2026, 7, indice + 1)),
            ),
        )
        for indice, valor in enumerate([5500] * 10 + [5665], 1)
    ]
    return [construtora, lucia, bruno, rafa, marcos, pedro, ana, juliana, carla, *quitaram]


def longo() -> list[Devedor]:
    """Vinte e três em aberto, trinta e um quitados e uma Construtora com pagamento todo mês.

    É o retrato das páginas de continuação: a tabela não cabe na primeira folha, e o bloco da
    Construtora não cabe numa folha só.
    """
    construtora = pessoa(
        "Construtora Horizonte",
        divida(
            99905432,
            date(2023, 12, 12),
            date(2026, 6, 30),
            "Material da obra, nota 4471",
            *(pagamento(300000, date(2024 + m // 12, m % 12 + 1, 12)) for m in range(30)),
        ),
    )
    abertos = [
        pessoa(f"Pessoa {indice:02d}", divida(32000 + indice, date(2026, 9, 1), date(2026, 11, 3)))
        for indice in range(22)
    ]
    quitados = [
        pessoa(
            f"Quitada {indice:02d}",
            divida(27000, date(2026, 3, 1), None, None, pagamento(27000, date(2026, 4, 1))),
        )
        for indice in range(31)
    ]
    return [construtora, *abertos, *quitados]
