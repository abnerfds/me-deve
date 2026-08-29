"""Ambiente do Alembic, confinado ao schema `medeve`.

O Postgres é compartilhado com outra aplicação do usuário. `--autogenerate` compara os modelos
com o banco **inteiro** e, ao encontrar tabelas que não conhece, gera `DROP TABLE` para elas.
As três travas abaixo — `include_schemas`, `include_object` e `version_table_schema` — existem
para que isso não seja possível.

Enquanto o usuário de banco restrito ao schema não existir, as migrations são escritas à mão e
`--autogenerate` fica proibido (ver docs/decisoes.md).
"""

from __future__ import annotations

import asyncio
import os
from typing import Any

from alembic import context
from sqlalchemy import Connection, pool, text
from sqlalchemy.ext.asyncio import async_engine_from_config

from app.configuracoes import SCHEMA
from app.infra.tabelas import Base

config = context.config
target_metadata = Base.metadata


def _url() -> str:
    return config.get_main_option("sqlalchemy.url") or os.environ["BANCO_URL"]


def incluir_objeto(
    objeto: Any, nome: str | None, tipo: str, reflexo: bool, comparar_com: Any
) -> bool:
    """Só deixa passar o que vive no schema `medeve`. Trava contra a outra aplicação."""
    del nome, reflexo, comparar_com
    if tipo == "table":
        return bool(objeto.schema == SCHEMA)
    return True


def _configurar(connection: Connection) -> None:
    context.configure(
        connection=connection,
        target_metadata=target_metadata,
        include_schemas=True,
        include_object=incluir_objeto,
        version_table="alembic_version",
        version_table_schema=SCHEMA,
        compare_type=True,
    )


def rodar_offline() -> None:
    context.configure(
        url=_url(),
        target_metadata=target_metadata,
        literal_binds=True,
        include_schemas=True,
        include_object=incluir_objeto,
        version_table_schema=SCHEMA,
        dialect_opts={"paramstyle": "named"},
    )
    with context.begin_transaction():
        context.run_migrations()


def _migrar(connection: Connection) -> None:
    # A tabela de versão do Alembic mora dentro do schema, então ele precisa existir antes de
    # qualquer migration rodar. Onde o usuário do banco não tiver permissão de criar schema —
    # que é o caso do banco compartilhado —, quem cria é o DBA, e este comando não faz nada.
    connection.execute(text(f'CREATE SCHEMA IF NOT EXISTS "{SCHEMA}"'))
    _configurar(connection)
    with context.begin_transaction():
        context.run_migrations()


async def rodar_online() -> None:
    secao: dict[str, Any] = dict(config.get_section(config.config_ini_section) or {})
    secao["sqlalchemy.url"] = _url()
    engine = async_engine_from_config(secao, prefix="sqlalchemy.", poolclass=pool.NullPool)
    async with engine.connect() as conexao:
        await conexao.run_sync(_migrar)
        await conexao.commit()
    await engine.dispose()


if context.is_offline_mode():
    rodar_offline()
else:
    asyncio.run(rodar_online())
