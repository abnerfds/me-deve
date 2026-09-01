"""Infraestrutura de teste da API.

O Postgres sobe pelo **Testcontainers**, não por um serviço declarado no workflow nem por um
`docker compose` que cada pessoa precisa lembrar de ligar: a mesma imagem roda no CI e na máquina
de quem desenvolve, sem ninguém instalar Postgres.

O container é de **sessão** e as migrations rodam uma vez só. O isolamento entre testes vem do
rollback da transação — é a diferença entre uma suíte de segundos e uma de minutos.
"""

from __future__ import annotations

import asyncio
import os
from collections.abc import AsyncIterator, Iterator

import hypothesis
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

# ---------------------------------------------------------------------------
# Hypothesis — determinismo
# ---------------------------------------------------------------------------
#
# Sem perfil, o `deadline` padrão (200ms) reprova um exemplo que só demorou porque o CI estava
# carregado, e o `pytest-randomly` reseeda os exemplos a cada execução — vermelho que não se
# reproduz. Aqui as invariantes rodam sem prazo e com a mesma semente: quebrou uma vez, quebra
# de novo, e a suíte não falha por timing.
hypothesis.settings.register_profile(
    "medeve",
    hypothesis.settings(
        deadline=None,
        derandomize=True,
        suppress_health_check=[hypothesis.HealthCheck.too_slow],
    ),
)
hypothesis.settings.load_profile("medeve")

#: A mesma imagem do Postgres da VM do usuário — testar numa major e rodar em outra devolve
#: exatamente a classe de bug que esta suíte existe para pegar.
IMAGEM_POSTGRES = "postgres:18.3-alpine3.23"


class _BancoJaDePe:
    """Um Postgres que alguém subiu antes — o mesmo contrato que o container oferece."""

    def __init__(self, url: str) -> None:
        self._url = url

    def get_connection_url(self) -> str:
        return self._url


@pytest.fixture(autouse=True, scope="session")
def documentacao_ligada() -> Iterator[None]:
    """A suíte liga `/docs` explicitamente.

    O padrão da aplicação é fechado — configuração de segurança que falha aberta chega assim em
    produção. `test_contrato.py` precisa de `/openapi.json` para conferir que o contrato diz a
    verdade, então quem quer a documentação a pede, aqui como na VM.
    """
    anterior = os.environ.get("MEDEVE_DOCS")
    os.environ["MEDEVE_DOCS"] = "1"
    yield
    if anterior is None:
        del os.environ["MEDEVE_DOCS"]
    else:
        os.environ["MEDEVE_DOCS"] = anterior


@pytest.fixture(scope="session")
def postgres() -> Iterator[PostgresContainer | _BancoJaDePe]:
    """Um Postgres de verdade, descartável, para a sessão inteira de testes.

    `BANCO_DE_TESTE_URL` aponta para um que já esteja de pé: numa máquina lenta, subir o
    container custa mais que a suíte inteira, e quem está iterando não devia pagar isso a cada
    execução. Sem a variável — que é o caso do CI —, cada execução sobe o seu, que é o que
    garante que a suíte não dependa de estado deixado por outra.
    """
    externo = os.environ.get("BANCO_DE_TESTE_URL")
    if externo:
        yield _BancoJaDePe(externo)
        return
    with PostgresContainer(IMAGEM_POSTGRES, driver="asyncpg") as container:
        yield container


#: Número arbitrário e fixo — só precisa ser o mesmo em toda execução da suíte.
_TRAVA = 8_312_004


async def _conferir_o_banco_externo(motor: AsyncEngine) -> AsyncConnection:
    """O que o container daria de graça e o banco reaproveitado não dá.

    Com `BANCO_DE_TESTE_URL`, `alembic upgrade head` vira no-op sobre um schema já migrado e o
    que os testes de concorrência commitam de verdade sobrevive à execução — foram medidas duas
    contas e duas sessões vivas de uma execução anterior. Estado que atravessa execuções é o
    ponto onde a suíte deixa de ser determinística sem que nada acuse, então aqui ele é apagado
    e a versão do servidor é conferida contra a imagem que o CI e a VM usam: § 08 da estratégia
    — "diferença de versão em teste é bug adiado".
    """
    esperada = IMAGEM_POSTGRES.split(":")[1].split("-")[0]
    # A conexão fica **aberta** e é devolvida: a trava do Postgres vive enquanto a conexão que a
    # tomou viver, e um `async with` a soltaria no fim deste bloco — cadeado que não tranca nada.
    conexao = await motor.connect()
    try:
        # Trava de sessão: o container é de uma execução só, mas o banco reaproveitado é de quem
        # chegar. Duas execuções ao mesmo tempo apagam os dados uma da outra na subida, e o
        # resultado é vermelho em teste que não tem defeito nenhum — foi o que aconteceu com dois
        # revisores rodando junto. A trava é do Postgres e cai sozinha quando a conexão morre, o
        # que evita deixar cadeado para trás quando a suíte é interrompida com Ctrl-C.
        if not await conexao.scalar(text(f"SELECT pg_try_advisory_lock({_TRAVA})")):
            raise RuntimeError(
                "outra execução da suíte já está usando BANCO_DE_TESTE_URL. Espere ela "
                "terminar, ou rode sem a variável para subir um container só seu."
            )
        versao = str(await conexao.scalar(text("SHOW server_version")))
        if not versao.startswith(esperada):
            raise RuntimeError(
                f"BANCO_DE_TESTE_URL aponta para o Postgres {versao}, e a suíte roda no "
                f"{esperada} ({IMAGEM_POSTGRES}). Suba o banco certo ou tire a variável."
            )
        # `usuarios` é a raiz: devedores, dívidas, pagamentos, sessões e o resto caem com ela.
        await conexao.execute(text(f'DELETE FROM "{SCHEMA}".usuarios'))
        await conexao.commit()
    except BaseException:
        await conexao.close()
        raise
    return conexao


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
    travada = await _conferir_o_banco_externo(motor) if isinstance(postgres, _BancoJaDePe) else None
    yield motor
    if travada is not None:
        await travada.close()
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
