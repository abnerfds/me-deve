"""Casos de uso da lista, do detalhe, das dívidas e dos pagamentos.

Toda escrita valida pelo domínio antes de tocar o banco, e toda leitura passa pelo repositório,
que já filtra pelo dono (RN-091).
"""

from __future__ import annotations

import unicodedata
import uuid
from collections.abc import Sequence
from dataclasses import dataclass
from datetime import date, datetime

from sqlalchemy import ColumnElement, delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio import dinheiro, modelos, ordenacao, rateio, validacoes
from app.dominio.erros import ErroDeRegra, NaoEncontrado
from app.dominio.modelos import Devedor, StatusDivida
from app.dominio.relogio import INSTANTE_MINIMO, Relogio
from app.esquemas import devedores as esquemas
from app.infra import repositorio, tabelas
from app.servicos import acompanhamento, apresentacao, journal


@dataclass(frozen=True, slots=True)
class DividaCriada:
    detalhe: esquemas.DetalheDoDevedor
    devedor_ja_existia: bool


#: `27a` — os dois chips que filtram a lista. Vazio é a lista inteira.
FILTROS = ("atrasados", "em_dia")


def _procurar(devedores: Sequence[Devedor], busca: str) -> list[Devedor]:
    """`27a` — a busca do topo, por pedaço do nome.

    Sem acento e sem caixa: quem procura "joelma" tem de achar "Tia Joelma", e quem digita
    "tia jo" também. Com 36 pessoas na lista, rolar até um nome é o gesto mais caro da tela.
    """
    alvo = _sem_acento(busca)
    return [d for d in devedores if alvo in _sem_acento(d.nome)]


def _sem_acento(texto: str) -> str:
    sem = unicodedata.normalize("NFD", texto.casefold())
    return "".join(c for c in sem if unicodedata.category(c) != "Mn")


async def listar(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    cursor: str | None,
    hoje: date,
    busca: str = "",
    filtro: str = "",
) -> esquemas.PaginaDeDevedores:
    """`5a` e `27a` — a lista, o topo, a busca e os chips que filtram.

    Os totais do topo e as contagens dos chips saem sempre da lista **inteira**: eles são o
    resumo de tudo, e mudariam a cada filtro se viessem do recorte — o chip diria "3 atrasados"
    depois de filtrar por atrasados.
    """
    if filtro and filtro not in FILTROS:
        raise ErroDeRegra("RN-182", "Filtro que não existe.")

    todos = await repositorio.carregar_devedores(sessao, usuario_id)
    abertos = ordenacao.ordenar_para_lista(todos, hoje)

    atrasados = [d for d in abertos if d.status(hoje) is StatusDivida.ATRASADA]
    escolhidos: Sequence[Devedor] = abertos
    if filtro == "atrasados":
        escolhidos = atrasados
    elif filtro == "em_dia":
        escolhidos = [d for d in abertos if d.status(hoje) is not StatusDivida.ATRASADA]
    if busca.strip():
        escolhidos = _procurar(escolhidos, busca.strip())

    pagina, proximo = ordenacao.paginar(tuple(escolhidos), cursor, hoje)

    total_aberto = sum(d.total_aberto for d in todos)
    total_recebido = sum(d.total_pago for d in todos)
    emprestado = total_aberto + total_recebido
    total_atrasado = sum(d.total_aberto for d in atrasados)
    # A próxima coisa a acontecer: a dívida em aberto que vence primeiro, de hoje em diante.
    # A que já venceu é atraso, e atraso tem a célula dele.
    a_vencer = [
        divida
        for devedor in abertos
        for divida in devedor.dividas_abertas()
        if divida.vence_em is not None and divida.vence_em >= hoje
    ]
    primeiro = min((d.vence_em for d in a_vencer if d.vence_em is not None), default=None)
    no_primeiro = sum(d.saldo for d in a_vencer if d.vence_em == primeiro)
    return esquemas.PaginaDeDevedores(
        devedores=[apresentacao.devedor_na_lista(d, hoje) for d in pagina],
        proximo_cursor=proximo,
        quantidade_atrasados=len(atrasados),
        quantidade_em_dia=len(abertos) - len(atrasados),
        total_aberto_centavos=total_aberto,
        total_aberto_formatado=dinheiro.formatar_reais(total_aberto),
        total_recebido_centavos=total_recebido,
        total_recebido_formatado=dinheiro.formatar_reais(total_recebido),
        percentual_recebido=dinheiro.percentual(total_recebido, emprestado) if emprestado else 0,
        quantidade_quitados=len(ordenacao.ordenar_quitados(todos)),
        total_atrasado_centavos=total_atrasado,
        total_atrasado_formatado=dinheiro.formatar_reais(total_atrasado),
        total_em_dia_centavos=total_aberto - total_atrasado,
        total_em_dia_formatado=dinheiro.formatar_reais(total_aberto - total_atrasado),
        proximo_vencimento_dias=None if primeiro is None else (primeiro - hoje).days,
        proximo_vencimento_formatado=None
        if primeiro is None
        else dinheiro.formatar_reais(no_primeiro),
    )


async def listar_quitados(
    sessao: AsyncSession, usuario_id: uuid.UUID, relogio: Relogio, configuracoes: Configuracoes
) -> esquemas.ListaDeQuitados:
    """`27e` — quem já acertou, fora da lista principal, com o total que a lista resume."""
    hoje = relogio.hoje()
    todos = await repositorio.carregar_devedores(sessao, usuario_id)
    quitados = ordenacao.ordenar_quitados(todos)
    devedores = [apresentacao.devedor_na_lista(d, hoje) for d in quitados]
    # RN-183 — o total sai daqui, e não da soma que o app faria: dinheiro tem uma formatação
    # só, e ela mora no servidor.
    total_pago = sum(d.total_pago for d in quitados)
    return esquemas.ListaDeQuitados(
        devedores=devedores,
        total_pago_centavos=total_pago,
        total_pago_formatado=dinheiro.formatar_reais(total_pago),
        quantidade_de_dividas=sum(len(d.dividas) for d in quitados),
        quitacoes_recentes=await _quitacoes_nos_quitados(
            sessao, usuario_id, quitados, relogio, configuracoes
        ),
        # A quitação mais antiga de **todas** — e não a mais antiga por pessoa: quem tem duas
        # dívidas acertadas em meses diferentes só aparece pela última, e o "desde abril" do topo
        # nascia dizendo agosto.
        desde=min(
            (
                divida.quitada_em
                for pessoa in quitados
                for divida in pessoa.dividas
                if divida.quitada_em is not None
            ),
            default=None,
        ),
    )


async def detalhar(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    devedor_id: uuid.UUID,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> esquemas.DetalheDoDevedor:
    """`1h` com uma dívida, `7b` com duas ou mais — e o "Desfazer" de cada linha (`52c`)."""
    devedor = await repositorio.carregar_devedor(sessao, usuario_id, devedor_id)
    desfaziveis = await journal.desfaziveis_por_pagamento(
        sessao, usuario_id, relogio.agora(), configuracoes
    )
    quitacoes = await journal.quitacoes_desfaziveis(
        sessao, usuario_id, relogio.agora(), configuracoes
    )
    return apresentacao.detalhe_do_devedor(
        devedor,
        relogio.hoje(),
        desfaziveis,
        _quitacao_recente(devedor, quitacoes),
        await journal.pagamentos_de_quitacao(sessao, usuario_id),
    )


async def _quitacoes_nos_quitados(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    quitados: Sequence[Devedor],
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> list[esquemas.QuitacaoNosQuitados]:
    """`52k` — a quitação mais nova de cada pessoa em Quitados, se foi ela que a fez entrar."""
    quitacoes = await journal.quitacoes_desfaziveis(
        sessao, usuario_id, relogio.agora(), configuracoes
    )
    cartoes: list[esquemas.QuitacaoNosQuitados] = []
    for devedor in quitados:
        recente = _quitacao_recente(devedor, quitacoes)
        # Só a quitação que pôs a pessoa aqui: a que deixou alguma em aberto não pôs, e nem a que
        # veio antes de outro pagamento — quem saiu (dívida nova) e voltou por um pagamento
        # comum entrou por ele, e não ganha cartão de desfazer a quitação.
        if recente is None or recente.abertas_depois or not _foi_a_ultima(devedor, recente):
            continue
        cartoes.append(
            esquemas.QuitacaoNosQuitados(
                journal_id=recente.journal_id,
                expira_em=recente.expira_em,
                devedor_id=str(devedor.identificador),
            )
        )
    return cartoes


def _foi_a_ultima(devedor: Devedor, quitacao: esquemas.QuitacaoDesfazivel) -> bool:
    """Nenhum pagamento da pessoa foi anotado depois dos desta quitação."""

    def momentos(so_dela: bool) -> list[datetime]:
        return [
            p.criado_em or INSTANTE_MINIMO
            for d in devedor.dividas
            if not so_dela or str(d.identificador) in quitacao.dividas
            for p in d.pagamentos
            if p.vale
        ]

    return max(momentos(so_dela=False)) <= max(momentos(so_dela=True))


def _quitacao_recente(
    devedor: Devedor, quitacoes: Sequence[journal.QuitacaoNoJournal]
) -> esquemas.QuitacaoDesfazivel | None:
    """`52h` — a quitação mais nova desta pessoa que ainda pode ser desfeita."""
    da_divida = {
        str(p.identificador): (divida, p)
        for divida in devedor.dividas
        for p in divida.pagamentos
        if p.vale
    }
    for quitacao in quitacoes:
        achados = [da_divida[p] for p in quitacao.pagamentos if p in da_divida]
        # Só a quitação que ainda vale: se uma dívida dela voltou a dever, ou voltou e foi
        # quitada de novo por outro pagamento, o cartão desfaria o que não é mais dela.
        if not achados or not all(apresentacao.quitou(d, p) for d, p in achados):
            continue
        valor = sum(p.valor_centavos for _, p in achados)
        return esquemas.QuitacaoDesfazivel(
            journal_id=str(quitacao.journal_id),
            expira_em=quitacao.expira_em,
            valor_formatado=dinheiro.formatar_reais(valor),
            dividas=[str(divida.identificador) for divida, _ in achados],
            abertas_depois=quitacao.abertas_depois,
        )
    return None


async def criar_divida(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    pedido: esquemas.PedidoDeDivida,
    relogio: Relogio,
) -> DividaCriada:
    """`1g` e `7a` — nome novo cria a pessoa; nome que já existe anexa à conta dela (RN-011)."""
    hoje = relogio.hoje()
    nome = validacoes.exigir_nome(pedido.nome, "nome", "Digite o nome de quem pegou emprestado")
    dinheiro.exigir_valor_valido(pedido.valor_centavos)
    validacoes.exigir_datas_da_divida(pedido.emprestado_em, pedido.vence_em, hoje)
    descricao = validacoes.exigir_descricao(pedido.descricao)

    linha = await repositorio.buscar_devedor_por_nome(sessao, usuario_id, nome)
    ja_existia = linha is not None
    if linha is None:
        linha = tabelas.Devedor(
            id=uuid.uuid4(),
            usuario_id=usuario_id,
            nome=nome,
            nome_normalizado=validacoes.normalizar_nome_para_comparacao(nome),
            criado_em=relogio.agora(),
        )
        try:
            # Savepoint: se o índice único recusar, só esta inserção é desfeita — desfazer a
            # transação inteira levaria junto o que o resto da requisição já tivesse feito.
            async with sessao.begin_nested():
                sessao.add(linha)
                await sessao.flush()
        except IntegrityError:
            # Duas requisições criaram a mesma pessoa ao mesmo tempo: o índice único de RN-011
            # decide, e quem chegou depois anexa à que já existe em vez de devolver 500.
            existente = await repositorio.buscar_devedor_por_nome(sessao, usuario_id, nome)
            if existente is None:
                raise
            linha = existente
            ja_existia = True

    sessao.add(
        tabelas.Divida(
            id=uuid.uuid4(),
            devedor_id=linha.id,
            valor_centavos=pedido.valor_centavos,
            descricao=descricao,
            emprestado_em=pedido.emprestado_em,
            vence_em=pedido.vence_em,
            criada_em=relogio.agora(),
        )
    )
    await sessao.flush()

    devedor = await repositorio.carregar_devedor(sessao, usuario_id, linha.id)
    return DividaCriada(apresentacao.detalhe_do_devedor(devedor, hoje), ja_existia)


async def editar_divida(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    divida_id: uuid.UUID,
    pedido: esquemas.PedidoDeEdicaoDeDivida,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> esquemas.DividaEditada:
    """`11d` — valor, datas, observação e a pessoa (RN-111).

    Mudar o vencimento é reversível (RN-120): o app mostra "Desfazer" por 5 minutos.
    """
    hoje = relogio.hoje()
    linha = await repositorio.buscar_linha_da_divida(sessao, usuario_id, divida_id)
    # A mesma trava do pagamento e da quitação: baixar o valor decide a partir do que já foi
    # pago, e sem o lock uma edição e um pagamento simultâneos passariam os dois. A soma dos
    # pagamentos ultrapassaria a dívida, e RN-041 — conferido na leitura — deixaria o devedor
    # ilegível para sempre, sem conserto pelo app.
    await repositorio.buscar_linha_do_devedor(sessao, usuario_id, linha.devedor_id, travar=True)
    atual = await repositorio.carregar_divida(sessao, usuario_id, divida_id)
    vencimento_anterior = linha.vence_em

    # As mudanças ficam em variáveis até a última validação passar. Escrever direto no objeto do
    # ORM e validar depois deixa a linha suja na sessão quando a regra recusa: na rota REST a
    # exceção descarta a sessão e ninguém vê, mas o Téo transforma `ErroDeRegra` em resposta ao
    # modelo e segue — e o próximo `flush` grava (ou estoura contra o CHECK do banco) uma dívida
    # que a regra acabou de recusar.
    valor = linha.valor_centavos if pedido.valor_centavos is None else pedido.valor_centavos
    if pedido.valor_centavos is not None:
        dinheiro.exigir_valor_valido(pedido.valor_centavos)
    emprestado_em = pedido.emprestado_em or linha.emprestado_em
    if pedido.limpar_vencimento:
        vence_em = None
    else:
        vence_em = pedido.vence_em if pedido.vence_em is not None else linha.vence_em
    descricao = (
        linha.descricao
        if pedido.descricao is None
        else validacoes.exigir_descricao(pedido.descricao)
    )

    # RN-110 e RN-113 conferidas juntas, com os valores **como eles vão ficar**. Julgar uma
    # contra o estado que a outra ainda não mudou recusava as duas combinações legítimas de
    # `11d` — subir a dívida e o pagamento juntos, e baixar os dois juntos. A tela tem um ponto
    # de confirmação só, então a regra tem de olhar o conjunto que ela confirmou. E a conta é
    # feita antes de escrever: gravar primeiro deixaria a dívida um instante fora de RN-041,
    # que é invariante do modelo e estoura na leitura seguinte.
    linha_do_pagamento = None
    if pedido.pagamento is not None:
        linha_do_pagamento = await _linha_do_pagamento_da_divida(
            sessao, usuario_id, linha, pedido.pagamento
        )
    validacoes.exigir_total_pago_dentro_da_divida(atual, valor, _mudanca(pedido.pagamento))

    validacoes.exigir_datas_da_divida(emprestado_em, vence_em, hoje)
    # RN-031 — mudar a data do empréstimo para depois de um pagamento já registrado deixaria o
    # histórico de `1h` com um pagamento anterior ao empréstimo, e a partir daí a própria data
    # real do pagamento passaria a ser recusada.
    validacoes.exigir_emprestimo_antes_dos_pagamentos(atual, emprestado_em)

    # RN-111 — "Trocar" leva a dívida inteira, com os pagamentos dela, para outra pessoa. A
    # pessoa de destino é conferida contra a conta de quem pede: sem isso, um id de outra conta
    # moveria a dívida para fora dela (RN-091).
    devedor_antes = linha.devedor_id
    para_quem = pedido.devedor_id
    mudou_de_pessoa = para_quem is not None and para_quem != devedor_antes
    if para_quem is not None and mudou_de_pessoa:
        destino = await repositorio.buscar_linha_do_devedor(
            sessao, usuario_id, para_quem, travar=True
        )
        linha.devedor_id = destino.id
        # RN-200 — levada para outra pessoa, a dívida leva os pagamentos, e o desfazer deles
        # (a quitação, sobretudo) passaria a mexer nas duas pessoas de uma vez.
        await journal.encerrar_por_pagamentos(
            sessao,
            usuario_id,
            await _pagamentos_de(sessao, tabelas.Divida.id == linha.id),
            relogio.agora(),
        )

    linha.valor_centavos = valor
    linha.emprestado_em = emprestado_em
    linha.vence_em = vence_em
    linha.descricao = descricao

    if linha_do_pagamento is not None and pedido.pagamento is not None:
        antes = (linha_do_pagamento.valor_centavos, linha_do_pagamento.pago_em)
        if pedido.pagamento.valor_centavos is not None:
            linha_do_pagamento.valor_centavos = pedido.pagamento.valor_centavos
        if pedido.pagamento.pago_em is not None:
            validacoes.exigir_data_de_pagamento(pedido.pagamento.pago_em, atual, hoje)
            linha_do_pagamento.pago_em = pedido.pagamento.pago_em
        if antes != (linha_do_pagamento.valor_centavos, linha_do_pagamento.pago_em):
            await journal.encerrar_por_pagamento(
                sessao, usuario_id, linha_do_pagamento.id, relogio.agora()
            )

    await sessao.flush()

    desfazer = None
    if linha.vence_em != vencimento_anterior:
        acao = await journal.registrar(
            sessao,
            usuario_id,
            journal.TipoDeAcao.VENCIMENTO,
            {
                "divida_id": str(linha.id),
                "vence_em_anterior": (
                    None if vencimento_anterior is None else vencimento_anterior.isoformat()
                ),
            },
            relogio.agora(),
        )
        desfazer = esquemas.AcaoDesfazivel(
            journal_id=str(acao.id),
            expira_em=journal.expira_em(acao, configuracoes),
        )

    # RN-111 — levar a **última** dívida de alguém deixaria a pessoa sem dívida nenhuma: fora
    # da lista, fora dos quitados, e sem caminho para ser removida, já que o único jeito de
    # apagar uma pessoa é apagar a última dívida dela. Ela vai junto, como já vai ali.
    if mudou_de_pessoa:
        origem = await repositorio.carregar_devedor(sessao, usuario_id, devedor_antes)
        if not origem.dividas:
            # RN-196 — sair da lista assim também acaba o acompanhamento, com a faixa de `50g`.
            await acompanhamento.antes_de_apagar_devedor(
                sessao,
                usuario_id,
                await repositorio.buscar_linha_do_devedor(sessao, usuario_id, devedor_antes),
            )
            await sessao.execute(delete(tabelas.Devedor).where(tabelas.Devedor.id == devedor_antes))
            await sessao.flush()

    devedor = await repositorio.carregar_devedor(sessao, usuario_id, linha.devedor_id)
    return esquemas.DividaEditada(
        devedor=apresentacao.detalhe_do_devedor(devedor, hoje), desfazer=desfazer
    )


def _mudanca(
    pedido: esquemas.PedidoDeEdicaoDePagamentoNaDivida | None,
) -> tuple[uuid.UUID, int] | None:
    """Qual pagamento muda de valor, e para quanto. Nulo quando nenhum muda."""
    if pedido is None or pedido.valor_centavos is None:
        return None
    dinheiro.exigir_valor_valido(pedido.valor_centavos)
    return (pedido.id, pedido.valor_centavos)


async def _linha_do_pagamento_da_divida(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    divida: tabelas.Divida,
    pedido: esquemas.PedidoDeEdicaoDePagamentoNaDivida,
) -> tabelas.Pagamento:
    """A linha do pagamento que `11d` mostra — e só ela (RN-113)."""
    linha = await repositorio.buscar_linha_do_pagamento(sessao, usuario_id, pedido.id)
    if linha.divida_id != divida.id:
        # O pagamento é de outra dívida: aceitar seria deixar `11d` mexer no que ela não mostra.
        raise NaoEncontrado
    return linha


async def renomear_devedor(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    devedor_id: uuid.UUID,
    pedido: esquemas.PedidoDeRenomeacao,
    relogio: Relogio,
) -> esquemas.DetalheDoDevedor:
    """`4e` — RN-112: o nome corrigido vale para todas as dívidas dela, de uma vez.

    Renomear para um nome que já é de outra pessoa é recusado, e não fundido: juntar duas
    pessoas apagaria a fronteira entre duas histórias de dívida sem ninguém pedir.
    """
    nome = validacoes.exigir_nome(pedido.nome, "nome", "Digite o nome da pessoa")
    linha = await repositorio.buscar_linha_do_devedor(sessao, usuario_id, devedor_id, travar=True)

    normalizado = validacoes.normalizar_nome_para_comparacao(nome)
    if normalizado != linha.nome_normalizado:
        ja_existe = await repositorio.buscar_devedor_por_nome(sessao, usuario_id, nome)
        if ja_existe is not None:
            raise ErroDeRegra("RN-112", f"Você já tem uma pessoa chamada {nome}", "nome")

    linha.nome = nome
    linha.nome_normalizado = normalizado
    await sessao.flush()

    devedor = await repositorio.carregar_devedor(sessao, usuario_id, devedor_id)
    return apresentacao.detalhe_do_devedor(devedor, relogio.hoje())


async def editar_pagamento(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    pagamento_id: uuid.UUID,
    pedido: esquemas.PedidoDeEdicaoDePagamento,
    relogio: Relogio,
) -> esquemas.DetalheDoDevedor:
    """`11d` — RN-113: a linha do pagamento, corrigida onde ela está.

    O valor novo é conferido contra o que a dívida comporta **sem** este pagamento: senão
    aumentar de R$ 30 para R$ 40 seria recusado por causa dos próprios R$ 30 já contados.
    """
    hoje = relogio.hoje()
    linha = await repositorio.buscar_linha_do_pagamento(sessao, usuario_id, pagamento_id)
    da_divida = await repositorio.buscar_linha_da_divida(sessao, usuario_id, linha.divida_id)
    await repositorio.buscar_linha_do_devedor(sessao, usuario_id, da_divida.devedor_id, travar=True)
    divida = await repositorio.carregar_divida(sessao, usuario_id, linha.divida_id)

    valor = linha.valor_centavos if pedido.valor_centavos is None else pedido.valor_centavos
    pago_em = pedido.pago_em or linha.pago_em
    validacoes.exigir_novo_valor_do_pagamento(divida, linha.id, valor)
    validacoes.exigir_data_de_pagamento(pago_em, divida, hoje)

    if (valor, pago_em) != (linha.valor_centavos, linha.pago_em):
        await journal.encerrar_por_pagamento(sessao, usuario_id, linha.id, relogio.agora())
    linha.valor_centavos = valor
    linha.pago_em = pago_em
    await sessao.flush()

    devedor = await repositorio.carregar_devedor(sessao, usuario_id, da_divida.devedor_id)
    return apresentacao.detalhe_do_devedor(devedor, hoje)


async def apagar_pagamento(
    sessao: AsyncSession, usuario_id: uuid.UUID, pagamento_id: uuid.UUID, relogio: Relogio
) -> esquemas.DetalheDoDevedor:
    """`11d` — RN-114: "Remover" tira a linha do histórico, sem volta.

    É diferente de desfazer (RN-032), que marca e mantém: aqui a pessoa está dizendo que o
    pagamento nunca existiu, e um registro errado no histórico é pior que um a menos.
    """
    linha = await repositorio.buscar_linha_do_pagamento(sessao, usuario_id, pagamento_id)
    da_divida = await repositorio.buscar_linha_da_divida(sessao, usuario_id, linha.divida_id)
    await repositorio.buscar_linha_do_devedor(sessao, usuario_id, da_divida.devedor_id, travar=True)

    # RN-200 — sem o pagamento, o desfazer dele não tem o que desfazer: respondia 204 sem mudar
    # nada, e o app dizia "Pagamento desfeito".
    await journal.encerrar_por_pagamento(sessao, usuario_id, linha.id, relogio.agora())
    await sessao.execute(delete(tabelas.Pagamento).where(tabelas.Pagamento.id == linha.id))
    await sessao.flush()

    devedor = await repositorio.carregar_devedor(sessao, usuario_id, da_divida.devedor_id)
    return apresentacao.detalhe_do_devedor(devedor, relogio.hoje())


async def apagar_divida(sessao: AsyncSession, usuario_id: uuid.UUID, divida_id: uuid.UUID) -> None:
    """RN-123 — sem volta; a confirmação de `4c` acontece no app antes de chegar aqui."""
    linha = await repositorio.buscar_linha_da_divida(sessao, usuario_id, divida_id)
    # RN-200 — o desfazer de um pagamento dela (o "Desfazer" do Téo dura 5 minutos) responderia
    # 204 sem mudar nada, e o app diria que desfez.
    await journal.encerrar_por_pagamentos(
        sessao, usuario_id, await _pagamentos_de(sessao, tabelas.Divida.id == linha.id)
    )
    await sessao.execute(delete(tabelas.Divida).where(tabelas.Divida.id == linha.id))
    await sessao.flush()


async def _pagamentos_de(sessao: AsyncSession, filtro: ColumnElement[bool]) -> list[uuid.UUID]:
    """Os ids dos pagamentos das dívidas que o filtro escolhe."""
    return list(
        await sessao.scalars(
            select(tabelas.Pagamento.id)
            .join(tabelas.Divida, tabelas.Divida.id == tabelas.Pagamento.divida_id)
            .where(filtro)
        )
    )


async def apagar_devedor(
    sessao: AsyncSession, usuario_id: uuid.UUID, devedor_id: uuid.UUID
) -> None:
    """Apaga a pessoa e tudo dela. RN-123."""
    linha = await repositorio.buscar_linha_do_devedor(sessao, usuario_id, devedor_id)
    # RN-196 — quem acompanhava fica sabendo, se esta era a última pessoa ligada a ele.
    await acompanhamento.antes_de_apagar_devedor(sessao, usuario_id, linha)
    await journal.encerrar_por_pagamentos(
        sessao, usuario_id, await _pagamentos_de(sessao, tabelas.Divida.devedor_id == linha.id)
    )
    await sessao.execute(delete(tabelas.Devedor).where(tabelas.Devedor.id == linha.id))
    await sessao.flush()


def _parcelas(
    devedor: modelos.Devedor, pedido: esquemas.PedidoDePagamento
) -> tuple[rateio.ParcelaDoRateio, ...]:
    """RN-080 a RN-085 — padrão "mais antiga primeiro", ou a dívida escolhida em `7c`."""
    if pedido.divida_id is None:
        return rateio.ratear(devedor, pedido.valor_centavos)

    escolhida = next(
        (d for d in devedor.dividas_abertas() if str(d.identificador) == pedido.divida_id),
        None,
    )
    if escolhida is None:
        raise ErroDeRegra("RN-085", "Essa dívida não está em aberto", "divida_id")
    return rateio.ratear_em_divida(escolhida, pedido.valor_centavos)


async def registrar_pagamento(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    devedor_id: uuid.UUID,
    pedido: esquemas.PedidoDePagamento,
    relogio: Relogio,
    configuracoes: Configuracoes,
    origem: str = "manual",
) -> esquemas.PagamentoRegistrado:
    """`1i` e `7c` — registra e devolve a ação desfazível (RN-120).

    A leitura trava a linha do devedor: o rateio decide a partir do saldo, e dois pagamentos
    simultâneos sem trava somariam mais do que a dívida (RN-041).
    """
    hoje = relogio.hoje()
    devedor = await repositorio.carregar_devedor(sessao, usuario_id, devedor_id, travar=True)
    aberto_antes = devedor.total_aberto
    parcelas = _parcelas(devedor, pedido)

    por_id = {d.identificador: d for d in devedor.dividas}
    criados: list[str] = []
    # Um instante só para todas as parcelas: elas são **um** pagamento, e o extrato do Resumo
    # (`45a`) as reconhece como um pelo instante em comum.
    agora = relogio.agora()
    for parcela in parcelas:
        validacoes.exigir_data_de_pagamento(pedido.pago_em, por_id[parcela.divida_id], hoje)
        pagamento = tabelas.Pagamento(
            id=uuid.uuid4(),
            divida_id=parcela.divida_id,
            valor_centavos=parcela.valor_centavos,
            pago_em=pedido.pago_em,
            criado_em=agora,
            origem=origem,
        )
        sessao.add(pagamento)
        criados.append(str(pagamento.id))
    await sessao.flush()

    acao = await journal.registrar(
        sessao,
        usuario_id,
        journal.TipoDeAcao.PAGAMENTO,
        {"pagamentos": criados},
        relogio.agora(),
    )

    atualizado = await repositorio.carregar_devedor(sessao, usuario_id, devedor_id)
    encerrado = aberto_antes - atualizado.total_aberto
    return esquemas.PagamentoRegistrado(
        devedor=apresentacao.detalhe_do_devedor(atualizado, hoje),
        quitou=atualizado.quitado,
        quitado_centavos=encerrado,
        quitado_formatado=dinheiro.formatar_reais(encerrado),
        desfazer=esquemas.AcaoDesfazivel(
            journal_id=str(acao.id),
            expira_em=journal.expira_em(acao, configuracoes),
        ),
    )


async def quitar(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    devedor_id: uuid.UUID,
    divida_id: uuid.UUID | None,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> esquemas.PagamentoRegistrado:
    """RN-055 e RN-056.

    Encerra com o que já foi pago: cria um pagamento de ajuste no valor exato do saldo. Sem esse
    ajuste, `total_pago + saldo == valor` deixaria de valer e o histórico não explicaria o
    encerramento. `divida_id` nulo é o "Marcar tudo como quitado" de `7b`, numa transação só.
    """
    hoje = relogio.hoje()
    devedor = await repositorio.carregar_devedor(sessao, usuario_id, devedor_id, travar=True)
    aberto_antes = devedor.total_aberto

    alvos = devedor.dividas_abertas()
    if divida_id is not None:
        alvos = tuple(d for d in alvos if d.identificador == divida_id)
        if not alvos:
            raise ErroDeRegra("RN-055", "Essa dívida já está quitada", "divida_id")
    if not alvos:
        raise ErroDeRegra("RN-055", "Não há nada em aberto para quitar", "divida_id")

    criados: list[str] = []
    for divida in alvos:
        pagamento = tabelas.Pagamento(
            id=uuid.uuid4(),
            divida_id=divida.identificador,
            valor_centavos=divida.valor_para_quitar,
            pago_em=hoje,
            criado_em=relogio.agora(),
        )
        sessao.add(pagamento)
        criados.append(str(pagamento.id))
    await sessao.flush()

    acao = await journal.registrar(
        sessao,
        usuario_id,
        journal.TipoDeAcao.QUITACAO,
        # `52l` — o resultado da ação vai junto: quantas ela deixou em aberto.
        {"pagamentos": criados, "abertas_depois": len(devedor.dividas_abertas()) - len(alvos)},
        relogio.agora(),
    )

    atualizado = await repositorio.carregar_devedor(sessao, usuario_id, devedor_id)
    encerrado = aberto_antes - atualizado.total_aberto
    return esquemas.PagamentoRegistrado(
        devedor=apresentacao.detalhe_do_devedor(atualizado, hoje),
        quitou=True,
        quitado_centavos=encerrado,
        quitado_formatado=dinheiro.formatar_reais(encerrado),
        desfazer=esquemas.AcaoDesfazivel(
            journal_id=str(acao.id),
            expira_em=journal.expira_em(acao, configuracoes),
        ),
    )
