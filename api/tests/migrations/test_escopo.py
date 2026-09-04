"""Migrations — protegendo a outra aplicação que divide o Postgres.

Três testes, conforme `docs/estrategia-de-testes.html`:
1. sobe do zero;
2. não deriva do modelo;
3. não invade nada fora do schema `medeve`.

O terceiro é análise de texto e não precisa de banco: é a trava que pega a migration errada
**antes** de ela chegar perto de um Postgres com dados de outra aplicação.
"""

from __future__ import annotations

import asyncio
import re
from pathlib import Path

import pytest
from alembic.autogenerate import compare_metadata
from alembic.config import Config
from alembic.migration import MigrationContext
from sqlalchemy import Connection, inspect, text
from sqlalchemy.ext.asyncio import create_async_engine
from sqlalchemy.pool import NullPool
from testcontainers.community.postgres import PostgresContainer

from app.configuracoes import SCHEMA
from app.infra.tabelas import Base
from tests.conftest import IMAGEM_POSTGRES, _subir_migrations

DIRETORIO_DAS_MIGRATIONS = Path(__file__).resolve().parents[2] / "app" / "migrations" / "versions"

#: Qualquer referência a um schema que não seja o nosso reprova o teste.
_SCHEMA_PROIBIDO = re.compile(r"\b(public|information_schema|pg_catalog)\s*\.", re.IGNORECASE)

_OPERACOES_DESTRUTIVAS = ("drop_table", "drop_schema", "drop_index", "drop_constraint")

#: O schema que uma operação destrutiva pode nomear — o nosso, e mais nenhum.
_SCHEMA_PERMITIDO = re.compile(rf"""schema\s*=\s*(SCHEMA|ESQUEMA|["']{SCHEMA}["'])""")


def violacoes_destrutivas(corpo: str) -> list[str]:
    """As chamadas `drop_*` que não dizem, explicitamente, que é dentro de `medeve`.

    Checar só a presença de `schema=` deixava passar `schema="public"`, que é exatamente a
    linha que derrubaria a tabela da outra aplicação.
    """
    achados = []
    for operacao in _OPERACOES_DESTRUTIVAS:
        for chamada in re.finditer(rf"{operacao}\((.*?)\)", corpo, re.DOTALL):
            argumentos = chamada.group(1)
            if not _SCHEMA_PERMITIDO.search(argumentos):
                achados.append(f"{operacao}({argumentos[:80]})")
    return achados


def _tabelas_dos_modelos() -> set[str]:
    """O que os modelos declaram, sem o schema na frente.

    Escrita à mão, esta lista envelhecia calada: ficou dois nomes atrás (`teo_propostas` e
    `exportacoes`) sem nada acusar, porque a asserção pedia **superconjunto** — uma migration
    que não criasse a tabela nova passava. Agora a fonte é o metadata, e a comparação é exata.
    """
    from app.infra.tabelas import Base

    return {nome.split(".")[-1] for nome in Base.metadata.tables}


def _arquivos_de_migration() -> list[Path]:
    return sorted(p for p in DIRETORIO_DAS_MIGRATIONS.glob("*.py") if p.name != "__init__.py")


def test_existe_ao_menos_uma_migration() -> None:
    """Sem isto, os dois testes abaixo passariam por vacuidade."""
    assert _arquivos_de_migration()


@pytest.mark.parametrize("arquivo", _arquivos_de_migration(), ids=lambda p: p.name)
def test_migration_nao_referencia_schema_de_fora(arquivo: Path) -> None:
    """O Postgres é compartilhado: nenhuma migration pode olhar para fora de `medeve`."""
    corpo = arquivo.read_text(encoding="utf-8")
    achado = _SCHEMA_PROIBIDO.search(corpo)
    assert achado is None, f"{arquivo.name} referencia schema fora de '{SCHEMA}': {achado}"


@pytest.mark.parametrize("arquivo", _arquivos_de_migration(), ids=lambda p: p.name)
def test_operacao_destrutiva_so_dentro_do_nosso_schema(arquivo: Path) -> None:
    """`drop_*` sem `schema=medeve` explícito derrubaria tabela da outra aplicação."""
    achados = violacoes_destrutivas(arquivo.read_text(encoding="utf-8"))
    assert achados == [], f"{arquivo.name}: destrutiva sem o schema certo — {achados}"


@pytest.mark.parametrize(
    ("linha", "aceita"),
    [
        ('op.drop_table("devedores", schema=SCHEMA)', True),
        ('op.drop_table("devedores", schema=ESQUEMA)', True),
        ('op.drop_index("ix_x", table_name="devedores", schema="medeve")', True),
        # As três que a trava existe para pegar.
        ('op.drop_table("usuarios")', False),
        ('op.drop_table("usuarios", schema="public")', False),
        ('op.drop_constraint("fk", "dividas", schema="outra_app")', False),
    ],
    ids=lambda v: v if isinstance(v, str) else "",
)
def test_a_propria_trava_pega_o_schema_errado(linha: str, aceita: bool) -> None:
    """Hoje nenhuma migration tem `drop_*`: sem estes casos, a trava passaria por vacuidade."""
    assert (violacoes_destrutivas(linha) == []) is aceita


def test_nenhuma_tabela_persiste_status_de_divida() -> None:
    """RN-054 — o status é derivado da data na leitura; gravado, ficaria defasado à meia-noite.

    Uma coluna `status` (ou `atrasada`, ou `dias_de_atraso`) em qualquer tabela é o começo de um
    job noturno que o produto não tem e não quer.
    """
    proibidas = {"status", "atrasada", "esta_atrasada", "dias_de_atraso"}
    for tabela in Base.metadata.tables.values():
        achadas = proibidas & {coluna.name for coluna in tabela.columns}
        assert achadas == set(), f"{tabela.name} persiste status derivado: {achadas}"


def test_toda_tabela_do_modelo_tem_o_schema_medeve() -> None:
    """A `MetaData` inteira precisa nascer presa ao schema; um `schema=None` vaza para o public."""
    for tabela in Base.metadata.tables.values():
        assert tabela.schema == SCHEMA, f"{tabela.name} está fora de '{SCHEMA}'"


# ---------------------------------------------------------------------------
# Testes com banco: sobe do zero e não deriva
# ---------------------------------------------------------------------------


@pytest.mark.lento
def test_sobe_do_zero_em_banco_vazio() -> None:
    """Banco limpo, `upgrade head`, e as dez tabelas existem — só dentro de `medeve`."""

    async def _verificar(url: str) -> None:
        motor = create_async_engine(url, poolclass=NullPool)
        try:
            async with motor.begin() as conexao:
                await conexao.execute(text(f'CREATE SCHEMA IF NOT EXISTS "{SCHEMA}"'))
            await asyncio.to_thread(_subir_migrations, url)
            async with motor.connect() as conexao:
                tabelas = await conexao.run_sync(
                    lambda sync: set(inspect(sync).get_table_names(schema=SCHEMA))
                )
                no_public = await conexao.run_sync(
                    lambda sync: set(inspect(sync).get_table_names(schema="public"))
                )
        finally:
            await motor.dispose()

        assert tabelas - {"alembic_version"} == _tabelas_dos_modelos()
        assert "alembic_version" in tabelas
        assert no_public == set(), f"a migration criou tabela no public: {no_public}"

    with PostgresContainer(IMAGEM_POSTGRES, driver="asyncpg") as container:
        asyncio.run(_verificar(container.get_connection_url()))


def _diferencas(sync: Connection) -> list[object]:
    contexto = MigrationContext.configure(
        sync,
        opts={
            "include_schemas": True,
            "version_table_schema": SCHEMA,
            "include_object": lambda obj, nome, tipo, reflexo, comparar: (
                obj.schema == SCHEMA if tipo == "table" else True
            ),
        },
    )
    return list(compare_metadata(contexto, Base.metadata))


@pytest.mark.lento
async def test_migrations_nao_derivam_dos_modelos(engine: object) -> None:
    """Depois do `upgrade`, comparar modelos com o banco precisa dar vazio.

    Se der com conteúdo, alguém mexeu no modelo e esqueceu a migration — e o app ia quebrar em
    produção, não aqui. A comparação é só de leitura: não gera nem aplica nada.
    """
    from sqlalchemy.ext.asyncio import AsyncEngine

    assert isinstance(engine, AsyncEngine)
    async with engine.connect() as conexao:
        diferencas = await conexao.run_sync(_diferencas)
    assert diferencas == [], f"modelo e migrations divergiram: {diferencas}"


def test_configuracao_do_alembic_esta_presa_ao_schema() -> None:
    """`version_table_schema` errado põe a tabela de controle no public da outra aplicação."""
    configuracao = Config("alembic.ini")
    assert configuracao.get_main_option("script_location") == "app/migrations"
    env = (Path("app") / "migrations" / "env.py").read_text(encoding="utf-8")
    assert "version_table_schema=SCHEMA" in env
    assert "include_object=incluir_objeto" in env
    assert "include_schemas=True" in env
