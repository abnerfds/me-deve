"""Dependências do FastAPI — sessão, relógio, configuração e usuário autenticado."""

from __future__ import annotations

from collections.abc import AsyncIterator
from typing import Annotated

from fastapi import Depends, Header, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.configuracoes import Configuracoes, obter_configuracoes
from app.dominio.relogio import Relogio, RelogioDoSistema
from app.infra import seguranca, tabelas
from app.infra.email import Correio, obter_correio
from app.infra.play import VerificadorDePlay, obter_verificador
from app.teo.provedor import ProvedorDeModelo, ProvedorGemini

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
    """A chave do modelo fica aqui, no servidor, e só aqui (RN-170)."""
    return ProvedorGemini(configuracoes)


def obter_verificador_do_play(configuracoes: Config) -> VerificadorDePlay:
    """Quem confere a compra é o Google, a partir daqui (RN-140)."""
    return obter_verificador(configuracoes)


Sessao = Annotated[AsyncSession, Depends(obter_sessao)]
Config = Annotated[Configuracoes, Depends(obter_configuracoes)]
Agora = Annotated[Relogio, Depends(obter_relogio)]
CorreioAtual = Annotated[Correio, Depends(obter_correio_configurado)]
ProvedorAtual = Annotated[ProvedorDeModelo, Depends(obter_provedor)]
VerificadorAtual = Annotated[VerificadorDePlay, Depends(obter_verificador_do_play)]


async def obter_usuario(
    sessao: Sessao,
    configuracoes: Config,
    relogio: Agora,
    authorization: Annotated[str | None, Header()] = None,
) -> tabelas.Usuario:
    """Resolve o portador do token. Token ausente, inválido ou expirado responde 401 (RN-102)."""
    if authorization is None or not authorization.lower().startswith("bearer "):
        raise _NAO_AUTENTICADO

    usuario_id = seguranca.ler_token_de_acesso(
        authorization[7:].strip(), configuracoes, relogio.agora()
    )
    if usuario_id is None:
        raise _NAO_AUTENTICADO

    usuario = await sessao.scalar(select(tabelas.Usuario).where(tabelas.Usuario.id == usuario_id))
    if usuario is None:
        raise _NAO_AUTENTICADO
    return usuario


UsuarioAtual = Annotated[tabelas.Usuario, Depends(obter_usuario)]
