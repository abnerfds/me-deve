"""A trava do atalho de desenvolvimento (`BANCO_DE_TESTE_URL`).

O container é de uma execução só; o banco reaproveitado é de quem chegar. Como a suíte apaga
`medeve.usuarios` na subida — senão o que os testes de concorrência commitam sobrevive à
execução —, duas execuções ao mesmo tempo destroem os dados uma da outra e o resultado é vermelho
em teste que não tem defeito nenhum. Aconteceu de verdade, com dois agentes rodando junto:
`test_carencia_aparece_no_perfil` estourou `KeyError` por interferência.
"""

from __future__ import annotations

import os

import pytest
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncEngine

from tests import conftest
from tests.conftest import _TRAVA, _conferir_o_banco_externo


async def test_a_segunda_execucao_no_mesmo_banco_e_recusada(engine: AsyncEngine) -> None:
    """Com a trava já tomada, a subida para com uma mensagem que diz o que fazer."""
    async with engine.connect() as outra:
        # Rodando com `BANCO_DE_TESTE_URL`, quem já detém a trava é a própria sessão de testes,
        # e o `try_lock` daqui volta falso — que é exatamente o estado que o teste quer. Com
        # container, ninguém detém e a trava é tomada aqui. Nos dois casos a conferência precisa
        # recusar, e sem chegar ao `DELETE` que ela faz depois.
        tomei = bool(await outra.scalar(text(f"SELECT pg_try_advisory_lock({_TRAVA})")))
        # Rodando com `BANCO_DE_TESTE_URL`, `tomei` **tem** que ser falso: a trava está com a
        # sessão de testes, presa numa conexão que fica aberta até o fim. Sem esta linha, a
        # regressão que importa — soltar a trava cedo demais, que é o que o `async with
        # motor.begin()` fazia — passava despercebida, porque o teste tomava a trava sozinho e
        # provava só a recusa sob contenção.
        if os.environ.get("BANCO_DE_TESTE_URL"):
            assert not tomei, "a suíte não está segurando a trava do banco reaproveitado"
        try:
            with pytest.raises(RuntimeError, match="outra execução da suíte"):
                await _conferir_o_banco_externo(engine)
        finally:
            if tomei:
                await outra.scalar(text(f"SELECT pg_advisory_unlock({_TRAVA})"))


async def test_a_trava_e_solta_quando_a_conexao_morre(engine: AsyncEngine) -> None:
    """Trava de sessão do Postgres, e não linha numa tabela: Ctrl-C não deixa cadeado para trás."""
    # Número vizinho, para não disputar com a trava que a própria sessão pode estar segurando.
    outra_trava = _TRAVA + 1
    async with engine.connect() as primeira:
        assert await primeira.scalar(text(f"SELECT pg_try_advisory_lock({outra_trava})"))

    async with engine.connect() as segunda:
        assert await segunda.scalar(text(f"SELECT pg_try_advisory_lock({outra_trava})"))
        await segunda.scalar(text(f"SELECT pg_advisory_unlock({outra_trava})"))


async def test_a_trava_e_segurada_ate_a_suite_terminar(
    engine: AsyncEngine, monkeypatch: pytest.MonkeyPatch
) -> None:
    """A regressão que importa não é a recusa: é soltar a trava cedo demais.

    A versão anterior tomava a trava dentro de um `async with motor.begin()`, e a conexão morria
    no fim do bloco — cadeado aberto antes do primeiro teste rodar. O teste que existia aqui
    tomava a trava sozinho e provava só a recusa sob contenção, então a versão quebrada passava
    verde. A `assert not tomei` acima só cobre isso quando a suíte roda com `BANCO_DE_TESTE_URL`,
    que não é como o CI roda.

    Aqui a conferência é chamada com uma trava própria — livre nos dois caminhos — e o que se
    exige é que a conexão devolvida **continue** segurando o cadeado, e o solte ao fechar.
    """
    monkeypatch.setattr(conftest, "_TRAVA", _TRAVA + 2)

    travada = await _conferir_o_banco_externo(engine)
    try:
        async with engine.connect() as outra:
            livre = await outra.scalar(text(f"SELECT pg_try_advisory_lock({_TRAVA + 2})"))
            assert not livre, "a trava foi solta antes de a suíte terminar"
    finally:
        await travada.close()

    async with engine.connect() as depois:
        assert await depois.scalar(text(f"SELECT pg_try_advisory_lock({_TRAVA + 2})"))
        await depois.scalar(text(f"SELECT pg_advisory_unlock({_TRAVA + 2})"))
