"""Caso de uso da tela Resumo (`1k`) — RN-130 a RN-134."""

from __future__ import annotations

import uuid
from datetime import date

from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio import dinheiro
from app.dominio import extrato as dominio_extrato
from app.dominio import resumo as dominio
from app.dominio.modelos import StatusDivida
from app.esquemas import resumo as esquemas
from app.infra import repositorio

#: Rótulos das barras do gráfico, como aparecem em `1k`: "abr", "mai", "jun"…
MESES = ("jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez")

#: "Recebi em outubro" e o cabeçalho "Outubro" do extrato (`45a`).
NOMES_DOS_MESES = (
    "janeiro",
    "fevereiro",
    "março",
    "abril",
    "maio",
    "junho",
    "julho",
    "agosto",
    "setembro",
    "outubro",
    "novembro",
    "dezembro",
)


async def calcular(sessao: AsyncSession, usuario_id: uuid.UUID, hoje: date) -> esquemas.Resumo:
    todos = await repositorio.carregar_devedores(sessao, usuario_id)
    numeros = dominio.calcular(todos, hoje)

    atrasados = [d for d in todos if d.status(hoje) is StatusDivida.ATRASADA]
    total_atrasado = sum(d.total_aberto for d in atrasados)

    return esquemas.Resumo(
        recebido_no_mes_centavos=numeros.recebido_no_mes_centavos,
        recebido_no_mes_formatado=dinheiro.formatar_reais_compacto(
            numeros.recebido_no_mes_centavos
        ),
        mes_corrente=MESES[hoje.month - 1],
        melhor_mes=numeros.melhor_mes,
        devedores_ativos=numeros.devedores_ativos,
        devedores_atrasados=numeros.devedores_atrasados,
        total_emprestado_centavos=numeros.total_emprestado_centavos,
        total_emprestado_formatado=dinheiro.formatar_reais_compacto(
            numeros.total_emprestado_centavos
        ),
        total_recebido_centavos=numeros.total_recebido_centavos,
        total_recebido_formatado=dinheiro.formatar_reais_compacto(numeros.total_recebido_centavos),
        total_aberto_centavos=numeros.total_aberto_centavos,
        total_aberto_formatado=dinheiro.formatar_reais_compacto(numeros.total_aberto_centavos),
        percentual_recebido=numeros.percentual_recebido,
        grafico=[
            esquemas.MesDoGrafico(
                ano=m.ano,
                mes=m.mes,
                rotulo=MESES[m.mes - 1],
                recebido_centavos=m.recebido_centavos,
                recebido_formatado=dinheiro.formatar_reais_compacto(m.recebido_centavos),
            )
            for m in numeros.grafico
        ],
        atrasados=[
            esquemas.DevedorAtrasado(
                id=str(d.identificador),
                nome=d.nome,
                inicial=d.nome.strip()[0].upper(),
                saldo_centavos=d.total_aberto,
                saldo_formatado=dinheiro.formatar_reais_compacto(d.total_aberto),
                dias_de_atraso=d.dias_de_atraso(hoje),
            )
            for d in sorted(atrasados, key=lambda d: (-d.dias_de_atraso(hoje), d.nome))
        ],
        total_atrasado_centavos=total_atrasado,
        percentual_atrasado_do_aberto=(
            dinheiro.percentual(total_atrasado, numeros.total_aberto_centavos)
            if numeros.total_aberto_centavos
            else 0
        ),
    )


async def extrato(sessao: AsyncSession, usuario_id: uuid.UUID, hoje: date) -> esquemas.Extrato:
    """`45a` — o total, a linha vermelha de atraso e o extrato mês a mês."""
    todos = await repositorio.carregar_devedores(sessao, usuario_id)
    atrasados = [d for d in todos if d.status(hoje) is StatusDivida.ATRASADA]
    total_aberto = sum(d.total_aberto for d in todos)
    total_atrasado = sum(d.total_aberto for d in atrasados)

    # ponytail: o extrato vem inteiro numa resposta só. Para quem anotar milhares de
    # movimentos, paginar por mês (a tela já pede mês a mês).
    return esquemas.Extrato(
        total_aberto_centavos=total_aberto,
        total_aberto_formatado=dinheiro.formatar_reais(total_aberto),
        total_atrasado_centavos=total_atrasado,
        total_atrasado_formatado=dinheiro.formatar_reais(total_atrasado),
        devedores_atrasados=len(atrasados),
        meses=[
            esquemas.MesDoExtrato(
                ano=m.ano,
                mes=m.mes,
                rotulo=MESES[m.mes - 1],
                nome=NOMES_DOS_MESES[m.mes - 1],
                recebido_centavos=m.recebido_centavos,
                recebido_formatado=dinheiro.formatar_reais(m.recebido_centavos),
                emprestado_centavos=m.emprestado_centavos,
                emprestado_formatado=dinheiro.formatar_reais(m.emprestado_centavos),
                pagamentos=m.pagamentos,
                dividas_novas=m.dividas_novas,
                movimentos=[
                    esquemas.MovimentoDoExtrato(
                        pagamento=mov.pagamento,
                        data=mov.data,
                        devedor_id=str(mov.devedor_id),
                        nome=mov.nome,
                        valor_centavos=mov.valor_centavos,
                        valor_formatado=dinheiro.formatar_reais(mov.valor_centavos),
                        vence_em=mov.vence_em,
                        quitou=mov.quitou,
                    )
                    for mov in m.movimentos
                ],
            )
            for m in dominio_extrato.montar(todos, hoje)
        ],
    )
