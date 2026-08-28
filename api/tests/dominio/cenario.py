"""O cenário canônico do design, em código.

É o retrato que aparece em `5a`, `1h`, `1k` e `3b` do design doc. Os números fecham:
emprestado R$ 2.000 · recebido R$ 760 · em aberto R$ 1.240 · 38% recebido · R$ 320 em agosto,
sendo agosto o melhor mês.

Usar este cenário nos testes faz com que qualquer divergência entre o código e o desenho apareça
como teste vermelho, e não como número estranho na tela.
"""

from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

from app.dominio.modelos import Devedor, Divida, Pagamento
from app.dominio.relogio import FUSO, RelogioFixo

#: "Hoje" do retrato canônico — a data que aparece como "Hoje, 27/08" em `1g`.
HOJE = date(2026, 8, 27)
RELOGIO = RelogioFixo(datetime(2026, 8, 27, 10, 30, tzinfo=FUSO))


def _id(sufixo: int) -> UUID:
    return UUID(int=sufixo)


def _instante(ano: int, mes: int, dia: int) -> datetime:
    """Meio-dia em São Paulo — longe da virada, para a data não depender da hora."""
    return datetime(ano, mes, dia, 12, 0, tzinfo=FUSO)


CARLOS = Devedor(
    identificador=_id(1),
    nome="Carlos Silva",
    criado_em=_instante(2026, 6, 2),
    dividas=(
        Divida(
            identificador=_id(101),
            valor_centavos=60000,
            emprestado_em=date(2026, 6, 2),
            vence_em=date(2026, 8, 15),
            descricao="Conserto do carro",
            criada_em=_instante(2026, 6, 2),
            pagamentos=(
                Pagamento(_id(1001), 5000, date(2026, 6, 20)),
                Pagamento(_id(1002), 10000, date(2026, 7, 10)),
            ),
        ),
    ),
)

ANA = Devedor(
    identificador=_id(2),
    nome="Ana Beatriz",
    criado_em=_instante(2026, 7, 14),
    dividas=(
        Divida(
            identificador=_id(102),
            valor_centavos=40000,
            emprestado_em=date(2026, 7, 14),
            descricao="Pix da viagem",
            pagamentos=(Pagamento(_id(1003), 2000, date(2026, 8, 3)),),
        ),
    ),
)

JOAO = Devedor(
    identificador=_id(3),
    nome="João Pedro",
    criado_em=_instante(2026, 7, 20),
    dividas=(
        Divida(
            identificador=_id(103),
            valor_centavos=50000,
            emprestado_em=date(2026, 7, 20),
            descricao="Parcela do celular",
            pagamentos=(
                Pagamento(_id(1004), 20000, date(2026, 7, 28)),
                Pagamento(_id(1005), 5000, date(2026, 8, 10)),
            ),
        ),
    ),
)

MARIANA = Devedor(
    identificador=_id(4),
    nome="Mariana Lopes",
    criado_em=_instante(2026, 8, 10),
    dividas=(
        Divida(
            identificador=_id(104),
            valor_centavos=30000,
            emprestado_em=date(2026, 8, 10),
            descricao="Mercado do mês",
            pagamentos=(Pagamento(_id(1006), 14000, date(2026, 8, 18)),),
        ),
    ),
)

RAFAEL = Devedor(
    identificador=_id(5),
    nome="Rafael Costa",
    criado_em=_instante(2026, 5, 20),
    dividas=(
        Divida(
            identificador=_id(105),
            valor_centavos=20000,
            emprestado_em=date(2026, 5, 20),
            descricao="Ingresso do show",
            pagamentos=(
                Pagamento(_id(1007), 9000, date(2026, 6, 15)),
                Pagamento(_id(1008), 11000, date(2026, 8, 20)),
            ),
        ),
    ),
)

#: Todos os devedores do retrato, na ordem em que foram criados.
TODOS = (RAFAEL, CARLOS, ANA, JOAO, MARIANA)

#: A ordem em que `5a` desenha a lista: atrasado primeiro, depois por criação.
ORDEM_DA_LISTA = ("Carlos Silva", "Ana Beatriz", "João Pedro", "Mariana Lopes")


def carlos_com_duas_dividas() -> Devedor:
    """O cenário de `7a`/`7b`: o Carlos pede mais R$ 30 do lanche.

    Acontece depois do retrato canônico — por isso o total dele vira R$ 480.
    """
    lanche = Divida(
        identificador=_id(106),
        valor_centavos=3000,
        emprestado_em=HOJE,
        descricao="Lanche",
        criada_em=RELOGIO.agora(),
    )
    return Devedor(
        identificador=CARLOS.identificador,
        nome=CARLOS.nome,
        criado_em=CARLOS.criado_em,
        dividas=(*CARLOS.dividas, lanche),
    )
