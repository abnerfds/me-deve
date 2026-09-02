"""Ponte entre as linhas do Postgres e os modelos do domínio.

Toda consulta aqui é filtrada pelo dono. Não existe função que carregue um recurso "por id" sem
o `usuario_id` junto — é assim que RN-091 deixa de depender de alguém lembrar de checar.
"""

from __future__ import annotations

import re
import unicodedata
import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio import modelos, validacoes
from app.dominio.erros import NaoEncontrado
from app.infra import tabelas

#: Relê do banco em vez de devolver o que já está no identity map da sessão.
#: Sem isto, uma leitura logo depois de inserir uma dívida devolveria a coleção antiga do
#: devedor — o total da tela ficaria defasado dentro da mesma requisição.
_SEMPRE_FRESCO = {"populate_existing": True}


def _para_pagamento(linha: tabelas.Pagamento) -> modelos.Pagamento:
    return modelos.Pagamento(
        identificador=linha.id,
        valor_centavos=linha.valor_centavos,
        pago_em=linha.pago_em,
        criado_em=linha.criado_em,
        desfeito_em=linha.desfeito_em,
        origem=linha.origem,
    )


def _para_divida(linha: tabelas.Divida) -> modelos.Divida:
    return modelos.Divida(
        identificador=linha.id,
        valor_centavos=linha.valor_centavos,
        emprestado_em=linha.emprestado_em,
        vence_em=linha.vence_em,
        descricao=linha.descricao,
        criada_em=linha.criada_em,
        pagamentos=tuple(
            _para_pagamento(p) for p in sorted(linha.pagamentos, key=lambda p: (p.pago_em, p.id))
        ),
    )


def para_devedor(linha: tabelas.Devedor) -> modelos.Devedor:
    """Converte uma linha (com dívidas e pagamentos já carregados) no modelo do domínio."""
    return modelos.Devedor(
        identificador=linha.id,
        nome=linha.nome,
        criado_em=linha.criado_em,
        dividas=tuple(
            _para_divida(d)
            for d in sorted(linha.dividas, key=lambda d: (d.emprestado_em, d.criada_em, d.id))
        ),
    )


async def carregar_devedores(
    sessao: AsyncSession, usuario_id: uuid.UUID
) -> tuple[modelos.Devedor, ...]:
    """Todos os devedores do usuário, com dívidas e pagamentos.

    Carregar tudo é deliberado: um usuário tem dezenas de devedores, não milhões, e assim a
    ordenação de RN-071 — que depende de estado derivado — fica no domínio, testável sem banco.
    """
    consulta = (
        select(tabelas.Devedor)
        .where(tabelas.Devedor.usuario_id == usuario_id)
        .execution_options(**_SEMPRE_FRESCO)
    )
    linhas = (await sessao.scalars(consulta)).unique().all()
    return tuple(para_devedor(linha) for linha in linhas)


async def buscar_linha_do_devedor(
    sessao: AsyncSession, usuario_id: uuid.UUID, devedor_id: uuid.UUID, *, travar: bool = False
) -> tabelas.Devedor:
    """RN-091 — o filtro por dono faz parte da consulta; ausente vira `NaoEncontrado` (404).

    `travar` segura a linha do devedor até o fim da transação. Toda escrita que decide a partir
    do saldo — pagamento e quitação — passa por aqui travando: sem isso, duas requisições
    simultâneas leem o mesmo saldo, cada uma grava o valor inteiro, e a soma dos pagamentos
    ultrapassa a dívida. O invariante de RN-041 é conferido na leitura, então o devedor ficaria
    ilegível para sempre — 422 em toda tela — sem caminho de conserto pelo app.
    """
    consulta = select(tabelas.Devedor).where(
        tabelas.Devedor.id == devedor_id, tabelas.Devedor.usuario_id == usuario_id
    )
    if travar:
        # `of` limita o lock à linha do devedor: as dívidas e os pagamentos vêm por relação, e
        # travar tudo travaria também linhas que outra transação só quer ler.
        consulta = consulta.with_for_update(of=tabelas.Devedor)
    linha = (
        (await sessao.scalars(consulta.execution_options(**_SEMPRE_FRESCO))).unique().one_or_none()
    )
    if linha is None:
        raise NaoEncontrado
    return linha


async def carregar_devedor(
    sessao: AsyncSession, usuario_id: uuid.UUID, devedor_id: uuid.UUID, *, travar: bool = False
) -> modelos.Devedor:
    return para_devedor(
        await buscar_linha_do_devedor(sessao, usuario_id, devedor_id, travar=travar)
    )


async def buscar_linha_da_divida(
    sessao: AsyncSession, usuario_id: uuid.UUID, divida_id: uuid.UUID
) -> tabelas.Divida:
    """RN-090 — a posse é provada pela cadeia dívida → devedor → usuário."""
    consulta = (
        select(tabelas.Divida)
        .join(tabelas.Devedor, tabelas.Divida.devedor_id == tabelas.Devedor.id)
        .where(tabelas.Divida.id == divida_id, tabelas.Devedor.usuario_id == usuario_id)
        .execution_options(**_SEMPRE_FRESCO)
    )
    linha = (await sessao.scalars(consulta)).unique().one_or_none()
    if linha is None:
        raise NaoEncontrado
    return linha


async def carregar_divida(
    sessao: AsyncSession, usuario_id: uuid.UUID, divida_id: uuid.UUID
) -> modelos.Divida:
    return _para_divida(await buscar_linha_da_divida(sessao, usuario_id, divida_id))


async def buscar_linha_do_pagamento(
    sessao: AsyncSession, usuario_id: uuid.UUID, pagamento_id: uuid.UUID
) -> tabelas.Pagamento:
    """RN-090 — a posse é provada pela cadeia pagamento → dívida → devedor → usuário."""
    consulta = (
        select(tabelas.Pagamento)
        .join(tabelas.Divida, tabelas.Pagamento.divida_id == tabelas.Divida.id)
        .join(tabelas.Devedor, tabelas.Divida.devedor_id == tabelas.Devedor.id)
        .where(tabelas.Pagamento.id == pagamento_id, tabelas.Devedor.usuario_id == usuario_id)
        .execution_options(**_SEMPRE_FRESCO)
    )
    linha = (await sessao.scalars(consulta)).unique().one_or_none()
    if linha is None:
        raise NaoEncontrado
    return linha


async def procurar_devedores(
    sessao: AsyncSession, usuario_id: uuid.UUID, termo: str
) -> list[tabelas.Devedor]:
    """Quem a pessoa quis dizer, falando como se fala (RN-170).

    A busca exata logo abaixo existe para **não duplicar** devedor na criação, e para isso ela
    tem que ser exata. Para o Téo, ela é errada: ninguém fala "Ti Clemilton", fala "meu tio
    clemilton"; ninguém fala "Tia Joelma", fala "a Joelma". As duas perguntas voltaram com "não
    encontrei ninguém com esse nome" enquanto as duas pessoas estavam lá.

    Aqui o casamento é por palavra, ignorando acento: um nome é candidato quando compartilha ao
    menos uma palavra de três letras com o que foi dito, e vence quem compartilha mais. Empate no
    topo devolve todos — quem decide é a pessoa, com o Téo perguntando qual.
    """
    palavras = _palavras(termo)
    if not palavras:
        return []

    linhas = (
        (
            await sessao.scalars(
                select(tabelas.Devedor)
                .where(tabelas.Devedor.usuario_id == usuario_id)
                .execution_options(**_SEMPRE_FRESCO)
            )
        )
        .unique()
        .all()
    )

    pontuados: list[tuple[int, tabelas.Devedor]] = []
    for linha in linhas:
        do_nome = _palavras(linha.nome)
        pontos = len(palavras & do_nome)
        # Um nome inteiro dito de uma vez ("tia joelma") vale mais que uma palavra solta.
        if pontos:
            pontuados.append((pontos, linha))

    if not pontuados:
        return []
    melhor = max(pontos for pontos, _ in pontuados)
    return [linha for pontos, linha in pontuados if pontos == melhor]


def _palavras(texto: str) -> frozenset[str]:
    """As palavras de três letras ou mais, sem acento e em minúsculas.

    Três letras porque é o que separa nome de conectivo: "de", "da", "do" e "e" aparecem em
    qualquer frase e casariam com qualquer pessoa.
    """
    sem_acento = unicodedata.normalize("NFKD", texto.casefold())
    limpo = "".join(c for c in sem_acento if not unicodedata.combining(c))
    return frozenset(p for p in re.split(r"[^a-z0-9]+", limpo) if len(p) >= 3)


async def buscar_devedor_por_nome(
    sessao: AsyncSession, usuario_id: uuid.UUID, nome: str
) -> tabelas.Devedor | None:
    """RN-011 — comparação sem diferenciar maiúsculas, para `7a` reconhecer quem já deve.

    A comparação é contra a coluna já normalizada — a mesma que o índice único usa —, então o
    que o Python considera a mesma pessoa é exatamente o que o banco recusa duplicar.
    """
    consulta = (
        select(tabelas.Devedor)
        .where(
            tabelas.Devedor.usuario_id == usuario_id,
            tabelas.Devedor.nome_normalizado == validacoes.normalizar_nome_para_comparacao(nome),
        )
        .execution_options(**_SEMPRE_FRESCO)
    )
    return (await sessao.scalars(consulta)).unique().one_or_none()
