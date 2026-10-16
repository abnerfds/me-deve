"""Assinatura Me Deve Pro (RN-140 a RN-143).

O app manda o token que o Google Play devolveu na compra; quem confere é aqui. `pro_ate` guarda
o fim do período pago, e é ele que decide o que a pessoa vê — cancelar no Play não corta nada
antes da hora (RN-142).
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timedelta

from sqlalchemy import or_, select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio.erros import ErroDeRegra, ServicoIndisponivel
from app.dominio.relogio import Relogio
from app.esquemas import assinatura as esquemas
from app.esquemas import autenticacao as esquemas_conta
from app.infra import tabelas
from app.infra.play import (
    CompraDoPlay,
    CompraEncerrada,
    CompraInvalida,
    PlayIndisponivel,
    VerificadorDePlay,
)
from app.servicos import autenticacao

_log = logging.getLogger(__name__)


async def assinatura_atual(
    sessao: AsyncSession, usuario_id: uuid.UUID
) -> tabelas.Assinatura | None:
    """A última assinatura registrada — é dela que sai o estado de carência de `12b`."""
    linha: tabelas.Assinatura | None = await sessao.scalar(
        select(tabelas.Assinatura)
        .where(tabelas.Assinatura.usuario_id == usuario_id)
        .order_by(tabelas.Assinatura.expira_em.desc())
        .limit(1)
    )
    return linha


async def estado(sessao: AsyncSession, usuario_id: uuid.UUID) -> tuple[bool, datetime | None]:
    """RN-143 e `12b` — se está em carência e desde quando a assinatura vale."""
    atual = await assinatura_atual(sessao, usuario_id)
    if atual is None:
        return False, None
    return atual.em_carencia, atual.inicia_em


async def _assinatura_do_token(
    sessao: AsyncSession, usuario: tabelas.Usuario, token: str
) -> tabelas.Assinatura | None:
    """A assinatura desse token — e a recusa quando ela é de outra conta (RN-140).

    A conferência mora aqui porque acontece **duas vezes**: antes de tentar inserir e depois de
    perder a corrida do índice único. Só na primeira, o perdedor escrevia por cima da linha
    alheia.
    """
    linha = await sessao.scalar(
        select(tabelas.Assinatura).where(tabelas.Assinatura.token_de_compra == token)
    )
    if linha is not None and linha.usuario_id != usuario.id:
        raise ErroDeRegra(
            "RN-140",
            "Essa compra já está ligada a outra conta.",
            "token_de_compra",
        )
    return linha


#: De quanto em quanto tempo, no máximo, o servidor pergunta de novo por uma assinatura.
RECONFERENCIA = timedelta(minutes=15)
#: Na primeira hora depois do vencimento, a pergunta é a cada minuto: o Google renova no
#: vencimento, mas leva alguns minutos para devolver a data nova — e com o freio de 15 minutos,
#: quem abrisse o app nessa janela ficava sem o Pro que acabou de pagar.
RECONFERENCIA_NA_VIRADA = timedelta(minutes=1)
VIRADA = timedelta(hours=1)


def _aplicar(
    usuario: tabelas.Usuario,
    assinatura: tabelas.Assinatura,
    compra: CompraDoPlay,
    agora: datetime,
) -> None:
    """O que o Google respondeu passa a valer — na validação e na reconferência."""
    assinatura.expira_em = compra.expira_em
    assinatura.em_carencia = compra.em_carencia
    assinatura.conferida_em = agora
    assinatura.encerrada = False

    # RN-141 e RN-142 — `pro_ate` é o fim do período já pago, cancelada ou não. Nunca anda para
    # trás: com dois produtos vivos, validar o mais curto depois do mais longo tiraria dias já
    # pagos por causa da ordem em que as validações chegaram.
    atual = usuario.pro_ate
    usuario.pro_ate = compra.expira_em if atual is None else max(atual, compra.expira_em)


async def renovar_se_vencida(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    agora: datetime,
    verificador: VerificadorDePlay,
) -> bool:
    """RN-141 e RN-143 — o Google renovou, ou recuperou a cobrança? Devolve se escreveu algo.

    `pro_ate` só sabia do período validado na compra. Sem perguntar de novo, quem pagava o
    segundo mês perdia o Pro na virada; e quem acertava o cartão durante a carência continuava
    com a faixa âmbar até o fim dela.

    Pergunta só quando precisa: período vencido ou em carência, compra não encerrada, e o freio
    da janela. Quem nunca assinou não custa nada. A vez de perguntar é **reservada** num `UPDATE`
    atômico e commitada antes do HTTP: das N requisições que o app dispara ao abrir, uma só fala
    com o Google — e nenhuma conexão do banco fica presa esperando por ele.
    # ponytail: reconferência sob demanda; o RTDN do Play (Pub/Sub) a substitui e trata reembolso.
    """
    if usuario.pro_ate is None:
        return False
    atual = await assinatura_atual(sessao, usuario.id)
    if atual is None or atual.encerrada:
        return False
    vencida = usuario.pro_ate <= agora
    if not (vencida or atual.em_carencia):
        return False

    na_virada = vencida and agora - usuario.pro_ate < VIRADA
    freio = RECONFERENCIA_NA_VIRADA if na_virada else RECONFERENCIA
    reservada = await sessao.scalar(
        update(tabelas.Assinatura)
        .where(
            tabelas.Assinatura.id == atual.id,
            or_(
                tabelas.Assinatura.conferida_em.is_(None),
                tabelas.Assinatura.conferida_em <= agora - freio,
            ),
        )
        .values(conferida_em=agora)
        .returning(tabelas.Assinatura.id)
    )
    # O commit fecha a transação e devolve a conexão antes de falar com o Google.
    await sessao.commit()
    if reservada is None:
        return False

    try:
        compra = await verificador.consultar(atual.token_de_compra)
    except CompraEncerrada:
        atual.encerrada = True
    except (CompraInvalida, PlayIndisponivel):
        pass
    except Exception:
        # Credencial colada errada, resposta que não é JSON: a reconferência não pode derrubar
        # todas as rotas de quem já assinou. Fica no log, e o freio segura a próxima tentativa.
        _log.exception("reconferência da assinatura %s falhou", atual.id)
    else:
        _aplicar(usuario, atual, compra, agora)
    await sessao.flush()
    return True


async def validar(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: esquemas.PedidoDeCompra,
    relogio: Relogio,
    verificador: VerificadorDePlay,
) -> esquemas_conta.Perfil:
    """RN-140 — o cliente nunca decide se é Pro; o Google responde e o servidor grava."""
    # O dono é conferido antes de perguntar ao Google: a conta Google do aparelho pode assinar
    # para outra conta do Me Deve, e a restauração de cada abertura não pode virar uma chamada
    # ao Google só para ouvir a mesma recusa.
    existente = await _assinatura_do_token(sessao, usuario, pedido.token_de_compra)
    try:
        compra = await verificador.consultar(pedido.token_de_compra)
    except CompraInvalida as erro:
        raise ErroDeRegra(
            "RN-140",
            "Não conseguimos confirmar essa compra no Google Play.",
            "token_de_compra",
        ) from erro
    except PlayIndisponivel as erro:
        # Nada é revogado quando o Google não responde: a assinatura que já existe segue valendo.
        raise ServicoIndisponivel from erro

    if compra.conta is not None and compra.conta != str(usuario.id):
        # `campo="conta"`, e não o token: a compra é válida, só não é desta conta. O app usa a
        # diferença para **não** confirmá-la ao Play — confirmada, quem pagou perderia o
        # reembolso automático se não voltasse a entrar com a própria conta em três dias.
        raise ErroDeRegra(
            "RN-140",
            "Essa compra foi feita por outra conta do Me Deve.",
            "conta",
        )

    agora = relogio.agora()

    if existente is None:
        # Ler e inserir em passos separados numa coluna `UNIQUE` é corrida: o app revalida a
        # compra a cada abertura da tela do plano, e duas validações simultâneas do mesmo token
        # faziam a segunda estourar `IntegrityError` — 500 em quem acabou de pagar. O mesmo
        # `on_conflict` que o contador do Téo usa; depois a linha é relida e atualizada.
        await sessao.execute(
            insert(tabelas.Assinatura)
            .values(
                id=uuid.uuid4(),
                usuario_id=usuario.id,
                token_de_compra=pedido.token_de_compra,
                produto=compra.produto or pedido.produto,
                inicia_em=agora,
                expira_em=compra.expira_em,
                em_carencia=compra.em_carencia,
                criado_em=agora,
            )
            .on_conflict_do_nothing(index_elements=[tabelas.Assinatura.token_de_compra])
        )
        await sessao.flush()
        # A releitura confere o dono de novo. Quem perde a corrida do índice único encontra aqui
        # a linha da **outra** conta: seguir daqui escreveria por cima dela, e a mesma compra
        # daria Pro a duas pessoas — com a segunda invisível para RN-142 e RN-143, porque
        # `assinatura_atual` já seria da primeira.
        existente = await _assinatura_do_token(sessao, usuario, pedido.token_de_compra)
        assert existente is not None

    existente.produto = compra.produto or pedido.produto
    _aplicar(usuario, existente, compra, agora)
    await sessao.flush()

    return await autenticacao.perfil_da_conta(
        sessao,
        usuario,
        agora,
        em_carencia=compra.em_carencia,
        assinante_desde=existente.inicia_em,
    )
