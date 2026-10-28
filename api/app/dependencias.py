"""Dependências do FastAPI — sessão, relógio, configuração e usuário autenticado."""

from __future__ import annotations

import uuid
from collections.abc import AsyncIterator
from dataclasses import dataclass
from typing import Annotated

from fastapi import Depends, Header, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.configuracoes import Configuracoes, obter_configuracoes
from app.dominio.relogio import Relogio, RelogioDoSistema
from app.infra import seguranca, tabelas
from app.infra.email import Correio, obter_correio
from app.infra.play import VerificadorDePlay, obter_verificador
from app.infra.rtdn import ConferenteDeEmpurrao, ConferenteDoGoogle
from app.servicos import assinatura
from app.teo.provedor import ProvedorDeModelo, ProvedorGemini
from app.teo.provedor_claude import ProvedorClaude
from app.teo.provedor_openai import ProvedorOpenAI

_NAO_AUTENTICADO = HTTPException(
    status_code=status.HTTP_401_UNAUTHORIZED,
    detail={"mensagem": "Sessão expirada. Entre de novo."},
    headers={"WWW-Authenticate": "Bearer"},
)


def obter_relogio() -> Relogio:
    """Trocado por um `RelogioFixo` nos testes (RN-061)."""
    return RelogioDoSistema()


_fabrica_de_sessoes: async_sessionmaker[AsyncSession] | None = None


def _sessoes() -> async_sessionmaker[AsyncSession]:  # pragma: no cover -- abre um engine real
    # contra o Postgres configurado; nos testes a sessão vem da transação do conftest, e cobrir
    # este caminho exigiria um segundo banco por teste sem nada a verificar em troca.
    global _fabrica_de_sessoes
    if _fabrica_de_sessoes is None:
        motor = create_async_engine(obter_configuracoes().banco_url, pool_pre_ping=True)
        _fabrica_de_sessoes = async_sessionmaker(motor, expire_on_commit=False)
    return _fabrica_de_sessoes


async def obter_sessao() -> AsyncIterator[AsyncSession]:
    """Uma sessão por requisição. Nos testes é sobrescrita pela transação do teste."""
    async with _sessoes()() as sessao:  # pragma: no cover -- exercitado só fora do teste, onde a
        # sessão vem da transação do conftest; cobrir aqui exigiria um segundo Postgres por teste.
        yield sessao


def obter_correio_configurado(configuracoes: Config) -> Correio:
    """Sobrescrita nos testes, para o e-mail nunca sair de verdade."""
    return obter_correio(configuracoes)


def obter_provedor(configuracoes: Config) -> ProvedorDeModelo:
    """A chave do modelo fica aqui, no servidor, e só aqui (RN-170).

    Qual provedor atende é configuração, não código: o loop e as ferramentas falam com a mesma
    fronteira, e trocar de modelo é uma linha no `.env`.
    """
    if configuracoes.teo_provedor == "openai":
        return ProvedorOpenAI(configuracoes)
    if configuracoes.teo_provedor == "claude":
        return ProvedorClaude(configuracoes)
    return ProvedorGemini(configuracoes)


def obter_verificador_do_play(configuracoes: Config) -> VerificadorDePlay:
    """Quem confere a compra é o Google, a partir daqui (RN-140)."""
    return obter_verificador(configuracoes)


def obter_conferente_do_play(configuracoes: Config) -> ConferenteDeEmpurrao:
    """Quem confere que o aviso do Play veio mesmo do Pub/Sub configurado (RTDN)."""
    return ConferenteDoGoogle(configuracoes)


Sessao = Annotated[AsyncSession, Depends(obter_sessao)]
Config = Annotated[Configuracoes, Depends(obter_configuracoes)]
Agora = Annotated[Relogio, Depends(obter_relogio)]
CorreioAtual = Annotated[Correio, Depends(obter_correio_configurado)]
ProvedorAtual = Annotated[ProvedorDeModelo, Depends(obter_provedor)]
VerificadorAtual = Annotated[VerificadorDePlay, Depends(obter_verificador_do_play)]
ConferenteAtual = Annotated[ConferenteDeEmpurrao, Depends(obter_conferente_do_play)]


@dataclass(frozen=True, slots=True)
class Portador:
    """Quem está do outro lado do token — e por qual sessão.

    A sessão importa porque "sair" derruba **um** aparelho (`9b`), não todos, e porque trocar a
    senha precisa expulsar quem já estava dentro.
    """

    usuario: tabelas.Usuario
    sessao_id: uuid.UUID


async def obter_portador(
    sessao: Sessao,
    configuracoes: Config,
    relogio: Agora,
    authorization: Annotated[str | None, Header()] = None,
) -> Portador:
    """Resolve o portador do token. Token ausente, inválido ou expirado responde 401 (RN-102)."""
    if authorization is None or not authorization.lower().startswith("bearer "):
        raise _NAO_AUTENTICADO

    lido = seguranca.ler_token_de_acesso(authorization[7:].strip(), configuracoes, relogio.agora())
    if lido is None:
        raise _NAO_AUTENTICADO
    usuario_id, sessao_id = lido

    # A sessão precisa estar viva. Sem esta conferência, o token continuaria valendo até quinze
    # minutos depois de a pessoa trocar a senha justamente para expulsar quem entrou no aparelho
    # dela — e "sair" não teria como derrubar só um aparelho.
    usuario = await sessao.scalar(
        select(tabelas.Usuario)
        .join(tabelas.Sessao, tabelas.Sessao.usuario_id == tabelas.Usuario.id)
        .where(
            tabelas.Usuario.id == usuario_id,
            tabelas.Sessao.id == sessao_id,
            tabelas.Sessao.revogada_em.is_(None),
        )
    )
    if usuario is None:
        raise _NAO_AUTENTICADO
    return Portador(usuario=usuario, sessao_id=sessao_id)


async def obter_usuario(
    portador: Annotated[Portador, Depends(obter_portador)],
    sessao: Sessao,
    relogio: Agora,
    verificador: VerificadorAtual,
) -> tabelas.Usuario:
    """A maioria das rotas só quer saber de quem é o pedido — já com o Pro em dia (RN-141).

    É aqui, e não em cada leitura de `pro_ate`, porque as três (Téo, exportação e o perfil)
    passam por esta dependência. O `commit` é dela: a reconferência é escrita própria, que vale
    mesmo quando a rota que vem depois só lê.
    """
    usuario = portador.usuario
    if await assinatura.renovar_se_vencida(sessao, usuario, relogio.agora(), verificador):
        await sessao.commit()
    return usuario


UsuarioAtual = Annotated[tabelas.Usuario, Depends(obter_usuario)]
PortadorAtual = Annotated[Portador, Depends(obter_portador)]
