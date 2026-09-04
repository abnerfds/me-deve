"""Assinatura Me Deve Pro (RN-140 a RN-143).

O app manda o token que o Google Play devolveu na compra; quem confere é aqui. `pro_ate` guarda
o fim do período pago, e é ele que decide o que a pessoa vê — cancelar no Play não corta nada
antes da hora (RN-142).
"""

from __future__ import annotations

import uuid
from datetime import datetime

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio.erros import ErroDeRegra, ServicoIndisponivel
from app.dominio.relogio import Relogio
from app.esquemas import assinatura as esquemas
from app.esquemas import autenticacao as esquemas_conta
from app.infra import tabelas
from app.infra.play import CompraInvalida, PlayIndisponivel, VerificadorDePlay
from app.servicos import autenticacao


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


async def validar(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: esquemas.PedidoDeCompra,
    relogio: Relogio,
    verificador: VerificadorDePlay,
) -> esquemas_conta.Perfil:
    """RN-140 — o cliente nunca decide se é Pro; o Google responde e o servidor grava."""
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

    agora = relogio.agora()
    existente = await _assinatura_do_token(sessao, usuario, pedido.token_de_compra)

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
    existente.expira_em = compra.expira_em
    existente.em_carencia = compra.em_carencia

    # RN-141 e RN-142 — `pro_ate` é o fim do período já pago, cancelada ou não. Nunca anda para
    # trás: com dois produtos vivos, validar o mais curto depois do mais longo tiraria dias já
    # pagos por causa da ordem em que as validações chegaram.
    atual = usuario.pro_ate
    usuario.pro_ate = compra.expira_em if atual is None else max(atual, compra.expira_em)
    await sessao.flush()

    return await autenticacao.perfil_da_conta(
        sessao,
        usuario,
        agora,
        em_carencia=compra.em_carencia,
        assinante_desde=existente.inicia_em,
    )
