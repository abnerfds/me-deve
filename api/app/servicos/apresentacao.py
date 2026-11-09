"""Transforma os modelos do domínio nos contratos que o app consome.

Aqui mora tudo que a tela mostra pronto — valor formatado, percentual, dias de atraso, texto de
cobrança. O app desenha; não recalcula regra.
"""

from __future__ import annotations

import uuid
from datetime import date, datetime

from app.dominio import dinheiro
from app.dominio.modelos import Devedor, Divida, Pagamento, StatusDivida
from app.esquemas import devedores as esquemas


def _inicial(devedor: Devedor) -> str:
    """A letra do avatar: sempre a primeira do nome.

    O desenho de `5b` põe um ✓ no lugar dela quando a pessoa está quitada, mas isso é decisão de
    tela e quem desenha é o app — o status já vai no mesmo card. Mandar o glifo aqui dentro
    obrigava o app a escrever um caractere que a fonte dele não tem, e o avatar saía como caixa
    vazia no aparelho.
    """
    return devedor.nome.strip()[0].upper()


def _divida_de_referencia(devedor: Devedor) -> Divida | None:
    """A dívida que dá contexto ao card: a mais recente entre as abertas, senão a última quitada.

    "Última quitada" é pela data de **quitação**, e não pela de empréstimo: o cartão de `27e`
    escreve a descrição dela ao lado da data em que a pessoa terminou de pagar, e quem pegou duas
    vezes e acertou a mais nova primeiro via a observação de uma dívida com a data de outra.
    """
    abertas = devedor.dividas_abertas()
    if abertas:
        return max(abertas, key=lambda d: (d.emprestado_em, str(d.identificador)))
    if not devedor.dividas:
        return None
    return max(
        devedor.dividas,
        key=lambda d: (d.quitada_em or d.emprestado_em, str(d.identificador)),
    )


#: `52c` — pagamento → (journal, fim da janela) dos que ainda podem ser desfeitos.
Desfaziveis = dict[str, tuple[uuid.UUID, datetime]]


def quitou(divida: Divida, pagamento: Pagamento) -> bool:
    """RN-201 — `pagamento` é o que deixou `divida` quitada, e ela continua assim."""
    ultimo = divida.ultimo_pagamento
    return (
        divida.quitada_em is not None
        and ultimo is not None
        and ultimo.identificador == pagamento.identificador
    )


def pagamentos_da_divida(
    divida: Divida,
    desfaziveis: Desfaziveis | None = None,
    de_quitacao: frozenset[str] = frozenset(),
) -> list[esquemas.PagamentoLido]:
    """Histórico de `1h`, do mais recente para o mais antigo, com o saldo que restou em cada um."""
    validos = [p for p in divida.pagamentos if p.vale]
    # No mesmo dia, quem foi anotado depois fica por cima: decidido pelo id (aleatório), o
    # pagamento de hoje ia ao acaso para baixo de outro — e ganhava o realce do `52f`.
    ordenados = sorted(
        validos,
        key=lambda p: (
            p.pago_em,
            p.criado_em.timestamp() if p.criado_em is not None else 0.0,
            str(p.identificador),
        ),
    )

    acumulado = 0
    saldo_apos: dict[str, int] = {}
    for pagamento in ordenados:
        acumulado += pagamento.valor_centavos
        saldo_apos[str(pagamento.identificador)] = divida.valor_centavos - acumulado

    linhas = [
        esquemas.PagamentoLido(
            id=str(p.identificador),
            valor_centavos=p.valor_centavos,
            valor_formatado=dinheiro.formatar_reais(p.valor_centavos),
            pago_em=p.pago_em,
            saldo_apos_centavos=saldo_apos[str(p.identificador)],
            # RN-179 — dinheiro de uma pessoa sempre com o centavo. Compacto, o "sobrou R$ 450"
            # de `27b` aparecia ora com centavo, ora sem, no mesmo campo.
            saldo_apos_formatado=dinheiro.formatar_reais(saldo_apos[str(p.identificador)]),
            desfeito=False,
            origem=p.origem,
            # A marca é do pagamento que quitou: a dívida quitada, e ele o último anotado nela.
            # Reaberta (valor maior, pagamento de antes desfeito) e quitada de novo por um
            # pagamento comum, a marca não volta para ele; e mexer num pagamento da quitação não
            # a tira dos outros (a entrada encerrada vale para o desfazer, não para a marca).
            quitacao=str(p.identificador) in de_quitacao and quitou(divida, p),
            desfazer=_desfazer(str(p.identificador), desfaziveis),
        )
        for p in ordenados
    ]
    return list(reversed(linhas))


def _desfazer(pagamento_id: str, desfaziveis: Desfaziveis | None) -> esquemas.AcaoDesfazivel | None:
    achado = (desfaziveis or {}).get(pagamento_id)
    if achado is None:
        return None
    journal_id, expira_em = achado
    return esquemas.AcaoDesfazivel(journal_id=str(journal_id), expira_em=expira_em)


def divida_lida(
    divida: Divida,
    hoje: date,
    desfaziveis: Desfaziveis | None = None,
    de_quitacao: frozenset[str] = frozenset(),
) -> esquemas.DividaLida:
    return esquemas.DividaLida(
        id=str(divida.identificador),
        valor_centavos=divida.valor_centavos,
        valor_formatado=dinheiro.formatar_reais(divida.valor_centavos),
        saldo_centavos=divida.saldo,
        saldo_formatado=dinheiro.formatar_reais(divida.saldo),
        total_pago_centavos=divida.total_pago,
        total_pago_formatado=dinheiro.formatar_reais(divida.total_pago),
        percentual_pago=divida.percentual_pago,
        descricao=divida.descricao,
        emprestado_em=divida.emprestado_em,
        vence_em=divida.vence_em,
        quitada_em=divida.quitada_em,
        status=divida.status(hoje).value,
        dias_de_atraso=divida.dias_de_atraso(hoje),
        pagamentos=pagamentos_da_divida(divida, desfaziveis, de_quitacao),
    )


def _dias_para_vencer(devedor: Devedor, hoje: date) -> int | None:
    """`27a` — quantos dias faltam para o vencimento mais próximo que ainda está em aberto.

    Nulo quando nenhuma dívida em aberto tem data combinada: aí o cartão diz "sem prazo", e não
    "vence em N dias" — sem data não existe nem prazo nem atraso.
    """
    prazos = [
        d.vence_em
        for d in devedor.dividas
        if d.vence_em is not None and d.status(hoje) is not StatusDivida.QUITADA
    ]
    return (min(prazos) - hoje).days if prazos else None


def devedor_na_lista(devedor: Devedor, hoje: date) -> esquemas.DevedorNaLista:
    """O card de `5b`, com tudo que ele desenha."""
    referencia = _divida_de_referencia(devedor)
    quitado = devedor.quitado and bool(devedor.dividas)

    data_de_referencia: date
    if referencia is None:
        data_de_referencia = devedor.criado_em.date()
        descricao = None
    elif quitado:
        # A data e a descrição saem da **mesma** dívida: a última que a pessoa acertou, que é
        # também por onde `ordenar_quitados` ordena a lista de `27e`. Enquanto a referência era a
        # dívida emprestada mais recentemente, quem pegou duas vezes e acertou a mais nova
        # primeiro via a observação de uma dívida com a data de outra — e o rótulo do mês da
        # lista se repetia.
        data_de_referencia = referencia.quitada_em or referencia.emprestado_em
        descricao = referencia.descricao
    else:
        data_de_referencia = referencia.emprestado_em
        descricao = referencia.descricao

    atrasadas = sum(1 for d in devedor.dividas if d.status(hoje) is StatusDivida.ATRASADA)
    return esquemas.DevedorNaLista(
        dias_para_vencer=_dias_para_vencer(devedor, hoje),
        total_emprestado_formatado=dinheiro.formatar_reais(devedor.total_emprestado),
        id=str(devedor.identificador),
        nome=devedor.nome,
        inicial=_inicial(devedor),
        descricao=descricao,
        data_de_referencia=data_de_referencia,
        saldo_centavos=devedor.total_aberto,
        saldo_formatado=dinheiro.formatar_reais(devedor.total_aberto),
        total_pago_centavos=devedor.total_pago,
        total_pago_formatado=dinheiro.formatar_reais(devedor.total_pago),
        total_emprestado_centavos=devedor.total_emprestado,
        percentual_pago=devedor.percentual_pago if devedor.total_emprestado else 0,
        status=devedor.status(hoje).value,
        dias_de_atraso=devedor.dias_de_atraso(hoje),
        quantidade_de_dividas=len(devedor.dividas),
        quantidade_atrasadas=atrasadas,
        quantidade_de_pagamentos=sum(1 for d in devedor.dividas for p in d.pagamentos if p.vale),
    )


def primeiro_nome(nome: str) -> str:
    """ "Bianca" de "Bianca Ramos" — como o Téo e a cobrança chamam a pessoa."""
    return nome.strip().split(" ")[0]


def mensagem_de_cobranca(devedor: Devedor) -> str:
    """O texto pronto do WhatsApp (`1h`), editável antes de enviar.

    Com uma dívida: "Oi Carlos! Passando pra lembrar dos R$ 450 que ficaram do dia 02/06.
    Consegue acertar essa semana?"
    Com duas ou mais, o valor é o total e as observações entram entre parênteses (`7b`).
    """
    primeiro = primeiro_nome(devedor.nome)
    abertas = devedor.dividas_abertas()
    valor = dinheiro.formatar_reais_compacto(devedor.total_aberto)

    if not abertas:
        return f"Oi {primeiro}! Tudo certo entre a gente — obrigado por acertar. 🙌"

    mais_antiga = min(abertas, key=lambda d: (d.emprestado_em, str(d.identificador)))
    dia = mais_antiga.emprestado_em.strftime("%d/%m")

    detalhe = ""
    if len(abertas) > 1:
        descricoes = [d.descricao.lower() for d in abertas if d.descricao]
        if descricoes:
            detalhe = f" ({' + '.join(descricoes)})"

    return (
        f"Oi {primeiro}! Passando pra lembrar dos {valor}{detalhe} "
        f"que ficaram do dia {dia}. Consegue acertar essa semana?"
    )


def detalhe_do_devedor(
    devedor: Devedor,
    hoje: date,
    desfaziveis: Desfaziveis | None = None,
    quitacao_recente: esquemas.QuitacaoDesfazivel | None = None,
    de_quitacao: frozenset[str] = frozenset(),
) -> esquemas.DetalheDoDevedor:
    return esquemas.DetalheDoDevedor(
        id=str(devedor.identificador),
        nome=devedor.nome,
        inicial=_inicial(devedor),
        status=devedor.status(hoje).value,
        dias_de_atraso=devedor.dias_de_atraso(hoje),
        total_aberto_centavos=devedor.total_aberto,
        total_aberto_formatado=dinheiro.formatar_reais(devedor.total_aberto),
        total_pago_centavos=devedor.total_pago,
        total_pago_formatado=dinheiro.formatar_reais(devedor.total_pago),
        total_emprestado_centavos=devedor.total_emprestado,
        total_emprestado_formatado=dinheiro.formatar_reais(devedor.total_emprestado),
        percentual_pago=devedor.percentual_pago if devedor.total_emprestado else 0,
        dividas=[
            divida_lida(d, hoje, desfaziveis, de_quitacao)
            for d in sorted(devedor.dividas, key=lambda d: (d.emprestado_em, str(d.identificador)))
        ],
        mensagem_de_cobranca=mensagem_de_cobranca(devedor),
        quitacao_recente=quitacao_recente,
    )
