"""Infraestrutura de teste da API.

O Postgres sobe pelo **Testcontainers**, não por um serviço declarado no workflow nem por um
`docker compose` que cada pessoa precisa lembrar de ligar: a mesma imagem roda no CI e na máquina
de quem desenvolve, sem ninguém instalar Postgres.

O container é de **sessão** e as migrations rodam uma vez só. O isolamento entre testes vem do
rollback da transação — é a diferença entre uma suíte de segundos e uma de minutos.
"""

from __future__ import annotations

import asyncio
from collections.abc import AsyncIterator, Iterator

import pytest
from alembic import command
from alembic.config import Config
from sqlalchemy import text
from sqlalchemy.ext.asyncio import (
    AsyncConnection,
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.pool import NullPool
from testcontainers.community.postgres import PostgresContainer

from app.configuracoes import SCHEMA

#: A mesma imagem do Postgres da VM do usuário — testar numa major e rodar em outra devolve
#: exatamente a classe de bug que esta suíte existe para pegar.
IMAGEM_POSTGRES = "postgres:18.3-alpine3.23"


@pytest.fixture(scope="session")
def postgres() -> Iterator[PostgresContainer]:
    """Um Postgres de verdade, descartável, para a sessão inteira de testes."""
    with PostgresContainer(IMAGEM_POSTGRES, driver="asyncpg") as container:
        yield container


def _subir_migrations(url: str) -> None:
    """Roda `alembic upgrade head`. Chamado numa thread: o env.py abre o próprio event loop."""
    configuracao = Config("alembic.ini")
    configuracao.set_main_option("sqlalchemy.url", url)
    command.upgrade(configuracao, "head")


@pytest.fixture(scope="session")
async def engine(postgres: PostgresContainer) -> AsyncIterator[AsyncEngine]:
    """Banco migrado uma vez por sessão."""
    url = postgres.get_connection_url()
    motor = create_async_engine(url, poolclass=NullPool)
    async with motor.begin() as conexao:
        await conexao.execute(text(f'CREATE SCHEMA IF NOT EXISTS "{SCHEMA}"'))
    await asyncio.to_thread(_subir_migrations, url)
    yield motor
    await motor.dispose()


@pytest.fixture
async def conexao(engine: AsyncEngine) -> AsyncIterator[AsyncConnection]:
    """Uma transação por teste, sempre revertida no fim.

    Nenhum teste enxerga o que outro escreveu, e a ordem de execução deixa de importar — que é
    o que permite rodar a suíte com `pytest-randomly` sem medo.
    """
    conn = await engine.connect()
    transacao = await conn.begin()
    try:
        yield conn
    finally:
        await transacao.rollback()
        await conn.close()


@pytest.fixture
async def sessao(conexao: AsyncConnection) -> AsyncIterator[AsyncSession]:
    """Sessão ORM presa à transação do teste."""
    fabrica = async_sessionmaker(bind=conexao, expire_on_commit=False, autoflush=False)
    async with fabrica() as s:
        yield s
