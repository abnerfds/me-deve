"""Desfazer — RN-120 a RN-123.

Ação reversível executa direto e fica desfazível por 5 minutos; o app desenha o "Desfazer" na
conversa do Téo (`3b`, `4c`) e no toast. Apagar dívida e excluir conta não passam por aqui: têm
a confirmação destrutiva que nomeia a perda.
"""

from __future__ import annotations

import uuid
from collections.abc import Sequence
from datetime import date, datetime, timedelta
from enum import StrEnum
from typing import Any, NamedTuple

from sqlalchemy import func, select, update
from sqlalchemy.dialects import postgresql
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio.erros import ErroDeRegra, ForaDoPrazo, NaoEncontrado
from app.infra import tabelas


class TipoDeAcao(StrEnum):
    """O que pode ser desfeito. Cada tipo sabe reverter a si mesmo."""

    PAGAMENTO = "pagamento"
    QUITACAO = "quitacao"
    VENCIMENTO = "vencimento"
    LEMBRETE = "lembrete"


async def registrar(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    tipo: TipoDeAcao,
    payload: dict[str, Any],
    agora: datetime,
) -> tabelas.JournalAcao:
    """Grava o que é preciso para reverter (RN-121)."""
    acao = tabelas.JournalAcao(
        id=uuid.uuid4(),
        usuario_id=usuario_id,
        tipo=tipo.value,
        payload_reversao=payload,
        criado_em=agora,
    )
    sessao.add(acao)
    await sessao.flush()
    return acao


def expira_em(acao: tabelas.JournalAcao, configuracoes: Configuracoes) -> datetime:
    return acao.criado_em + timedelta(minutes=configuracoes.minutos_para_desfazer)


async def desfaziveis_por_pagamento(
    sessao: AsyncSession, usuario_id: uuid.UUID, agora: datetime, configuracoes: Configuracoes
) -> dict[str, tuple[uuid.UUID, datetime]]:
    """`52c` — cada pagamento que ainda pode ser desfeito, com o journal e o fim da janela.

    Só pagamento: a quitação se desfaz inteira pelo cartão do detalhe (RN-201). Um pagamento
    rateado entre duas dívidas (RN-082) aparece nas duas linhas com o mesmo journal, e desfazer
    por qualquer uma desfaz o pagamento inteiro.
    """
    janela = timedelta(minutes=configuracoes.minutos_para_desfazer)
    acoes = await sessao.scalars(
        select(tabelas.JournalAcao).where(
            tabelas.JournalAcao.usuario_id == usuario_id,
            tabelas.JournalAcao.tipo == TipoDeAcao.PAGAMENTO.value,
            tabelas.JournalAcao.revertido_em.is_(None),
            tabelas.JournalAcao.encerrado_em.is_(None),
            tabelas.JournalAcao.criado_em >= agora - janela,
        )
    )
    desfaziveis: dict[str, tuple[uuid.UUID, datetime]] = {}
    for acao in acoes:
        pagamentos: list[str] = acao.payload_reversao["pagamentos"]  # type: ignore[assignment]
        for pagamento in pagamentos:
            desfaziveis[str(pagamento)] = (acao.id, expira_em(acao, configuracoes))
    return desfaziveis


class QuitacaoNoJournal(NamedTuple):
    """Uma quitação que ainda pode ser desfeita, como o journal a guardou."""

    journal_id: uuid.UUID
    expira_em: datetime
    pagamentos: list[str]
    #: `52l` — quantas dívidas a ação deixou em aberto. O texto do cartão sai daqui, e não da
    #: contagem de agora: uma dívida anotada depois faria o cartão dizer "continua em aberto"
    #: de algo que nem existia. Nulo nas quitações de antes de o número ser guardado.
    abertas_depois: int | None


async def quitacoes_desfaziveis(
    sessao: AsyncSession, usuario_id: uuid.UUID, agora: datetime, configuracoes: Configuracoes
) -> list[QuitacaoNoJournal]:
    """`52h` — as quitações que ainda podem ser desfeitas: journal, fim da janela e pagamentos.

    Da mais nova para a mais antiga.
    """
    janela = timedelta(minutes=configuracoes.minutos_para_desfazer)
    acoes = await sessao.scalars(
        select(tabelas.JournalAcao)
        .where(
            tabelas.JournalAcao.usuario_id == usuario_id,
            tabelas.JournalAcao.tipo == TipoDeAcao.QUITACAO.value,
            tabelas.JournalAcao.revertido_em.is_(None),
            tabelas.JournalAcao.encerrado_em.is_(None),
            tabelas.JournalAcao.criado_em >= agora - janela,
        )
        .order_by(tabelas.JournalAcao.criado_em.desc())
    )
    desfaziveis: list[QuitacaoNoJournal] = []
    for acao in acoes:
        pagamentos: list[str] = acao.payload_reversao["pagamentos"]  # type: ignore[assignment]
        abertas: int | None = acao.payload_reversao.get("abertas_depois")  # type: ignore[assignment]
        desfaziveis.append(
            QuitacaoNoJournal(acao.id, expira_em(acao, configuracoes), pagamentos, abertas)
        )
    return desfaziveis


async def pagamentos_de_quitacao(sessao: AsyncSession, usuario_id: uuid.UUID) -> frozenset[str]:
    """RN-201 — os pagamentos que uma quitação criou: "09/11 · quitação" no histórico.

    Lidos do journal, que guarda os ids e nunca é apagado: vale também para as quitações de
    antes desta marca existir, sem migração que reescreva dado.
    """
    payloads = await sessao.scalars(
        select(tabelas.JournalAcao.payload_reversao).where(
            tabelas.JournalAcao.usuario_id == usuario_id,
            tabelas.JournalAcao.tipo == TipoDeAcao.QUITACAO.value,
        )
    )
    ids: set[str] = set()
    for payload in payloads:
        pagamentos: list[str] = payload["pagamentos"]  # type: ignore[assignment]
        ids.update(pagamentos)
    return frozenset(ids)


async def encerrar_por_pagamento(
    sessao: AsyncSession, usuario_id: uuid.UUID, pagamento_id: uuid.UUID, agora: datetime
) -> None:
    """RN-200 — o pagamento foi editado: o desfazer do registro dele (ou da quitação) acaba.

    Encerra o journal inteiro: um pagamento rateado (RN-082) não se desfaz pela metade.
    """
    await encerrar_por_pagamentos(sessao, usuario_id, [pagamento_id], agora)


async def encerrar_por_pagamentos(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    pagamentos: Sequence[uuid.UUID],
    agora: datetime | None = None,
) -> None:
    """RN-200 — encerra o desfazer de toda entrada que toca um destes pagamentos.

    Sem `agora`, o instante é o do banco: quem apaga a dívida ou a pessoa não tem relógio na
    mão, e o instante só marca que acabou.
    """
    if not pagamentos:
        return
    await sessao.execute(
        update(tabelas.JournalAcao)
        .where(
            tabelas.JournalAcao.usuario_id == usuario_id,
            tabelas.JournalAcao.tipo.in_([TipoDeAcao.PAGAMENTO.value, TipoDeAcao.QUITACAO.value]),
            tabelas.JournalAcao.revertido_em.is_(None),
            tabelas.JournalAcao.encerrado_em.is_(None),
            tabelas.JournalAcao.payload_reversao["pagamentos"].has_any(
                postgresql.array([str(p) for p in pagamentos])
            ),
        )
        .values(encerrado_em=agora if agora is not None else func.now())
    )


async def desfazer(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    journal_id: uuid.UUID,
    agora: datetime,
    configuracoes: Configuracoes,
) -> TipoDeAcao:
    """Reverte a ação. Fora da janela ou já revertida responde 410 (RN-121, RN-122).

    Idempotente por construção: a segunda chamada encontra `revertido_em` preenchido e recusa,
    em vez de reverter duas vezes.
    """
    consulta = select(tabelas.JournalAcao).where(
        tabelas.JournalAcao.id == journal_id,
        tabelas.JournalAcao.usuario_id == usuario_id,
    )
    acao = (await sessao.scalars(consulta)).one_or_none()
    if acao is None:
        raise NaoEncontrado
    tipo = TipoDeAcao(acao.tipo)
    if tipo in (TipoDeAcao.PAGAMENTO, TipoDeAcao.QUITACAO):
        # RN-200 — a mesma ordem de travas da edição: o devedor primeiro, depois a entrada.
        # Sem isto, um desfazer e uma edição simultâneos passavam os dois (o pagamento editado
        # saía desfeito, e o encerramento valia nada) ou se travavam um ao outro em deadlock.
        await _travar_devedores(sessao, usuario_id, acao.payload_reversao)
    # Relida travada: a entrada pode ter sido encerrada ou desfeita enquanto esperava.
    acao = (
        await sessao.scalars(consulta.with_for_update().execution_options(populate_existing=True))
    ).one()
    if (
        acao.revertido_em is not None
        or acao.encerrado_em is not None
        or agora > expira_em(acao, configuracoes)
    ):
        raise ForaDoPrazo

    if tipo in (TipoDeAcao.PAGAMENTO, TipoDeAcao.QUITACAO):
        await _reverter_pagamentos(sessao, acao.payload_reversao, agora)
    elif tipo is TipoDeAcao.VENCIMENTO:
        await _reverter_vencimento(sessao, acao.payload_reversao)
    else:
        await _reverter_lembrete(sessao, usuario_id, acao.payload_reversao)

    acao.revertido_em = agora
    await sessao.flush()
    return tipo


async def _travar_devedores(
    sessao: AsyncSession, usuario_id: uuid.UUID, payload: dict[str, Any]
) -> None:
    """Trava, em ordem de id, os devedores dos pagamentos da entrada (RN-082 pode ter dois)."""
    identificadores = [uuid.UUID(i) for i in payload["pagamentos"]]
    dos_pagamentos = (
        select(tabelas.Divida.devedor_id)
        .join(tabelas.Pagamento, tabelas.Pagamento.divida_id == tabelas.Divida.id)
        .where(tabelas.Pagamento.id.in_(identificadores))
    )
    await sessao.execute(
        select(tabelas.Devedor.id)
        .where(
            tabelas.Devedor.id.in_(dos_pagamentos),
            tabelas.Devedor.usuario_id == usuario_id,
        )
        .order_by(tabelas.Devedor.id)
        .with_for_update()
    )


async def _reverter_pagamentos(
    sessao: AsyncSession, payload: dict[str, Any], agora: datetime
) -> None:
    """RN-032 — o pagamento não é apagado; sai dos cálculos e fica no histórico."""
    identificadores = [uuid.UUID(i) for i in payload["pagamentos"]]
    await sessao.execute(
        update(tabelas.Pagamento)
        .where(tabelas.Pagamento.id.in_(identificadores))
        .values(desfeito_em=agora)
    )


async def _reverter_vencimento(sessao: AsyncSession, payload: dict[str, Any]) -> None:
    """Devolve a data de pagamento que estava lá antes — se ela ainda fizer sentido.

    Entre a mudança e o "Desfazer", a data de empréstimo pode ter mudado também: voltar um
    vencimento anterior a ela violaria RN-023 e o `CHECK` do banco, e o 500 derrubaria a
    transação inteira, deixando a ação pendurada e o toast oferecendo um desfazer que só dá
    erro. Nesse caso o certo é recusar com a mensagem da regra.
    """
    anterior = payload["vence_em_anterior"]
    volta = None if anterior is None else date.fromisoformat(str(anterior))
    divida_id = uuid.UUID(payload["divida_id"])

    emprestado_em = await sessao.scalar(
        select(tabelas.Divida.emprestado_em).where(tabelas.Divida.id == divida_id)
    )
    if volta is not None and emprestado_em is not None and volta < emprestado_em:
        raise ErroDeRegra(
            "RN-023",
            "A data de pagamento não pode ser antes do empréstimo",
            "vence_em",
        )

    await sessao.execute(
        update(tabelas.Divida).where(tabelas.Divida.id == divida_id).values(vence_em=volta)
    )


#: As únicas colunas que o desfazer de lembrete pode escrever.
#:
#: O nome vem do payload, e payload é dado — hoje só `atualizar_configuracoes` o escreve, mas uma
#: escrita montada com `**{nome_do_payload: valor}` sem lista fechada é uma porta aberta para
#: `pro_ate`, `email` ou `senha_hash` no dia em que qualquer outro caminho alimentar o journal.
_LEMBRETES_REVERSIVEIS = frozenset({"lembrete_atraso", "lembrete_diario"})


async def _reverter_lembrete(
    sessao: AsyncSession, usuario_id: uuid.UUID, payload: dict[str, Any]
) -> None:
    # O payload antigo trazia um campo só; o novo traz a lista do PATCH inteiro.
    campos: list[dict[str, Any]] = payload.get("campos") or [payload]
    valores = {
        str(item["campo"]): bool(item["valor_anterior"])
        for item in campos
        if str(item["campo"]) in _LEMBRETES_REVERSIVEIS
    }
    if not valores:  # pragma: no cover -- só alcançável por payload adulterado no banco
        return
    await sessao.execute(
        update(tabelas.Usuario).where(tabelas.Usuario.id == usuario_id).values(**valores)
    )
