# ruff: noqa: T201 -- ferramenta de linha de comando: a saída dela é o relatório para quem roda.
"""Enche uma conta com um cenário variado, para conferir o app com dados de verdade.

Não é fixture de teste nem seed de produção: é uma ferramenta de mão, para rodar contra o
Postgres de desenvolvimento quando se quer ver as telas cheias. Passa pelos serviços, e não pelo
SQL, justamente para que tudo o que entrar tenha obedecido às regras — um cenário montado por
`INSERT` mostraria estados que o app nunca produz.

    docker compose exec -T api python -m ferramentas.semear conta@exemplo.com

Acrescenta ao que já existe; nada é apagado.
"""

from __future__ import annotations

import asyncio
import sys
import uuid
from dataclasses import dataclass
from datetime import date, timedelta

from sqlalchemy import select

from app.configuracoes import obter_configuracoes
from app.dependencias import _sessoes
from app.dominio.relogio import RelogioDoSistema
from app.esquemas import devedores as esquemas
from app.infra import tabelas
from app.servicos import devedores as servico


@dataclass(frozen=True, slots=True)
class Emprestimo:
    """Uma dívida do cenário, com os pagamentos que já entraram nela."""

    nome: str
    centavos: int
    dias_atras: int
    descricao: str | None = None
    #: Dias a partir de hoje. Negativo é vencimento no passado — a dívida nasce atrasada.
    vence_em_dias: int | None = None
    #: `(centavos, dias_atras, origem)` de cada pagamento.
    pagamentos: tuple[tuple[int, int, str], ...] = ()


#: Um nome comprido de verdade, para ver onde o texto corta.
LONGO = "Maria Fernanda de Albuquerque Cavalcanti Wanderley Sobrinha"

CENARIO: tuple[Emprestimo, ...] = (
    # --- extremos de valor ---------------------------------------------------------------
    Emprestimo("Zé do Um Centavo", 1, 3, "o menor valor que existe"),
    Emprestimo(
        "Construtora Horizonte Ltda",
        99_999_999,
        400,
        "reforma inteira da casa, material e mão de obra",
        vence_em_dias=-120,
        pagamentos=((12_345_67, 300, "manual"), (5_000_00, 120, "teo")),
    ),
    # --- nome e observação no limite -----------------------------------------------------
    Emprestimo(
        LONGO,
        45_90,
        12,
        "almoço no japonês da esquina, aquele que a gente foi depois da reunião de terça",
        vence_em_dias=5,
    ),
    Emprestimo("Ana", 20_00, 2),
    # --- acentuação e símbolos -----------------------------------------------------------
    Emprestimo("João Gonçalves d'Ávila", 1_234_56, 45, "peças do carro · óleo & filtro"),
    Emprestimo("Ângela Müller-Souza", 300_00, 90, "Ingresso — show", vence_em_dias=-30),
    # --- muitos pagamentos numa dívida só ------------------------------------------------
    Emprestimo(
        "Carlos das Parcelas",
        1_200_00,
        180,
        "notebook, combinado em 8 vezes",
        pagamentos=tuple(
            (150_00, 180 - i * 20, "teo" if i % 3 == 0 else "manual") for i in range(7)
        ),
    ),
    # --- quitada por completo ------------------------------------------------------------
    Emprestimo(
        "Rafael Quitado",
        80_00,
        60,
        "cinema",
        pagamentos=((30_00, 40, "manual"), (50_00, 10, "teo")),
    ),
    # --- atrasadas, em graus diferentes ---------------------------------------------------
    Emprestimo("Bianca Atrasadinha", 75_50, 20, "farmácia", vence_em_dias=-1),
    Emprestimo("Douglas do Ano Passado", 2_500_00, 500, "empréstimo grande", vence_em_dias=-380),
    # --- em dia, com prazo à frente -------------------------------------------------------
    Emprestimo("Patrícia Combinada", 640_00, 10, "passagem", vence_em_dias=25),
    # --- sem observação e sem prazo -------------------------------------------------------
    Emprestimo("Sem Descrição", 15_00, 7),
    # --- a mesma pessoa com várias dívidas ------------------------------------------------
    Emprestimo("Tio Multiplicado", 300_00, 100, "primeira parte", vence_em_dias=-40),
    Emprestimo("Tio Multiplicado", 47_35, 50, "segunda parte", pagamentos=((20_00, 30, "manual"),)),
    Emprestimo("Tio Multiplicado", 1_000_00, 20, "terceira, a maior de todas", vence_em_dias=60),
    # --- valores que testam o arredondamento do percentual --------------------------------
    Emprestimo("Terço Exato", 3_00, 15, "um terço pago", pagamentos=((1_00, 5, "manual"),)),
    Emprestimo("Quase Quitado", 999_99, 30, "falta um centavo", pagamentos=((999_98, 2, "teo"),)),
)

#: Gente suficiente para passar da primeira página da lista (30 por vez) e exercitar o
#: "Trocar" de `11d`, que precisa percorrer as páginas.
QUANTAS_A_MAIS = 22


async def semear(email: str) -> None:
    relogio = RelogioDoSistema()
    hoje = relogio.hoje()
    configuracoes = obter_configuracoes()

    async with _sessoes()() as sessao:
        usuario = (
            await sessao.scalars(select(tabelas.Usuario).where(tabelas.Usuario.email == email))
        ).one_or_none()
        if usuario is None:
            print(f"não achei a conta {email}")
            raise SystemExit(1)

        criados = 0
        for item in CENARIO:
            criados += await _criar(sessao, usuario.id, item, hoje, relogio, configuracoes)

        for i in range(QUANTAS_A_MAIS):
            criados += await _criar(
                sessao,
                usuario.id,
                Emprestimo(
                    f"Pessoa {i + 1:02d} da Segunda Página",
                    (i + 1) * 1_37,
                    # Emprestado bem antes do prazo: RN-023 recusa vencimento anterior ao
                    # empréstimo, e foi ela que reprovou a primeira versão deste cenário.
                    i + 30,
                    "para ver a lista rolar",
                    vence_em_dias=(i % 11) - 5,
                ),
                hoje,
                relogio,
                configuracoes,
            )

        await sessao.commit()
        print(f"{criados} dívidas criadas em {email}")


async def _criar(
    sessao: object,
    usuario_id: uuid.UUID,
    item: Emprestimo,
    hoje: date,
    relogio: RelogioDoSistema,
    configuracoes: object,
) -> int:
    emprestado_em = hoje - timedelta(days=item.dias_atras)
    criada = await servico.criar_divida(
        sessao,  # type: ignore[arg-type]
        usuario_id,
        esquemas.PedidoDeDivida(
            nome=item.nome,
            valor_centavos=item.centavos,
            emprestado_em=emprestado_em,
            vence_em=None
            if item.vence_em_dias is None
            else hoje + timedelta(days=item.vence_em_dias),
            descricao=item.descricao,
        ),
        relogio,
    )

    divida_id = criada.detalhe.dividas[-1].id
    for centavos, dias, origem in item.pagamentos:
        await servico.registrar_pagamento(
            sessao,  # type: ignore[arg-type]
            usuario_id,
            uuid.UUID(criada.detalhe.id),
            esquemas.PedidoDePagamento(
                valor_centavos=centavos,
                pago_em=max(emprestado_em, hoje - timedelta(days=dias)),
                divida_id=divida_id,
            ),
            relogio,
            configuracoes,  # type: ignore[arg-type]
            origem=origem,
        )
    return 1


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("uso: python -m ferramentas.semear conta@exemplo.com")
        raise SystemExit(2)
    asyncio.run(semear(sys.argv[1]))
