"""Cliente HTTP de teste — app real, Postgres real, relógio parado.

Só três coisas são falsas aqui: o relógio (RN-061), o correio e, mais adiante, o provedor do
Téo. Banco, rotas, autenticação e serialização são os de produção — é o que faz o verde desta
camada significar alguma coisa.
"""

from __future__ import annotations

import inspect
from collections.abc import AsyncIterator, Awaitable, Callable, Iterator
from typing import Any

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient
from sqlalchemy.ext.asyncio import AsyncConnection, AsyncSession, async_sessionmaker

from app.configuracoes import Configuracoes, obter_configuracoes
from app.dependencias import (
    obter_correio_configurado,
    obter_provedor,
    obter_relogio,
    obter_sessao,
    obter_verificador_do_play,
)
from app.dominio.relogio import Relogio
from app.infra.email import CorreioSilencioso
from app.infra.play import CompraDoPlay, PlayIndisponivel
from app.principal import criar_app
from tests.dominio import cenario
from tests.teo.roteiro import ProvedorRoteirizado

#: Segredo só de teste — 40 caracteres para satisfazer o mínimo da configuração.
SEGREDO_DE_TESTE = "segredo-de-teste-que-nao-vai-para-lugar-nenhum"


@pytest.fixture
def configuracoes() -> Configuracoes:
    return Configuracoes(
        banco_url="postgresql+asyncpg://nao-usado/nao-usado",
        jwt_segredo=SEGREDO_DE_TESTE,
    )


@pytest.fixture
def relogio() -> Relogio:
    """O instante do retrato canônico do design: 27/08/2026, 10h30 em São Paulo."""
    return cenario.RELOGIO


@pytest.fixture
async def sessao_da_api(conexao: AsyncConnection) -> AsyncIterator[AsyncSession]:
    """Sessão presa à transação do teste.

    `join_transaction_mode="create_savepoint"` faz o `commit()` das rotas soltar um savepoint em
    vez de gravar de verdade — o rollback do teste continua limpando tudo.
    """
    fabrica = async_sessionmaker(
        bind=conexao,
        expire_on_commit=False,
        join_transaction_mode="create_savepoint",
    )
    async with fabrica() as s:
        yield s


@pytest.fixture
def correio() -> CorreioSilencioso:
    """Guarda o que "seria enviado". Rede nunca é tocada em teste."""
    return CorreioSilencioso()


class VerificadorRoteirizado:
    """O Google Play de mentira. Nenhum teste fala com a loja."""

    def __init__(self) -> None:
        self.resposta: CompraDoPlay | Exception = PlayIndisponivel("nada roteirizado")
        self.consultados: list[str] = []
        self.cancelados: list[str] = []
        self.falha_ao_cancelar: Exception | None = None
        #: Chamado no instante da consulta — para ver o que o servidor segura enquanto espera, ou
        #: para fazer outra coisa acontecer **enquanto** o Google responde (a revogação, RN-154).
        self.ao_consultar: Callable[[], Awaitable[None] | None] | None = None

    def responder_com(self, resposta: CompraDoPlay | Exception) -> None:
        self.resposta = resposta

    async def consultar(self, token_de_compra: str) -> CompraDoPlay:
        self.consultados.append(token_de_compra)
        if self.ao_consultar is not None:
            resultado = self.ao_consultar()
            if inspect.isawaitable(resultado):
                await resultado
        if isinstance(self.resposta, Exception):
            raise self.resposta
        return self.resposta

    async def cancelar(self, produto: str, token_de_compra: str) -> None:
        self.cancelados.append(token_de_compra)
        if self.falha_ao_cancelar is not None:
            raise self.falha_ao_cancelar


@pytest.fixture
def play() -> VerificadorRoteirizado:
    return VerificadorRoteirizado()


@pytest.fixture
def provedor() -> Iterator[ProvedorRoteirizado]:
    """O modelo é roteirizado em toda a suíte: a chave do Gemini nunca sai do servidor, e o
    teste não pode depender de rede nem de resposta variável.

    No fim, o roteiro tem de estar vazio. Resposta programada e não consumida quer dizer que o
    loop deu uma volta a **menos** do que o teste supunha — o espelho de acabar antes da hora, e
    igualmente invisível se ninguém conferir.
    """
    roteirizado = ProvedorRoteirizado()
    yield roteirizado
    assert not roteirizado.roteiro, (
        f"sobraram {len(roteirizado.roteiro)} respostas no roteiro do modelo — "
        "o loop chamou o modelo menos vezes do que o teste programou"
    )


@pytest.fixture
def aplicacao(
    sessao_da_api: AsyncSession,
    relogio: Relogio,
    configuracoes: Configuracoes,
    correio: CorreioSilencioso,
    provedor: ProvedorRoteirizado,
    play: VerificadorRoteirizado,
) -> FastAPI:
    app = criar_app()

    async def _sessao() -> AsyncIterator[AsyncSession]:
        yield sessao_da_api

    app.dependency_overrides[obter_sessao] = _sessao
    app.dependency_overrides[obter_relogio] = lambda: relogio
    app.dependency_overrides[obter_configuracoes] = lambda: configuracoes
    app.dependency_overrides[obter_correio_configurado] = lambda: correio
    app.dependency_overrides[obter_provedor] = lambda: provedor
    app.dependency_overrides[obter_verificador_do_play] = lambda: play
    return app


@pytest.fixture
async def cliente(aplicacao: FastAPI) -> AsyncIterator[AsyncClient]:
    transporte = ASGITransport(app=aplicacao)
    async with AsyncClient(transport=transporte, base_url="http://teste") as c:
        yield c


class Conta:
    """Uma conta criada de verdade, com o cabeçalho pronto."""

    def __init__(self, dados: dict[str, Any]) -> None:
        self.id: str = dados["perfil"]["id"]
        self.nome: str = dados["perfil"]["nome"]
        self.email: str = dados["perfil"]["email"]
        self.token: str = dados["sessao"]["token_de_acesso"]
        self.token_de_renovacao: str = dados["sessao"]["token_de_renovacao"]

    @property
    def cabecalho(self) -> dict[str, str]:
        return {"Authorization": f"Bearer {self.token}"}


async def criar_conta(
    cliente: AsyncClient, email: str = "marina@gmail.com", senha: str = "senha-boa"
) -> Conta:
    resposta = await cliente.post(
        "/auth/cadastro", json={"nome": "Marina", "email": email, "senha": senha}
    )
    assert resposta.status_code == 201, resposta.text
    return Conta(resposta.json())


@pytest.fixture
async def marina(cliente: AsyncClient) -> Conta:
    return await criar_conta(cliente, "marina@gmail.com")


@pytest.fixture
async def bob(cliente: AsyncClient) -> Conta:
    """O invasor das varreduras de isolamento."""
    return await criar_conta(cliente, "bob@gmail.com")


def token_do_link(correio: CorreioSilencioso) -> str:
    """Extrai o token do link do último e-mail — é o que o navegador faz ao abrir a página.

    O token viaja no fragmento (`#t=…`), que nunca chega ao servidor: é o que o mantém fora do
    log de acesso.
    """
    _, link = correio.enviados[-1]
    return link.split("#t=", 1)[1]
