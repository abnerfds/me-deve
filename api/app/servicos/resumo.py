"""Caso de uso da tela Resumo (`1k`) — RN-130 a RN-134."""

from __future__ import annotations

import uuid
from datetime import date

from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio import dinheiro
from app.dominio import resumo as dominio
from app.dominio.modelos import StatusDivida
from app.esquemas import resumo as esquemas
from app.infra import repositorio

#: Rótulos das barras do gráfico, como aparecem em `1k`: "abr", "mai", "jun"…
MESES = ("jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez")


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
